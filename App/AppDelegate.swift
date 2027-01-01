import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = MicController(device: CoreAudioInput())
    private let item = NSStatusBar.system.statusItem(withLength: StatusControl.compactWidth)
    private var control: StatusControl?
    private lazy var shortcut = GlobalShortcut { [weak self] in self?.control?.performPrimaryAction() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else {
            NSApp.terminate(nil)
            return
        }
        control = StatusControl(button: button, controller: controller, shortcutActive: shortcut.register(),
                                preferences: .standard) { [weak self] width in
            self?.item.length = width
        }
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
        control?.differentiateWithoutColor = NSWorkspace.shared.accessibilityDisplayShouldDifferentiateWithoutColor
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
