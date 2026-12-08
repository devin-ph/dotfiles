# Refactor Execution Plan — Washi, Shoji & Ink (Zen Organic)

> Temporary working plan mirroring the approved implementation plan so a fresh session (or post-`/compact` coordinator) can execute Layer 0 → Layer 7 with zero context loss. Removed at Layer 7 cleanup.

Authoritative design spec: [`docs/DESIGN.md`](./DESIGN.md)
Glossaries: [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md), [`theme/.config/theme/GLOSSARY.md`](../theme/.config/theme/GLOSSARY.md), [`quickshell/.config/quickshell/GLOSSARY.md`](../quickshell/.config/quickshell/GLOSSARY.md)
ADRs: [`theme/.config/theme/docs/adr/0013`–`0015`](../theme/.config/theme/docs/adr/)

## Execution Rules (Anti-Dumb-Zone)

1. **Fresh subagent per layer (`invoke_subagent`, `TypeName: "self"`)**: Each layer runs in a clean context reading only `docs/DESIGN.md` + that layer's manifest. Split disjoint files into parallel micro-workers (Layer 3: 3a/3b/3c; Layer 5: 5a/5b).
2. **No silent installs & no new tarball downloaders**: Always print explicit `yay` / font / script / `sudo` commands with 1-line explanations and wait for user approval before installing external packages or assets.
3. **Gate cadence**: Auto-advance across clean backend checks (Layer 1); **STOP immediately** on any error, test failure, or missing asset; **PAUSE for user visual review** after **Layer 2**, **Layer 3**, **Layer 4+5**, **Layer 6**, and **Layer 7**.
4. **Locked visual specifics**: Horizontal `12 : 45` light-weight `Lora` clock on Lock/Login (zero ornamental rules/dividers); clean balanced pill workspaces (`radius = height / 2`, zero wobble); 4-Ring System Sheet; `Lora` + `Be Vietnam Pro` + `Maple Mono`; Kozo warmth (`~22%`) + mineral pigment (`C <= 0.135`); feathered *Ma* top bar; Karesansui touch ripples; dual-phase silk audio wave; Zen Focus Veil (`dim_inactive = true, dim_strength = 0.06`).
5. **Commit boundary per layer**: After each verified layer, record progress in `docs/REFACTOR-PROGRESS.md` and suggest/create a concise Conventional Commit.

## Layer Sequence & Gates

- **Layer 0 — Baseline, Fonts & Assets Wiring**: User baseline commits + user-approved installs (`yay -S --needed colloid-icon-theme bibata-cursor-theme-bin maplemono`, `Lora` & `Be Vietnam Pro` `.ttf` into `~/.local/share/fonts/`, run updated `install-gtk-theme` & `fetch-icons.sh`) + update `fontconfig/fonts.conf`, `fontconfig/packages`, `theme/packages`, `install-gtk-theme`, `fetch-icons.sh`, create `docs/REFACTOR-PROGRESS.md`.
- **Layer 1 — Theme Core Pipeline**: `palette-interpreter.py` (bidirectional OKLCH Light/Dark + Kozo warmth + mineral cap + full `on_*` + `dark_*` grounds for Tier C), `glass-policy.py` (polarity-aware surface policy), `theme-update` + `consumers.toml` (`fade` 1.25s ease-out, `color-scheme`, GTK light/dark twins, `Colloid`/`Colloid-Dark`, `Bibata-Modern-{Classic,Ice}`, polarity-aware SDDM staging). Gate: isolated `--output` builds on real Light & Dark wallpapers with 0 WCAG/deltaE violations.
- **Layer 2 — Hyprland Compositor (Visual Review Gate)**: `appearance.lua` (squircle `15 / 3.3`, gaps `8/14`, `1px` border, `dim_inactive 0.06`, soft shadow `22`, `haze` blur + noise), `animations.lua` (`silkWindow`, `silkWorkspace`, `breathEase`, zero `linear`), `theme.lua` + `hyprland-colors.lua`, `rules.lua` (`^q0-polkit$`), `environment.lua`. Gate: `luac -p` + live `hyprctl` check + user visual review.
- **Layer 3 — All 18 App Consumers (3 Parallel Workers + Visual Review Gate)**:
  - `3a`: Kitty (`Maple Mono`, veil alpha), Neovim (`vim.o.background`, lualine/highlights `on_*`), Yazi (`on_*`), Zathura (`on_*`), VSCodium (dual `Wallust Dark`/`Light` + `autoDetectColorScheme` + `Maple Mono`).
  - `3b`: GTK3/4 (`adw-gtk3` light/dark, `@media prefers-color-scheme` CSS vars, remove dark hardcodes), Kvantum (`lxqt-wallust.{svg,kvconfig}` tokenized), Zen (`zen-colors.css` + `api.js` Light opacity), fcitx5 (fix Light hairline).
  - `3c`: Spotify (`spotify-text.{ini,css}`) & Discord (`discord.theme.css`) wired to `dark_*` grounds + live wallpaper accent/tint.
  - Gate: `theme-update --output` full validator suite on Light & Dark + user visual review.
