import AppKit
import Carbon.HIToolbox
import Testing

@MainActor
private final class FakeInput: InputDevice {
    var observers: [Reply<Reading>] = []
    var writes: [(Bool, Snapshot)] = []
    var submission: Reply<Submission>?
    var finalRead: Reply<Reading>?
    var stopped = false

    func observe(generation: UInt64, receive: @escaping Reply<Reading>) {
        observers.append(receive)
    }

    func emit(_ reading: Reading) {
        observers.last?(reading)
    }

    func setMuted(_ muted: Bool, expecting: Snapshot, completion: @escaping Reply<Submission>) {
        writes.append((muted, expecting))
        submission = completion
    }

    func read(_ token: InputToken, completion: @escaping Reply<Reading>) {
        finalRead = completion
    }

    func stop(completion: @escaping Reply<Void>) {
        stopped = true
        completion(())
    }
}

private func input(_ muted: Bool, generation: UInt64 = 1) -> Snapshot {
    Snapshot(token: InputToken(id: 7, generation: generation), name: "Test mic", muted: muted)
}

@MainActor
struct MicControllerTests {
    private let fake: FakeInput
    private let controller: MicController

    init() {
        let fake = FakeInput()
        self.fake = fake
        controller = MicController(device: fake, timeout: .zero)
        controller.refresh()
    }

    @Test(arguments: [true, false])
    func oneWriteAndConfirmedReadback(muted: Bool) {
        let before = input(muted)
        let after = input(!muted)
        fake.emit(.ready(before))
        #expect(fake.writes.isEmpty)
        #expect(controller.state == .ready(before))
        controller.toggle(before)
        controller.toggle(before)
        #expect(fake.writes.count == 1)
        #expect(fake.writes.first?.0 == !muted)
        #expect(fake.writes.first?.1 == before)
        fake.emit(.ready(after)) // observation predates the setter result
        #expect(controller.state == .changing(before))
        fake.submission?(.submitted)
        fake.emit(.ready(before))
        #expect(controller.state == .changing(before))
        fake.emit(.ready(after))
        #expect(controller.state == .ready(after))
        #expect(controller.notice == nil)
        #expect(fake.writes.count == 1)
    }

    @Test func staleMenuActionAndExternalChange() {
        fake.emit(.ready(input(false)))
        fake.emit(.ready(input(true)))
        controller.toggle(input(false))
        #expect(fake.writes.isEmpty)
        #expect(controller.state == .ready(input(true)))
    }

    @Test func routeSwapInvalidatesRequestAndOldCallbacks() {
        fake.emit(.ready(input(false)))
        controller.toggle(input(false))
        fake.emit(.routeChanged)
        #expect(controller.state == .checking)
        fake.emit(.ready(input(false, generation: 2)))
        fake.submission?(.submitted)
        fake.observers[0](.ready(input(true)))
        #expect(controller.state == .ready(input(false, generation: 2)))
        #expect(controller.notice != nil)
        #expect(fake.writes.count == 1)
    }

    @Test func rejectedWriteShowsFreshStateAndReason() {
        fake.emit(.ready(input(false)))
        controller.toggle(input(false))
        fake.submission?(.rejected(.ready(input(false)), reason: "Denied"))
        #expect(controller.state == .ready(input(false)))
        #expect(controller.notice == "Denied")
        fake.emit(.ready(input(true)))
        #expect(controller.notice == nil)
    }

    @Test(arguments: [true, false])
    func deadlineUsesFinalRead(confirmed: Bool) async throws {
        fake.emit(.ready(input(false)))
        controller.toggle(input(false))
        fake.submission?(.submitted)
        let limit = ContinuousClock.now + .seconds(2)
        while fake.finalRead == nil && ContinuousClock.now < limit { await Task.yield() }
        let finish = try #require(fake.finalRead)
        finish(.ready(input(confirmed)))
        #expect(controller.state == .ready(input(confirmed)))
        #expect((controller.notice == nil) == confirmed)
        fake.emit(.ready(input(true)))
        finish(.ready(input(false)))
        #expect(controller.state == .ready(input(true)))
        #expect(fake.writes.count == 1)
    }

    @Test func unreadableConfirmationIsNeverSuccess() {
        fake.emit(.ready(input(false)))
        controller.toggle(input(false))
        fake.submission?(.submitted)
        fake.emit(.unavailable(.unreadable, name: nil))
        #expect(controller.state == .unavailable(.unreadable, name: nil))
        #expect(controller.notice != nil)
        #expect(Presentation(controller.state).action == .refresh)
    }

