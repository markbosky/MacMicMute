import AppKit

@MainActor
final class StatusControl: NSObject, NSMenuDelegate {
    private let controller: MicController
    private let button: NSButton
    private let dot = StatusDot()
    private let menu = NSMenu()
    private let feedback = FeedbackPanel()
    private var previous: MicState = .checking

    init(button: NSButton, controller: MicController) {
        self.button = button
        self.controller = controller
        super.init()
        button.target = self
        button.action = #selector(activate)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("Default microphone")
        button.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: "Show menu", target: self, selector: #selector(showMenuAction(_:)))
        ])
        menu.delegate = self
        menu.autoenablesItems = false
        dot.install(in: button)
        controller.onUpdate = { [weak self] in self?.render() }
        render()
    }

    @objc private func activate() {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || (event.type == .leftMouseUp && event.modifierFlags.contains(.control)) {
            showMenu()
            return
        }
        switch Presentation(controller.state).action {
        case .toggle(let snapshot): controller.toggle(snapshot)
        case .refresh: refresh()
        case .details: showMenu()
        case .none: break
        }
    }

    @objc private func showMenuAction(_ action: NSAccessibilityCustomAction) -> Bool {
        showMenu()
        return true
    }

    private func showMenu() {
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
    }

    @objc private func refresh() {
        controller.refresh()
    }

    @objc private func toggleFromMenu(_ sender: NSMenuItem) {
        guard let expected = sender.representedObject as? Snapshot else { return }
        controller.toggle(expected)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let view = Presentation(controller.state)
        menu.removeAllItems()
        let heading = menu.addItem(withTitle: view.name, action: nil, keyEquivalent: "")
        heading.isEnabled = false
        let status = menu.addItem(withTitle: view.status, action: nil, keyEquivalent: "")
        status.image = statusSymbol(view.symbol)
        status.isEnabled = false
        for message in [controller.notice, view.detail].compactMap({ $0 }) {
            for line in message.components(separatedBy: ". ") {
                menu.addItem(withTitle: line, action: nil, keyEquivalent: "").isEnabled = false
            }
        }
        menu.addItem(.separator())
        if case .toggle(let snapshot) = view.action {
            let action = menu.addItem(withTitle: view.actionTitle, action: #selector(toggleFromMenu(_:)), keyEquivalent: "")
            action.representedObject = snapshot
            action.target = self
        }
        let refreshItem = menu.addItem(withTitle: "Refresh", action: #selector(refresh), keyEquivalent: "r")
        refreshItem.target = self
        refreshItem.isEnabled = view.action != .none
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit MacMicMute", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
    }

    private func render() {
        let view = Presentation(controller.state)
        let tooltip = [view.help, controller.notice].compactMap { $0 }.joined(separator: "\n")
        button.image = paddedSymbol(view.symbol)
        button.toolTip = tooltip
        button.setAccessibilityValue("\(view.name), \(view.status)")
        button.setAccessibilityHelp(tooltip)
        dot.accent = view.accent

        feedback.hide()
        if let message = controller.notice {
            feedback.show(message, below: button)
            announce(message)
        } else if case .ready = controller.state, previous != .checking {
            announce("\(view.name), \(view.status)")
        }
        previous = controller.state
    }

    private func announce(_ text: String) {
        NSAccessibility.post(element: NSApplication.shared, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue
        ])
    }
}
