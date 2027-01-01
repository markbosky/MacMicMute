enum MicState: Equatable {
    case checking
    case ready(Snapshot)
    case changing(Snapshot)
    case unavailable(InputIssue, name: String?)
}

@MainActor
final class MicController {
    private enum Warning {
        case interrupted, lostMute

        // This text is also safe to display while the new input is unknown.
        var reminder: String {
            switch self {
            case .interrupted: "Input changed during the request. Check the previous microphone."
            case .lostMute: "Mute was interrupted. Check your meeting app."
            }
        }
    }

    private let device: any InputDevice
    private let readbackDelay: Duration
    private let operationTimeout: Duration
    private var generation: UInt64 = 0
    private var request: UInt64 = 0
    private var submitted = false
    private var lastConfirmedMuted = false
    private var warning: Warning?
    private var permit: WritePermit?
    private var deadline: Task<Void, Never>?
    private var readback: Task<Void, Never>?
    private(set) var state: MicState = .checking
    private(set) var notice: String?
    var onUpdate: () -> Void = {}

    init(device: any InputDevice, readbackDelay: Duration = .seconds(1), operationTimeout: Duration = .seconds(2)) {
        self.device = device
        self.readbackDelay = readbackDelay
        self.operationTimeout = operationTimeout
    }

    // An explicit refresh acknowledges the warning. Route changes and wake do not.
    func refresh() {
        warning = nil
        rebind()
    }

    func rebind() {
        if case .changing = state { warning = .interrupted }
        cancelPending()
        generation += 1
        update(.checking, notice: warning?.reminder)
        startDeadline(at: .now + operationTimeout)
        device.observe(generation: generation) { [weak self, generation] reading in
            guard let self, self.generation == generation else { return }
            self.receive(reading)
        }
    }

    func toggle(_ expected: Snapshot) {
        guard state == .ready(expected) else { return }
        warning = nil
        request += 1
        let expires = ContinuousClock.now + operationTimeout
        let permit = WritePermit(expires: expires)
        self.permit = permit
        update(.changing(expected))
        startDeadline(at: expires)
        device.setMuted(!expected.muted, expecting: expected, permit: permit) { [weak self, request] result in
            guard let self, self.request == request else { return }
            switch result {
            case .submitted:
                self.submitted = true
                self.readback = Task { [weak self, delay = self.readbackDelay] in
                    do { try await Task.sleep(for: delay) } catch { return }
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

    // Bound the entire operation independently of the driver's serial queue.
    // A write already inside Core Audio cannot be recalled. Never retry it.
    private func startDeadline(at expires: ContinuousClock.Instant) {
        deadline = Task { [weak self, request] in
            do { try await Task.sleep(until: expires, clock: .continuous) } catch { return }
            guard let self, self.request == request else { return }
            self.receive(.unavailable(.timedOut, name: nil), final: true)
        }
    }

    private func receive(_ reading: Reading, final: Bool = false, initialNotice: String? = nil) {
        if reading == .routeChanged {
            rebind()
            return
        }
        var message = initialNotice
        if case .changing(let before) = state {
            // A notification queued before the setter ran cannot confirm this click.
            guard submitted || final else { return }
            if case .ready(let now) = reading {
                guard before.token == now.token else {
                    rebind()
                    return
                }
                if before.muted == now.muted {
                    guard final else { return }
                    message = message ?? (before.muted ? "Couldn’t unmute." : "Couldn’t mute.")
                }
            } else {
                message = "Mute status unknown. Check your meeting app."
            }
            cancelPending()
        } else if state == .checking {
            cancelPending()
        }

        switch reading {
        case .ready(let snapshot):
            let status = snapshot.muted ? "muted" : "unmuted"
            let recovering = switch state {
            case .checking, .unavailable: true
            default: false
            }
            if warning == .interrupted {
                message = "Input changed during the request. The default is now \(status). Check the previous microphone."
            } else if let reason = message {
                message = "\(reason) Microphone is \(status)."
            } else if snapshot.muted {
                warning = nil
            } else if warning == .lostMute || (recovering && lastConfirmedMuted) {
                warning = .lostMute
                message = "The default microphone is now unmuted. Check your meeting app."
            }
            lastConfirmedMuted = snapshot.muted
            update(.ready(snapshot), notice: message)
        case .unavailable(let issue, let name):
            if warning == .interrupted {
                message = "Input changed during the request. Mute status unknown. Check the previous microphone."
            } else if issue == .timedOut {
                message = "Mute status unknown. Check your meeting app."
            } else if message == nil && (lastConfirmedMuted || warning == .lostMute) {
                message = "Mute is no longer confirmed. Check your meeting app."
            }
            update(.unavailable(issue, name: name), notice: message)
        case .routeChanged: break
        }
    }

    private func cancelPending() {
        request += 1
        submitted = false
        permit?.cancel()
        permit = nil
        deadline?.cancel()
        deadline = nil
        readback?.cancel()
        readback = nil
    }

    private func update(_ next: MicState, notice: String? = nil) {
        guard next != state || (notice != nil && notice != self.notice) else { return }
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
