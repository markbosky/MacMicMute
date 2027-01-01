# Implementation status

The native app and its hostless tests are implemented. See [build and run](../README.md), [architecture](ARCHITECTURE.md) and [interaction design](DESIGN.md). Local builds use ad hoc signing. Nothing has been released publicly.

## Verified locally

- [x] Built Debug and Release with Xcode 27.3 on macOS 26.7.6, Apple silicon. Launched the menu bar process. Release includes arm64 and x86_64 slices. Only arm64 was run.
- [x] Ran the signed app’s read-only `--check-input` diagnostic. The built-in default input exposed a readable main input mute switch, reported it as settable and accepted listener registration. The diagnostic performs no writes and does not capture audio.
- [x] Verified the Release signature, Hardened Runtime and sandbox-only entitlements. The app requests no audio capture or network access.
- [x] Passed 14 Swift Testing tests with fake devices, including an AppKit button and menu exercised offscreen. Inspected offscreen light and dark icon renders. The test bundle excludes the Core Audio adapter.
- [x] Added the [MIT license](../LICENSE) and a [macOS workflow](../.github/workflows/macos.yml) with read-only repository access and a pinned checkout action. The workflow has not run on GitHub.

## Next milestone · live verification

**A settable property does not prove that audio is silenced.** No live mute or unmute was attempted during development checks. Listener delivery, real audio behavior, the on-screen menu appearance and VoiceOver still need a live check.

Outside a call, choose a nonsensitive environment and verify that the app and an independent input meter are using the same device. Note the initial mute state. Only operate the switch through deliberate clicks. Restore the initial state when finished. Record the macOS version, device type and observed results without personal identifiers or recordings.

| Check | Expected result |
| --- | --- |
| Hover, right-click and Control-click | Correct name, state and action. No write until Mute or Unmute is chosen |
| Click once in each direction | Confirmed status follows the switch. The independent meter responds accordingly |
| Another utility changes mute | Indicator updates via a listener without a manual refresh |
| Swap devices, unplug a headset, sleep and wake | New input state replaces the old one. No automatic writes |
| Quit and relaunch | Device state persists, with no forced unmute |
| VoiceOver, keyboard, grayscale and high contrast | State and action remain distinguishable. Menu and Quit are reachable |
| Idle in Instruments | No recurring polling, audio stream or network traffic |

Repeat on available USB, Bluetooth and virtual inputs. All three remain untested. Verify the minimum macOS version and Intel hardware before claiming coverage.

## Before publication

- [ ] Review commit metadata, bundle identifier and tracked files. Run the tests from a fresh checkout.
- [ ] When publication is authorized, create the GitHub repository, enable private vulnerability reports, verify the reporting path, push main and inspect CI results.
- [ ] Before distributing binaries, add an original app icon, sign with Developer ID, verify entitlements, notarize, staple and test a fresh download. Update the README with verified devices, limitations and installation steps.
