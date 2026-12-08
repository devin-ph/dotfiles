# Refactor Progress — Washi, Shoji & Ink (Zen Organic)

> Temporary execution tracker paired with [`docs/REFACTOR-PLAN.md`](./REFACTOR-PLAN.md) and [`docs/DESIGN.md`](./DESIGN.md). Removed at Layer 7 cleanup.

## Layer Status

| Layer | Scope | Status | Gate | Notes |
|---|---|---|---|---|
| **Layer 0** | Baseline, Fonts & Assets Wiring | **Done** | Verified | Baseline committed (`010984e`); `Lora`, `Be Vietnam Pro`, `Maple Mono` verified via `fc-match`; `Colloid` (27 variants) & `Bibata-Modern-{Classic,Ice}` installed; `adw-gtk3` Light/Dark + `Wallust`/`Wallust-Light` installed; 92×2 Phosphor `light`/`duotone` icons fetched |
| **Layer 1** | Theme Core Pipeline | **Done** | Verified (0 violations) | Bidirectional OKLCH + Kozo warmth + mineral cap + `on_*` + `dark_*` + polarity Surface policy + Colloid/Bibata/GTK twins + 1.25s fade; verified on 7 isolated full builds + 50-wallpaper sweep |
| **Layer 2** | Hyprland Compositor | **Done** | Visual review approved (`luac` + live `hyprctl` PASS, 0 errors) | Squircle `15 / 3.3`, gaps `8/14`, `1px` border, Zen Focus Veil `dim_inactive 0.06`, shadow `22/24`, `haze` blur (`variant=10`, `iridescence=0.08`), silk bezier `silkWindow`/`silkWorkspace` + `breathEase`, `^q0-polkit$` rule |
| **Layer 3** | All 18 App Consumers (3a / 3b / 3c) | **Done** | Visual review approved (24/24 Light & Dark PASS, all 16 ANSI `>= 4.88:1`) | All 18 apps bidirectional Light/Dark (incl. Spotify `text` + 349-line Washi/Shoji Discord theme); calibrated Light translucency (`VEIL 0.72-0.77`, `WASHI 0.82-0.86`); Kitty `text_fg_override_threshold 4.5 ratio`; Zen `zen.view.window.scheme=2` |
| **Layer 4** | Quickshell Core Engine | **Done** | Verified (`qsb` + `qmllint` + live `qs ipc call theme inspect` PASS, 0 errors) | `Palette.js` (OKLab `blend()`, bidirectional `readableAccent()`), `Theme.qml` + `Spring.qml` (Silk & Breath, 3-role fonts, organic geometry, Restrained Ink), `ArtTone.qml`, `washi_grain.frag/.qsb`, `GlassSurface.qml`, `SymbolIcon.qml` (`light`+`duotone`) |
| **Layer 5** | Quickshell Primary Surfaces (5a / 5b) | **Done** | Visual review approved (0 `qmllint` errors + live `qs` loaded) | 6-band `cava` silk ribbon + adaptive duration-synced lyrics, shared `CenterSheet` (Calendar ↔ 2-col Option C Media steady `640px` for Spotify / `412px` single-col for active webplaying only, full-width quiet Up Next strip, instant player-switch `CoverArt`), System Option B (4 rings + Disk active I/O % + clean essential detail), Local Ink Bloom, Tactile Craft Control Centre (A-top + B-mid + rich Battery + no NightLight), zero panel Hints, interactive tactile OSD |
| **Layer 6** | Full-Screen Overlays & Polkit S22 | **In Progress** | Visual review | Launcher, Picker + BarPreview, Power, new Polkit prompt |
| **Layer 7** | Lock Screen, SDDM Login & Final Polish | Pending | Final review | `hyprlock`, `sddm-wallust-sync`, docs/screenshots, remove temp refactor docs |

## Layer 0 Checklist

### Completed (Repo Wiring)
- [x] `fontconfig/.config/fontconfig/fonts.conf` — ADR-0015 three-role aliases (`Lora`, `Be Vietnam Pro`, `Maple Mono`, `Noto Color Emoji` + fallbacks)
- [x] `fontconfig/packages` — added `maplemono-ttf`; documented user-local `Lora` & `Be Vietnam Pro` `.ttf` fonts
- [x] `theme/packages` — added `colloid-icon-theme` and `bibata-cursor-theme-bin`; updated `librsvg` note to Colloid
- [x] `theme/.config/theme/tools/install-gtk-theme` — extracts both `adw-gtk3` & `adw-gtk3-dark` from pinned `v6.5` tarball; installs `Wallust`/`Wallust-alt` & `Wallust-Light`/`Wallust-Light-alt`
- [x] `quickshell/.config/quickshell/scripts/fetch-icons.sh` — switched to `{light,duotone}` weights and added `shield-check`, `key`, `eye`, `eye-slash` (92 icons total)
- [x] `docs/REFACTOR-PROGRESS.md` — created progress tracker

### Completed (User Actions & Local Installs)
- [x] Baseline git commit (`010984e`)
- [x] `Colloid` (9 folder colours × Light/Dark/default) & `Bibata-Modern-{Classic,Ice}` installed in `~/.local/share/icons/`
- [x] `Lora`, `Be Vietnam Pro`, `Maple Mono` `.ttf` installed in `~/.local/share/fonts/` + `fc-cache -fv` (`fc-match serif/sans-serif/monospace` verified)
- [x] `install-gtk-theme` (`adw-gtk3`, `adw-gtk3-dark`, `Wallust`/`Wallust-alt`, `Wallust-Light`/`Wallust-Light-alt`) and `fetch-icons.sh` (92 × `light`/`duotone` SVGs) completed
