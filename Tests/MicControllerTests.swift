import AppKit
import Carbon.HIToolbox
import Testing

@MainActor
private final class FakeShortcut: ShortcutRegistration {
    var available = true
    var registrations = 0
    var removals = 0

    func register() -> Bool {
        registrations += 1
        return available
    }
    func unregister() { removals += 1 }
}

@MainActor
private final class FakeInput: InputDevice {
    var observers: [Reply<Reading>] = []
    var writes: [(Bool, Snapshot)] = []
    var submission: Reply<Submission>?
    var permit: WritePermit?
    var finalRead: Reply<Reading>?
    var stopped = false

    func observe(generation: UInt64, receive: @escaping Reply<Reading>) {
        observers.append(receive)
    }

    func emit(_ reading: Reading) {
        observers.last?(reading)
    }

    func setMuted(_ muted: Bool, expecting: Snapshot, permit: WritePermit, completion: @escaping Reply<Submission>) {
        writes.append((muted, expecting))
        self.permit = permit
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
        controller = MicController(device: fake, readbackDelay: .zero)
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
        #expect(fake.permit?.isValid == false)
        #expect(controller.state == .checking)
        fake.emit(.ready(input(false, generation: 2)))
        fake.submission?(.submitted)
        fake.observers[0](.ready(input(true)))
        #expect(controller.state == .ready(input(false, generation: 2)))
        #expect(controller.notice != nil)
        #expect(fake.writes.count == 1)
    }

    @Test func sameNameReplacementWarnsAndRejectsOldUnmute() {
        let first = input(true)
        let replacement = Snapshot(token: InputToken(id: 9, generation: 2), name: first.name, muted: false)
        fake.emit(.ready(first))
        fake.emit(.routeChanged)
        fake.emit(.ready(replacement))
        controller.toggle(first)
        fake.observers[0](.ready(first))
        #expect(fake.writes.isEmpty)
        #expect(controller.state == .ready(replacement))
        #expect(controller.notice?.contains("unmuted") == true)
    }

    @Test func disconnectThenNewUnmutedDefaultDoesNotInheritMute() {
        fake.emit(.ready(input(true)))
        fake.emit(.routeChanged)
        fake.emit(.unavailable(.noInput, name: nil))
        #expect(controller.notice?.contains("no longer confirmed") == true)
        fake.emit(.routeChanged)
        fake.emit(.ready(input(false, generation: 3)))
        #expect(controller.notice?.contains("unmuted") == true)
        #expect(fake.writes.isEmpty)
    }

    @Test func severalRouteChangesDuringUnmuteDoNotRedirectTheWrite() {
        let first = input(true)
        fake.emit(.ready(first))
        controller.toggle(first)
        fake.submission?(.submitted)
        fake.emit(.routeChanged)
        fake.emit(.routeChanged)
        let last = Snapshot(token: InputToken(id: 49, generation: 3), name: "Headset", muted: true)
        fake.emit(.ready(last))
        fake.observers[1](.ready(input(false, generation: 2)))
        #expect(controller.notice?.contains("previous microphone") == true)
        #expect(fake.writes.map { $0.1 } == [first])
        #expect(controller.state == .ready(last))
    }

    @Test func losingConfirmationOnAMutedDeviceWarnsOnce() {
        fake.emit(.ready(input(true)))
        var notifications = 0
        controller.onUpdate = { notifications += 1 }
        fake.emit(.unavailable(.unreadable, name: "Test mic"))
        fake.emit(.unavailable(.unreadable, name: "Test mic"))
        #expect(controller.notice?.contains("no longer confirmed") == true)
        #expect(notifications == 1)
        #expect(fake.writes.isEmpty)
    }

    @Test func refreshingTheSameMutedDefaultDoesNotWarn() {
        fake.emit(.ready(input(true)))
        controller.refresh()
        fake.emit(.ready(input(true, generation: 2)))
        #expect(controller.notice == nil)
        #expect(fake.writes.isEmpty)
    }