    @Test(arguments: [InputIssue.noInput, .unsupported, .readOnly, .denied, .unreadable, .observationFailed])
    func unavailableCannotToggle(issue: InputIssue) {
        fake.emit(.unavailable(issue, name: nil))
        controller.toggle(input(true))
        let ui = Presentation(controller.state)
        #expect(ui.action == (issue == .unsupported || issue == .readOnly ? .details : .refresh))
        #expect(ui.badge == nil)
        controller.refresh()
        fake.emit(.ready(input(true, generation: 2)))
        #expect(fake.writes.isEmpty)
    }

    @Test func stopDiscardsPendingCallbacks() {
        fake.emit(.ready(input(true)))
        controller.stop { _ in }
        fake.emit(.ready(input(false)))
        #expect(controller.state == .checking)
        #expect(fake.stopped)
        #expect(fake.writes.isEmpty)
    }
}

@Test func preflightPreventsStaleWrites() {
    var writes = [Bool]()
    for reading in [Reading.ready(input(true)), .ready(input(false, generation: 2)),
                    .routeChanged, .unavailable(.denied, name: nil)] {
        let result = submitChange(to: true, expecting: input(false), read: { reading }, write: { writes.append($0) })
        guard case .rejected = result else { Issue.record("Stale command accepted"); return }
    }
    #expect(writes.isEmpty)
}

@Test func deniedWriteReadsAgainWithoutRetry() {
    var reads = 0
    var writes = [Bool]()
    let result = submitChange(to: true, expecting: input(false)) {
        reads += 1
        return .ready(input(false))
    } write: {
        writes.append($0)
        throw InputIssue.denied
    }
    guard case .rejected(let reading, let reason) = result else { Issue.record("Expected rejection"); return }
    #expect(reason.contains("denied"))
    #expect(reading == .ready(input(false)))
    #expect(reads == 2)
    #expect(writes == [true])
}

@Test func validateRawValues() throws {
    #expect(try Snapshot.decodeMute(1, size: 4))
    #expect(try !Snapshot.decodeMute(0, size: 4))
    #expect(throws: InputIssue.unreadable) { try Snapshot.decodeMute(1, size: 2) }
    #expect(throws: InputIssue.unreadable) { try Snapshot.decodeMute(2, size: 4) }
}

@Test func presentationDistinguishesMuteWithoutColor() {
    let muted = Presentation(.ready(input(true)))
    let unmuted = Presentation(.ready(input(false)))
    #expect(muted.symbol == "mic.slash.fill" && muted.badge == .cross)
    #expect(unmuted.symbol == "mic.fill" && unmuted.badge == .circle)
    #expect(muted.help.contains("Muted · Click to unmute"))
    #expect(unmuted.help.contains("Unmuted · Click to mute"))
    #expect(Presentation(.checking).action == .none)
    #expect(Presentation(.changing(input(false))).action == .none)
}

@MainActor
@Test func nativeControlsUseTheDisplayedSnapshot() throws {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton(frame: NSRect(x: 0, y: 0, width: 36, height: 22))
    let control = StatusControl(button: button, controller: controller)
    let menu = NSMenu()
    menu.autoenablesItems = false
    controller.refresh()
    fake.emit(.ready(input(false)))
    #expect(button.toolTip?.contains("Click to mute") == true)
    #expect(button.image?.isTemplate == true)
    #expect(button.accessibilityLabel() == "Default microphone")
    #expect(button.accessibilityCustomActions()?.first?.name == "Show menu")
    control.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Quit MacMicMute") != nil)
    #expect(menu.item(withTitle: "Refresh")?.isEnabled == true)
    #expect(menu.item(withTitle: "Mute") != nil)
    #expect(fake.writes.isEmpty)
    button.performClick(nil)
    #expect(fake.writes.first?.0 == true)
    #expect(button.toolTip?.contains("Muting…") == true)
    fake.submission?(.submitted)
    fake.emit(.ready(input(true)))
    #expect(button.toolTip?.contains("Click to unmute") == true)
    menu.performActionForItem(at: menu.indexOfItem(withTitle: "Mute"))
    #expect(fake.writes.count == 1)
    control.menuNeedsUpdate(menu)
    let index = menu.indexOfItem(withTitle: "Unmute")
    try #require(index >= 0)
    menu.performActionForItem(at: index)
    #expect(fake.writes.count == 2)
    #expect(fake.writes.last?.0 == false)
}

@Test(arguments: [true, false])
func preflightSubmitsExactlyOneExplicitValue(muted: Bool) {
    var writes = [Bool]()
    let current = input(muted)
    let result = submitChange(to: !muted, expecting: current,
                              read: { .ready(current) }, write: { writes.append($0) })
    guard case .submitted = result else {
        Issue.record("Valid command was rejected")
        return
    }
    #expect(writes == [!muted])
}

@Test func deviceNamesStayOnOneLine() {
    #expect(Snapshot.displayName("  USB\n\tMic\u{202E}abc\u{202C}\u{2028}Test") == "USB Mic abc Test")
    #expect(Snapshot.displayName("\r\n\u{200B}") == "Default microphone")
    #expect(Snapshot.displayName(String(repeating: "A", count: 400)).count == 64)
}

