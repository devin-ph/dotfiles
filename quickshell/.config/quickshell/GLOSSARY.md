# UI host (quickshell)

The Quickshell desktop shell: the top bar on each screen and the surfaces it opens (sheets, hints, overlays, OSD, notifications).

## Language

### Bar

**Bar**:
The strip across the top of each screen, made of three islands.
_Avoid_: Topbar, panel, waybar

**Island**:
One of the bar's three glass surfaces: left (metrics and workspaces), centre (clock) and right (control cluster).
_Avoid_: Module group, section, pill

**Control cluster**:
The row of status controls in the right island: notifications, now playing, audio, connections, battery and power, led by the recording's red dot while a recording runs.
_Avoid_: Tray, status area

**Workspace indicator**:
The row of dots in the left island, one per workspace on that screen (solid when it has windows, faint when empty), and the single capsule that slides to the current one.
_Avoid_: Workspace pills, workspace buttons

**Metric**:
A system reading shown in the left island as an icon and a percentage: processor, graphics, memory or disk.
_Avoid_: Stat, sensor, telemetry item

**Metric history**:
The readings of a metric over the last two minutes, drawn as a chart in the system sheet.
_Avoid_: Graph data, samples

**Severity**:
How alarming a reading is: normal, warning or critical. It is the only thing that gives a metric or the battery a status colour.
_Avoid_: Level, alert state

**Charge limit**:
The charge the battery stops at, 80% from every boot. Full charge lifts it to 100% until the charger is next unplugged.
_Avoid_: Battery threshold, conservation mode

**Badge**:
The small dot on the notifications control that says unread notifications exist, without counting them.
_Avoid_: Counter, indicator

### Surfaces

**Sheet**:
A glass popup opened from a bar control that takes the pointer grab until dismissed (system, calendar, media & audio, notifications, connections, battery & performance). Every sheet has the same width.
_Avoid_: Popup, dropdown, menu

**System sheet**:
The sheet a metric opens: one tab per metric with its history chart and details; the disk tab adds usage and what it reads and writes.
_Avoid_: Task manager, stats popup

**Calendar sheet**:
The sheet the clock opens: the selected day's weekday and date above the month grid, all named and ordered as the system locale says (its first day of the week included).
_Avoid_: Date picker, agenda

**Battery sheet**:
The sheet the battery control opens, titled battery & performance: the charge with its state and estimate, energy and power draw, full charge, the display brightness and the performance profiles.
_Avoid_: Power sheet, battery popup

**Card**:
A grouped block inside a sheet, a soft layer above its glass (the output and microphone levels, the app streams, do not disturb, a notification, full charge).
_Avoid_: Panel, box, section

**Tile**:
A large switch you act on directly: the connection tiles (Wi-Fi, Bluetooth), the performance profile tiles in the battery sheet and the power overlay's switches.
_Avoid_: Button, toggle card

**Ambient cover**:
The media deck's backdrop: the current track's artwork, heavily blurred, tinting the card.
_Avoid_: Background image

**Media deck**:
The now-playing card at the top of the media & audio sheet: one media player at a time (Spotify, browsers), stepped through with arrows and a dot per player, with the player's track, position, transport and its app's own volume. Both the now-playing button and the audio control open this sheet.
_Avoid_: Mini player, media widget, media sheet

**Hint**:
A passive glass label shown after hovering a control. It never takes input. While a sheet is open, only the controls inside that sheet show theirs.
_Avoid_: Tooltip, hover over

**Control centre**:
The notifications view of the controls sheet: the notification history, as one notification stack per app, and do not disturb.
_Avoid_: Notification panel, notifications sheet

**Notification stack**:
One app's notifications in the control centre, gathered under its newest one. Collapsed it reads as that one card with the others' edges behind it; touching it expands it into one frame around all of them, and touching anywhere but a notification collapses it again. Only one stack is expanded at a time. Dismissing a collapsed stack dismisses all of it.
_Avoid_: Group, notification group

**Toast**:
A notification card shown on its own at the screen edge, outside the control centre. It never sits under a sheet: when a sheet would cover it, it moves aside, and touching it closes that sheet. Only the power overlay holds toasts back.
_Avoid_: Popup, banner

**OSD**:
The card at the bottom of the screen that shows what a key just changed: volume and brightness as a percentage, the keyboard backlight in steps, the performance profile as the three profiles with the current one marked. The last two are keys the firmware handles itself.
_Avoid_: Volume popup, indicator

**Power overlay**:
The full-screen, blurred surface with the session switches: lock, log out, reboot and power off.
_Avoid_: Power menu, logout screen, wlogout

