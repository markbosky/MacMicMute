# Contributing to MacMicMute

Start with the [implementation handoff](docs/START-HERE.md) and [architecture](docs/ARCHITECTURE.md). Keep the first version focused on one-click control of the default input.

## Build from source

Use full Xcode 16 or later with Swift 6 and a macOS SDK. Open `MacMicMute.xcodeproj`, choose the shared **MacMicMute** scheme and select **My Mac**. The project uses local ad hoc signing. No team, signing secrets, package install or project generator is required.

For a local Release build, use Terminal with Xcode in Applications.

```sh
git clone https://github.com/markbosky/MacMicMute.git
cd MacMicMute
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute \
  -configuration Release -derivedDataPath DerivedData build
open DerivedData/Build/Products/Release/MacMicMute.app
```

## Tests and checks

Run the following from the repository root.

```sh
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -destination 'platform=macOS' test
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -configuration Release -derivedDataPath DerivedData build
bash Scripts/check-release.sh
python3 Tests/test_packaging.py
```

To check device capabilities without writing to the input, run the following after building Release.

```sh
DerivedData/Build/Products/Release/MacMicMute.app/Contents/MacOS/MacMicMute --check-input
```

The diagnostic reports transport and control availability without printing device names or mute state.

## Package the DMG

The packaging tools are separate from the app. Use Python 3.13 with full Xcode on macOS. Run these commands from the repository root.

```sh
python3.13 -m venv DerivedData/dmg-venv
DerivedData/dmg-venv/bin/python -m pip install dmgbuild==2.0.0 ds-store==1.3.4 mac-alias==2.2.4
bash Scripts/package-dmg.sh
```

The default command creates a free universal ad hoc build, checks the signature and entitlements, packages it with an Applications shortcut and writes a SHA-256 checksum. Find both files under `DerivedData/Distribution/<version>/`. No Apple credentials are needed.

For Developer ID distribution, follow the [one-time Keychain setup and release guide](docs/RELEASING.md). Run `bash Scripts/package-dmg.sh --check-signing` to check readiness and `bash Scripts/package-dmg.sh --notarize` to sign, submit to Apple and validate the result. Signed releases have a separate output folder. Neither command publishes to GitHub.

Before publishing, test a copy from the mounted disk, review Gatekeeper’s assessment, and document the actual signing status. Keep the asset name `MacMicMute.dmg` so the README’s latest-release download link continues to work.

## Changes

- Put UI and hardware integration in App, device-independent logic in Core and fakes in Tests. Automated tests must never change a real microphone.
- Describe user-visible behavior and how you verified it. For visual changes, include light and dark examples with personal data removed.
- Explain any new permission, dependency or network access before introducing it. See [Security](SECURITY.md) for sensitive reports.