- **Layer 4 — Quickshell Core Engine**: `Palette.js` + `Theme.qml` (OKLab `blend()`, bidirectional `readableAccent()`, Restrained Ink Harmony, Silk & Breath springs, typography & geometry), `ArtTone.qml` (`onFallbackChanged`), `shaders/washi_grain.frag` + `.qsb`, `GlassSurface.qml` (Washi/Shoji + double-paper rim), `SymbolIcon.qml` (Phosphor `light` + `duotone`). Gate: `qsb` + `qmllint` + `qs ipc call theme inspect`.
- **Layer 5 — Quickshell Primary Surfaces (2 Disjoint Workers + Visual Review Gate)**:
  - `5a`: `Bar.qml` (Borderless Shoji Top Veil + *Ma* fade), `WorkspaceIndicator.qml` (clean full-pill), `Telemetry.qml` (4-stem System pulse), `ClockDisplay.qml` + `MediaButton.qml` (Living centrepiece + dual-phase silk wave), `SystemPopup.qml` + `MetricPage.qml` (4-Ring Organic Overview + single detail spline card), `CalendarPopup.qml` (`Lora` hero + *Ensō* today ring).
  - `5b`: `PopupSheet.qml`, `RightSheet.qml`, `ControlCluster.qml`, `Card.qml`, `SwitchTile.qml` (Karesansui ripple), `LevelSlider.qml` (dewdrop tip), `MediaDeck.qml` & `LyricsView.qml` (`Lora` lyrics), `NotificationCenter.qml`, `NotificationCard.qml`, `OsdCard.qml`, `KeyGuideView.qml`, `CaptureWindow.qml`, `AnnotatorView.qml`.
  - Gate: `qmllint` + live IPC inspect + user visual review.
- **Layer 6 — Full-Screen Overlays & Polkit S22 (Visual Review Gate)**: `LauncherView.qml`/`SearchField.qml` (800px Washi notebook, unboxed ruled search, 5-col Apps, watercolor wash + ripple, borderless Clipboard), `PickerView.qml`/`BarPreview.qml` (Borderless BarPreview + floating Gallery Ribbon + granulation drops + ☀/☾ + type-to-filter), `PowerView.qml` (clean `Lora` farewell + radial veil), NEW `Polkit.qml`/`PolkitWindow.qml` (`Quickshell.Services.Polkit`, retiring `hyprpolkitagent`). Gate: `qmllint` + live `pkexec true` + user visual review.
- **Layer 7 — Lock Screen, SDDM Login Screen & Final Polish (Final Gate)**: `hyprlock.conf` & `hyprlock-colors.conf` (horizontal `12 : 45` `Lora`, radial aperture veil, 1px quiet pill, `breathEase`), `sddm-wallust-sync/{sddm-theme/Main.qml,theme.conf,wallust-sddm-sync}` (verified via `./preview` on Light & Dark before asking user to run `sudo ./install`), update `README.md`, `ROADMAP.md`, screenshots, remove `docs/REFACTOR-PLAN.md` & `docs/REFACTOR-PROGRESS.md`, verify `./install --dry-run` & `--status`.
