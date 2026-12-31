# Security and privacy

MacMicMute is in design and setup. There are no supported releases yet.

## Reporting a vulnerability

Use **Security → Report a vulnerability** on the project’s GitHub repository when available. If private reporting is unavailable, request a private contact channel without including details in a public issue. Never attach recordings, serial numbers, account names, raw system profiles or signing material.

Please include the affected revision, macOS version, general input type and minimal reproduction steps. Treat an unexpected unmute or a false muted indicator as a privacy issue.

## Design boundaries

- Read device-control metadata only. No audio samples, recording sessions, analytics, telemetry, network clients, privileged helpers or global event monitors.
- Use App Sandbox and Hardened Runtime. The checked-in entitlements request only the sandbox. Reassess any observed permission failure before changing that baseline.
- Show a confirmed mute state only for the current default input. A device mute indicator cannot guarantee privacy across other inputs, meeting apps or hardware switches.
- Never unmute on launch, device replacement, wake, quit or error recovery. Keep identifiers out of persistent logs. Treat device names as untrusted plain text.
