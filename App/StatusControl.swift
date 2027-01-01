import AppKit

enum IconStyle: String, CaseIterable {
    case dots, shapes, text, textOnly, automatic

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .dots: "Classic Dots"
        case .shapes: "Circle & X"
        case .text: "Icon & Text"
        case .textOnly: "Text Only"
        }
    }
}

@MainActor
final class StatusControl: NSObject, NSMenuDelegate {
    private let controller: MicController
    private let button: NSButton
    private let badge = StatusBadge()
    private let menu = NSMenu()
    private let feedback = FeedbackPanel()
    private var previous: MicState = .checking
    private var lastNotice: String?
    private var lastStatus: String?
    private var pressedAction: Presentation.Action?
    private var controlPressed = false
    var announce: (String) -> Void = { text in
        NSAccessibility.post(element: NSApplication.shared, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue
        ])
    }
    // Cache only the two confirmed microphone icons.
    private var images: [String: NSImage] = [:]

    static let compactWidth: CGFloat = 30
    private var currentWidth: CGFloat?
    private let preferences: UserDefaults?
    private let setWidth: (CGFloat) -> Void
    private static let styleKey = "iconStyle"
    private(set) var style: IconStyle
    var increaseContrast: Bool {
        get { badge.increaseContrast }
        set { badge.increaseContrast = newValue }
    }
    var differentiateWithoutColor = false {
        didSet {
            if style == .automatic && oldValue != differentiateWithoutColor { updateButton() }
        }
    }

    private var effectiveStyle: IconStyle {
        style == .automatic ? (differentiateWithoutColor ? .text : .dots) : style
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? IconStyle, choice != style else { return }
        style = choice
        if choice == .dots {
            preferences?.removeObject(forKey: Self.styleKey)
        } else {
            preferences?.set(choice.rawValue, forKey: Self.styleKey)
        }
        updateButton()
    }

    private func addStyleMenu(to menu: NSMenu) {
        let submenu = NSMenu(title: "Icon Style")
        for choice in IconStyle.allCases {
            let option = submenu.addItem(withTitle: choice.title, action: #selector(selectStyle(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = choice
            option.state = choice == style ? .on : .off
        }
        let item = menu.addItem(withTitle: submenu.title, action: nil, keyEquivalent: "")
        item.submenu = submenu
    }

    private static let shortcutDisabledKey = "shortcutDisabled"
    private let shortcut: (any ShortcutRegistration)?
    private(set) var shortcutEnabled: Bool
    private(set) var shortcutActive = false

    // A conflict must not overwrite the user's preference. A disabled shortcut
    // never registers, including when the machine wakes.
    func renewShortcut() {
        if shortcutActive { shortcut?.unregister() }
        shortcutActive = shortcutEnabled && shortcut?.register() == true
        updateButton()
    }

    @objc private func toggleShortcut() {
        shortcutEnabled.toggle()
        if shortcutEnabled {
            preferences?.removeObject(forKey: Self.shortcutDisabledKey)
        } else {
            preferences?.set(true, forKey: Self.shortcutDisabledKey)
        }
        renewShortcut()
        if shortcutEnabled && !shortcutActive {
            let message = "Control Command M is unavailable. Check for a shortcut conflict."
            feedback.show(message, below: button)
            announce(message)
        }
    }

    init(button: NSButton, controller: MicController, shortcut: (any ShortcutRegistration)? = nil,
         preferences: UserDefaults? = nil, setWidth: @escaping (CGFloat) -> Void = { _ in }) {
        self.preferences = preferences
        self.setWidth = setWidth
        style = preferences?.string(forKey: Self.styleKey).flatMap(IconStyle.init(rawValue:)) ?? .dots
        self.shortcut = shortcut
        shortcutEnabled = preferences?.bool(forKey: Self.shortcutDisabledKey) != true
        self.button = button
        self.controller = controller
        super.init()
        button.target = self
        button.action = #selector(activate)
        button.sendAction(on: [.leftMouseDown, .leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("Default microphone")
        button.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: "Show menu", target: self, selector: #selector(showMenuAction(_:)))
        ])
        menu.delegate = self
        menu.autoenablesItems = false
        badge.install(in: button)
        controller.onUpdate = { [weak self] in self?.render() }
        renewShortcut()
    }

    @objc private func activate() {
        if let event = NSApp.currentEvent {
            switch event.type {
            case .leftMouseDown: beginPress(control: event.modifierFlags.contains(.control))
            case .leftMouseUp: endPress(control: event.modifierFlags.contains(.control))
            case .rightMouseUp: showMenu()
            default: performPrimaryAction() // Keyboard or accessibility press
            }
        } else {
            performPrimaryAction()
        }
    }

    func beginPress(control: Bool) {
        controlPressed = control
        pressedAction = Presentation(controller.state).action
    }

    func endPress(control: Bool) {
        defer { pressedAction = nil; controlPressed = false }
        if controlPressed || control { showMenu(); return }
        guard let pressedAction, pressedAction == Presentation(controller.state).action else { return }
        performPrimaryAction()
    }

    func performPrimaryAction() {
        if menuIsOpen { menu.cancelTracking() }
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
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.isFlipped ? button.bounds.maxY + 4 : -4), in: button)
    }

    @objc private func refresh() {
        controller.refresh()
    }

    @objc private func toggleFromMenu(_ sender: NSMenuItem) {
        guard let expected = sender.representedObject as? Snapshot else { return }
        controller.toggle(expected)
    }

    private var menuIsOpen = false

    func menuWillOpen(_ menu: NSMenu) { menuIsOpen = true }
    func menuDidClose(_ menu: NSMenu) { menuIsOpen = false }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let view = Presentation(controller.state)
        menu.removeAllItems()
        menu.addItem(.sectionHeader(title: "Default input · " + view.name))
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
            action.image = statusSymbol(snapshot.muted ? "mic" : "mic.slash")
            if shortcutActive {
                action.keyEquivalent = "m"
                action.keyEquivalentModifierMask = [.control, .command]
            }
            action.representedObject = snapshot
            action.target = self
        }
        if shortcutEnabled && !shortcutActive {
            menu.addItem(withTitle: "\(GlobalShortcut.label) unavailable", action: nil, keyEquivalent: "").isEnabled = false
        }
        let refreshItem = menu.addItem(withTitle: "Refresh", action: #selector(refresh), keyEquivalent: "r")
        refreshItem.image = statusSymbol("arrow.clockwise")
        refreshItem.target = self
        refreshItem.isEnabled = view.action != .none
        menu.addItem(.separator())
        addStyleMenu(to: menu)
        let option = menu.addItem(withTitle: "Keyboard Shortcut (\(GlobalShortcut.label))",
                                  action: #selector(toggleShortcut), keyEquivalent: "")
        option.target = self
        option.state = shortcutEnabled ? .on : .off
        option.setAccessibilityLabel("Keyboard Shortcut, Control Command M")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit MacMicMute", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
    }

    private func shortcutHint(_ label: String) -> String? {
        guard shortcutEnabled else { return nil }
        return shortcutActive ? label : "\(label) unavailable"
    }

    private func updateButton() {
        let view = Presentation(controller.state)
        let shortcut = shortcutHint(GlobalShortcut.label)
        let tooltip = [view.help, controller.notice, shortcut].compactMap { $0 }.joined(separator: "\n")
        let style = effectiveStyle
        let showsStatusText = style == .text || style == .textOnly
        if !showsStatusText, let shape = view.badge {
            if images[view.symbol] == nil { images[view.symbol] = paddedSymbol(view.symbol) }
            button.image = images[view.symbol]
            badge.usesDots = style == .dots
            badge.shape = shape
        } else {
            button.image = style == .textOnly ? nil : statusSymbol(view.symbol)
            badge.shape = nil
        }
        button.imagePosition = style == .textOnly ? .noImage : (showsStatusText ? .imageLeading : .imageOnly)
        button.title = showsStatusText ? view.compactStatus : ""
        // Measure the native title and symbol. macOS adds its own spacing between items.
        let width: CGFloat
        if showsStatusText {
            let symbolWidth = button.image.map { $0.size.width + 4 } ?? 0
            width = ceil(button.attributedTitle.size().width + symbolWidth) + 6
        } else {
            width = Self.compactWidth
        }
        if width != currentWidth {
            currentWidth = width
            setWidth(width)
        }
        button.toolTip = tooltip
        button.setAccessibilityValue("\(view.name), \(view.status)")
        let spokenShortcut = shortcutHint("Control Command M")
        let action = view.actionTitle.isEmpty ? nil : view.actionTitle
        button.setAccessibilityHelp([action, view.detail, controller.notice, spokenShortcut]
            .compactMap { $0 }.joined(separator: ". "))
    }

    private func render() {
        // Invalidate even if the input switches away and back during one press.
        pressedAction = nil
        if menuIsOpen && previous != controller.state { menu.cancelTracking() }
        updateButton()
        defer { previous = controller.state }
        if let message = controller.notice {
            feedback.show(message, below: button)
        } else {
            feedback.hide()
        }
        // Ignore intermediate rebinds when deciding whether to speak again.
        if controller.state == .checking { return }
        let view = Presentation(controller.state)
        if let message = controller.notice {
            if message != lastNotice { announce(message) }
        } else if lastStatus != nil && view.status != lastStatus {
            switch controller.state {
            case .ready(let input):
                announce(input.muted ? "Microphone muted." : "Microphone unmuted.")
            case .unavailable:
                announce("Mute status unknown. Check your meeting app.")
            default: break
            }
        }
        lastStatus = view.status
        lastNotice = controller.notice
    }
}
