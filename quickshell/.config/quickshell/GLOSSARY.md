# UI host (quickshell)

The Quickshell desktop shell: the top bar on each screen and the surfaces it opens (sheets, hints, overlays, OSD, notifications).

## Language

### Bar

**Bar**:
The strip across the top of each screen, made of three islands.
_Avoid_: Topbar, panel, waybar

**Island**:
One of the bar's three glass surfaces: left (metrics and workspaces), centre (clock) and right (the controls). The left island reads, an icon and a figure per metric; the right one controls, its icons showing their state without figures. Each island has one highlight that marks the control whose sheet is open, in that control's tone.
_Avoid_: Module group, section, pill

**Input method**:
The way fcitx5 types, shown in the right island as a two-letter code: the input method's language in the tone (VI while Ngó Sen or Unikey types), EN in grey on the plain keyboard, whichever of the two comes first in fcitx5's group. A click switches, a right click opens fcitx5's settings, as does its row on the Input page. Each window keeps its own state; the bar follows the focused one.
_Avoid_: Keyboard layout, IME indicator

**Control cluster**:
The audio, network and battery icons in the right island, read as one control that opens the control centre; each keeps its own hint, and audio its scroll and right click. While an app captures the microphone, a microphone icon leads it (its hint names the apps; a right click mutes). The right island reads, in order: the recording's red dot while a recording runs, now playing, the input method, the control cluster, the bell and power, every icon at one even pitch.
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
An option, off by default, that stops charging at 80% instead of 100%, switched in the Battery panel and on the Power page; the choice is remembered across boots. On the charger at that charge the battery reads "Held at 80%", which is not a fault; turned on above 80%, it holds the charge where it is, since the battery is not drained down to the limit.
_Avoid_: Battery threshold, conservation mode

**Power source profile**:
The performance profile chosen for each power source, Plugged in and On battery, applied at login and whenever the charger goes in or out. A profile changed by hand (the Fn key, the control centre) lasts until then. On battery at 20% or less, Power saver takes over while *Power saver when low* is on.
_Avoid_: Power plan, battery mode

**Low battery notification**:
One notification as the battery falls to 20%, 10% and 5% on battery, each replacing the last, gone once the charger is in.
_Avoid_: Battery alert

**Night light**:
The screen's colours warmed to about 4500 K, with no warmth to set: on by hand, or from sunset to sunrise, worked out from the time zone's place. A change by hand lasts until the next sunset or sunrise. Both choices are remembered across logins.
_Avoid_: Blue light filter, night shift, redshift

**Badge**:
A small mark at a bar icon's corner that adds a state without a figure: the dot on the notifications control (unread notifications exist, uncounted), the warning dot on the network (no internet, or a sign-in page), and the battery's bolt (charging), heart (held at the charge limit) or plug (full on the charger).
_Avoid_: Counter, indicator

### Surfaces

**Sheet**:
A glass popup opened from a bar control that takes the pointer grab until dismissed by Escape, a click outside or its control; it has no close button (system, calendar, control centre, media, notification centre). Every sheet has the same width.
_Avoid_: Popup, dropdown, menu

**System sheet**:
The sheet a metric opens: one tab per metric with its history chart and details; the disk tab adds usage and what it reads and writes. Another tab pushes its page in from its side, as the right island's sheets do.
_Avoid_: Task manager, stats popup

**Calendar sheet**:
The sheet the clock opens: the selected day's weekday and date above the month grid, all named and ordered as the system locale says (its first day of the week included).
_Avoid_: Date picker, agenda

**Battery panel**:
The control centre's panel for the battery, opened from its battery card: the charge with its state and estimate, the power draw, the energy stored, the battery's health, the last day's charge with the time on the charger shaded, and the charge limit.
_Avoid_: Power sheet, battery popup

**Card**:
A grouped block inside a sheet, a soft layer above its glass (do not disturb, a notification, the battery's power, energy and health, the charge limit).
_Avoid_: Panel, box, section

**Tile**:
A large control you act on directly: the control centre's Wi-Fi and Bluetooth tiles (the icon's disc switches the radio, the rest opens its panel) and the power overlay's switches.
_Avoid_: Button, toggle card

**Ambient cover**:
The media sheet's backdrop: the current track's artwork, heavily blurred, tinting the whole glass.
_Avoid_: Background image

**Media deck**:
The player at the top of the media sheet: one media player at a time (Spotify, browsers), stepped through with arrows and a dot per player, with what Spotify plays next opposite the app's name, the player's track beside its artwork, its position as a thin bar with the times beneath, its transport, and the player's own volume.
_Avoid_: Mini player, media widget, media sheet

**Media sheet**:
The sheet now playing opens: the media deck and, under it, the lyrics, on the ambient cover. It has no heading.
_Avoid_: Media panel, player popup

