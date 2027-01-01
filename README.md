<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon-256.png" width="112" alt="MacMicMute app icon">
</p>

# MacMicMute · Microphone mute shortcut for Mac

**Click the microphone in your Mac’s menu bar or press <kbd>Control</kbd> + <kbd>Command</kbd> + <kbd>M</kbd> to mute your default microphone.** Click or press again to unmute. The menu bar shows the confirmed state as an icon, text or both.

<p align="center">
  <a href="https://github.com/markbosky/MacMicMute/releases/latest/download/MacMicMute.dmg"><img src="docs/download.svg" alt="Download MacMicMute for macOS (.dmg)" width="348"></a><br>
  <strong>v0.1.2 · macOS 14 or later · Apple silicon and Intel · Free</strong><br>
  <a href="https://github.com/markbosky/MacMicMute/releases/latest">Release notes and checksum</a> · <a href="#choose-your-menu-bar-style">Icon styles</a> · <a href="#install-macmicmute">Installation help</a>
</p>

> **First launch** — Apple hasn’t notarized version 0.1.2, so macOS may block it. Read the [first-open instructions](#if-macos-blocks-the-app) before installing.

MacMicMute is an [MIT-licensed](LICENSE), open-source Mac utility. It runs locally without recording audio, changing input volume or sending data over the network.

![MacMicMute menu bar illustration showing a green dot with a microphone for unmuted and a red dot with a slashed microphone for muted](docs/menu-bar.svg)

## What’s new in v0.1.2

- **Prefer clicking?** Right-click the microphone and uncheck **Keyboard Shortcut (⌃⌘M)**. MacMicMute remembers your choice and releases the shortcut immediately.
- **Switching headsets?** Warnings stay in the menu across repeated input changes. If the input or mute state changes while you’re pressing the button, release it and click again to act on the new state.
- **Clearer feedback.** VoiceOver announcements include the confirmed result after a failed change. Badges have stronger outlines with **Increase Contrast**, and warnings use a solid background with **Reduce Transparency**.

## Install MacMicMute

1. [Download MacMicMute.dmg](https://github.com/markbosky/MacMicMute/releases/latest/download/MacMicMute.dmg) and double-click it in **Downloads**.
2. Drag **MacMicMute** onto the **Applications** folder in the window. Wait for the copy to finish, then eject the MacMicMute disk in Finder.
3. Open **Finder → Applications** and double-click **MacMicMute**. Look for the microphone near the clock. There’s no Dock icon or main window.

**Updating from an earlier version?** Right-click the microphone and choose **Quit MacMicMute** before dragging the new copy into Applications. Choose **Replace**, then reopen the app.

### If macOS blocks the app

Version 0.1.2 uses an ad hoc signature without an Apple Developer ID. If macOS says it can’t verify the developer, click **Done**. Only proceed if you trust this release and downloaded it from this repository. After trying to open the app, go to **System Settings → Privacy & Security**, scroll to **Security**, and look for **Open Anyway** next to MacMicMute. Confirm the prompt if you choose to open it.

If macOS reports malware or a damaged file, stop. Don’t disable Gatekeeper. [Apple’s guide to safely opening Mac apps](https://support.apple.com/en-us/102445) explains the different alerts.

## How to mute and unmute your Mac microphone

| What you want to do | How to do it |
| --- | --- |
| Toggle mute without switching apps | Press **⌃⌘M** (Control–Command–M) while MacMicMute is running. Release the keys before pressing again. |
| Turn the shortcut off or on | Right-click the microphone and select **Keyboard Shortcut (⌃⌘M)**. A checkmark means enabled. |
| Toggle with the mouse | Click the microphone or status text once. Wait for confirmation. |
| Check the selected microphone | Hover over the icon or text for the input name, current state and next action. |
| See controls or refresh the status | Right-click or Control-click the icon or text. Choose **Refresh** to read the state again. |
| Quit | Right-click and choose **Quit MacMicMute**. The shortcut stops working and the microphone stays in its current state. |

### What do the icons mean?

| Icon | Meaning |
| --- | --- |
| 🟢 Microphone | **Unmuted.** The selected device’s mute switch is open. |
| 🔴 Slashed microphone | **Muted.** The selected device confirmed mute. |
| ••• Three dots | Checking the device or waiting for a change. |
| ⚠️ Triangle or question mark | **Mute is unconfirmed.** Hover for details. Use your meeting app’s mute control if you need immediate privacy. |

Text styles show **Muting…** or **Unmuting…** while a change is pending. If the microphone hasn’t responded after two seconds, the status becomes **Unknown**. Check the mute control in your call, then choose **Refresh** to read the device again. A delayed change can still take effect. MacMicMute never retries a mute or unmute command on its own.

## Choose your menu bar style

Right-click the microphone or status text and choose **Icon Style**. Try **Circle & X** to distinguish the states without color, or **Text Only** to read the status at a glance. MacMicMute remembers your selection on this Mac.

| Style | What appears in the menu bar |
| --- | --- |
| Classic Dots (default) | Microphone with a green dot when unmuted, slashed microphone with a red dot when muted |
| Circle & X | Circle when unmuted, X when muted |
| Icon & Text | Microphone and the word **Muted** or **Unmuted** |
| Text Only | Just the status, with no icon |
| Automatic | Icon & Text when macOS **Differentiate without color** is on, otherwise Classic Dots |

The four layouts in grayscale, from left to right, are Classic Dots, Circle & X, Icon & Text, and Text Only. Each pair shows unmuted first.

![Unmuted and muted in each of the four layouts on light and dark menu bars](docs/menu-bar-grayscale.png)

In every style, a click controls **only the Mac’s default input**. A meeting app may use another microphone.

### How can I check that my microphone is muted?

1. Outside a call, open **System Settings → Sound → Input**. Confirm that the selected device matches MacMicMute’s tooltip.
2. Speak and watch the **Input level** bars move.
3. Click the microphone or status text. Keep speaking. Look for a slashed microphone or **Muted** and check that the meter goes quiet.
4. Unmute when ready. Check that the bars respond again, then leave the mic in your preferred state.

[See the test scope and remaining checks](docs/START-HERE.md).

## Troubleshooting

**Why can people still hear me in Zoom, Teams, Google Meet or FaceTime?**

Check which microphone the call uses. MacMicMute controls the macOS default input. A call can use a different headset, webcam or virtual microphone. Select the same device in both places and check the call’s own mute control. Switching inputs does not copy the previous device’s mute setting.

**What if I have multiple microphones?**

Right-click to check the default input. Other microphones can still pick up sound. If your last confirmed state was muted, MacMicMute warns you when a replacement input is unmuted or mute can no longer be confirmed. Confirm the input inside your call, especially after unplugging a headset.

**Why does the menu say “Mute unavailable”?**

Some devices lack a writable mute switch. Select another microphone under **System Settings → Sound → Input**, then choose **Refresh**. MacMicMute leaves your gain alone. USB, Bluetooth and virtual device support varies.

**Why isn’t the keyboard shortcut working?**

Make sure MacMicMute is running and **Keyboard Shortcut (⌃⌘M)** is checked in the menu. If the tooltip says **⌃⌘M unavailable**, another app may have reserved the shortcut. Quit duplicate copies, resolve the conflict, then turn the shortcut off and on again. The menu bar button remains available. The shortcut uses the physical M key position on a US keyboard.

**Does the green dot mean an app is recording?**

No. Green means unmuted. MacMicMute reads the device’s mute control and never opens an audio stream. The Classic Dots indicator is separate from macOS privacy indicators.

**How do I remove MacMicMute?**

Choose the mic state you want to keep, quit from the menu bar, then move the app to the Trash. There’s no driver or background service to uninstall.

## Privacy and development

MacMicMute uses Swift, AppKit and Core Audio. It registers one shortcut without monitoring your typing. There are no third-party packages, analytics or audio recordings. Release builds use App Sandbox and Hardened Runtime.

[![macOS build and tests](https://github.com/markbosky/MacMicMute/actions/workflows/macos.yml/badge.svg)](https://github.com/markbosky/MacMicMute/actions/workflows/macos.yml)

[Build from source](CONTRIBUTING.md#build-from-source) · [Contribute](CONTRIBUTING.md) · [Architecture](docs/ARCHITECTURE.md) · [Design](docs/DESIGN.md) · [Report a bug](https://github.com/markbosky/MacMicMute/issues/new/choose) · [Report a security issue privately](SECURITY.md)
