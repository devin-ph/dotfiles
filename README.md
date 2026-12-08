# dotfiles

An Arch Linux + Hyprland desktop built around **Washi, Shoji & Ink** (*Zen Organic*), where the whole system follows the wallpaper in both **Light** and **Dark** polarity. Pick a wallpaper and its OKLCH palette, polarity and Washi/Shoji surface policy are interpreted once, then pushed to every program that draws something: the compositor, the borderless Shoji bar, terminals, both editors, file manager, GTK and Qt apps, Colloid icons, Bibata cursor, Spotify, Discord, Zen, the input method, the PDF viewer, the lock screen, the login screen and the keyboard's backlight. All of them switch together, timed to the wallpaper's transition.

![The desktop with the Lofoten sample wallpaper](docs/screenshot.jpg)

The same desktop with each of the three sample wallpapers:

![The same windows under three wallpapers, each recoloured](docs/three-wallpapers.jpg)

## What's inside

Each top-level directory is one **config**: one program's settings, laid out like `$HOME`, plus the packages it needs. Removing a directory removes that program from the desktop.

| Config | What it is |
| --- | --- |
| `hypr` | Hyprland, written in Lua (squircle windows, quiet 1 px borders, haze blur, Zen Focus Veil); editorial Lora hyprlock and hypridle; gnome-keyring (secrets and the SSH agent, unlocked at login) and udiskie (USB drives mount as they are plugged in) |
| `quickshell` | The UI host: borderless Shoji bar with living centrepiece, notifications, shared `CenterSheet` launcher (apps and their actions, files, clipboard history with pins, emoji), native Polkit authentication prompt, Key guide, gallery wallpaper picker, OSD, control centre (Wi-Fi, Bluetooth, sound devices, brightness and night light, battery), 4-ring system sheet, media sheet with synced lyrics, screen capture with annotation, screen recording |
| `theme` | The bidirectional Light & Dark OKLCH theme pipeline (`theme-update`), Washi/Shoji surface policy, semantic templates for all 18 consumers, Colloid icon & Bibata-Modern cursor installers, sample wallpapers |
| `kitty`, `zsh`, `starship` | Terminal, shell (fzf's keys, zoxide), prompt |
| `nvim` | Neovim for text and configuration, with a wallust colour scheme; code goes to VSCodium (`docs/adr/0005`) |
| `vscodium` | VSCodium for code, in the theme's colours as they change (`theme/.config/theme/docs/adr/0011`); extensions are yours to install |
| `zathura` | PDFs, the default viewer |
| `yazi` | File manager, with its plugins |
| `zen` | Zen, the web browser, recoloured live by a receiver add-on (`theme/.config/theme/docs/adr/0007`) |
| `spotify` | Spotify through spicetify, recoloured live |
| `discord` | Discord with BetterDiscord, kept working across Discord updates by bd-class-sync (see Related) |
| `fontconfig` | Quiet Botanical typefaces: Lora for editorial display, Be Vietnam Pro for the interface, Maple Mono for monospace, Noto for emoji and additional scripts |
| `gtk`, `xdg` | GTK settings, portals, default applications (code in VSCodium, other text in Neovim) |
| `fcitx5` | Vietnamese input (Unikey); its candidate panel is the theme's glass |
| `pipewire` | A low-latency quantum override; Bluetooth headsets keep their music profile until their microphone is chosen as the input |
| `easyeffects` | The microphone's effects (a high-pass filter, noise removal, EQ, compressor, limiter), a preset loaded at every login; the filtered microphone is the default input, and nothing else goes through EasyEffects |
| `system` | Root's files, copied rather than linked and installed only by name: the login greeter on Wayland, a charge limit the shell may set, Timeshift snapshots, maintenance timers, service watchdogs off, a stable name for the integrated GPU, a boot-time re-probe that lets the NVIDIA GPU sleep |

`docs/DESIGN.md` is the Washi, Shoji & Ink visual specification. `GLOSSARY.md` defines the terms used here; `theme/.config/theme/GLOSSARY.md` and `quickshell/.config/quickshell/GLOSSARY.md` define the theme's and the UI host's, and `theme/.config/theme/docs/adr/` records why the theme works the way it does. `docs/adr/` records the decisions about the repo as a whole (numbered separately from the theme's), and `docs/ROADMAP.md` tracks the work in progress.

The media sheet's lyrics come from [LRCLIB](https://lrclib.net): for each new track the UI host sends it the title, artist, album and length, and keeps the answer in `~/.cache/quickshell/lyrics`.

## Install

On Arch, with an AUR helper (`paru` or `yay`) for the few AUR packages:

```sh
git clone https://github.com/devin-ph/dotfiles ~/dotfiles
cd ~/dotfiles
./install --dry-run    # shows every package, link and hook
./install              # every config but `system` (see below)
./install hypr kitty   # or only some configs
```

For each config, `install`:

1. installs the packages in its `packages` file (pacman first, the rest through the AUR helper);
2. links its files into `$HOME`, one symlink per file, so files a program writes next to its config never end up in the repo. A directory listed in the config's `link-dirs` is linked whole instead (quickshell reloads on changes there). Anything already in the way is moved to `~/.local/state/dotfiles/backup/<time>/`;
3. runs its `hook`, if it has one, for the steps that are not a symlink (the GTK theme, a first wallpaper, spicetify, seeding `local.lua`).

`install` needs root only for `pacman` and for the `system` config. The links point into the clone, so keep it where it is, or run `./install` again after moving it.

```sh
./install --status       # files a program has replaced with its own copy
./install --uninstall    # turn every link back into a plain copy of the file
```

### The system config

`system` holds files that root reads or runs, laid out like `/`. A link from `/etc` into a clone the user can write would let any of the user's programs change what root runs, so its hook copies the files instead (owner root, mode 644; see `docs/adr/0001`). A plain `./install` leaves it out:

```sh
./install system            # copy the files, then reload udev and systemd and enable the timers and services
./install --status system   # diff each copy in / against the repo (a plain --status does too, once installed)
```

An edit in the repo reaches `/` only when `./install system` runs again. It sets:

- **The login greeter** on Wayland, under weston, so the NVIDIA GPU sleeps once the session starts (`docs/adr/0003`).
- **`/dev/dri/igpu`**, a udev name for the integrated GPU's card that stays the same across boots, for Hyprland's `AQ_DRM_DEVICES` (`docs/adr/0003`).
- **A re-probe of the NVIDIA GPU** at boot, before the login screen: since Linux 7.3 the driver otherwise keeps it awake (`docs/adr/0003`). It does nothing once the driver enables runtime D3 by itself.
- **No service watchdogs.** This machine's suspend keeps the clock running, so on wake systemd would kill logind, udevd and journald for missing their pings (`docs/adr/0007`).
- **An optional charge limit.** A udev rule lets members of `wheel` change the battery's charge limit, and set the keyboard's colour. The *Charge limit* switch, in the Battery panel, stops charging at 80%; it is off by default (charge to 100%), and the shell applies the choice at every login, since the firmware forgets it at boot.
- **Maintenance**: `fstrim.timer`, and `paccache.timer` keeping two versions of each package.
- **Restore points** (`docs/adr/0004`): a Timeshift snapshot of `/` before every pacman upgrade (the newest 5 are kept) and every week (3 kept), without `/home` and the package cache. A systemd timer takes the weekly one, because Timeshift's own schedule needs cron, which stays disabled. Snapshots taken by hand are never pruned.

### Restoring the system

The snapshots are in `/timeshift/snapshots/<date>/`, on the root partition. Each one's `info.json` says why it was taken (`before upgrade: linux mesa …`). If the system still reaches a terminal, `sudo timeshift --restore` does everything below. Otherwise, boot the Arch ISO:

```sh
mount /dev/<root partition> /mnt      # only /: /boot is restored by hand below
S=/mnt/timeshift/snapshots/<date>
rsync -aAXH --checksum --delete --exclude-from=$S/exclude.list --exclude='/boot/*' \
    $S/localhost/ /mnt/
mount /dev/<boot partition> /mnt/boot
cp $S/localhost/boot/{vmlinuz-*,initramfs-*.img,*-ucode.img} /mnt/boot/
umount -R /mnt && reboot
```

The exclude list is the snapshot's own, so `--delete` leaves `/home`, the snapshots and the package cache alone. The snapshot also holds `/boot`, so the kernel copied back matches the modules just restored. The boot loader stays as it is.

The first Hyprland login activates one of the sample wallpapers, which themes everything. Run `./install hypr` once from inside that session, so `hypr/hook` can see your outputs (see below). `Super + Shift + W` picks a random wallpaper; put your own in `~/Pictures/Wallpapers`.

## Different hardware

Everything adapts to the machine it runs on, or does nothing where its hardware is missing. Only the last item needs a change by hand:

- **Outputs.** `monitor.lua` starts every output at its preferred mode. `hypr/hook` writes `~/.config/hypr/local.lua` once, with each output at its largest resolution and highest refresh rate. That file is yours and never in the repo: change modes, scale or layout there, and add anything else only this machine needs. It is loaded last, so it can override everything.
- **GPU.** On an NVIDIA-only machine `local.lua` gets the VA-API and GLX variables NVIDIA needs. On a hybrid laptop Hyprland drives only the integrated GPU, and OpenGL apps on Wayland load only Mesa's EGL, so the NVIDIA GPU can sleep; the outputs wired to it stay dark until you comment that block out (`docs/adr/0003`). It needs the system config's `/dev/dri/igpu`, and is skipped without it; since Linux 7.3 the GPU also sleeps only with that config's re-probe. If an NVIDIA GPU has no driver, the hook says so; it does not pick one for you.
- **The bar.** Battery, backlight and performance profiles hide when the machine has none; the GPU metric reads AMD, Intel or NVIDIA. Performance profiles go through `power-profiles-daemon` (`sudo systemctl enable --now power-profiles-daemon`; the quickshell hook reminds you).
- **The theme.** The wallpaper transition runs at the fastest output's refresh rate, and the login screen is rendered at the largest output's size.
- **Laptop parts.** The charge limit works on any battery whose driver offers one (`charge_control_end_threshold`: asus-wmi, thinkpad_acpi, dell-laptop and others). The keyboard's colour needs asus-wmi's `kbd_rgb_mode`, so it is ASUS-only. The OSD for the firmware's Fn keys shows only what the driver reports (the keyboard backlight's `brightness_hw_changed`, the platform profile), as asus-wmi does. Without these, each one does nothing.
- **Service watchdogs.** The system config turns them off for this machine, whose suspend keeps the clock running (`docs/adr/0007`). Elsewhere, delete `system/etc/systemd/system/service.d/10-no-watchdog.conf` before `./install system`.

## Related

- [sddm-wallust-sync](https://github.com/devin-ph/sddm-wallust-sync): the login screen half. `theme-update` stages each login screen; that repo's root-owned sync publishes it to SDDM.
- [refind-meridian](https://github.com/devin-ph/refind-meridian): Meridian, the rEFInd boot screen.
- [bd-class-sync](https://github.com/devin-ph/bd-class-sync): puts BetterDiscord back after each Discord update, and rewrites the Discord theme's class names when Discord renames them. The `discord` config clones and installs it.

## Keys

| Keys | Action |
| --- | --- |
| `Super + T` / `E` / `R` | Terminal / file manager / launcher |
| ``Super + ` `` | Drop-down terminal: shows or hides it over the open workspace |
| `Super + V` / `.` | Launcher on the clipboard history / emoji |
| `Super + W` / `Shift + W` | Wallpaper picker / random wallpaper |
| `Super + Q` / `F` / `Space` | Close / fullscreen / float (centred, 70%) |
| `Super + H J K L` | Focus; with `Shift` move, with `Ctrl` resize |
| `Super + 1…0` | Workspace; with `Shift` move the window there, with `Ctrl` move it silently |
| `Super + Tab` / `Escape` | Lock / power overlay |
| `Super + /` | Key guide: every bind, filtered as you type |
| `Print` / `Shift + Print` | Capture / record a region, window or screen; `Shift + Print` again stops the recording |

The bar's sheets have no keys: they open from the bar (`docs/adr/0006`). In the launcher, an app's actions are found by name ("zen private" finds Zen's New Private Window), when nothing matches the last row searches the web with Zen, and Backspace in the empty box goes back to apps. `/` typed first searches the files and folders in your home folder, leaving out hidden ones, what a git repo ignores and what `~/.config/fd/ignore` lists: Enter opens one in its default app, `Shift + Enter` shows a file in yazi. In the clipboard history, Enter copies an entry again, its pin keeps it at the top and past the 200-entry limit, and `Shift + Delete` removes it. In emoji, Enter types the emoji into the window you were in (with `wtype`; without it, the emoji is copied); emoji are listed in their default colour only, without skin tones.

The capture overlay's toolbar switches between capturing and recording. A recording has no sound unless the switches that slide out beside the toolbar turn on the system audio, the microphone or both, and is saved to `~/Videos/Recordings/` when it stops: from the red dot on the bar or `Shift + Print`. The keyboard backlight and performance profile keys (`Fn`) are handled by the firmware; the OSD shows what they changed.

## Credits

The sample wallpapers in `theme/Pictures/Wallpapers/` are CC0; see its `CREDITS.md`. Icons in the bar are [Phosphor](https://phosphoricons.com) (MIT, `quickshell/.config/quickshell/icons/phosphor/LICENSE`).
