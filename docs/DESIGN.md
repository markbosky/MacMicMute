# Menu bar design

The icon answers “Am I muted?” The tooltip answers “Which microphone?” and “What happens if I click?”

![Light and dark menu bar preview in grayscale. A circle and plain microphone indicate unmuted. An X and slashed microphone indicate muted. Text mode spells out each state.](menu-bar-grayscale.png)

## The button

The 36-point button pairs a template microphone with an outlined circle or X. Pending and unknown states use a centered symbol without a badge. The whole button stays clickable.

With **Differentiate without color** enabled, the button expands to a fixed 112 points. A text label replaces the badge. The label reads **Unmuted**, **Muted**, **Checking…**, **No input** or **Unknown**. Changing display preferences updates the button without sending a microphone command or repeating an announcement.

| Confirmed state | Glyph | Badge | Tooltip after the input name | Primary action |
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

- Control–Command–M (⌃⌘M) invokes the same action as a primary click. Show the shortcut in the tooltip and beside the menu action. On conflict show “⌃⌘M unavailable” and retain click access. Use the physical ANSI M key.
- Use a section header for the device name, separate from status and action. Close the menu when the displayed input or state changes to prevent stale commands.

- Act on primary release inside the button. No menu, confirmation, window, sound or focus change on success. Show pressed feedback immediately. Coalesce repeated clicks while a request is outstanding.
- Right-click or Control-click opens a native context menu without toggling. Show the current device and state, then **Mute** or **Unmute**, **Refresh**, a separator and **Quit MacMicMute**. Disable unavailable actions. Refresh only reads state. Quit leaves the device as it is.
- For an unsupported device show “This input has no writable mute switch. Choose another input in System Settings → Sound.” An absent name falls back to “Default microphone.”
- On an unsuccessful mute or changed input during a click, surface a short, nonactivating explanation beside the button and announce it to VoiceOver. Leave the reason in the tooltip or menu after dismissal.

## Accessibility and finish

Support keyboard activation and the accessibility press and show-menu actions. Name the button “Default microphone” and expose the input name, state and next action as value and help. Announce confirmed changes once. Use native menu navigation and Escape to dismiss. Never rely on color, motion or hover alone.

Verify both states on black, white and translucent menu bars, including highlighted, high contrast and grayscale appearances. Keep the slash legible at actual size. Use no continuous animation. The grayscale preview uses the native status button with a simulated input.
