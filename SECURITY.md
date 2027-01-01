# Security and privacy

Please report issues against the [latest release](https://github.com/markbosky/MacMicMute/releases/latest). Version 0.1.2 is ad hoc signed and has no Apple notarization. Download only from this repository. The SHA-256 file can help detect a corrupted download.

## Reporting a vulnerability

Use [GitHub’s private reporting form](https://github.com/markbosky/MacMicMute/security/advisories/new) to contact the maintainers. Keep sensitive details out of public issues. Never attach recordings, serial numbers, account names, raw system profiles or signing material.

Please include the affected revision, macOS version, general input type and minimal reproduction steps. Treat an unexpected unmute or a false muted indicator as a privacy issue.

## Design boundaries

- Read device-control metadata only. No audio samples, recording sessions, analytics, telemetry, network clients, privileged helpers or global event monitors.
- Register only Control–Command–M through the system hot key API while enabled. Ignore unrelated shortcut identifiers and repeated presses until release. Unregister when disabled or on quit.
- Use App Sandbox and Hardened Runtime. The checked-in entitlements request only the sandbox. Reassess any observed permission failure before changing that baseline.
- Show a confirmed mute state only for the current default input. A device mute indicator cannot guarantee privacy across other inputs, meeting apps or hardware switches.
- Check the current default, numeric device ID, binding generation, device UID and displayed state before a write. Keep device identifiers in memory only. Never transfer a pending toggle to another input. A route change during the hardware write can still affect the previous device.
- Cancel a queued write if the input changes, the request expires or the app quits. After a timeout, show an unknown state until a fresh reading arrives. A write already in progress may still complete. Never retry a write automatically.
- Never unmute on launch, device replacement, wake, quit or error recovery. Keep identifiers out of persistent logs. Treat device names as untrusted plain text.
