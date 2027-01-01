# Menu bar design

The icon answers “Am I muted?” The tooltip answers “Which microphone?” and “What happens if I click?”

![Light and dark menu bar design](menu-bar.svg)

## The button

Use one stationary status item, roughly 36 points wide. Center a 15–16 pt medium-weight SF Symbol beside a 6 pt status dot with a subtle contrasting keyline. Use the system’s menu bar foreground for the glyph, dynamic system colors for the dot and native pressed highlighting. Keep the dot inside the button. Check that it stays distinct from macOS privacy indicators.

| Confirmed state | Glyph | Accent | Tooltip after the input name | Primary action |
| --- | --- | --- | --- | --- |
| Unmuted | `mic.fill` | Green | Unmuted · Click to mute | Request mute |
| Muted | `mic.slash.fill` | Red | Muted · Click to unmute | Request unmute |
| Reading or switching | `ellipsis` | Neutral | Checking microphone… | Ignore |
| Write pending | `ellipsis` | Neutral | Muting… or Unmuting… | Ignore |
| No default input | `questionmark.circle` | Gray | No input selected · Click to refresh | Refresh |
| Unsupported or read-only | `exclamationmark.triangle` | Amber | Mute unavailable for this input | Show details |
| Read or verification failed | `exclamationmark.triangle` | Amber | Mute status unknown · Click to refresh | Refresh |

A failed change with a reliable fresh state should show that state and explain the failure, e.g. “Still unmuted · Couldn’t mute.” Never substitute “off” for an unknown state. Unmuted means the mute switch is open, even if input gain is zero.

## Interaction

- Control–Command–M (⌃⌘M) invokes the same action as a primary click. Show the shortcut in the tooltip and beside the menu action. On conflict show “⌃⌘M unavailable” and retain click access. Use the physical ANSI M key.
- Use a section header for the device name, separate from status and action. Close the menu when the displayed input or state changes to prevent stale commands.

- Act on primary release inside the button. No menu, confirmation, window, sound or focus change on success. Show pressed feedback immediately. Coalesce repeated clicks while a request is outstanding.
- Right-click or Control-click opens a native context menu without toggling. Show the current device and state, then **Mute** or **Unmute**, **Refresh**, a separator and **Quit MacMicMute**. Disable unavailable actions. Refresh only reads state. Quit leaves the device as it is.
- For an unsupported device show “This input has no writable mute switch. Choose another input in System Settings → Sound.” An absent name falls back to “Default microphone.”
- On an unsuccessful mute or changed input during a click, surface a short, nonactivating explanation beside the button and announce it to VoiceOver. Leave the reason in the tooltip or menu after dismissal.

## Accessibility and finish

Support keyboard activation and the accessibility press and show-menu actions. Name the button “Default microphone” and expose the input name, state and next action as value and help. Announce confirmed changes once. Use native menu navigation and Escape to dismiss. Never rely on color, motion or hover alone.

Verify both states on black, white and translucent menu bars, including highlighted, high contrast and grayscale appearances. Keep the slash legible at actual size. Use no continuous animation. The illustration shows intent at enlarged scale, and runtime icons should use system symbols.
