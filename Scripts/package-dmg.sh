#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

usage() {
    echo 'Usage: bash Scripts/package-dmg.sh [--free | --check-signing | --notarize]'
    echo 'Default: build a free ad hoc DMG without Apple credentials.'
    echo '--check-signing checks the local identity and authenticates without uploading.'
    echo '--notarize signs and submits the DMG to Apple. Neither mode publishes to GitHub.'
}

if (( $# > 1 )); then usage >&2; exit 2; fi
mode=--free
if (( $# == 1 )); then mode=$1; fi
case "$mode" in
    --free) ;;
    --check-signing|--notarize)
        source Scripts/developer-id.sh
        check_signing
        if [[ $mode == --check-signing ]]; then exit 0; fi
        ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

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
product="$build/Build/Products/Release/MacMicMute.app"
version=$(plutil -extract CFBundleShortVersionString raw "$product/Contents/Info.plist")
[[ $version =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || { echo "Invalid app version" >&2; exit 1; }

# Keep the Xcode product ad hoc and never expose a partially verified release.
stage=$(mktemp -d "$build/.package.XXXXXX")
mount="$stage/volume"
cleanup() {
    if [[ -d "$mount" ]]; then
        hdiutil detach "$mount" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
app="$stage/MacMicMute.app"
ditto "$product" "$app"
out="$build/$version"
if [[ $mode == --notarize ]]; then
    out="$build/notarized/$version"
    sign_app "$app"
fi
bash Scripts/check-release.sh "$app"
architectures=$(lipo -archs "$app/Contents/MacOS/MacMicMute")
for arch in arm64 x86_64; do
    grep -qw "$arch" <<< "$architectures" || { echo "Missing $arch" >&2; exit 1; }
done
cmp LICENSE "$app/Contents/Resources/LICENSE"
swift Scripts/InstallerArtwork.swift "$stage"
dmg="$stage/MacMicMute.dmg"
"$builder" -s Scripts/dmg-settings.py -D app="$app" -D artwork="$stage/install.png" \
    "MacMicMute" "$dmg"
hdiutil verify "$dmg"

if [[ $mode == --notarize ]]; then
    bundle_id=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    notarize_image "$dmg" "$bundle_id"
    hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$dmg"
    verify_developer_id "$mount/MacMicMute.app"
    bash Scripts/check-release.sh "$mount/MacMicMute.app"
    spctl --assess --type execute --verbose=2 "$mount/MacMicMute.app"
    hdiutil detach "$mount"
    mount=""
fi

# Signing and stapling change the bytes. Hash only the finished image.
cd "$stage"
shasum -a 256 MacMicMute.dmg > MacMicMute.dmg.sha256
shasum -a 256 -c MacMicMute.dmg.sha256
mkdir -p "$out"
mv MacMicMute.dmg MacMicMute.dmg.sha256 "$out/"
echo "Release files in $out"
