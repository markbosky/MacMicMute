# Implementation handoff

The Xcode project, shared scheme, build settings and [design](DESIGN.md) are ready. App, Core and Tests contain only directory placeholders. No Swift sources, builds, hardware checks or releases exist yet.

## Next chat

> Begin implementing MacMicMute in this repository. Read docs/ARCHITECTURE.md and docs/DESIGN.md first. Start with the sandboxed, read-only capability check and fake-device tests below. Build the one-click menu bar control around confirmed device state. Keep hardware changes behind explicit user clicks. Stay local and report what you could verify.

## 1. Establish device support

- [ ] Create a minimal AppKit entry point and a read-only Core Audio adapter in the existing app target. Start with the checked-in sandbox and no microphone capture permission.
- [ ] Check whether the default input exposes a readable, writable main input mute control and delivers notifications. Distinguish a missing property from a denied operation. Record the macOS version, input type and outcome without personal identifiers.
- [ ] Verify a built-in Mac microphone first when available. If it lacks support, document the limitation and revisit the design before claiming general compatibility. Do not silently lower input gain, disable the sandbox or add privileges.
- [ ] Use a fake device to exercise the state transitions independently of hardware. Add Swift Testing tests under Tests. Remove the empty directory placeholders as sources are added.

## 2. Complete the one-click experience

- [ ] Wire the status button and context menu to the same controller. Cover every row in the [state table](DESIGN.md).
- [ ] Add explicit mute and unmute, confirmation, recovery, and listener cleanup as described in the [architecture](ARCHITECTURE.md).
- [ ] Run the hostless tests and build both configurations. Only test live changes through deliberate clicks on a Mac outside a call. Verify input behavior with a separate level meter on the same device. Leave the tester in control of restoring the original state.

| Test | Expected outcome |
| --- | --- |
| Launch muted, unmuted or without input | Correct initial state with zero writes |
| Click, double-click while pending, delayed callback | One write, no false success, eventual confirmed state |
| Missing property, denied setter, timeout, malformed read | Actionable explanation, no automatic writes |
| Another app changes mute, including just before a click | Refresh without reversing the external change |
| Swap inputs mid-request, remove a headset, sleep and wake | Fresh route, no stale completion or inherited command |
| Quit and relaunch | No reset or forced unmute, observers released |
| VoiceOver, keyboard, grayscale, light and dark mode | State and action remain distinguishable |
| Idle in Instruments | No recurring polling, audio stream or network requests |

Repeat on available USB, Bluetooth and virtual inputs. Record untested combinations explicitly. Check the oldest supported macOS and a current release before advertising support.

## 3. Prepare for public use

- [ ] Choose and approve the license and copyright attribution before adding a root LICENSE. MIT is proposed. Review commit metadata, bundle identifier and tracked files for private data.
- [ ] When publication is authorized, create the GitHub repository, enable private vulnerability reports, verify the reporting path, and push main. No credentials belong in Git.
- [ ] Once tests exist, add a macOS build and test workflow with read-only permissions and pinned actions. Keep signing credentials out of pull request jobs.
- [ ] Before publishing binaries, add an original app icon, check the signed entitlements, sign with Developer ID, notarize, staple and test a fresh download. Update the README with verified devices, limitations and installation steps.
