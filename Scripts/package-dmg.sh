#!/bin/bash
# Build the current ad hoc distribution. This does not sign with Developer ID or notarize.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
builder="${DMGBUILD:-$PWD/DerivedData/dmg-venv/bin/dmgbuild}"
if [[ ! -x "$builder" ]]; then
    echo "Install dmgbuild as described in CONTRIBUTING.md first." >&2
    exit 1
fi
build="$PWD/DerivedData/Distribution"
mkdir -p "$build"
xcodebuild -project MacMicMute.xcodeproj -scheme MacMicMute -configuration Release \
    -derivedDataPath "$build" -destination 'generic/platform=macOS' \
    ONLY_ACTIVE_ARCH=NO ARCHS="arm64 x86_64" build
app="$build/Build/Products/Release/MacMicMute.app"
bash Scripts/check-release.sh "$app"
architectures=$(lipo -archs "$app/Contents/MacOS/MacMicMute")
for arch in arm64 x86_64; do
    grep -qw "$arch" <<< "$architectures" || { echo "Missing $arch" >&2; exit 1; }
done
cmp LICENSE "$app/Contents/Resources/LICENSE"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
out="$build/$version"
mkdir -p "$out"
swift Scripts/InstallerArtwork.swift "$build"
"$builder" -s Scripts/dmg-settings.py -D app="$app" -D artwork="$build/install.png" \
    "MacMicMute" "$out/MacMicMute.dmg"
cd "$out"
hdiutil verify MacMicMute.dmg
shasum -a 256 MacMicMute.dmg > MacMicMute.dmg.sha256
shasum -a 256 -c MacMicMute.dmg.sha256
echo "Release files in $out"