**Lyrics**:
The words of the track the media deck shows, under it. Synced lyrics follow the song: the line being sung is bright, a long pause shows as breathing dots, and touching a line seeks there. Plain lyrics only scroll. Without either, the media sheet keeps only the deck.
_Avoid_: Karaoke, subtitles

**Hint**:
A passive glass label shown after hovering a control. It never takes input. While a sheet is open, only the controls inside that sheet show theirs.
_Avoid_: Tooltip, hover over

**Control centre**:
The sheet for quick controls, opened from the control cluster (audio, network and battery on the bar): the Wi-Fi and Bluetooth tiles; volume, microphone and brightness as bars of one length, each with a square beside it that opens its panel (Output, Input, Display); the battery, which opens its panel, and the performance profile.
_Avoid_: Quick settings, control panel

**Panel**:
An area of the control centre pushed in sideways over its main page, on the same glass: Wi-Fi, Bluetooth, Output (the level, where the sound goes, each app's level) and Input (the level with a live meter, where it comes from, the apps listening), Display (the brightness, night light and its schedule), Battery. Every panel reads the same way: ← and its name (with its radio's switch), its content, then its Settings page where one exists (Network settings…, Bluetooth settings…, Sound settings…, Power settings…). Its ← (or Escape) leads back to the main page. Settings has pages, not panels.
_Avoid_: Page, subpage, submenu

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
The card at the bottom of the screen that shows what a key just changed: the volume, the microphone and the brightness as a percentage, the keyboard backlight as its steps alone, the performance profile as the three profiles with the current one marked. The last two are keys the firmware handles itself.
_Avoid_: Volume popup, indicator

**Power overlay**:
The full-screen, blurred surface with a farewell for the time of day, the uptime and the five session switches: lock, sleep, log out, reboot and power off. Lock and sleep run once the overlay has left the screen, so hyprlock's screenshot never holds it.
_Avoid_: Power menu, logout screen, wlogout

**Hold to confirm**:
The way a destructive switch in the power overlay runs: only after it has been held, while a ring fills around it.
_Avoid_: Confirmation dialog, double click

### Settings

**Settings**:
The window, floating in the theme's glass, that holds everything about an area of the system, one page per area, and stays open on its workspace while other windows are used. It writes straight into the system's own stores and keeps nothing itself. The launcher finds it, and each page by its name; a panel's settings button opens its page.
_Avoid_: Control centre (the quick-controls sheet), control panel, preferences, system settings app

