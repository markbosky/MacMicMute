#!/bin/bash
# Sourced by package-dmg.sh only for explicit Developer ID operations.

check_signing() {
    local candidates
    xcrun --find notarytool >/dev/null
    xcrun --find stapler >/dev/null
    profile=${MACMICMUTE_NOTARY_PROFILE:-MacMicMute}
    candidates=$(security find-identity -v -p codesigning |
        awk '/^[[:space:]]*[0-9]+\) [[:xdigit:]]+ "Developer ID Application: / {print $2}' | sort -u)
    identity=${MACMICMUTE_SIGNING_SHA1:-$candidates}
    if [[ ! $identity =~ ^[0-9A-Fa-f]{40}$ ]] || ! grep -Fxiq "$identity" <<< "$candidates"; then
        echo "Select one valid Developer ID Application identity. See docs/RELEASING.md." >&2
        echo "If you have several, set MACMICMUTE_SIGNING_SHA1 to the certificate fingerprint." >&2
        exit 1
    fi
    # Authenticate without uploading anything or printing submission history.
    if ! xcrun notarytool history --keychain-profile "$profile" --output-format json >/dev/null; then
        echo "Check your network and the notarytool Keychain profile. See docs/RELEASING.md." >&2
        exit 1
    fi
    echo "Developer ID Application identity found and notary service authentication succeeded."
}

verify_developer_id() {
    # Match the exact certificate we selected, including on both app slices.
    codesign --verify --strict --all-architectures \
        -R="anchor apple generic and certificate leaf = H\"$identity\"" "$1"
    local signature
    signature=$(codesign --display --verbose=4 "$1" 2>&1)
    if ! grep -q '^Timestamp=' <<< "$signature"; then
        echo "Missing secure signing timestamp on $1" >&2
        exit 1
    fi
}

sign_app() {
    codesign --force --sign "$identity" --timestamp --options runtime \
        --entitlements Config/MacMicMute.entitlements "$1"
    verify_developer_id "$1"
}

notarize_image() {
    local dmg=$1 bundle_id=$2 response status submission
    codesign --sign "$identity" --timestamp --identifier "$bundle_id.dmg" "$dmg"
    verify_developer_id "$dmg"

    # Only the outer container goes to Apple. A completed request can still be Invalid.
    echo "Submitting the signed disk image to Apple and waiting for the result…"
    response=$(xcrun notarytool submit "$dmg" --keychain-profile "$profile" \
        --wait --output-format json) || {
        echo "Submission failed. Check notarytool history as described in docs/RELEASING.md." >&2
        exit 1
    }
    submission=$(plutil -extract id raw -o - - <<< "$response")
    status=$(plutil -extract status raw -o - - <<< "$response")
    echo "Apple submission $submission returned $status"
    if [[ $status != Accepted ]]; then
        echo "Review this submission with notarytool log before retrying. See docs/RELEASING.md." >&2
        exit 1
    fi
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
    verify_developer_id "$dmg"
    spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg"
}