@MainActor
@Test func shortcutAndClicksShareConfirmedState() throws {
    _ = NSApplication.shared
    let device = FakeInput()
    let controller = MicController(device: device)
    let button = NSButton()
    let control = StatusControl(button: button, controller: controller, shortcutActive: true)
    let shortcut = GlobalShortcut { control.performPrimaryAction() }
    let menu = NSMenu()
    controller.refresh()
    device.emit(.ready(input(false)))
    control.menuNeedsUpdate(menu)
    let initialImage = try #require(button.image)
    let mute = try #require(menu.item(withTitle: "Mute"))
    #expect(mute.keyEquivalent == "m")
    #expect(mute.keyEquivalentModifierMask == [.control, .command])
    #expect(button.toolTip?.contains("⌃⌘M") == true)
    shortcut.handle(pressed: true)
    #expect(device.writes.map(\.0) == [true])
    button.performClick(nil)
    device.submission?(.submitted)
    device.emit(.ready(input(true)))
    #expect(button.toolTip?.contains("Muted · Click to unmute") == true)
    shortcut.handle(pressed: true) // still held after confirmation
    #expect(device.writes.count == 1)
    shortcut.handle(pressed: false)
    shortcut.handle(pressed: true)
    #expect(device.writes.map(\.0) == [true, false])
    device.submission?(.submitted)
    device.emit(.ready(input(false)))
    #expect(button.toolTip?.contains("Unmuted · Click to mute") == true)
    #expect(button.image === initialImage)
    control.shortcutActive = false
    control.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Mute")?.keyEquivalent == "")
    #expect(button.toolTip?.contains("⌃⌘M unavailable") == true)
    button.performClick(nil)
    #expect(device.writes.map(\.0) == [true, false, true])
}

@MainActor
@Test func carbonShortcutAcceptsOnlyItsOwnPressAndRelease() throws {
    var activations = 0
    let shortcut = GlobalShortcut { activations += 1 }
    // Local payloads only. Never register a shortcut or post events to the OS in CI.
    func receive(_ kind: Int, _ id: EventHotKeyID) throws -> OSStatus {
        var ref: EventRef?
        let created = CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kind), 0, 0, &ref)
        try #require(created == noErr)
        let event = try #require(ref)
        defer { ReleaseEvent(event) }
        var id = id
        let status = SetEventParameter(event, EventParamName(kEventParamDirectObject),
                                       EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id)
        try #require(status == noErr)
        return shortcut.receive(event)
    }
    let id = GlobalShortcut.identifier
    let other = EventHotKeyID(signature: id.signature, id: id.id + 1)
    #expect(try receive(kEventHotKeyPressed, other) == eventNotHandledErr)
    #expect(activations == 0)
    #expect(try receive(kEventHotKeyPressed, id) == noErr)
    #expect(try receive(kEventHotKeyPressed, id) == noErr)
    #expect(activations == 1)
    #expect(try receive(kEventHotKeyReleased, id) == noErr)
    #expect(try receive(kEventHotKeyPressed, id) == noErr)
    #expect(activations == 2)
}

@MainActor
@Test func statusTextAndAccessibilityTrackOnlyConfirmedChanges() throws {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton(frame: NSRect(x: 0, y: 0, width: 112, height: 22))
    let control = StatusControl(button: button, controller: controller, shortcutActive: true)
    let badge = try #require(button.subviews.compactMap { $0 as? StatusBadge }.first)
    controller.refresh()
    fake.emit(.ready(input(false)))
    #expect(badge.shape == .circle)
    #expect(badge.hitTest(.zero) == nil)
    control.showsStatusText = true
    #expect(badge.isHidden)
    #expect(button.title == "Unmuted")
    #expect(button.accessibilityValue() as? String == "Test mic, Unmuted")
    #expect(button.accessibilityHelp()?.contains("Mute. Control Command M") == true)
    #expect(fake.writes.isEmpty)
    button.performClick(nil)
    #expect(button.title == "Checking…")
    #expect(button.accessibilityValue() as? String == "Test mic, Muting…")
    fake.submission?(.submitted)
    fake.emit(.ready(input(true)))
    #expect(button.title == "Muted")
    #expect(button.accessibilityValue() as? String == "Test mic, Muted")
    #expect(button.accessibilityHelp()?.contains("Unmute. Control Command M") == true)
    control.showsStatusText = false
    #expect(button.title.isEmpty && badge.shape == .cross && !badge.isHidden)
    fake.emit(.unavailable(.unreadable, name: nil))
    #expect(badge.isHidden)
    control.showsStatusText = true
    #expect(button.title == "Unknown")
    #expect(fake.writes.count == 1)
}
