# Roadmap

A polish pass over the whole desktop, done one session at a time in the order below. An item is ticked once it is verified on the machine; a dropped item stays, struck through, with the reason. The Q numbers point to the planning notes, which are kept outside the repo.

Decisions behind these items: `docs/adr/` for the repo, `theme/.config/theme/docs/adr/` for the theme (numbered separately).

## Not in this plan

- Night light (Q24), window switching and `Alt+Tab` (Q39), Plymouth, btrfs.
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

- [x] Launcher calculator: a maths expression answered in the first row (Q8, Q21, Q41)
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