    @Test func rejectedWriteShowsFreshStateAndReason() {
        fake.emit(.ready(input(false)))
        controller.toggle(input(false))
        fake.submission?(.rejected(.ready(input(false)), reason: "Denied."))
        #expect(controller.state == .ready(input(false)))
        #expect(controller.notice == "Denied. Microphone is unmuted.")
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

    @Test(arguments: [InputIssue.noInput, .unsupported, .readOnly, .denied, .unreadable, .observationFailed, .timedOut])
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
    let duplicate = Snapshot(token: InputToken(id: 8, generation: 1), name: "Test mic", muted: false)
    for reading in [Reading.ready(input(true)), .ready(duplicate), .ready(input(false, generation: 2)),
                    .routeChanged, .unavailable(.denied, name: nil)] {
        let result = submitChange(to: true, expecting: input(false), permit: WritePermit(expires: .now + .seconds(2)),
                                  read: { reading }, write: { writes.append($0) })
        guard case .rejected = result else { Issue.record("Stale command accepted"); return }
    }
    #expect(writes.isEmpty)
}

@Test func deniedWriteReadsAgainWithoutRetry() {
    var reads = 0
    var writes = [Bool]()
    let result = submitChange(to: true, expecting: input(false), permit: WritePermit(expires: .now + .seconds(2))) {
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
    let result = submitChange(to: !muted, expecting: current, permit: WritePermit(expires: .now + .seconds(2)),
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
    let registration = FakeShortcut()
    let control = StatusControl(button: button, controller: controller, shortcut: registration)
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
    registration.available = false
    control.renewShortcut()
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
    let control = StatusControl(button: button, controller: controller, shortcut: FakeShortcut())
    let badge = try #require(button.subviews.compactMap { $0 as? StatusBadge }.first)
    controller.refresh()
    fake.emit(.ready(input(false)))
    #expect(badge.shape == .circle)
    #expect(badge.hitTest(.zero) == nil)
    let menu = NSMenu()
    control.menuNeedsUpdate(menu)
    let options = try #require(menu.item(withTitle: "Icon Style")?.submenu)
    options.performActionForItem(at: options.indexOfItem(withTitle: IconStyle.automatic.title))
    control.differentiateWithoutColor = true
    #expect(badge.isHidden)
    #expect(button.title == "Unmuted")
    #expect(button.accessibilityValue() as? String == "Test mic, Unmuted")
    #expect(button.accessibilityHelp()?.contains("Mute. Control Command M") == true)
    #expect(fake.writes.isEmpty)
    button.performClick(nil)
    #expect(button.title == "Muting…")
    #expect(button.accessibilityValue() as? String == "Test mic, Muting…")
    fake.submission?(.submitted)
    fake.emit(.ready(input(true)))
    #expect(button.title == "Muted")
    #expect(button.accessibilityValue() as? String == "Test mic, Muted")
    #expect(button.accessibilityHelp()?.contains("Unmute. Control Command M") == true)
    control.differentiateWithoutColor = false
    #expect(button.title.isEmpty && badge.shape == .cross && !badge.isHidden)
    fake.emit(.unavailable(.unreadable, name: nil))
    #expect(badge.isHidden)
    control.differentiateWithoutColor = true
    #expect(button.title == "Unknown")
    #expect(fake.writes.count == 1)
}


@MainActor
@Test func styleMenuPersistsOnlyExplicitChoicesWithoutChangingMute() throws {
    _ = NSApplication.shared
    let suite = "MacMicMuteTests." + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton()
    var width: CGFloat = 0
    let control = StatusControl(button: button, controller: controller, preferences: prefs) { width = $0 }
    let menu = NSMenu()
    let badge = try #require(button.subviews.compactMap { $0 as? StatusBadge }.first)
    controller.refresh()
    fake.emit(.ready(input(true)))
    control.differentiateWithoutColor = true
    #expect(control.style == .dots && badge.usesDots && width == 30)
    var iconTextWidth: CGFloat = 0
    for choice in [IconStyle.shapes, .text, .textOnly, .automatic, .dots] {
        control.menuNeedsUpdate(menu)
        let styles = try #require(menu.item(withTitle: "Icon Style")?.submenu)
        let selected = styles.items.filter { $0.state == .on }
        #expect(selected.map(\.title) == [control.style.title])
        let index = styles.indexOfItem(withTitle: choice.title)
        try #require(index >= 0)
        styles.performActionForItem(at: index)
        #expect(control.style == choice)
        control.differentiateWithoutColor = true
        let text = choice == .text || choice == .textOnly || choice == .automatic
        if choice == .text { iconTextWidth = width }
        if choice == .textOnly { #expect(width < iconTextWidth) }
        #expect((button.image == nil) == (choice == .textOnly))
        #expect(text ? width > 30 && width < 112 : width == 30)
        #expect(button.title == (text ? "Muted" : ""))
        #expect(badge.isHidden == text)
        if !text { #expect(badge.usesDots == (choice == .dots)) }
        let restored = StatusControl(button: NSButton(), controller: MicController(device: FakeInput()),
                                     preferences: prefs)
        #expect(restored.style == choice)
    }
    #expect(prefs.object(forKey: "iconStyle") == nil)
    #expect(fake.writes.isEmpty)
}

@MainActor
@Test func textOnlyTracksChangingAndUnknownWithoutShowingAStaleIcon() throws {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton()
    var width: CGFloat = 0
    let control = StatusControl(button: button, controller: controller) { width = $0 }
    let menu = NSMenu()
    control.menuNeedsUpdate(menu)
    let styles = try #require(menu.item(withTitle: "Icon Style")?.submenu)
    let index = styles.indexOfItem(withTitle: "Text Only")
    try #require(index >= 0)
    styles.performActionForItem(at: index)
    controller.refresh()
    #expect(button.title == "Checking…" && button.image == nil)
    fake.emit(.ready(input(false)))
    let before = width
    #expect(button.title == "Unmuted" && button.image == nil)
    #expect(button.imagePosition == .noImage)
    button.performClick(nil)
    #expect(button.title == "Muting…" && button.image == nil)
    fake.submission?(.submitted)
    fake.emit(.ready(input(true)))
    #expect(button.title == "Muted" && width < before)
    #expect(button.accessibilityValue() as? String == "Test mic, Muted")
    fake.emit(.unavailable(.unreadable, name: nil))
    #expect(button.title == "Unknown" && button.image == nil)
    fake.emit(.unavailable(.noInput, name: nil))
    #expect(button.title == "No input" && button.image == nil)
    #expect(fake.writes.count == 1)
}

@Test(arguments: [true, false])
func preflightCannotWriteAfterExpiryOrCancellation(expired: Bool) {
    let permit = WritePermit(expires: expired ? .now : .now + .seconds(2))
    let result = submitChange(to: false, expecting: input(true), permit: permit) {
        if !expired { permit.cancel() }
        return .ready(input(true))
    } write: { _ in Issue.record("Stale unmute reached the driver") }
    guard case .rejected = result else { Issue.record("Stale permit accepted"); return }
}

@MainActor
@Test(arguments: ["initial", "submission", "readback"])
func unresponsiveDeviceOffersRefreshAndIgnoresLateResults(stage: String) async throws {
    let fake = FakeInput()
    // Exercise the real two-second budget. Other AppKit tests can occupy
    // the main actor for longer than a short synthetic timeout.
    let controller = MicController(device: fake, readbackDelay: .zero)
    controller.refresh()
    if stage != "initial" {
        fake.emit(.ready(input(true)))
        controller.toggle(input(true))
        if stage == "readback" { fake.submission?(.submitted) }
    }
    let limit = ContinuousClock.now + .seconds(6)
    while controller.state != .unavailable(.timedOut, name: nil) && ContinuousClock.now < limit {
        try await Task.sleep(for: .milliseconds(10))
    }
    #expect(controller.state == .unavailable(.timedOut, name: nil))
    #expect(controller.notice?.contains("unknown") == true)
    #expect(Presentation(controller.state).action == .refresh)
    #expect(fake.permit?.isValid != true)
    #expect((fake.finalRead != nil) == (stage == "readback"))
    fake.submission?(.submitted)
    fake.finalRead?(.ready(input(true)))
    #expect(controller.state == .unavailable(.timedOut, name: nil))
    controller.refresh()
    fake.emit(.ready(input(false, generation: 2)))
    fake.observers[0](.ready(input(true)))
    #expect(controller.state == .ready(input(false, generation: 2)))
    #expect(fake.writes.count == (stage == "initial" ? 0 : 1))
}

@MainActor
@Test func quitRevokesQueuedUnmute() {
    let fake = FakeInput()
    let controller = MicController(device: fake)
    controller.refresh()
    fake.emit(.ready(input(true)))
    controller.toggle(input(true))
    #expect(fake.permit?.isValid == true)
    controller.stop { _ in }
    #expect(fake.permit?.isValid == false)
    fake.submission?(.submitted)
    #expect(controller.state == .checking)
}

@MainActor
@Test func warningSurvivesRouteBurstWithoutRepeatedSpeech() throws {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton()
    let control = StatusControl(button: button, controller: controller)
    var messages = [String]()
    control.announce = { messages.append($0) }
    controller.refresh()
    fake.emit(.ready(input(true)))
    for generation in 2...5 {
        fake.emit(.routeChanged)
        if generation > 2 {
            #expect(controller.notice?.contains("Check your meeting app") == true)
            #expect(Presentation(controller.state).badge == nil)
        }
        fake.emit(.ready(input(false, generation: UInt64(generation))))
        #expect(controller.notice?.contains("unmuted") == true)
        #expect(button.toolTip?.contains("Check your meeting app") == true)
    }
    let warning = try #require(controller.notice)
    #expect(messages == [warning])
    let menu = NSMenu()
    control.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Check your meeting app.") != nil)
    controller.refresh()
    fake.emit(.ready(input(false, generation: 6)))
    #expect(controller.notice == nil)
    #expect(messages.count == 1)
    #expect(fake.writes.isEmpty)
}

@MainActor
@Test func timeoutAcceptsFreshObservationsWithoutRetryingTheWrite() async throws {
    let fake = FakeInput()
    let controller = MicController(device: fake, operationTimeout: .zero)
    controller.refresh()
    fake.emit(.ready(input(true)))
    controller.toggle(input(true))
    let limit = ContinuousClock.now + .seconds(2)
    while controller.state == .changing(input(true)) && ContinuousClock.now < limit { await Task.yield() }
    #expect(controller.state == .unavailable(.timedOut, name: nil))
    fake.emit(.ready(input(false)))
    fake.submission?(.rejected(.ready(input(true)), reason: "Late result"))
    #expect(controller.state == .ready(input(false)))
    #expect(controller.notice?.contains("unmuted") == true)
    #expect(fake.writes.count == 1)
}

@MainActor
@Test func interruptedWarningSurvivesNoInputAndAnotherRebind() {
    let fake = FakeInput()
    let controller = MicController(device: fake)
    controller.refresh()
    fake.emit(.ready(input(true)))
    controller.toggle(input(true))
    fake.submission?(.submitted)
    fake.emit(.routeChanged)
    fake.emit(.unavailable(.noInput, name: nil))
    #expect(controller.notice?.contains("unknown") == true)
    for generation in 3...4 {
        controller.rebind()
        fake.emit(.ready(input(true, generation: UInt64(generation))))
        #expect(controller.notice?.contains("previous microphone") == true)
        #expect(controller.notice?.contains("now muted") == true)
    }
    #expect(fake.writes.count == 1)
}

@MainActor
@Test func changeDuringPointerPressCannotReverseTheIntendedAction() {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let control = StatusControl(button: NSButton(), controller: controller)
    control.announce = { _ in }
    controller.refresh()
    fake.emit(.ready(input(false)))
    control.beginPress(control: false)
    fake.emit(.ready(input(true)))
    control.endPress(control: false)
    control.beginPress(control: false)
    fake.emit(.routeChanged)
    fake.emit(.ready(input(true, generation: 2)))
    control.endPress(control: false)
    #expect(fake.writes.isEmpty)
    control.beginPress(control: false)
    #expect(fake.writes.isEmpty)
    control.endPress(control: false)
    control.endPress(control: false)
    #expect(fake.writes.map(\.0) == [false])
}

@MainActor
@Test func speechIncludesFreshStateAndNeverAnnouncesPendingAsSuccess() throws {
    _ = NSApplication.shared
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton()
    let control = StatusControl(button: button, controller: controller)
    var messages = [String]()
    control.announce = { messages.append($0) }
    controller.refresh()
    fake.emit(.ready(input(true)))
    control.performPrimaryAction()
    #expect(Presentation(controller.state).compactStatus == "Unmuting…")
    #expect(messages.isEmpty)
    fake.submission?(.rejected(.ready(input(false)), reason: "No change was sent."))
    #expect(messages == ["No change was sent. Microphone is unmuted."])
    control.performPrimaryAction()
    fake.submission?(.submitted)
    fake.emit(.ready(input(true)))
    fake.emit(.ready(input(true)))
    fake.emit(.ready(input(false)))
    #expect(messages.suffix(2) == ["Microphone muted.", "Microphone unmuted."])
    #expect(messages.count == 3)
    control.increaseContrast = true
    let badge = try #require(button.subviews.compactMap { $0 as? StatusBadge }.first)
    #expect(badge.increaseContrast && !badge.isHidden)
    #expect(button.accessibilityValue() as? String == "Test mic, Unmuted")
    #expect(messages.count == 3)
}

@MainActor
@Test func shortcutToggleReleasesAndRestoresWithoutTouchingMic() throws {
    _ = NSApplication.shared
    let suite = "MacMicMuteTests." + UUID().uuidString
    let prefs = try #require(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let fake = FakeInput()
    let controller = MicController(device: fake)
    let button = NSButton()
    let hotkey = FakeShortcut()
    let control = StatusControl(button: button, controller: controller, shortcut: hotkey, preferences: prefs)
    var messages = [String]()
    control.announce = { messages.append($0) }
    controller.refresh()
    fake.emit(.ready(input(false)))
    let menu = NSMenu()
    menu.autoenablesItems = false
    control.menuNeedsUpdate(menu)
    let title = "Keyboard Shortcut (⌃⌘M)"
    let option = try #require(menu.item(withTitle: title))
    #expect(option.state == .on && option.isEnabled)
    #expect(option.accessibilityLabel()?.contains("Control Command M") == true)
    #expect(hotkey.registrations == 1 && control.shortcutActive)
    menu.performActionForItem(at: menu.index(of: option))
    #expect(!control.shortcutActive && !control.shortcutEnabled)
    #expect(hotkey.removals == 1)
    control.renewShortcut() // wake
    control.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: title)?.state == .off)
    #expect(menu.item(withTitle: "Mute")?.keyEquivalent == "")
    #expect(menu.item(withTitle: "⌃⌘M unavailable") == nil)
    #expect(button.toolTip?.contains("⌃⌘M") == false)
    #expect(button.accessibilityHelp()?.contains("Control Command M") == false)
    let restored = StatusControl(button: NSButton(), controller: MicController(device: FakeInput()),
                                 shortcut: hotkey, preferences: prefs)
    #expect(!restored.shortcutEnabled && hotkey.registrations == 1)
    hotkey.available = false
    menu.performActionForItem(at: menu.indexOfItem(withTitle: title))
    #expect(control.shortcutEnabled && !control.shortcutActive)
    #expect(messages.count == 1 && messages[0].contains("unavailable"))
    #expect(button.toolTip?.contains("⌃⌘M unavailable") == true)
    hotkey.available = true
    control.renewShortcut()
    #expect(control.shortcutActive && hotkey.registrations == 3)
    control.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Mute")?.keyEquivalent == "m")
    #expect(prefs.object(forKey: "shortcutDisabled") == nil)
    #expect(fake.writes.isEmpty)
}
