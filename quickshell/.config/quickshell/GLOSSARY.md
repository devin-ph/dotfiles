# UI host (quickshell)

The Quickshell desktop shell: the top bar on each screen and the surfaces it opens (sheets, hints, overlays, OSD, notifications).

## Language

### Bar

**Bar**:
The continuous, borderless **Shoji veil** strip across the top of each screen, carrying workspaces and the **System pulse** on the left, the **Living centrepiece** in the middle, and quiet controls on the right.
_Avoid_: Topbar, panel, waybar, island

**Living centrepiece**:
The middle zone of the **Bar**: at rest it shows the clock and brief date; while media plays it expands adaptively into available bar space to weave a 6-band live audio silk ribbon and the current track or synced lyric line (gliding at a speed synced to the line's remaining duration when wider than the ribbon).
_Avoid_: Centre island, dynamic island, media pill

**System pulse**:
The subtle organic micro-visualisation in the **Bar**'s left zone reflecting processor, graphics, memory and disk load without permanent percentage readouts; hovering reveals figures and clicking opens the **System sheet**.
_Avoid_: Telemetry, stats bar, sensor readout

**Input method**:
The way fcitx5 types, shown in the **Bar**'s right zone as a two-letter code: the input method's language in the **Tone** (VI while Ngó Sen or Unikey types), EN in muted ink on the plain keyboard, whichever of the two comes first in fcitx5's group. A click switches, a right click opens fcitx5's settings. Each window keeps its own state; the **Bar** follows the focused one.
_Avoid_: Keyboard layout, IME indicator

**Control cluster**:
The audio, network and battery icons in the **Bar**'s right zone, read as one control that opens the **Control centre**; each keeps its own **Hint**, and audio its scroll and right click. While an app captures the microphone, a microphone icon leads it (its **Hint** names the apps; a right click mutes). The right zone reads, in order: the recording's red dot while a **Recording** runs, the **Input method**, the **Control cluster**, the bell and power, every icon at one even pitch.
_Avoid_: Tray, status area

**Workspace indicator**:
The row of organic marks in the **Bar**'s left zone, one per workspace on that screen (solid when it has windows, faint when empty), with the current one blooming smoothly into a soft pebble.
_Avoid_: Workspace pills, workspace buttons

**Metric**:
A system reading (processor, graphics, memory or disk) reflected on the **Bar** through the **System pulse**, with exact percentages shown in its **Hint** and the **System sheet**.
_Avoid_: Stat, sensor, telemetry item

**Metric history**:
The readings of a metric over the last two minutes, drawn as a chart in the system sheet.
_Avoid_: Graph data, samples

**Severity**:
How alarming a reading is: normal, warning or critical. It is the only thing that gives a metric or the battery a status colour.
_Avoid_: Level, alert state

**Charge limit**:
An option, off by default, that stops charging at 80% instead of 100%, switched in the Battery panel; the choice is remembered across boots. On the charger at that charge the battery reads "Held at 80%", which is not a fault; turned on above 80%, it holds the charge where it is, since the battery is not drained down to the limit.
_Avoid_: Battery threshold, conservation mode

**Low battery notification**:
One notification as the battery falls to 20%, 10% and 5% on battery, each replacing the last, gone once the charger is in.
_Avoid_: Battery alert

**Badge**:
A small mark at a bar icon's corner that adds a state without a figure: the dot on the notifications control (unread notifications exist, uncounted), the warning dot on the network (no internet, or a sign-in page), and the battery's bolt (charging), heart (held at the charge limit) or plug (full on the charger).
_Avoid_: Counter, indicator

### Surfaces

**Sheet**:
A **Washi surface** popup opened from a **Bar** control that takes the pointer grab until dismissed by Escape, a click outside or its control; it has no close button (system, calendar, control centre, media, notification centre). Every sheet has the same width.
_Avoid_: Popup, dropdown, menu

**System sheet**:
The **Sheet** the **System pulse** opens: four organic circular ring gauges (`CPU`, `GPU`, `MEM`, `DSK`) showing each percentage and primary sub-reading at a glance, paired with one clean spline history card underneath holding only essential, non-duplicated figures.
_Avoid_: Task manager, stats popup

**Calendar sheet**:
The centred **Sheet** the clock opens (sharing the centred **Washi surface** with the **Media sheet** so switching between clock and media glides cleanly in place): the selected day's weekday and date in editorial serif above the month grid, with today marked by an Ensō ink ring, all named and ordered by the system locale.
_Avoid_: Date picker, agenda

**Battery panel**:
The control centre's panel for the battery, opened from its battery card: the charge with its state and estimate, the power draw, the energy stored, the battery's health, the last day's charge with the time on the charger shaded, and the charge limit.
_Avoid_: Power sheet, battery popup

**Card**:
A grouped block inside a **Sheet**, separated by a subtle tonal step of the **Washi surface** rather than a heavy border (do not disturb, a notification, the battery's power, energy and health, the charge limit).
_Avoid_: Panel, box, section

**Tile**:
A large control you act on directly: the control centre's Wi-Fi and Bluetooth tiles (the icon's disc switches the radio, the rest opens its panel) and the power overlay's switches.
_Avoid_: Button, toggle card

**Ambient cover**:
The **Media sheet**'s backdrop: the current track's artwork diffused softly through a **Shoji veil**, tinting the whole surface.
_Avoid_: Background image

**Media deck**:
The player at the top of the media sheet: one media player at a time (Spotify, browsers), stepped through with arrows and a dot per player, with what Spotify plays next opposite the app's name, the player's track beside its artwork, its position as a thin bar with the times beneath, its transport, and the player's own volume.
_Avoid_: Mini player, media widget, media sheet

**Media sheet**:
The centred **Sheet** opened directly below the **Living centrepiece**'s media view (sharing the centred **Washi surface** with the **Calendar sheet**): when **Lyrics** are present it expands cleanly into two columns (**Media deck** left, **Lyrics** right) over the **Ambient cover**; without lyrics it stays a single compact column. It has no heading.
_Avoid_: Media panel, player popup

**Lyrics**:
The words of the track the media deck shows, under it. Synced lyrics follow the song: the line being sung is bright, a long pause shows as breathing dots, and touching a line seeks there. Plain lyrics only scroll. Without either, the media sheet keeps only the deck.
_Avoid_: Karaoke, subtitles

**Hint**:
A passive **Shoji veil** label shown only when hovering the **Bar**'s compact micro-icons while no **Sheet** is open. It never takes input and never appears inside a **Sheet**, **Panel**, or overlay (where direct visual cues and inline labels replace hover hints).
_Avoid_: Tooltip, hover over

**Control centre**:
The sheet for quick controls, opened from the control cluster (audio, network and battery on the bar): split Wi-Fi and Bluetooth ceramic tiles at the top; two horizontal tactile sliders (volume and microphone, each showing its inline device label and chevron cue into Output and Input) beside a vertical ceramic brightness column; a tactile battery gauge card opening the Battery panel; and the three-step ceramic performance profile strip.
_Avoid_: Quick settings, control panel

**Panel**:
An area of the **Control centre** pushed in sideways over its main page, on the same **Washi surface**: Wi-Fi, Bluetooth, Output (the level, where the sound goes, each app's level), Input (the level with a live meter, where it comes from, the apps listening), and Battery. Every panel reads the same way: ← and its name (with its radio's switch), then its content. Its ← (or Escape) leads back to the main page.
_Avoid_: Page, subpage, submenu

**Noise filter**:
EasyEffects' chain on the microphone, always on: while EasyEffects runs, its filtered microphone is the default input, and it listens to the microphone with the highest priority (a headset's or a USB one over the laptop's). Choosing a lower microphone uses it without the filter, and the Input panel says so. Nothing else goes through EasyEffects.
_Avoid_: Noise suppression, EasyEffects (the program), mic effects

**Notification centre**:
The sheet the bell opens: the notification history, as one notification stack per app, and do not disturb.
_Avoid_: Notification panel, notifications sheet

**Notification stack**:
One app's notifications in the notification centre, gathered under its newest one. Collapsed it reads as that one card with the others' edges behind it; touching it expands it into one frame around all of them, and touching anywhere but a notification collapses it again. Only one stack is expanded at a time. Dismissing a collapsed stack dismisses all of it.
_Avoid_: Group, notification group

**Toast**:
A notification card shown on its own at the screen edge, outside the notification centre. It never sits under a sheet: when a sheet would cover it, it moves aside, and touching it closes that sheet. Only the power overlay holds toasts back.
_Avoid_: Popup, banner

**OSD**:
The interactive **Shoji veil** pill at the bottom of the screen that shows what a key just changed: volume, microphone, brightness, keyboard backlight steps, or the three performance profiles. Left untouched it fades away automatically; hovering holds it open for direct dragging, scrolling, mute toggling, or profile switching.
_Avoid_: Volume popup, indicator

**Power overlay**:
The full-screen, blurred surface with a farewell for the time of day, the uptime and the five session switches: lock, sleep, log out, reboot and power off. Lock and sleep run once the overlay has left the screen, so hyprlock's screenshot never holds it.
_Avoid_: Power menu, logout screen, wlogout

**Hold to confirm**:
The way a destructive switch in the power overlay runs: only after it has been held, while a ring fills around it.
_Avoid_: Confirmation dialog, double click

### Keyboard

**Polkit prompt**:
The centred **Washi surface** dialog the **UI host** presents when a privileged action asks for authentication, replacing external polkit agents so security prompts share the desktop's **Semantic palette**, **Polarity** and typography.
_Avoid_: Auth popup, sudo dialog, polkit agent

**Launcher**:
The centred **Washi surface** notebook sheet, with an unboxed ruled search field, where you type to find and open apps, files, **Clipboard history** or emoji. It is opened from the keyboard, never from the **Bar**.
_Avoid_: Palette (that word means the colours), command palette, menu, runner, Rofi

**Mode**:
One kind of thing the launcher lists: apps (the default), files, the clipboard history or emoji. Apps, the clipboard history and emoji each open with their own key, files with `/` typed first in apps; the search box names the one in use. Only the launcher has modes.
_Avoid_: Tab, view, plugin

**App action**:
Something an app's desktop entry offers besides opening it, such as Zen's New Private Window. The launcher lists it among the apps, with the app's icon and the action's name, once the query names it.
_Avoid_: Jump list, quick action, shortcut

**Clipboard history**:
The texts and images copied lately, newest first after its pinned entries, kept on disk up to 200 entries. An entry its source marks sensitive (a password) never enters it.
_Avoid_: Clipboard manager, clips, pasteboard

**Pinned entry**:
A clipboard history entry kept on purpose: listed first, and kept when the history would drop it (past 200 entries, or a wipe). Its pin button in the launcher pins and unpins it.
_Avoid_: Pin (that is a capture), favourite, starred clip

**Wallpaper picker**:
The full-screen gallery surface where the **Wallpaper** is chosen: the selected wallpaper fills the screen as the desktop would show it, with the **Bar** drawn in the **Semantic palette** and **Polarity** of its **Preview**, over a **Shoji veil** gallery ribbon of the library (newest first, with ink-drop swatches, a light/dark cue, and type-to-filter search). Choosing one with Return sends a **Theme request** and closes the picker; a click on the selected one sends it and leaves the picker open to try another. Delete moves the selected one to the Trash; the wallpaper in use only after a dialog (Delete again, or Escape to cancel), and the next one takes its place. It is opened from the keyboard, never from the **Bar**.
_Avoid_: Wallpaper switcher, gallery, preview (that is a built theme)

**Key guide**:
The centred **Washi surface**, aligned like the **Launcher**, that lists every key bind in groups, with a field to filter them. It is neither a **Sheet** nor an overlay.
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
A capture floating above every window until closed. A double-click opens it in the annotator. Not a pinned clipboard entry (**Pinned entry**).
_Avoid_: Sticky, float, overlay image

**Saved capture**:
A capture kept on purpose in the screenshots folder. Nothing is saved unless asked.
_Avoid_: Screenshot history, auto-save

**Recording**:
A video of a region, one window or one screen, chosen in the capture overlay switched to recording, with the system audio and the microphone only if switched on for it. While it runs, the bar shows a red dot and its length; clicking the dot stops it. Unlike a capture, it is saved to the recordings folder as soon as it stops. A window is recorded as the area it covered when the recording started.
_Avoid_: Screencast, video capture, clip

### Colour

**Palette role**:
One of the named colours in the **Semantic palette** derived from the **Wallpaper** (`accent`, `accent_alt`, `selection`, `border_active`, the **Status roles**…).
_Avoid_: Theme colour, wal colour

**Presentation colour**:
A colour the **UI host** derives from **Palette roles** for one purpose: calm neutral ink for resting controls, primary and secondary accents for **On** and **Selected** states, highlight for noteworthy marks, focus for keyboard focus, and selection fill for the item in use.
_Avoid_: Theme colour, custom colour, accent2

**Tone**:
The restrained accent colour a control or surface carries while **On** or **Selected**. Resting controls share neutral ink rather than per-module rainbow hues; only media keeps its own **Tone** drawn from the playing track's artwork (a grey cover keeps the palette's), and **Status roles** override it while a warning or critical state lasts.
_Avoid_: Module colour, category colour, hue

### States

**Selected**:
The one chosen among siblings: a tab, a segment, a date, the control whose **Sheet** is open. Shown as a soft ink wash of its **Tone** (primary outside a module), with its icon in duotone.
_Avoid_: Active, highlighted

**On**:
A thing that is enabled or running: a switch, a connection tile, today, playback, a charging battery, the current workspace. Shown solid in its tone (primary outside a module).
_Avoid_: Active, checked

**Hover**:
The pointer resting on a control. Neutral: it never uses an accent, so colour keeps meaning selected or on. One exception, asked for: the Wi-Fi panel's rows tint in the tone under the pointer to say a click there joins the network.
_Avoid_: Highlight

**Muted**:
A sound level switched off while it keeps its value: an output, the microphone, an app's stream. Shown grey, on the bar and in the sheet; red stays for severity and recording.
_Avoid_: Disabled, off

