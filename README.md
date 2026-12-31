# MacMicMute

Mute or unmute your Mac’s default microphone with one click in the menu bar.

**Design and project setup only.** The Xcode targets are empty. There’s no runnable app or download yet.

![Design concept showing a green microphone indicator for unmuted and a red indicator with a slashed microphone for muted](docs/menu-bar.svg)

*Menu bar concept in light and dark appearances. The tooltip names the input, its current state, and what clicking will do.*

## How it will work

- **Click once** to mute or unmute. The icon changes after the device confirms the new state.
- **Hover** to check which microphone you’re controlling.
- **Right-click or Control-click** for input details, Refresh, and Quit.

The indicator describes the default input’s mute switch. It cannot tell you whether an app is recording, whether a meeting has its own mute enabled, or whether another microphone is live. A warning replaces the normal indicator when the switch is unavailable or its state is uncertain.

## Project map

| Start here | What’s inside |
| --- | --- |
| [Implementation handoff](docs/START-HERE.md) | First milestone, acceptance checks and release checklist |
| [Architecture](docs/ARCHITECTURE.md) | Component boundaries, Core Audio operations and device changes |
| [Interaction design](docs/DESIGN.md) | Status icons, copy, keyboard behavior and accessibility |
| [Xcode project](MacMicMute.xcodeproj) | Swift 6, macOS 14+, native app and hostless unit tests |
| [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) | Local setup, testing boundaries and reporting |

The planned app uses AppKit and Core Audio with no third-party dependencies. It will work locally without recording audio, collecting analytics or contacting a server.
