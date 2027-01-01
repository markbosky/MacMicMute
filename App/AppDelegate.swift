import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = MicController(device: CoreAudioInput())
    private let item = NSStatusBar.system.statusItem(withLength: 36)
    private var control: StatusControl?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else {
            NSApp.terminate(nil)
            return
        }
        control = StatusControl(button: button, controller: controller)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil
        )
        controller.refresh()
    }

    @objc private func woke(_ notification: Notification) {
        controller.refresh()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        controller.stop { _ in NSApp.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
}
