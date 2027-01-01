# MacMicMute

Mute or unmute your Mac’s default microphone with one click in the menu bar.

![Design concept showing a green microphone indicator for unmuted and a red indicator with a slashed microphone for muted](docs/menu-bar.svg)

*Menu bar design concept. The native app uses SF Symbols and a system tooltip.*

## Using the app

- **Green dot and microphone** means unmuted. Click to mute.
- **Red dot and slashed microphone** means muted. Click to unmute.
- **Three dots** mean the app is checking the input or confirming a change. Wait for the result.
- **Warning triangle or question mark** means the control is unavailable or uncertain. Hover for details.
- **Right-click or Control-click** for the input name, state, mute action, Refresh and Quit.

The switch belongs to the current default input. Other apps may use a different device or have their own mute controls. The icon does not indicate recording activity. Switching devices refreshes the indicator without changing the new input. Quitting leaves the switch alone.

## Build and run

This is a development build for macOS 14 or later. Open [MacMicMute.xcodeproj](MacMicMute.xcodeproj) in Xcode 16 or later, select **MacMicMute → My Mac** and press **⌘R**. Look in the menu bar. There is no Dock icon or main window.

Alternatively, from the repository root with full Xcode installed, run these commands.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -configuration Release -derivedDataPath DerivedData build
open DerivedData/Build/Products/Release/MacMicMute.app
```

To inspect the default input without opening the menu bar app or changing the switch, run the following after building.

```sh
DerivedData/Build/Products/Release/MacMicMute.app/Contents/MacOS/MacMicMute --check-input
```

The diagnostic reports transport and control availability without printing device names or mute state. A device must expose a readable, writable main input mute switch. MacMicMute never substitutes a volume change. See [verification and limitations](docs/START-HERE.md) before relying on it during a call.

## Project

Built in Swift with AppKit and Core Audio. No third-party packages, recording, telemetry or network access. The app uses local ad hoc signing. No public binary is available yet.

[Architecture](docs/ARCHITECTURE.md) · [Design](docs/DESIGN.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT license](LICENSE)
