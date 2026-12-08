# Roadmap

A polish pass over the whole desktop, done one session at a time in the order below. An item is ticked once it is verified on the machine; a dropped item stays, struck through, with the reason. The Q numbers point to the planning notes, which are kept outside the repo.

Decisions behind these items: `docs/adr/` for the repo, `theme/.config/theme/docs/adr/` for the theme (numbered separately).

## Not in this plan

- Window switching and `Alt+Tab` (Q39), Plymouth, btrfs.
- A Quickshell Settings app (S16–S21 dropped on 2026-12-08: the control centre panels keep the quick controls; deeper system settings stay in their own tools and `local.lua`).
- The hardware stability workarounds: kernel arguments and the core-offlining services (Q1, `docs/adr/0002`).

## S1 · Docs

- [x] This roadmap (all)
- [x] Repo ADRs 0001–0006: system config, hardware workarounds, Wayland greeter, Timeshift, Neovim, keyboard rule (Q1, Q2, Q3, Q7, Q10, Q32, Q36, Q40)
- [x] Theme ADRs: amend 0005 (Rofi removed) and 0008 (lock before sleep); new 0009 typefaces, 0010 launcher modes, 0011 VSCodium (Q4, Q8, Q13, Q20, Q31)
- [x] GLOSSARY: Launcher, Mode, Key guide, Drop-down terminal, Recording; root: System config (Q11, Q25, Q26, Q42)

## S2 · Phase 0: base fixes

