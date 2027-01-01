import AppKit

/// Temporary, non-interactive feedback for failed changes, even when another app has focus.
@MainActor
final class FeedbackPanel {
    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    func hide() {
        dismissal?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }

    func show(_ text: String, below button: NSButton) {
        hide()
        guard let window = button.window, let screen = window.screen else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.preferredMaxLayoutWidth = 250
        label.frame = NSRect(origin: NSPoint(x: 14, y: 10), size: label.fittingSize)
        let width = label.frame.width + 28
        let height = label.frame.height + 20
        let x = min(max(screen.frame.minX + 8, anchor.midX - width / 2), screen.frame.maxX - width - 8)
        let frame = NSRect(x: x, y: anchor.minY - height - 6, width: width, height: height)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .popUpMenu
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let background: NSView
        if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            background = NSView()
            background.wantsLayer = true
            background.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        } else {
            let effect = NSVisualEffectView()
            effect.material = .popover
            effect.state = .active
            background = effect
        }
        background.wantsLayer = true
        background.layer?.cornerRadius = 12
        background.layer?.masksToBounds = true
        background.addSubview(label)
        panel.contentView = background
        self.panel = panel
        panel.orderFrontRegardless()
        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.hide()
        }
    }
}
