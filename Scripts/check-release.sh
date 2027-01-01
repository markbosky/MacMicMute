#!/bin/bash
set -euo pipefail
app="${1:-DerivedData/Build/Products/Release/MacMicMute.app}"
codesign --verify --strict "$app"
architectures=$(lipo -archs "$app/Contents/MacOS/MacMicMute")
for arch in $architectures; do
  signature=$(codesign --display --arch "$arch" --verbose=2 "$app" 2>&1)
  grep -q 'flags=.*runtime' <<< "$signature" || {
    echo "Missing Hardened Runtime on $arch" >&2
    exit 1
  }
  codesign --display --arch "$arch" --entitlements - --xml "$app" | python3 -c '
import plistlib
import sys

entitlements = plistlib.loads(sys.stdin.buffer.read())
if entitlements != {"com.apple.security.app-sandbox": True}:
    raise SystemExit("Release must request only App Sandbox")
'
  echo "$arch passed signature, runtime and entitlement checks"
done
