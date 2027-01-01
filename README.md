<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon-256.png" width="112" alt="MacMicMute app icon">
</p>

# MacMicMute · Microphone mute shortcut for Mac

**Click the microphone in your Mac’s menu bar or press <kbd>Control</kbd> + <kbd>Command</kbd> + <kbd>M</kbd> to mute your default microphone.** Click or press again to unmute. The icon changes when your Mac confirms the new state.

MacMicMute is a free, open-source macOS utility. It runs locally without recording audio, changing input volume or sending data over the network.

[![macOS build and tests](https://github.com/markbosky/MacMicMute/actions/workflows/macos.yml/badge.svg)](https://github.com/markbosky/MacMicMute/actions/workflows/macos.yml)
**macOS 14+** · [MIT license](LICENSE) · [Install](#install-macmicmute) · [Check your microphone](#how-can-i-check-that-my-microphone-is-muted) · [Troubleshooting](#troubleshooting)

![MacMicMute menu bar illustration showing a green dot with a microphone for unmuted and a red dot with a slashed microphone for muted](docs/menu-bar.svg)

## Install MacMicMute

You’ll need a Mac running **macOS Sonoma 14 or later** and **Xcode 16 or later**. MacMicMute currently builds from source. There’s no signed installer yet.

### With Xcode

1. [Download the source ZIP](https://github.com/markbosky/MacMicMute/archive/refs/heads/main.zip) and unzip it.
2. Open **MacMicMute.xcodeproj**. Select the **MacMicMute** scheme and **My Mac**.
3. Press **⌘R**. Look for the microphone near the clock. MacMicMute has no Dock icon or main window.
4. To keep the app, stop it in Xcode, choose **Product → Show Build Folder in Finder**, then open **Products → Debug** and copy **MacMicMute.app** to **Applications**. Launch the copy.

### With Terminal

For a Release build, open Terminal and run the following with Xcode installed in Applications.

```sh
git clone https://github.com/markbosky/MacMicMute.git
cd MacMicMute
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute \
  -configuration Release -derivedDataPath DerivedData build
open DerivedData/Build/Products/Release/MacMicMute.app
```

The app is in `DerivedData/Build/Products/Release`. You can move it to Applications after quitting it. No package manager or paid developer account is required for a local build.

## How to mute and unmute your Mac microphone

| What you want to do | How to do it |
| --- | --- |
| Toggle mute without switching apps | Press **⌃⌘M** (Control–Command–M) while MacMicMute is running. Release the keys before pressing again. |
| Toggle with the mouse | Click the microphone once. Wait for the icon to change. |
| Check the selected microphone | Hover over the icon for the input name, current state and next action. |
| See controls or refresh the status | Right-click or Control-click the icon. Choose **Refresh** to read the state again. |
| Quit | Right-click and choose **Quit MacMicMute**. The shortcut stops working and the microphone stays in its current state. |

### What do the icons mean?

| Icon | Meaning |
| --- | --- |
| 🟢 Microphone | **Unmuted.** The selected device’s mute switch is open. |
| 🔴 Slashed microphone | **Muted.** The selected device confirmed mute. |
| ••• Three dots | Checking the device or waiting for a change. |
| ⚠️ Triangle or question mark | **Mute is unconfirmed.** Hover for details. Use your meeting app’s mute control if you need immediate privacy. |

### How can I check that my microphone is muted?

1. Outside a call, open **System Settings → Sound → Input**. Confirm that the selected device matches MacMicMute’s tooltip.
2. Speak and watch the **Input level** bars move.
3. Click the menu bar microphone. Keep speaking. The icon should show a red dot and slash, and the meter should go quiet.
4. Unmute when ready. Check that the bars respond again, then leave the mic in your preferred state.

On a MacBook Pro with the built-in microphone and macOS 26.7.6, the Sound meter went from four active bars to zero when muted and back to four after unmuting. [See the test scope and remaining checks](docs/START-HERE.md).

## Troubleshooting

**Why can people still hear me in Zoom, Teams, Google Meet or FaceTime?**

Check which microphone the call uses. MacMicMute controls the macOS default input. A call can use a different headset, webcam or virtual microphone. Select the same device in both places and check the call’s own mute control. Switching inputs does not copy the previous device’s mute setting.

**Why does the menu say “Mute unavailable”?**

Some devices lack a writable mute switch. Select another microphone under **System Settings → Sound → Input**, then choose **Refresh**. MacMicMute leaves your gain alone. USB, Bluetooth and virtual device support varies.

**Why isn’t the keyboard shortcut working?**

Make sure MacMicMute is running. If the tooltip says **⌃⌘M unavailable**, another app may have reserved the shortcut. Quit duplicate copies, resolve the conflict and reopen MacMicMute. The menu bar button remains available. The shortcut uses the physical M key position on a US keyboard.

**Does the green dot mean an app is recording?**

No. Green means unmuted. MacMicMute reads the device’s mute control and never opens an audio stream. Its colored dot is separate from macOS privacy indicators.

**How do I remove MacMicMute?**

Choose the mic state you want to keep, quit from the menu bar, then move the app to the Trash. There’s no driver or background service to uninstall.

## Privacy and development

MacMicMute uses Swift, AppKit and Core Audio. It registers one shortcut without monitoring your typing. There are no third-party packages, analytics or audio recordings. Release builds use App Sandbox and Hardened Runtime.

[Contribute](CONTRIBUTING.md) · [Architecture](docs/ARCHITECTURE.md) · [Design](docs/DESIGN.md) · [Report a bug](https://github.com/markbosky/MacMicMute/issues/new/choose) · [Report a security issue privately](SECURITY.md)
