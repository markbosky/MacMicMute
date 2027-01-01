"""Exercise the release script on macOS without Apple credentials or uploads."""
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
FINGERPRINT = "A" * 40
# The real shell orchestration, plutil, ditto and shasum run in a disposable project.
TOOL = r'''#!/bin/bash
set -eu
tool=${0##*/}
echo "$tool $*" >> "$RUN_LOG"
case "$tool $*" in
    security\ *) echo "$IDENTITIES" ;;
    "xcrun notarytool history"*) exit "$AUTH_EXIT" ;;
    "xcrun notarytool submit"*) echo "$RESPONSE" ;;
    "xcrun stapler staple"*) echo ticket >> "$3" ;;
    "xcrun stapler validate"*) exit "$VALIDATION_EXIT" ;;
    "xcrun --find "*|xcodebuild\ *|swift\ *) ;;
    "codesign --display"*) echo "Timestamp=Jan 1" ;;
    "codesign --force"*) exit "$SIGN_EXIT" ;;
    "codesign --verify"*|"codesign --sign"*) ;;
    lipo\ *) echo "arm64 x86_64" ;;
    dmgbuild\ *) echo image > "${!#}" ;;
    "hdiutil verify"*) ;;
    "hdiutil attach"*) mkdir -p "$6/MacMicMute.app" ;;
    "hdiutil detach"*) rmdir "$2/MacMicMute.app" "$2" ;;
    "spctl --assess --type open"*) ;;
    "spctl --assess --type execute"*) exit "$GATEKEEPER_EXIT" ;;
    *) echo "Unexpected command: $tool $*" >&2; exit 2 ;;
esac
'''


class PackagingTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="MacMicMute tests ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        tools = self.root / "bin"
        tools.mkdir()
        stub = tools / "stub"
        stub.write_text(TOOL)
        stub.chmod(0o700)
        for tool in "xcrun security xcodebuild codesign swift lipo dmgbuild hdiutil spctl".split():
            (tools / tool).symlink_to(stub)
        scripts = self.root / "Scripts"
        scripts.mkdir()
        for name in ("package-dmg.sh", "developer-id.sh"):
            shutil.copy(ROOT / "Scripts" / name, scripts)
        (scripts / "check-release.sh").write_text('test -d "$1"\n')
        build = self.root / "DerivedData/Distribution"
        contents = build / "Build/Products/Release/MacMicMute.app/Contents"
        (contents / "Resources").mkdir(parents=True)
        (contents / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleShortVersionString": "1.2.3", "CFBundleIdentifier": "org.example.Test"
        }))
        for directory in (self.root, contents / "Resources"):
            (directory / "LICENSE").touch()
        self.free = build / "1.2.3"
        self.signed = build / "notarized/1.2.3"
        self.log = self.root / "commands"
        self.env = dict(
            PATH=f"{tools}:/usr/bin:/bin", DMGBUILD=str(tools / "dmgbuild"),
            RUN_LOG=str(self.log), IDENTITIES=f'  1) {FINGERPRINT} "Developer ID Application: Test (TEAM)"',
            RESPONSE='{"id":"test","status":"Accepted"}', AUTH_EXIT="0", SIGN_EXIT="0",
            VALIDATION_EXIT="0", GATEKEEPER_EXIT="0",
        )

    def package(self, *args, success=True, **changes):
        self.log.write_text("")
        result = subprocess.run(
            ["bash", "Scripts/package-dmg.sh", *args], cwd=self.root,
            env={**self.env, **changes}, capture_output=True, text=True,
        )
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return self.log.read_text()

    def test_default_never_uses_credentials(self):
        log = self.package()
        self.assertNotRegex(log, r"security |codesign |xcrun |spctl ")
        self.assertTrue((self.free / "MacMicMute.dmg").is_file())
        self.assertFalse(self.signed.exists())

    def test_preflight_only(self):
        log = self.package("--check-signing")
        self.assertIn("notarytool history --keychain-profile MacMicMute", log)
        self.assertNotRegex(log, "xcodebuild|notarytool submit")

    def test_invalid_configuration_stops_before_build(self):
        for changes in ({"IDENTITIES": ""}, {"MACMICMUTE_SIGNING_SHA1": "B" * 40},
                        {"AUTH_EXIT": "1"}, {"IDENTITIES": self.env["IDENTITIES"].replace(
                            "Application:", "Installer:")}):
            log = self.package("--notarize", success=False, **changes)
            self.assertNotIn("xcodebuild", log)
        self.assertEqual(self.package("--typo", success=False), "")

    def test_explicit_identity_and_final_checksum(self):
        identities = self.env["IDENTITIES"]
        identities += "\n" + identities.replace(FINGERPRINT, "B" * 40)
        self.package("--notarize", success=False, IDENTITIES=identities)
        self.package("--free")
        log = self.package("--notarize", IDENTITIES=identities,
                           MACMICMUTE_SIGNING_SHA1=FINGERPRINT, MACMICMUTE_NOTARY_PROFILE="Test Profile")
        self.assertIn(f"--sign {FINGERPRINT} --timestamp --options runtime", log)
        self.assertIn(f"--sign {FINGERPRINT} --timestamp --identifier org.example.Test.dmg", log)
        self.assertIn(".dmg --keychain-profile Test Profile --wait --output-format json", log)
        self.assertEqual(log.count("notarytool submit"), 1)
        self.assertIn("stapler validate", log)
        self.assertIn("hdiutil detach", log)
        self.assertEqual((self.free / "MacMicMute.dmg").read_bytes(), b"image\n")
        digest = hashlib.sha256(b"image\nticket\n").hexdigest()
        self.assertEqual((self.signed / "MacMicMute.dmg.sha256").read_text(),
                         f"{digest}  MacMicMute.dmg\n")

    def test_rejections_never_produce_release_files(self):
        for changes, forbidden in [
            ({"SIGN_EXIT": "1"}, "notarytool submit"),
            ({"RESPONSE": '{"id":"test","status":"Invalid"}'}, "stapler staple"),
            ({"RESPONSE": '{}'}, "stapler staple"),
            ({"VALIDATION_EXIT": "1"}, "spctl"),
            ({"GATEKEEPER_EXIT": "1"}, None),
        ]:
            with self.subTest(changes=changes):
                log = self.package("--notarize", success=False, **changes)
                if forbidden:
                    self.assertNotIn(forbidden, log)
                if "GATEKEEPER_EXIT" in changes:
                    self.assertIn("hdiutil detach", log)
                self.assertFalse(self.signed.exists())
                self.assertFalse(self.free.exists())


if __name__ == "__main__":
    unittest.main()
