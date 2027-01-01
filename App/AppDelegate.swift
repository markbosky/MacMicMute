import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = MicController(device: CoreAudioInput())
    private let item = NSStatusBar.system.statusItem(withLength: 36)
    private var control: StatusControl?
    private lazy var shortcut = GlobalShortcut { [weak self] in self?.control?.performPrimaryAction() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else {
            NSApp.terminate(nil)
            return
        }
        control = StatusControl(button: button, controller: controller, shortcutActive: shortcut.register())
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(updateDisplay),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
        updateDisplay(notification)
        controller.refresh()
    }

    @objc private func updateDisplay(_ notification: Notification) {
        let showText = NSWorkspace.shared.accessibilityDisplayShouldDifferentiateWithoutColor
        // Keep the click target stationary while the microphone state changes.
        item.length = showText ? 112 : 36
        control?.showsStatusText = showText
    }

    @objc private func woke(_ notification: Notification) {
        shortcut.unregister()
        control?.shortcutActive = shortcut.register()
        controller.refresh()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        shortcut.unregister()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        controller.stop { _ in NSApp.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
}
