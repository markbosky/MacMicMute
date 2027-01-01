import AppKit
import CoreAudio
import Foundation

private typealias Address = AudioObjectPropertyAddress

private func address(_ selector: AudioObjectPropertySelector,
                     scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> Address {
    Address(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

private let system = AudioObjectID(kAudioObjectSystemObject)
private let defaultInput = address(kAudioHardwarePropertyDefaultInputDevice)
private let mute = address(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeInput)
private let alive = address(kAudioDevicePropertyDeviceIsAlive)

private func check(_ status: OSStatus, failure: InputIssue = .unreadable) throws {
    guard status != noErr else { return }
    if status == kAudioDevicePermissionsError { throw InputIssue.denied }
    throw failure
}

private func readWord(_ id: AudioObjectID, _ property: Address) throws -> (value: UInt32, size: UInt32) {
    var property = property
    var value: UInt32 = 0
    var size = UInt32(MemoryLayout.size(ofValue: value))
    try check(AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value))
    return (value, size)
}

private func number(_ id: AudioObjectID, _ property: Address) throws -> UInt32 {
    let word = try readWord(id, property)
    guard word.size == MemoryLayout<UInt32>.size else { throw InputIssue.unreadable }
    return word.value
}

private func stringProperty(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) throws -> String {
    var property = address(selector)
    var result: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout.size(ofValue: result))
    try check(AudioObjectGetPropertyData(id, &property, 0, nil, &size, &result))
    guard let value = result?.takeRetainedValue(), size == MemoryLayout.size(ofValue: result),
          CFGetTypeID(value) == CFStringGetTypeID() else { throw InputIssue.unreadable }
    return value as String
}

// All mutable state is confined to queue. HAL callbacks only enqueue invalidations.
final class CoreAudioInput: InputDevice, @unchecked Sendable {
    private let queue = DispatchQueue(label: "MacMicMute.CoreAudio")
    private var listeners: [(AudioObjectID, Address, AudioObjectPropertyListenerBlock)] = []
    private var token: InputToken?
    // Transient only. Numeric device IDs may be reused after a disconnect.
    private var boundUID: String?
    private var name: String?
    private var generation: UInt64?
    private var receive: Reply<Reading>?

    func observe(generation: UInt64, receive: @escaping Reply<Reading>) {
        queue.async { [self] in
            detach()
            self.generation = generation
            self.receive = receive
            let reading = bind()
            DispatchQueue.main.async { receive(reading) }
        }
    }

    private func bind() -> Reading {
        do {
            try listen(system, address(kAudioHardwarePropertyServiceRestarted))
            try listen(system, defaultInput)
            let id = try number(system, defaultInput)
            guard id != kAudioObjectUnknown, let generation else { throw InputIssue.noInput }
            let input = InputToken(id: id, generation: generation)
            token = input
            name = Snapshot.displayName((try? stringProperty(id, kAudioObjectPropertyName)) ?? "")
            try listen(id, alive)
            var property = mute
            guard AudioObjectHasProperty(id, &property) else { throw InputIssue.unsupported }
            let uid = try stringProperty(id, kAudioDevicePropertyDeviceUID)
            guard !uid.isEmpty else { throw InputIssue.unreadable }
            boundUID = uid
            try listen(id, mute, isMute: true)
            return snapshot(input)
        } catch {
            return .unavailable(error as? InputIssue ?? .unreadable, name: name)
        }
    }

    private func snapshot(_ input: InputToken) -> Reading {
        guard token == input, let name else { return .routeChanged }
        do {
            let id = input.id
            guard try number(system, defaultInput) == id else { return .routeChanged }
            guard try number(id, alive) == 1 else { throw InputIssue.unreadable }
            var property = mute
            guard AudioObjectHasProperty(id, &property) else { throw InputIssue.unsupported }
            var writable = DarwinBoolean(false)
            try check(AudioObjectIsPropertySettable(id, &property, &writable))
            let word = try readWord(id, mute)
            let muted = try Snapshot.decodeMute(word.value, size: word.size)
            guard writable.boolValue else { throw InputIssue.readOnly }
            guard let boundUID else { throw InputIssue.unreadable }
            let uid = try stringProperty(id, kAudioDevicePropertyDeviceUID)
            guard try number(system, defaultInput) == id else { return .routeChanged }
            // If the ID stayed the same but its identity changed, wait for a route
            // notification or manual refresh instead of repeatedly rebinding.
            guard uid.utf8.elementsEqual(boundUID.utf8) else { throw InputIssue.unreadable }
            return .ready(Snapshot(token: input, name: name, muted: muted))
        } catch {
            return .unavailable(error as? InputIssue ?? .unreadable, name: name)
        }
    }

    private func listen(_ id: AudioObjectID, _ property: Address, isMute: Bool = false) throws {
        var property = property
        let block: AudioObjectPropertyListenerBlock = { [weak self, generation] _, _ in
            self?.queue.async { [weak self] in
                guard let self, self.generation == generation, let receive = self.receive else { return }
                let result: Reading
                if isMute, let input = self.token {
                    result = self.snapshot(input)
                } else {
                    self.token = nil
                    result = .routeChanged
                }
                DispatchQueue.main.async { receive(result) }
            }
        }
        try check(AudioObjectAddPropertyListenerBlock(id, &property, queue, block), failure: .observationFailed)
        listeners.append((id, property, block))
    }

    func read(_ token: InputToken, completion: @escaping Reply<Reading>) {
        queue.async { [self] in
            let reading = snapshot(token)
            DispatchQueue.main.async { completion(reading) }
        }
    }

    func setMuted(_ muted: Bool, expecting: Snapshot, permit: WritePermit, completion: @escaping Reply<Submission>) {
        queue.async { [self] in
            guard permit.isValid else { return }
            let result = submitChange(to: muted, expecting: expecting, permit: permit) {
                snapshot(expecting.token)
            } write: { desired in
                var property = mute
                var value: UInt32 = desired ? 1 : 0
                try check(AudioObjectSetPropertyData(expecting.token.id, &property, 0, nil,
                                                     UInt32(MemoryLayout.size(ofValue: value)), &value))
            }
            DispatchQueue.main.async { completion(result) }
        }
    }

    func stop(completion: @escaping Reply<Void>) {
        queue.async { [self] in
            detach()
            // AppKit can wait for a termination reply inside a main-queue task.
            // Its nested run loop can service a run-loop block, but not that queue.
            RunLoop.main.perform(inModes: [.common, .default, .modalPanel]) {
                MainActor.assumeIsolated { completion(()) }
            }
        }
    }

    private func detach() {
        generation = nil
        token = nil
        name = nil
        boundUID = nil
        receive = nil
        for (id, address, block) in listeners {
            var property = address
            AudioObjectRemovePropertyListenerBlock(id, &property, queue, block)
        }
        listeners.removeAll()
    }

    // A diagnostic never reports the device name, ID or current mute value.
    func checkInput() {
        queue.async { [self] in
            generation = 1
            let result = bind()
            let transport = token.flatMap { try? number($0.id, address(kAudioDevicePropertyTransportType)) }
            let kind: String
            switch transport {
            case kAudioDeviceTransportTypeBuiltIn: kind = "built-in"
            case kAudioDeviceTransportTypeUSB: kind = "USB"
            case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: kind = "Bluetooth"
            case kAudioDeviceTransportTypeVirtual: kind = "virtual"
            default: kind = "other or unavailable"
            }
            print("Default input transport: \(kind)")
            switch result {
            case .ready: print("Main input mute: readable, settable, listeners registered")
            case .unavailable(let reason, _): print("Main input mute: \(reason)")
            case .routeChanged: print("Default input changed during check")
            }
            detach()
            DispatchQueue.main.async { exit(0) }
        }
    }
}
