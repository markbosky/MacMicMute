# Implementation status

The native app and its hostless tests are implemented. See [build and run](../README.md), [architecture](ARCHITECTURE.md) and [interaction design](DESIGN.md). Version 0.1.2 ships as a universal DMG. The free build uses ad hoc signing without Developer ID or Apple notarization.

## Verified locally

- [x] Built Debug and Release with Xcode 27.3 on macOS 26.7.6, Apple silicon. Launched the menu bar process. Release includes arm64 and x86_64 slices. Only arm64 was run.
- [x] Ran the signed app’s read-only `--check-input` diagnostic. The built-in default input exposed a readable main input mute switch, reported it as settable and accepted listener registration. The diagnostic performs no writes and does not capture audio.
- [x] Verified the Release signature, Hardened Runtime and sandbox-only entitlements. The app requests no audio capture or network access.
- [x] Passed 34 Swift Testing tests with fake devices, including stalled operations, stale clicks, repeated input changes, accessibility announcements and shortcut preferences. The test bundle excludes the Core Audio adapter.
- [x] With a simulated input, exercised the accessibility press on the status button, Control-click and keyboard menu navigation on a test button. An independent hot key registration confirmed that turning the shortcut off releases it and turning it back on reserves it again.
- [x] Added the [MIT license](../LICENSE) and a [macOS workflow](../.github/workflows/macos.yml) with read-only repository access and a pinned checkout action. See [GitHub Actions](https://github.com/markbosky/MacMicMute/actions/workflows/macos.yml) for CI results.

## Live verification on earlier builds

On macOS 26.7.6 with the built-in input idle, a temporary sandboxed Release build used the production controller and Core Audio adapter to mute and unmute. An independent process read the main input mute property throughout the test. Both changes produced listener notifications. The status button was rendered directly from the running app’s menu bar window.

| Stage | Core Audio mute | Status button | Tooltip action |
| --- | --- | --- | --- |
| Initial | 0 | Microphone, green dot | Click to mute |
| Muted | 1 | Slashed microphone, red dot | Click to unmute |
| Restored | 0 | Microphone, green dot | Click to mute |

The final button image matched the initial image byte for byte. The live harness is excluded from the repository and CI.

### Menu bar clicks and input level

A second sandboxed build exposed the real menu bar button to accessibility automation through a temporary window. With **System Settings → Sound → Input** showing the built-in MacBook Pro microphone, the meter displayed four active segments. Clicking the button changed its value to Muted and the meter fell to zero. Clicking again restored Unmuted and four segments. Input gain and speaker volume stayed unchanged. MacMicMute did not capture audio.

Control–Command–M also muted and unmuted from the open menu. An independent registration check verified that the shortcut was free before launch and reserved while the app ran. Tests exercise the hot key event payload, held keys, conflicts in the menu and the shared action. App-targeted automation did not trigger the global shortcut from a different foreground app. Verify that specific path with a physical keyboard. Pointer location, secondary mouse clicks and VoiceOver also need manual testing.

## Further checks

Outside a call, choose a nonsensitive environment and verify that the app and an independent input meter are using the same device. Note the initial mute state. Use deliberate clicks or the keyboard shortcut. Restore the initial state when finished. Record the macOS version, device type and observed results without personal identifiers or recordings.

| Check | Expected result |
| --- | --- |
| Hover, right-click and Control-click | Correct name, state and action. No write until Mute or Unmute is chosen |
| Click once in each direction | Confirmed status follows the switch. The independent meter responds accordingly |
| Press Control–Command–M while typing in another app | One change per press, matching icon and meter, no focus change |
| Disable Keyboard Shortcut, quit, reopen and wake | Shortcut remains off, no conflict hint, button still works |
| Another utility changes mute | Indicator updates via a listener without a manual refresh |
| Swap devices, unplug a headset, sleep and wake | New input state replaces the old one. No automatic writes |
| Quit and relaunch | Device state persists, with no forced unmute |
| VoiceOver, keyboard, grayscale, Increase Contrast and Reduce Transparency | State and action remain distinguishable. Menu and Quit are reachable. Confirmed outcomes are spoken once |
| Idle in Instruments | No recurring polling, audio stream or network traffic |

Repeat on available USB, Bluetooth and virtual inputs. All three remain untested. Verify the minimum macOS version and Intel hardware before claiming coverage.

## Distribution

- [x] Review commit metadata, bundle identifier and tracked files.
- [x] Enabled private vulnerability reporting and linked the reporting form in [SECURITY.md](../SECURITY.md).
- [x] Packaged the universal app, MIT license and Applications shortcut. Verified a copy from the mounted DMG on Apple silicon.
- [x] Added opt-in Developer ID packaging and automated tests with simulated Apple services. Free builds remain the default.
- [ ] Verify a fresh download of the first notarized release on a clean Mac.