**Hold to confirm**:
The way a destructive switch in the power overlay runs: only after it has been held, while a ring fills around it.
_Avoid_: Confirmation dialog, double click

### Keyboard

**Launcher**:
The glass card, centred on the screen, where you type to find something and open or run it. It is opened from the keyboard, never from the bar.
_Avoid_: Palette (that word means the colours), command palette, menu, runner, Rofi

**Mode**:
One kind of thing the launcher lists: apps (the default), commands, emoji or the clipboard history. Only the launcher has modes.
_Avoid_: Tab, view, plugin

**Command**:
An action the launcher runs by name, listed in its commands mode: lock, a performance profile, do not disturb, a random wallpaper. A command that ends the session opens the power overlay at its switch instead of acting.
_Avoid_: Action, shortcut, power menu entry

**Clipboard history**:
The texts and images copied lately, newest first, kept on disk up to 200 entries. An entry its source marks sensitive (a password) never enters it.
_Avoid_: Clipboard manager, clips, pasteboard

**Key guide**:
The glass card, centred like the launcher, that lists every key bind in groups, with a field to filter them. It is neither a sheet nor an overlay.
_Avoid_: Cheat sheet, shortcuts, keymap, help overlay

**Drop-down terminal**:
The single terminal that one key shows and hides at the top of the screen, over whichever workspace is open, keeping its state while hidden. It is a terminal window, not a surface of the UI host.
_Avoid_: Scratchpad, quake terminal, dropdown

### Capture

**Capture**:
An image of the screen just taken: a region, one window or one screen. It is copied to the clipboard at once and stays temporary until saved.
_Avoid_: Screenshot file, shot, snap

**Capture overlay**:
The full-screen surface that freezes the screen while you choose what to capture or record. Its buttons pick whether it captures or records, and what it takes: a region (drag a rectangle), one window (the window under the pointer is outlined and named, a click takes it) or the whole screen at once.
_Avoid_: Selector, slurp, region picker

**Annotator**:
The surface a capture opens in when its toast is clicked: a brush, crop and undo, then copy, save, read text or pin the result.
_Avoid_: Editor, Satty, markup tool

**Pin**:
A capture floating above every window until closed. A double-click opens it in the annotator.
_Avoid_: Sticky, float, overlay image

**Saved capture**:
A capture kept on purpose in the screenshots folder. Nothing is saved unless asked.
_Avoid_: Screenshot history, auto-save

**Recording**:
A video of a region, one window or one screen, chosen in the capture overlay switched to recording, with the system audio and the microphone only if switched on for it. While it runs, the bar shows a red dot and its length; clicking the dot stops it. Unlike a capture, it is saved to the recordings folder as soon as it stops. A window is recorded as the area it covered when the recording started.
_Avoid_: Screencast, video capture, clip

### Colour

**Palette role**:
One of the named colours in the palette output that the wallpaper produces (accent, accent_alt, selection, border_active, the status roles…). The extracted colours are roles too: every distinct colour Wallust found, made readable but otherwise untouched.
_Avoid_: Theme colour, wal colour

**Presentation colour**:
A colour the shell derives from palette roles for one purpose: primary for the workspace indicator and anything on or selected outside a module, highlight for noteworthy content (the badge), focus for keyboard focus, the selection fill for the item in use, and each module's tone. It never adds chroma the roles do not have, and colours are flat: no gradients.
_Avoid_: Theme colour, custom colour, accent2

**Tone**:
The colour a module carries everywhere it appears: a metric's icon and chart, a control's icon in the right island, and the sheet it opens (its sliders, switches, tabs and selected tint). Tones are dealt from the most distinct palette colours so that neighbours on the bar never share one; a wallpaper with few colours repeats them further apart. Status colours override a tone while a warning or critical state lasts.
_Avoid_: Module colour, category colour, hue

### States

**Selected**:
The one chosen among siblings: a tab, a segment, a date, the control whose sheet is open. Shown as a soft tint of its tone (primary outside a module), with its icon filled.
_Avoid_: Active, highlighted

**On**:
A thing that is enabled or running: a switch, a connection tile, today, playback, a charging battery, the current workspace. Shown solid in its tone (primary outside a module).
_Avoid_: Active, checked

**Hover**:
The pointer resting on a control. Neutral: it never uses an accent, so colour keeps meaning selected or on.
_Avoid_: Highlight

**Muted**:
A sound level switched off while it keeps its value: an output, the microphone, an app's stream. Shown grey, on the bar and in the sheet; red stays for severity and recording.
_Avoid_: Disabled, off