- [x] `system` config: copied as root, only through `./install system`, own `--status` diff; README's root line updated (Q2, Q36)
- [x] Login greeter on Wayland (weston), its file moved into `system`: no Xorg runs after login (Q3)
- [x] hypridle started with only its `general` block: the session locks before sleep (Q4)
- [x] Charge limit of 80% by a udev rule in `system`, with group write (`wheel`) for the full-charge switch and the keyboard RGB (Q5)
- [x] `fstrim.timer` and `paccache.timer` (keep 2 versions); `man-db` and `man-pages` (Q6)
- [x] Remove unused packages: `rust` (if unused), `wallust-debug`, `yay-bin-debug`, `hyprpaper`, `fcitx5-bamboo` (Q6, Q31)
- [x] Remove leftovers: stale ibus and fcitx4 address files (fcitx5's compatibility frontends write those directories, so they stay), the swaync mask, the local `grimblast` (Q6, Q31)
- [x] `hyprpicker` from extra instead of the local copy, listed in quickshell's `packages` (Q6, Q31)
- [x] Hyprland logo and splash off (Q6, Q31)
- [x] Rofi drift: the comment in `rules.lua` (Q6, Q31)
- [x] Timeshift rsync snapshots before each upgrade and weekly, `/boot` included (a separate copy turned out redundant); restore guide (Q7, Q28)
- [x] Quiet boot: `loglevel=3 rd.udev.log_level=3 vt.global_cursor_default=0` appended in the boot theme's `entries.conf` (Q15)
- [x] Suspend completes and wakes cleanly: service watchdogs off, since the clock keeps running through suspend-to-idle; logind, NetworkManager and the session survive it (found in S2)
- [x] The dGPU runtime-suspends after login: nothing in the session (Hyprland, Qt/EGL clients) holds it open, external outputs decided with the user (Q3, found in S2)

## S3 · Phase 1a: launcher and keys

- [x] Launcher calculator: a maths expression answered in the first row (Q8, Q21, Q41); removed in S14b
- [x] Launcher `>` commands: session (log out, reboot and power off open the power overlay), performance profile, do not disturb, random wallpaper, clear the clipboard; the recording command needs recording, so it moved to S4 (Q8, Q21, Q41)
- [x] ~~Launcher colour picker command~~ (dropped: not needed, the user's call; `hyprpicker` left quickshell's `packages`)
- [x] Launcher `:` emoji mode (Q8, Q21, Q41)
- [x] Launcher clipboard mode: text and images, 200 items, kept across reboots, sensitive entries skipped, delete one or clear all (Q33)
- [x] Launcher web search row when no app matches (Q8, Q21, Q41)
- [x] Keys `Super+V`, `Super+.`, `Super+/`, `Super+Escape`; `keybinds.lua` rewritten with a description on every bind; README's Keys table updated (Q32, Q40)
- [x] Key guide: binds read live in five groups, filter field, closes with Esc, `Super+/` or a click outside (Q26, Q42)

## S4 · Phase 1b: daily tools

- [x] Recording in the capture overlay: region, window or screen, 60 fps on the integrated GPU, optional system audio and mic, saved to `~/Videos/Recordings/` (Q11, Q22)
- [x] Recording on the bar: red dot with elapsed time, click to stop; `Shift+Print` and a launcher `>` command start and stop it; toast when it stops (Q11, Q22)
- [x] Drop-down terminal on ``Super+` `` (Q25)
- [x] zsh: fzf key bindings and zoxide (Q9)
- [x] gnome-keyring unlocked at login, with its SSH agent (Q12a)
- [x] udiskie automount, notifying through UI host toasts (Q12b)
- [x] "Full charge this time" switch in the battery sheet, back to 80% when unplugged, and its `>` command (Q27)
- [x] OSD for the keyboard backlight and the Fn performance profile key (Q32)
- [x] `discord` config: package, BetterDiscord, bd-class-sync; linked in README → Related (Q30)

## S5 · Phase 2: visual sync

- [x] Typefaces: Inter and JetBrains Mono through fontconfig, Noto for emoji and CJK; GTK, hyprlock and the login screen sized to Quickshell's type scale (Q13)
- [x] fcitx5 consumer: a generated glass theme at the midpoint phase (Q14)
- [x] kitty: padding, beam cursor, cursor trail, tab bar only with two or more tabs in the accent, JetBrains Mono 11 (Q19, Q23)
- [x] Neovim: trimmed Treesitter parsers, a one-line dashboard header, `smear-cursor.nvim` removed (Q17, Q18, Q19)
- [x] zathura consumer, and the default PDF viewer; it changes live, not only on launch (Q12c)
- [x] Keyboard RGB consumer at the post phase, in the accent (Q34)
- [x] A sheet closed from the UI host (its control clicked again, Esc) gives the keyboard back to the window; before, typing went nowhere until another window was focused (found in S5)
- [x] The battery sheet's switch is "Full charge"; the system sheet's disk tab has no "Throughput" heading (found in S5)

## S6 · Phase 3: VSCodium

- [x] `vscodium` config: package, settings (JetBrains Mono), `argv.json` (libsecret); VSCodium runs on Wayland, with the input method, by itself (Q20, Q35)
- [x] ~~VSCodium extension list~~ (dropped: the user installs extensions themselves)
- [x] VSCodium theme: a generated local extension, syntax colours matching Neovim; it changes live, not only on launch (Q20, Q35)
- [x] Default applications: code types open in VSCodium, from yazi too; text, configuration (Lua included), markdown and CSV stay on Neovim, which GIO now starts in kitty (Q20, Q35)

## S7 · Upgrade and machine clean-up

- [x] Full upgrade, with the Timeshift hook's first snapshot before it; after the reboot the dGPU still suspends (on Linux 7.3 through a re-probe at boot, `docs/adr/0003`) and Hyprland and the UI host load cleanly (Q76)
- [x] Charge limit for any battery that exposes `charge_control_end_threshold`; `./install system` run and `--status` clean; README's *Different hardware* names the ASUS-only parts (Q51, Q80)
- [x] `rtkit` in `pipewire`: PipeWire runs real-time (Q75)
- [x] Unused packages removed, rustup with them; old caches, backups and recovery files cleared (Q51, Q72, Q74, Q77)
- [x] Reviewed and checked: `./install --dry-run` and `--status` clean, the journal without the RTKit warning

## S8 · Configs: Zen, EasyEffects and packages

- [x] `zen` config: the package, and the receiver install moved out of `theme/hook` (Q70)
- [x] `easyeffects` config: the package, its plugins, the microphone chain as a preset loaded at login (Q71)
- [x] Every config lists the packages it calls: quickshell, theme, discord (Q51, Q92)
- [x] Reviewed and checked: a fresh `./install --dry-run`, Zen recolours on a theme change, EasyEffects loads the preset

## S9 · Bar, shared sheet parts, system, calendar and battery sheets

- [x] Shared parts: one sheet width, card radius, focus ring and hover from `Theme`; dead properties gone (Q51, Q60)
- [x] Bar: the power control's name; hints only with what the bar does not show (audio, notifications, connections, battery; none on power); muted in grey (Q51, Q59, Q63)
- [x] System sheet: the processor's and graphics' model as the label, no repeated percentage (Q52)
- [x] Calendar: one calendar for any locale: the selected day as the hero; names, order and the first day of the week from the system locale; no lunar date or holidays (Q102–Q107)
- [x] Battery sheet: no charge bar, headings or low-battery line; charging shown as on; built from `Card` (Q51, Q52, Q54, Q67)
- [x] Reviewed and checked on screen

## S10 · Media & audio, control centre and connections sheets

- [x] Media & audio: no status word, "Muted" or apps heading, a flat media deck, muted in grey, one source for the endpoints; the levels as rows like the deck's; the deck kept between openings, so its artwork never loads again (Q51, Q52, Q59, Q66, Q110)
- [x] Control centre: Clear all acts at once; the empty state stays, the user's call; switching to it from media & audio enters like any sheet (Q53, Q61)
- [x] Connections: the first tile is always Wi-Fi, no headings or repeated states, Disconnect acts at once on Wi-Fi, the radio switch has a hint; hints show inside sheets (Q51, Q52, Q61, Q62, Q109)
- [x] Closing a sheet on an empty workspace logs nothing (Q51)
- [x] A kitty notification focuses the kitty window that sent it, not the drop-down terminal (found in S10)
- [x] Reviewed and checked on screen

## S10a · Control centre: prototype

- [x] An interactive HTML prototype of the control centre in the live palette: main page, panels, tiles, sliders and every motion, changed until the user approved it; no now playing on the main page and a Media panel without back, the user's call (Q111–Q130)
- [x] The approved prototype and its motion values recorded for S10b and S10c

## S10b · Control centre: main page

- [x] The bar's audio, network and battery icons as one cluster that opens the control centre; each icon keeps its hint and gestures (Q116)
- [x] The control centre's main page as the prototype's module grid: Wi-Fi and Bluetooth tiles, tall volume and brightness sliders, the battery and the performance profile (Q118, Q119, Q125)
- [x] Spring motion, a sheet that grows from its control with its rows in sequence, for every sheet; tiles filling from the touch point; numbers that roll (Q121, Q122, Q124, Q127)
- [x] An ADR: one control centre instead of the audio, connections and battery sheets
- [x] Reviewed and checked on screen

## S10c · Control centre: panels

- [x] Wi-Fi, Bluetooth and Battery panels on the control centre's glass, pushed in sideways, with back and Escape; the old connections and battery sheets removed (Q120, Q123, Q135, Q136; pulled into S10b)
- [x] Devices panel, from the device in the volume's corner: output level and balance, outputs and ports, microphone level, inputs and ports, each card's profile, every app's level; the media sheet without levels; the bar's live spectrum (Q137, Q139–Q143; pulled into S10b)
- [x] Media opened from now playing, as its own sheet with no back (Q117, Q142)
- [x] Media: the compact deck with synced lyrics below (LRCLIB, cached; a click on a line seeks), the cover across the glass, no title; without lyrics it folds to the deck (Q157, Q163–Q165)
- [x] One anatomy for every panel: ← name, content, then "… settings" where a tool exists; Wi-Fi's disconnect on its row, "Sign in" for a captive portal (Q153, Q159)
- [x] Bluetooth devices' battery; the Battery panel's 24-hour charge chart and "Held at 80%" (Q154, Q155, Q169)
- [x] The notification centre: the notifications sheet renamed, do not disturb only there, an empty state without filler (Q114, Q115, Q156)
- [x] The media & audio sheet removed; README and theme docs updated
- [x] The media sheet's thin seek bar, the player's own volume, and the next track beside its name (Q170–Q172, Q179)
- [x] Sound as two panels, Output and Input: ports as entries, the live input meter, the apps listening, a headset's call profile chosen with its microphone (Q175)
- [x] Charge limit as an option, full charge by default and the choice remembered; ↻ in the Wi-Fi and Bluetooth panels (Q173, Q174)
- [x] EasyEffects running at every login, and a notification when it fails (Q175): fixed by Qt 6.12.1
- [x] Reviewed and checked on screen

## S10e · Control centre: Stack main page

- [x] The prototype's Stack page approved by the user (Q176, Q182)
- [x] Wi-Fi and Bluetooth tiles in a row, three level bars of equal length each with its square beside it (Output, Input, Display), then the battery in full and the profile by name as two tall cards (Q176, Q182, Q184)
- [x] Night light and the Display panel: hyprsunset, remembered, a launcher command; the brightness, night light's switch, sunset to sunrise as its one schedule, worked out from the time zone (Q181, Q183, Q186, Q190)
- [x] GLOSSARY and README updated; reviewed and checked on screen

## S10d · Bar: one design language

- [x] The bar in the prototype: all three islands, the right island's order, spacing and type, every icon state, approved by the user (Q144–Q149, Q177)
- [x] The right island as approved: recording, now playing, the cluster, the bell, power; the cluster icons only, every control at one even 32 px pitch; only the clock bold; grey only for off states (Q144–Q148, Q188)
- [x] Icons that show their state: the volume by output device, Wi-Fi connecting and without internet, no Bluetooth dot, the battery's bolt, heart and plug as a badge at its corner, with a sweep that returns to the charge (Q158–Q161, Q167, Q168, Q185)
- [x] The microphone indicator while an app captures the microphone (Q151, Q162)
- [x] One design language across the islands: one control anatomy, a sliding highlight per island, one rhythm, rolling figures, one resize spring, one rounded shape (Q177)
- [x] GLOSSARY updated; reviewed and checked on screen

## S11 · Power overlay, OSD and wallpaper picker

- [x] Power overlay: a farewell for the time of day, Sleep waits for the overlay to fade, neutral hover, `Super+Tab` locks through the UI host (Q51, Q57, Q65)
- [x] OSD: a tone per kind, no step count; the volume and brightness scripts trimmed (Q51, Q52)
- [x] Wallpaper picker: swatches only, the count only while filtering (Q52, Q58)
- [x] System sheet: another metric's page pushed in from its tab's side, as the right island's sheets (asked in S11)
- [x] Waking from sleep: the lock screen draws at once, not only once the pointer moves (found in S11)
- [x] Reviewed and checked on screen

## S12 · Capture, annotator, pins and toasts

- [x] Toast and annotator text without repeats (Q52)
- [x] Hints on icon-only annotator buttons; pins sized to their own screen; the window capture's real size in its toast (Q51)
- [x] Reviewed and checked on screen

## S13 · Theme pipeline, scripts and hygiene

- [x] `theme-update` without the Rofi validator or wallust's cache (changed from pruning it in S13); `theme-snapshot` and the wallpaper library's cache bookkeeping removed (Q51, Q77)
- [x] Unused icons, the `hyprland-run` rule and stale or padded comments gone (Q46, Q51)
- [x] Reviewed

## S14a · Launcher and wallpaper picker: prototype

- [x] An interactive HTML prototype of three launcher and three picker layouts, built from the live system and cut back until the user approved it: the launcher as a grid with a mode chip in the search box, the picker as a filmstrip

## S14b · Launcher: grid, clipboard pins, emoji tones

- [x] ~~One search in the default mode: apps and commands ranked together, `>` for commands only (Q95)~~ (dropped: the launcher has no commands any more; each mode opens with its own key)
- [x] ~~Ranking remembers use, with recency (Q96)~~ (dropped: plain launch counts stay)
- [x] ~~`>` commands for Wi-Fi, Bluetooth, clearing notifications, audio devices and capture (Q64, Q69, Q93)~~ (dropped: no commands; the bar, its sheets, the keys and the power overlay do these)
- [x] Three modes, apps, the clipboard history and emoji, with no prefixes, no commands and no calculator (Q94)
- [x] Apps as a grid, the mode named by a chip in the search box, no footer and no row details; clipboard images named by their size (Q52, Q56)
- [x] Smooth motion on all three pages: the pages slide between modes, the selection glows up and dies away slowly, the glass grows and scrolling follows a spring
- [x] Pinned clipboard entries, with a pin button on each row (Q99, moved from S15)
- [x] Enter on an emoji types it into the window that had the keyboard; one with skin tones offers them first, also when the pointer is on it
- [x] The look of prototype v2, without its dock and with a glow for the selection: tiles coming in on opening, the clipboard as cards in three columns, emoji under Recent and their groups
- [x] Theme ADR-0010 and repo ADR-0006 amended; README's launcher paragraph and GLOSSARY's Mode, Command, Pinned entry and Skin tone updated (Q101)
- [x] Reviewed and checked on screen

## S14c · Wallpaper picker: filmstrip

- [x] The picker as the prototype's filmstrip, newest first, with no favourites, no sort switch and no colour filter
- [x] Thumbnails and anything else computed per wallpaper made incrementally, keyed by path, size and modification time; removed files dropped, no full rescan when the picker opens
- [x] The bar over the full-screen backdrop, drawn in the palette of the selected wallpaper's preview (asked for during the session)
- [x] Return applies and closes; Delete moves the selected wallpaper to the Trash, the wallpaper in use after a dialog (Delete confirms, Escape cancels), and the next one is applied (asked for during the session)
- [x] The sample wallpapers, linked into the library, are listed; newest first means newest in the library, as copies keep their old modification time; switching wallpapers quickly no longer lets the windows behind show through (found in the review)
- [x] Reviewed and checked on screen

## S15 · Launcher: files and app actions

- [x] `/` searches files in the home folder: Enter opens one in its default app, Shift+Enter shows it in yazi (Q98); folders too, accents ignored, `~/.config/fd/ignore` honoured
- [x] App actions found by name, as tiles with the app's icon; a tile's name runs to two lines (Q97)
- [x] ~~Currency conversion in the calculator (Q100)~~ (dropped: the calculator was removed in S14b)
- [x] Reviewed and checked on screen

## S16 · ~~Settings: the window and the Sound page~~

- [x] ~~Settings: a floating window in the theme's glass, with pages, opened from the launcher by name and from the sheets' settings buttons (Q84–Q87)~~ (dropped 2026-12-08: the separate Settings app was removed)
- [x] ~~An ADR on where Settings writes (Q88)~~ (removed with Settings)
- [x] ~~Sound page~~ (removed with Settings; the Output and Input panels keep devices, app levels, the microphone's noise filter, and EasyEffects/WirePlumber fixes; pavucontrol stays removed)

## S17 · ~~Settings: Network page~~

- [x] ~~Saved and hidden networks, wired, addresses and a DNS choice per network~~ (dropped 2026-12-08: removed with Settings; the Wi-Fi panel keeps live speed and Disconnect)

## S18 · ~~Settings: Bluetooth page~~

- [x] ~~Paired devices (forget, rename, connect automatically) and pairing~~ (dropped 2026-12-08: removed with Settings; the Bluetooth panel keeps quick pairing and connection)

## S19 · ~~Settings: Power page~~

- [x] ~~Power page, profiles per power source, lid and power button~~ (dropped 2026-12-08: removed with Settings; low battery notifications at 20%/10%/5% and the Battery panel's charge limit stay)

## S20 · ~~Settings: Input page~~

- [x] ~~Key repeat, touchpad, mouse speed and acceleration through a generated `settings.lua`~~ (dropped 2026-12-08: removed with Settings; input options stay in `input.lua` and `local.lua`)

## S21 · ~~Settings: About & updates page~~

- [x] ~~About page with hardware, system info and copy~~ (dropped 2026-12-08: removed with Settings)

## S22 · Polkit prompt

- [x] The UI host answers polkit natively via `CenterSheet` (`Polkit.qml` / `PolkitWindow.qml`) in Washi material, replacing `hyprpolkitagent` (Q89)
- [ ] Reviewed and checked with a real prompt

## Washi, Shoji & Ink (*Zen Organic*) Refactor

- [x] Bidirectional Light & Dark OKLCH palette interpreter (`palette-interpreter.py`), Washi/Shoji surface policy (`glass-policy.py`), and all 18 app consumers synced live across both polarities (`docs/DESIGN.md`)
- [x] Quiet Botanical Typography (`Lora`, `Be Vietnam Pro`, `Maple Mono`), Phosphor `light`/`duotone` UI icons, `Colloid` Light/Dark folder-matched desktop icons, and `Bibata-Modern` native Hyprcursor (`Classic` / `Ice`)
- [x] Hyprland squircle geometry, 1 px borders, haze blur, Zen Focus Veil, and Silk & Breath motion (`silkWindow`, `silkWorkspace`, `breathEase`)
- [x] Quickshell borderless Shoji bar with living centrepiece, Washi `CenterSheet` (Launcher, Key guide, Polkit), 4-ring System sheet, Ensō Calendar, Media/Lyrics, Gallery Wallpaper Picker, and Power overlay
- [x] Editorial `Lora` horizontal clock, polarity-adaptive veil, and 1 px Washi password pill mirrored across `hyprlock` and `sddm-wallust-sync`

## S23 · Docs and release

- [ ] GLOSSARY links, ADR-0004's title, ADR-0005 on completion, the theme's missing ADR 0006, the theme GLOSSARY's UI host (Q51, Q79)
- [ ] Commit e-mail: the user's commands for noreply and the history rewrite (Q81)
- [ ] Ready to publish: a whole-repo review, `./install --dry-run` and `--status` clean, nothing personal tracked (Q43)
- [ ] This roadmap removed, with README's line about it, and `polish-next` retired (Q78)
