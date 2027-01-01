struct Presentation {
    enum Badge { case circle, cross }
    enum Action: Equatable { case toggle(Snapshot), refresh, details, none }

    let name: String
    let status: String
    let symbol: String
    let badge: Badge?
    let compactStatus: String
    let action: Action
    let detail: String?

    var actionTitle: String {
        switch action {
        case .toggle(let input): input.muted ? "Unmute" : "Mute"
        case .refresh: "Refresh"
        case .details: "Show details"
        case .none: ""
        }
    }

    var help: String {
        var lines = [name, status]
        if !actionTitle.isEmpty { lines[1] += " · Click to " + actionTitle.lowercased() }
        if let detail { lines.append(detail) }
        return lines.joined(separator: "\n")
    }

    init(_ state: MicState) {
        let fallback = "Default microphone"
        switch state {
        case .ready(let input):
            name = input.name
            status = input.muted ? "Muted" : "Unmuted"
            symbol = input.muted ? "mic.slash.fill" : "mic.fill"
            badge = input.muted ? .cross : .circle
            compactStatus = status
            action = .toggle(input)
            detail = nil
        case .checking, .changing:
            if case .changing(let input) = state {
                name = input.name
                status = input.muted ? "Unmuting…" : "Muting…"
                compactStatus = status
            } else {
                name = fallback
                status = "Checking microphone…"
                compactStatus = "Checking…"
            }
            symbol = "ellipsis"
            badge = nil
            action = .none
            detail = nil
        case .unavailable(let issue, let deviceName):
            name = deviceName ?? fallback
            symbol = issue == .noInput ? "questionmark.circle" : "exclamationmark.triangle"
            badge = nil
            compactStatus = issue == .noInput ? "No input" : "Unknown"
            action = issue == .unsupported || issue == .readOnly ? .details : .refresh
            switch issue {
            case .noInput:
                status = "No input selected"
                detail = nil
            case .unsupported, .readOnly:
                status = "Mute unavailable for this input"
                detail = "This input has no writable mute switch. Choose another input in System Settings → Sound."
            case .denied:
                status = "Mute status unknown"
                detail = "Access to this microphone’s mute switch was denied."
            case .unreadable:
                status = "Mute status unknown"
                detail = "Couldn’t read the mute switch."
            case .observationFailed:
                status = "Mute status unknown"
                detail = "Couldn’t monitor microphone changes."
            case .timedOut:
                status = "Mute status unknown"
                detail = "The microphone didn’t respond in time. Choose Refresh to check again."
            }
        }
    }
}
