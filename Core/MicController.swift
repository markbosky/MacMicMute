enum MicState: Equatable {
    case checking
    case ready(Snapshot)
    case changing(Snapshot)
    case unavailable(InputIssue, name: String?)
}

@MainActor
final class MicController {
    private let device: any InputDevice
    private let timeout: Duration
    private var generation: UInt64 = 0
    private var request: UInt64 = 0
    private var submitted = false
    private var lastConfirmedMuted = false
    private var interruptedChange = false
    private var deadline: Task<Void, Never>?
    private(set) var state: MicState = .checking
    private(set) var notice: String?
    var onUpdate: () -> Void = {}

    init(device: any InputDevice, timeout: Duration = .seconds(1)) {
        self.device = device
        self.timeout = timeout
    }

    func refresh() {
        // Several route notifications may arrive before the replacement input is readable.
        if case .changing = state { interruptedChange = true }
        cancelPending()
        generation += 1
        update(.checking)
        device.observe(generation: generation) { [weak self, generation] reading in
            guard let self, self.generation == generation else { return }
            self.receive(reading)
        }
    }

    func toggle(_ expected: Snapshot) {
        guard state == .ready(expected) else { return }
        request += 1
        update(.changing(expected))
        device.setMuted(!expected.muted, expecting: expected) { [weak self, request] result in
            guard let self, self.request == request else { return }
            switch result {
            case .submitted:
                self.submitted = true
                self.deadline = Task { [weak self, timeout = self.timeout] in
                    do { try await Task.sleep(for: timeout) } catch { return }
                    guard let self, self.request == request else { return }
                    self.device.read(expected.token) { [weak self] reading in
                        guard let self, self.request == request else { return }
                        self.receive(reading, final: true)
                    }
                }
            case .rejected(let reading, let reason):
                self.receive(reading, final: true, initialNotice: reason)
            }
        }
    }

    private func receive(_ reading: Reading, final: Bool = false, initialNotice: String? = nil) {
        if reading == .routeChanged {
            refresh()
            return
        }
        var message = initialNotice
        if case .changing(let before) = state {
            // A notification queued before the setter ran cannot confirm this click.
            guard submitted || final else { return }
            switch reading {
            case .ready(let now):
                guard before.token == now.token else {
                    refresh()
                    return
                }
                if before.muted == now.muted {
                    guard final else { return }
                    message = message ?? (before.muted ? "Still muted. Couldn’t unmute." : "Still unmuted. Couldn’t mute.")
                }
            case .unavailable:
                message = message ?? "Couldn’t confirm the change. Check the microphone."
            case .routeChanged: return
            }
            cancelPending()
        }
        switch reading {
        case .ready(let snapshot):
            let recovering = switch state {
            case .checking, .unavailable: true
            default: false
            }
            if interruptedChange {
                let status = snapshot.muted ? "muted" : "unmuted"
                message = "Input changed during the request. The default is now \(status). Check the previous microphone."
            } else if recovering && lastConfirmedMuted && !snapshot.muted {
                message = "The default microphone is now unmuted."
            }
            interruptedChange = false
            lastConfirmedMuted = snapshot.muted
            update(.ready(snapshot), notice: message)
        case .unavailable(let issue, let name):
            if interruptedChange {
                message = "Input changed during the request. Check the previous microphone."
                interruptedChange = false
            } else if lastConfirmedMuted && message == nil {
                switch state {
                case .ready, .checking: message = "Mute is no longer confirmed. Check your meeting app."
                default: break
                }
            }
            update(.unavailable(issue, name: name), notice: message)
        case .routeChanged: break
        }
    }

    private func cancelPending() {
        request += 1
        submitted = false
        deadline?.cancel()
        deadline = nil
    }

    private func update(_ next: MicState, notice: String? = nil) {
        guard next != state || notice != nil else { return }
        state = next
        self.notice = notice
        onUpdate()
    }

    func stop(completion: @escaping Reply<Void>) {
        generation += 1
        cancelPending()
        state = .checking
        device.stop(completion: completion)
    }
}
