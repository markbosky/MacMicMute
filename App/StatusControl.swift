import AppKit

enum IconStyle: String, CaseIterable {
    case dots, shapes, text, textOnly, automatic

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .dots: "Classic Dots"
        case .shapes: "Circle & X (Color Blind)"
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
    // Cache only the two confirmed microphone icons.
    private var images: [String: NSImage] = [:]

    static let compactWidth: CGFloat = 30
    private var currentWidth: CGFloat?
    private let preferences: UserDefaults?
    private let setWidth: (CGFloat) -> Void
    private static let styleKey = "iconStyle"
    private(set) var style: IconStyle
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

    var shortcutActive: Bool {
        didSet { if oldValue != shortcutActive { updateButton() } }
    }

    init(button: NSButton, controller: MicController, shortcutActive: Bool = false,
         preferences: UserDefaults? = nil, setWidth: @escaping (CGFloat) -> Void = { _ in }) {
        self.preferences = preferences
        self.setWidth = setWidth
        style = preferences?.string(forKey: Self.styleKey).flatMap(IconStyle.init(rawValue:)) ?? .dots
        self.shortcutActive = shortcutActive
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
        badge.install(in: button)
        controller.onUpdate = { [weak self] in self?.render() }
        updateButton()
    }

    @objc private func activate() {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || (event.type == .leftMouseUp && event.modifierFlags.contains(.control)) {
            showMenu()
            return
        }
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
        if !shortcutActive {
            menu.addItem(withTitle: "\(GlobalShortcut.label) unavailable", action: nil, keyEquivalent: "").isEnabled = false
        }
        let refreshItem = menu.addItem(withTitle: "Refresh", action: #selector(refresh), keyEquivalent: "r")
        refreshItem.image = statusSymbol("arrow.clockwise")
        refreshItem.target = self
        refreshItem.isEnabled = view.action != .none
        addStyleMenu(to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit MacMicMute", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
    }

    private func updateButton() {
        let view = Presentation(controller.state)
        let shortcut = shortcutActive ? GlobalShortcut.label : "\(GlobalShortcut.label) unavailable"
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
        let spokenShortcut = shortcutActive ? "Control Command M" : "Control Command M unavailable"
        let action = view.actionTitle.isEmpty ? nil : view.actionTitle
        button.setAccessibilityHelp([action, view.detail, controller.notice, spokenShortcut]
            .compactMap { $0 }.joined(separator: ". "))
    }

    private func render() {
        if menuIsOpen && previous != controller.state { menu.cancelTracking() }
        updateButton()
        let view = Presentation(controller.state)
        feedback.hide()
        if let message = controller.notice {
            feedback.show(message, below: button)
            announce(message)
        } else if case .ready = controller.state, previous != .checking, previous != controller.state {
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
