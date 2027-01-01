# Architecture

One native macOS process owns a menu bar button and observes the current default input. It targets Swift 6 and macOS 14+. It needs no main window, Dock icon, background helper or package manager. Local UserDefaults store only a nondefault icon style and whether the user disabled the keyboard shortcut. Microphone state is always read from the device.

## Components

```mermaid
flowchart LR
    UI["Status item · AppKit"] -->|User intent| State["MicController"]
    State -->|Presentation state| UI
    State -->|Read or set| Port["InputDevice protocol"]
    Port -->|Snapshot or invalidation| State
    HAL["CoreAudioInput"] -. implements .-> Port
    Fake["FakeInput · tests"] -. implements .-> Port
    HAL <--> Device["Default input · Core Audio"]
```

| Folder | Responsibility | Target membership |
| --- | --- | --- |
| `App/` | App delegate, status item, appearance, wake notifications and Core Audio adapter | MacMicMute, with presentation files also in tests |
| `Core/` | Device protocol, value types, state transitions and presentation rules | Both targets |
| `Tests/` | Fake device and deterministic tests for Core | MacMicMuteTests |
| `Config/` | Shared settings, app settings and entitlements | Project configuration |

Xcode synchronizes the three source folders. The hostless test bundle compiles Core and the AppKit controls directly. It excludes the entry point, app delegate and Core Audio adapter, so tests use a fake device and an offscreen button. Keep Core free of AppKit and hardware calls.

Use an AppKit [status item button](https://developer.apple.com/documentation/appkit/nsstatusitem/button) for direct activation. Retain the item for the app lifetime. Present the contextual menu on demand so a normal click always reaches the button. [LSUIElement](https://developer.apple.com/documentation/bundleresources/information-property-list/lsuielement) configures the agent app.

## Keyboard and rendering

The app delegate owns one Carbon hot key registration for Control–Command–M. The application event handler checks the hot key signature and ID, then accepts one press until release. It never listens to ordinary keyboard events. The status control registers on launch and wake only when enabled. Disabling or quitting releases the registration. A conflict leaves the preference and button functional. Both keyboard and button call `StatusControl.performPrimaryAction()`. A pointer press captures the displayed action and any intervening state change cancels that press.

The status control caches the fixed set of template images. It displays untrusted input names on one line, removes control characters and limits length before display. No device names are used as cache keys.

## State and ownership

The main actor owns the controller and the UI. Expose a single state value to the renderer. Valid states are checking, ready with a confirmed snapshot, changing with a pending request, and unavailable with a reason. Derive the entire [presentation](DESIGN.md) from that value.

A snapshot carries an opaque device token, display name, mute value and control availability. The token combines device identity with a generation that changes on rebinding. The adapter also compares the bound Core Audio device UID on each snapshot, including immediately before a write. A missing or changed UID makes the state unconfirmed. Keep names and identifiers in memory only. The device protocol provides observation, refresh, an explicit set operation with an expected snapshot, and teardown.

Use one serial queue in the adapter for hardware operations. Listener blocks enqueue invalidations and return promptly. Deliver immutable, ordered results to the main actor. Ignore stale generations and superseded reads. Never block the UI waiting for a driver.

## Core Audio contract

1. Observe and read [the default input](https://developer.apple.com/documentation/coreaudio/kaudiohardwarepropertydefaultinputdevice) on the system object, global scope, main element. Handle unknown IDs, removal and read errors.
2. On that device, check for [the mute property](https://developer.apple.com/documentation/coreaudio/kaudiodevicepropertymute) on **input scope, main element**. Check existence and writability separately. Subscribe before the initial read, then recheck the route. Validate status codes, data size and the UInt32 value. Only 0 and 1 map to unmuted and muted.
3. A ready click requests the opposite of the **displayed** value. Recheck the token, current default, property and current value immediately before writing. If the value or device changed, refresh and explain. Never invert a newer value or transfer a click to another device.
4. Issue at most one write for that click. A [successful setter return](https://developer.apple.com/documentation/coreaudio/audioobjectsetpropertydata(_:_:_:_:_:_:)) can precede the change. Wait for a [listener notification](https://developer.apple.com/documentation/coreaudio/audioobjectaddpropertylistenerblock(_:_:_:_:)) and read back on the same device. Allow unrelated callbacks. Request a final read one second after submission if confirmation is delayed.
5. Confirm only the observed value on the still-current route. For a mismatch, show the actual state and the failed action. For an unreadable result, show unknown. Continue observing late events. Never automatically retry a write or undo an external change.

Initial observation and each change have a two-second deadline independent of the driver queue. The change deadline includes preflight, submission and readback. A revocable permit checks expiry immediately before writing. Timeout invalidates queued work and late completions, displays unknown and offers Refresh. Current observation callbacks can still restore confirmed status. No timer runs while idle.

The route check and device write cannot be atomic. A write already inside Core Audio can still take effect. If the route changes during a write, discard the pending result, rebind and indicate that the previous input may have changed. Do not silently apply mute to the new microphone. Warn if a previously muted input loses confirmation or the replacement is unmuted. Preserve warnings across automatic rebinds, including temporary disconnections. An explicit refresh or new toggle acknowledges a previous warning.

## Lifetime and scope

- On launch, read without writing. On default changes, disconnection, audio service restart or wake, invalidate the old generation, cancel pending work, detach old listeners and rebind. Retain each listener block with its registration queue and address for removal. Remove observers on quit.
- External changes trigger reads. If observation fails, surface uncertainty and offer Refresh. No idle polling or optimistic mute indicator.
- Control only the default input’s device mute. Per-process mute cannot satisfy this use case. Do not use output mute, gain-zero emulation, per-channel guesses, AppleScript or a virtual audio driver as a silent fallback.
- The [App Sandbox](https://developer.apple.com/documentation/security/app-sandbox) configuration requests no capture permissions. Check [verification and remaining work](START-HERE.md) for device coverage. Never infer device support from a successful build.
