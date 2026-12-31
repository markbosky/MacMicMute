# Contributing to MacMicMute

Start with the [implementation handoff](docs/START-HERE.md) and [architecture](docs/ARCHITECTURE.md). Keep the first version focused on one-click control of the default input.

## Local setup

Use full Xcode 16 or later with Swift 6 and a macOS SDK. Open `MacMicMute.xcodeproj`, choose the shared **MacMicMute** scheme and select **My Mac**. The project uses local ad hoc signing. No team, signing secrets, package install or project generator is required.

If your shell points to Command Line Tools, select Xcode for that shell only. Inspect the project without building it with these commands.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -list -project MacMicMute.xcodeproj
```

Once app and test sources exist, run the following from the repository root.

```sh
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -destination 'platform=macOS' test
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -configuration Release build
```

## Changes

- Put UI and hardware integration in App, device-independent logic in Core and fakes in Tests. Automated tests must never change a real microphone.
- Describe user-visible behavior and how you verified it. For visual changes, include light and dark examples with personal data removed.
- Explain any new permission, dependency or network access before introducing it. See [Security](SECURITY.md) for sensitive reports.