**Page**:
One area of Settings, listed in the window's column: Sound, Network, Bluetooth, Power, Input and About. A page holds everything about its area. The control centre's panels for Sound hold the same for their side (Output, Input); the Wi-Fi panel keeps only the quick part (the networks nearby, the connection's speed, Disconnect; a click on the network in use opens its page in Settings), and so does the Bluetooth panel (connect, disconnect, pair). A page shows its content in cards of rows, as other systems' settings do; one may push a page of its own for one thing in it, named after the page in the title (Network › the network's name). The Sound page: the output and where it plays, the microphone and where it listens, and the apps playing (each with its level) and listening. The Network page: Ethernet while a cable is plugged in, Wi-Fi with the network in use, the available networks (nearby, strongest first) and the saved networks out of range, faded; the network in use opens its own page. The Bluetooth page: its switch, the paired devices (each opens its own page) and the devices nearby, paired from their row. The Power page: the battery's charge over a day or a week, its health, capacity and model; the charge limit; a performance profile for each power source and Power saver when the battery is low; what closing the lid does, plugged in and on battery; what the power button does. A machine with neither a battery nor performance profiles has no Power page. The Input page: how long a held key waits before it repeats and how fast it repeats, and the input methods fcitx5 types with (its own settings open from their row); the touchpad, where the machine has one (on or off, speed, tap to click, scroll speed, natural scrolling, off while typing); the mouse, while one is plugged in (speed, acceleration, scroll speed, natural scrolling). The About page: read-only cards for Hardware (device model, processor, every GPU, memory and root disk) and System (OS, kernel, Hyprland version and uptime), with a Copy button for the whole summary.
_Avoid_: Panel (that is the control centre's), tab, pane, section

**Saved network**:
A network NetworkManager keeps a profile for, joined once: Wi-Fi ones and the wired one. The one in use has its own page under the Network page: what it has (on Wi-Fi its security, band, channel, link speed and signal; its addresses, router, DNS and MAC address), whether it connects by itself, its IP assignment and DNS server assignment (Automatic or Manual, each edited in a dialog as on Windows, IPv4 and IPv6 apart), Disconnect, and Forget (Wi-Fi). A saved Wi-Fi network out of range can only be forgotten, from its faded row; one nearby is joined from its row, and forgotten from its page once in use.
_Avoid_: Connection, profile (NetworkManager's words), known network

**Paired device**:
A Bluetooth device BlueZ keeps a pairing for. Each has its own page under the Bluetooth page: its state and battery with Connect or Disconnect, its name (edited in a dialog; the name is this computer's for it, the device keeps its own), whether it connects automatically (off, the device cannot connect by itself, only when asked from here), its address, and Remove. Pairing a nearby device makes it connect automatically; connecting one leaves that as it is.
_Avoid_: Known device, bonded device, trusted device (BlueZ's words)

**Noise filter**:
EasyEffects' chain on the microphone, always on: while EasyEffects runs, its filtered microphone is the default input, and it listens to the microphone with the highest priority (a headset's or a USB one over the laptop's). Choosing a lower microphone uses it without the filter, and Sound says so. Nothing else goes through EasyEffects.
_Avoid_: Noise suppression, EasyEffects (the program), mic effects

### Keyboard

**Launcher**:
The glass card, centred on the screen, where you type to find something and open or run it. It is opened from the keyboard, never from the bar.
_Avoid_: Palette (that word means the colours), command palette, menu, runner, Rofi

**Mode**:
One kind of thing the launcher lists: apps (the default), files, the clipboard history or emoji. Apps, the clipboard history and emoji each open with their own key, files with `/` typed first in apps; the search box names the one in use. Only the launcher has modes.
_Avoid_: Tab, view, plugin

**App action**:
Something an app's desktop entry offers besides opening it, such as Zen's New Private Window. The launcher lists it among the apps, with the app's icon and the action's name, once the query names it. Settings is listed like an app, each page as one of its actions, named as a place in it ("Settings › Sound").
_Avoid_: Jump list, quick action, shortcut

**Clipboard history**:
The texts and images copied lately, newest first after its pinned entries, kept on disk up to 200 entries. An entry its source marks sensitive (a password) never enters it.
_Avoid_: Clipboard manager, clips, pasteboard

**Pinned entry**:
A clipboard history entry kept on purpose: listed first, and kept when the history would drop it (past 200 entries, or a wipe). Its pin button in the launcher pins and unpins it.
_Avoid_: Pin (that is a capture), favourite, starred clip

**Wallpaper picker**:
The full-screen surface where the wallpaper is chosen: the selected wallpaper fills the screen as the desktop would show it, with the bar drawn in the palette of its preview, over a filmstrip of the whole library, newest first. Choosing one with Return sends a theme request and closes the picker; a click on the selected one sends it and leaves the picker open to try another. Delete moves the selected one to the Trash; the wallpaper in use only after a dialog (Delete again, or Escape to cancel), and the next one takes its place. It is opened from the keyboard, never from the bar.
_Avoid_: Wallpaper switcher, gallery, preview (that is a built theme)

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
One of the named colours in the palette output that the wallpaper produces (accent, accent_alt, selection, border_active, the status roles…). The extracted colours are roles too: every distinct colour Wallust found, made readable but otherwise untouched.
_Avoid_: Theme colour, wal colour

**Presentation colour**:
A colour the shell derives from palette roles for one purpose: primary for the workspace indicator and anything on or selected outside a module, highlight for noteworthy content (the badge), focus for keyboard focus, the selection fill for the item in use, and each module's tone. It never adds chroma the roles do not have, and colours are flat: no gradients.
_Avoid_: Theme colour, custom colour, accent2

**Tone**:
The colour a module carries everywhere it appears: a metric's icon and chart, a control's icon in the right island, and the sheet it opens (its sliders, switches, tabs and selected tint). Tones are wallust's extracted colours as they are (readable, never made more vivid, and never a grey one, which would read as off), dealt along the bar so that each control takes the one farthest from its neighbour and none goes unused: neighbours never share a colour, and a calm wallpaper gives a calm bar, in step with every other consumer. Status colours override a tone while a warning or critical state lasts. Media's tone comes from the playing track's artwork instead (its most colourful part at the palette tone's lightness), in now playing and the media sheet; a grey cover keeps the palette's.
_Avoid_: Module colour, category colour, hue

### States

**Selected**:
The one chosen among siblings: a tab, a segment, a date, the control whose sheet is open. Shown as a soft tint of its tone (primary outside a module), with its icon filled.
_Avoid_: Active, highlighted

**On**:
A thing that is enabled or running: a switch, a connection tile, today, playback, a charging battery, the current workspace. Shown solid in its tone (primary outside a module).
_Avoid_: Active, checked

**Hover**:
The pointer resting on a control. Neutral: it never uses an accent, so colour keeps meaning selected or on. One exception, asked for: the Wi-Fi panel's rows tint in the tone under the pointer, and the network in use slides in a ›, to say a click there does something (joins, or opens its page).
_Avoid_: Highlight

**Muted**:
A sound level switched off while it keeps its value: an output, the microphone, an app's stream. Shown grey, on the bar and in the sheet; red stays for severity and recording.
_Avoid_: Disabled, off

