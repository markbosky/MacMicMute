import Foundation

struct InputToken: Equatable, Sendable {
    let id: UInt32
    let generation: UInt64
}

struct Snapshot: Equatable, Sendable {
    let token: InputToken
    let name: String
    let muted: Bool

    // Keep a device-supplied name on one line, separate from the trusted status.
    static func displayName(_ raw: String) -> String {
        let separators = CharacterSet.controlCharacters.union(.whitespacesAndNewlines)
        let parts = raw.unicodeScalars.prefix(256).split { separators.contains($0) }
        let name = parts.map(String.init).joined(separator: " ")
        return name.isEmpty ? "Default microphone" : String(name.prefix(64))
    }

    static func decodeMute(_ value: UInt32, size: UInt32) throws -> Bool {
        guard size == MemoryLayout<UInt32>.size, value <= 1 else { throw InputIssue.unreadable }
        return value == 1
    }
}

enum InputIssue: Error, Equatable, Sendable {
    case noInput, unsupported, readOnly, denied, unreadable, observationFailed, timedOut
}

enum Reading: Equatable, Sendable {
    case ready(Snapshot)
    case unavailable(InputIssue, name: String?)
    case routeChanged
}

enum Submission: Sendable {
    case submitted
    case rejected(Reading, reason: String)
}

typealias Reply<Value> = @MainActor @Sendable (Value) -> Void

// A driver can stall during preflight. Never let a queued click start a write
// after its deadline, a refresh or quit. No lock is held across a driver call.
final class WritePermit: @unchecked Sendable {
    private let expires: ContinuousClock.Instant
    private let lock = NSLock()
    private var cancelled = false

    init(expires: ContinuousClock.Instant) { self.expires = expires }

    func cancel() { lock.withLock { cancelled = true } }

    var isValid: Bool { lock.withLock { !cancelled && ContinuousClock.now < expires } }
}

protocol InputDevice: Sendable {
    @MainActor func observe(generation: UInt64, receive: @escaping Reply<Reading>)
    @MainActor func setMuted(_ muted: Bool, expecting: Snapshot, permit: WritePermit,
                             completion: @escaping Reply<Submission>)
    @MainActor func read(_ token: InputToken, completion: @escaping Reply<Reading>)
    @MainActor func stop(completion: @escaping Reply<Void>)
}

// Run the preflight and single write on the same serial queue as the device reads.
func submitChange(to muted: Bool, expecting expected: Snapshot, permit: WritePermit,
                  read: () -> Reading, write: (Bool) throws -> Void) -> Submission {
    let current = read()
    guard current == .ready(expected), muted != expected.muted else {
        return .rejected(current, reason: "Microphone state changed. No change was sent.")
    }
    guard permit.isValid else {
        return .rejected(.unavailable(.timedOut, name: expected.name), reason: "Request expired.")
    }
    do {
        try write(muted)
        return .submitted
    } catch {
        let message = (error as? InputIssue) == .denied
            ? "Access to the mute switch was denied."
            : (muted ? "Couldn’t mute the microphone." : "Couldn’t unmute the microphone.")
        return .rejected(read(), reason: message)
    }
}
