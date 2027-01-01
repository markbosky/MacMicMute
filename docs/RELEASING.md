# Package MacMicMute for GitHub

Run these commands from the repository root on a Mac with [the packaging tools installed](../CONTRIBUTING.md#package-the-dmg). Both builds produce `MacMicMute.dmg` and `MacMicMute.dmg.sha256`. Publishing to GitHub is a separate step.

| Command | Result |
| --- | --- |
| `bash Scripts/package-dmg.sh` | Free ad hoc build in `DerivedData/Distribution/<version>/`. No Apple account needed. |
| `bash Scripts/package-dmg.sh --check-signing` | Checks the local signing identity and authenticates with Apple. No build or file upload. |
| `bash Scripts/package-dmg.sh --notarize` | Submits the signed DMG to Apple. Verified files go in `DerivedData/Distribution/notarized/<version>/`. |

The default command and `--free` are equivalent, even on a Mac with a Developer ID certificate. Ad hoc builds may trigger a Gatekeeper warning. Xcode development builds stay ad hoc.

## One-time setup after enrollment

1. [Enroll in the Apple Developer Program](https://developer.apple.com/programs/enroll/). In Xcode settings, sign in with the Apple Account for your team.
2. Have the Account Holder [create a Developer ID Application certificate](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) using Xcode’s **Manage Certificates** or the developer portal. The signing Mac needs both the certificate and its private key in Keychain. The Installer certificate is for installer packages.
3. Find your Team ID under Membership details in your developer account. Generate an [app-specific password](https://support.apple.com/en-us/102654) for the notarization tool.
4. Run the commands below in Terminal. Use the Apple Account option when prompted, enter your account email and Team ID, and paste the app-specific password into the secure password prompt. Adjust the Xcode path if necessary.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun notarytool store-credentials MacMicMute
bash Scripts/package-dmg.sh --check-signing
```

The preflight uses the only valid Developer ID Application identity it finds and checks access to the notary service using the `MacMicMute` Keychain profile. Confirm the certificate and profile belong to the same team. A successful preflight still requires a real signing run to verify private-key access.

- **Multiple certificates** — Run `security find-identity -v -p codesigning`. Set `MACMICMUTE_SIGNING_SHA1` to the 40-character fingerprint beside the intended Developer ID Application identity. The fingerprint identifies the certificate and does not set the signature algorithm.
- **Existing Keychain profile** — Set `MACMICMUTE_NOTARY_PROFILE` to its name. Use the same profile name in the diagnostic commands below.
- **Credentials** — Keep keys and passwords in Keychain. Never commit or paste secrets into a shell command, issue, build log or chat. Run signing only from a trusted checkout with trusted packaging tools. GitHub Actions uses simulated credentials and needs no signing secrets.

## Build a notarized release

Update `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in [Shared.xcconfig](../Config/Shared.xcconfig) for a new release. Run the [tests](../CONTRIBUTING.md#tests-and-checks), then run one command.

```sh
bash Scripts/package-dmg.sh --notarize
```

The command signs a copy of the universal app with a secure timestamp and Hardened Runtime, verifies the sandbox entitlement, and signs the read-only disk image. [Apple’s packaging guide](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) explains why only the outer DMG is submitted.

The script waits for an explicit `Accepted` response, attaches and validates the ticket, and checks Gatekeeper’s assessment of the DMG and the app inside it. It ejects the image and computes the checksum after stapling. A failure stops the command without falling back to ad hoc signing. If an earlier build exists, its files can still be present. Use the output path printed by a successful run.

## Troubleshoot a submission

If Apple reports an invalid submission, inspect the log using the ID printed by the script. If the connection dropped, look up the ID in the history first. Keep diagnostic output private.

```sh
xcrun notarytool history --keychain-profile MacMicMute
xcrun notarytool log SUBMISSION_ID --keychain-profile MacMicMute
```

Resolve the reported issue and rerun the packaging command. For authentication errors, verify the team and repeat the interactive credential setup. See [Apple’s notarization guide](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

## Publish and verify

1. Create a new GitHub release from the tested commit. Upload both files from the same output folder. Keep the filename `MacMicMute.dmg` for the README button. Leave previously published assets intact.
2. Describe the actual signing status in the release notes, README and security policy. For the first signed release, update the existing 0.1.0 first-launch guidance.
3. Download the published DMG and checksum into the same folder. Run `shasum -a 256 -c MacMicMute.dmg.sha256` there. For a notarized build also run `xcrun stapler validate MacMicMute.dmg`.
4. Test a browser download on a clean Mac with normal Gatekeeper settings. Drag to Applications, eject, open the app and check the menu bar. Test upgrading from the previous release too.
