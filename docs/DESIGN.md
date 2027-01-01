# Menu bar design

The icon answers “Am I muted?” The tooltip answers “Which microphone?” and “What happens if I click?”

![Grayscale preview of Classic Dots, Circle & X, Icon & Text and Text Only on light and dark menu bars. Each pair shows unmuted then muted.](menu-bar-grayscale.png)

## The button

Right-click or Control-click the button and open **Icon Style**. A checkmark identifies the current selection.

| Style | Unmuted | Muted |
| --- | --- | --- |
| Classic Dots (default) | Microphone and green dot | Slashed microphone and red dot |
| Circle & X | Microphone and green circle | Slashed microphone and red X |
| Icon & Text | Microphone and “Unmuted” | Slashed microphone and “Muted” |
| Text Only | “Unmuted” | “Muted” |
| Automatic | Follows macOS display preferences | Follows macOS display preferences |

Automatic uses Icon & Text when **Differentiate without color** is enabled in macOS and Classic Dots otherwise. An explicit choice overrides the system setting. Only the selected style is saved locally. Choosing Classic Dots restores the default.

Compact styles occupy 30 points. Text styles fit the current label and optional symbol with three points of padding per side. Pending and unknown states hide the badge. Text Only omits symbols in every state. Text styles distinguish **Checking…**, **Muting…**, **Unmuting…**, **No input** and **Unknown**. Changing styles sends no microphone command or announcement.

| Confirmed state | Glyph | Circle & X badge | Tooltip after the input name | Primary action |
| --- | --- | --- | --- | --- |
| Unmuted | `mic.fill` | Green circle | Unmuted · Click to mute | Request mute |
| Muted | `mic.slash.fill` | Red X | Muted · Click to unmute | Request unmute |
| Reading or switching | `ellipsis` | None | Checking microphone… | Ignore |
| Write pending | `ellipsis` | None | Muting… or Unmuting… | Ignore |
| No default input | `questionmark.circle` | None | No input selected · Click to refresh | Refresh |
| Unsupported or read-only | `exclamationmark.triangle` | None | Mute unavailable for this input | Show details |
| Read or verification failed | `exclamationmark.triangle` | None | Mute status unknown · Click to refresh | Refresh |

A failed change with a reliable fresh state should show that state and explain the failure, e.g. “Still unmuted · Couldn’t mute.” Never substitute “off” for an unknown state. Unmuted means the mute switch is open, even if input gain is zero.

## Interaction

- Control–Command–M (⌃⌘M) invokes the same action as a primary click. The **Keyboard Shortcut (⌃⌘M)** menu item starts checked. When disabled, remove shortcut hints and the menu key equivalent. On conflict show “⌃⌘M unavailable” and retain click access. Use the physical ANSI M key.
- Use a section header for the device name, separate from status and action. Close the menu when the displayed input or state changes to prevent stale commands.

- Act on primary release inside the button. No menu, confirmation, window, sound or focus change on success. Show pressed feedback immediately. Coalesce repeated clicks while a request is outstanding.
- Right-click or Control-click opens a native context menu without toggling. Show the current device and state, then **Mute** or **Unmute**, **Refresh**, **Icon Style**, **Keyboard Shortcut (⌃⌘M)** and **Quit MacMicMute**. Disable unavailable actions. Refresh only reads state. Quit leaves the device as it is.
- For an unsupported device show “This input has no writable mute switch. Choose another input in System Settings → Sound.” An absent name falls back to “Default microphone.”
- On an unsuccessful mute or changed input during a click, surface a short, nonactivating explanation beside the button and announce it to VoiceOver. Leave the reason in the tooltip or menu after dismissal.

## Accessibility and finish

Support keyboard activation and the accessibility press and show-menu actions. Name the button “Default microphone” and expose the input name, state and next action as value and help. Announce the confirmed outcome once, including after rejected requests. Strengthen badge outlines for Increase Contrast and use a solid warning panel for Reduce Transparency. Use native menu navigation and Escape to dismiss. Never rely on color, motion or hover alone.

Verify both states on black, white and translucent menu bars, including highlighted, high contrast and grayscale appearances. Keep the slash legible at actual size. Use no continuous animation. The grayscale preview uses the native status button with a simulated input.
