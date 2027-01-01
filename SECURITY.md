# Security and privacy

MacMicMute is in development. There are no supported releases yet.

## Reporting a vulnerability

Use [GitHub’s private reporting form](https://github.com/markbosky/MacMicMute/security/advisories/new) to contact the maintainers. Keep sensitive details out of public issues. Never attach recordings, serial numbers, account names, raw system profiles or signing material.

Please include the affected revision, macOS version, general input type and minimal reproduction steps. Treat an unexpected unmute or a false muted indicator as a privacy issue.

## Design boundaries

- Read device-control metadata only. No audio samples, recording sessions, analytics, telemetry, network clients, privileged helpers or global event monitors.
- Register only Control–Command–M through the system hot key API. Ignore unrelated shortcut identifiers and repeated presses until release. Unregister on quit.
- Use App Sandbox and Hardened Runtime. The checked-in entitlements request only the sandbox. Reassess any observed permission failure before changing that baseline.
- Show a confirmed mute state only for the current default input. A device mute indicator cannot guarantee privacy across other inputs, meeting apps or hardware switches.
- Never unmute on launch, device replacement, wake, quit or error recovery. Keep identifiers out of persistent logs. Treat device names as untrusted plain text.
