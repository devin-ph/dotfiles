# Design Vision & System Specification

> **North Star — *Washi, Shoji & Ink (Quiet Botanical)***
> A calm, tactile, productivity-first desktop inspired by handmade kozo paper, diffused light through a shoji screen, and mineral ink settling on fibre — warm and organic without ever becoming ornamental, floral, or slow to scan. Every surface, colour, typeface and motion flows from one source: the **Wallpaper** you chose.

This document is the authoritative design reference for refactoring [`dotfiles`](../README.md) and [`sddm-wallust-sync`](../../sddm-wallust-sync). Domain terminology follows [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md), [`theme/GLOSSARY.md`](../theme/.config/theme/GLOSSARY.md) and [`quickshell/GLOSSARY.md`](../quickshell/.config/quickshell/GLOSSARY.md); architectural trade-offs live in [`theme/docs/adr/0013`–`0015`](../theme/.config/theme/docs/adr/).

---

## 1. Scope & Core Principles

### Scope
- **Included**: Full visual circuit across **Login screen** (`sddm-wallust-sync`) → **Lock screen** (`hyprlock`) → **Compositor** (`hypr`) → **UI host** (`quickshell`, including **Polkit prompt** S22) → **Theme pipeline & 18 app consumers**.
- **Excluded**: `rEFInd` boot manager (`refind-meridian`), Quickshell Settings app (permanently dropped), and machine-specific hardware workarounds (`docs/adr/0002`).

### Five Design Principles
1. **Organic over Mechanical**: Continuous squircle curvature, diffused shadows, fine paper grain and breath-paced critically-damped motion replace sharp corners, heavy borders, neon highlights and abrupt springs.
2. **Wallpaper as Sole Source of Truth**: One image determines hue families, **Semantic palette**, **Surface policy** and **Polarity** (`light` or `dark`). No hidden polarity toggles or circadian state machines ([ADR-0013](../theme/.config/theme/docs/adr/0013-polarity-from-wallpaper-with-fixed-dark-consumers.md)).
3. **Washi & Shoji Material Honesty**: Work surfaces behave like high-opacity tactile matte paper (**Washi surface**); floating chrome and translucent windows behave like softly hazy translucent screens (**Shoji veil**) letting wallpaper light breathe through without turning muddy.
4. **Restrained Ink Harmony**: Controls rest in calm neutral ink. Colour is earned — reserved for **On**, **Selected**, **Media** cover art (**ArtTone**) and **Status roles**.
5. **Living yet Uncluttered HUD**: Rich, responsive presence on screen (live audio waves, lyrics, workspace pebbles, organic **System pulse**) without permanent monospace telemetry readouts.

---

## 2. Polarity & Bidirectional OKLCH Colour System

### 2.1 Polarity Detection (`palette-interpreter.py`)
From the 16:9 cover-cropped `320×180` sample in OKLCH:

```text
brightness = 0.5 × mean(L) + 0.5 × median(L)
polarity   = "light" if brightness >= 0.54 else "dark"
```

- Combining weighted mean and weighted median prevents a small bright highlight in a night scene from triggering Light, and prevents dark foreground silhouettes in a bright sky/painting from forcing Dark.
- Calibrated against the user's wallpaper collection (`~40%` daytime/misty paintings score `0.55–0.91`, overcast/twilight/night scenes score `0.27–0.49`).

### 2.2 Tonal Ramps (Quiet Botanical Kozo Paper & Mineral Ink)
Hue families remain extracted and ranked by `share × min(1, C / 0.16)` ([ADR-0012](../theme/.config/theme/docs/adr/0012-palette-from-hue-families-ranked-by-area.md)). To keep long coding/reading sessions easy on the eyes without sacrificing wallpaper fidelity:
- **Unbleached Kozo Paper Warmth**: Every ground (`background`, `background_alt`, `surface`, `surface_alt`) blends `~22%` in OKLab toward a subtle natural-fibre anchor (`L = 0.956, C = 0.011, h = 82°` in Light; `L = 0.21, C = 0.010, h = 68°` in Dark), removing cold plastic grey while keeping the wallpaper's hue unmistakable.
- **Mineral Pigment Tempering**: Accent chroma is gently tempered (`C ≤ 0.135`) so accents read like grounded mineral/botanical pigments rather than harsh LED neon.

Only ground construction, emphasis direction and contrast solving become polarity-aware:

| Role | Dark Polarity (*Sumi Washi*) | Light Polarity (*Ivory Washi*) | Notes |
|---|---|---|---|
| `background` | `L = 0.19`, `C ≤ 0.015` | `L = 0.955`, `C ≤ 0.014` | Achromatic light seed gets subtle warm paper tint (`h = 85°`, `C = 0.005`) |
| `background_alt` | `L = 0.22` | `L = 0.925` | Recessed area / secondary pane |
| `surface` | `L = 0.255` | `L = 0.975` | Elevated card / sheet layer (lighter on light paper) |
| `surface_alt` | `L = 0.29` | `L = 0.905` | Interactive well / pressed card |
| `foreground` | `L = 0.92`, `C ≤ 0.012` | `L = 0.23`, `C ≤ 0.016` | Guaranteed `≥ 4.5:1` on every ground |
| `foreground_bright` | `L = 0.965` | `L = 0.15` | Emphasis ink (brighter in dark, deeper in light) |
| `foreground_muted` | `mix(fg, bg, 0.36)` lifted `≥ 4.5:1` | `mix(fg, bg, 0.40)` darkened `≥ 4.5:1` | Supporting labels & metadata |
| `accent` / `accent_alt` | `L` lifted `≥ 4.5:1` on `bg`/`bg_alt` | `L` darkened `≥ 4.5:1` on `bg`/`bg_alt` | Preserves hue & sRGB-feasible chroma |
| `*_bright` | `L + 0.07` (`≤ 0.94`) | `L - 0.07` (`≥ 0.22`) | Always moves toward higher contrast |
| `selection` | `L = 0.66`, `≥ 3.0:1` on `bg` | `L = 0.56`, `≥ 3.0:1` on `bg` | Used as soft wash (`12–20%` alpha) or solid fill with `on_selection` |
| `border` | `L = 0.40`, `C ≤ 0.035` | `L = 0.76`, `C ≤ 0.030` | Applied at low alpha (`0.14–0.28`), never hard lines |
| `shadow` | `L = 0.05`, `C ≤ 0.015` | `L = 0.28`, `C ≤ 0.025` | Warm tinted shadow, low alpha in light (`~0.16`) |
| Status (`error 25°`, `warning 80°`, `success 145°`, `info 235°`) | Target `L = 0.73`, `C ∈ [0.11, 0.14]` | Target `L = 0.48`, `C ∈ [0.10, 0.15]` | Pulled up to `±12°` toward seed, `OKLab ΔE ≥ 0.08` from `accent`, `≥ 4.5:1` |
| On-roles | `on_accent`, `on_accent_alt`, `on_selection`, `on_error`, `on_warning`, `on_success`, `on_info` | Same full set | Guaranteed `≥ 4.5:1` on every coloured fill in both polarities |

### 2.3 Restrained Ink Harmony (UI Host)
- **Resting controls**: neutral ink (`foreground` / `foreground_muted`). No per-module rainbow tones on the **Bar**.
- **Active / Selected controls**: primary `accent` (and secondary `accent_alt` for subtle badges/accents) as a soft ink wash (`12–16%` alpha) + `duotone` icon.
- **Media exception**: **Living centrepiece** audio wave and **Media sheet** keep **ArtTone** extracted from album art, dynamically matched to the current **Polarity**'s lightness (`onFallbackChanged` re-triggers `ArtTone.pick()`).
- **Status roles**: strictly reserved for warnings, errors, recording indicator and charging/critical severity.
- **OKLab colour interpolation**: `Palette.blend()` interpolates in OKLab `(L, a, b)` rather than linear sRGB so Light↔Dark transitions glide smoothly through warm paper tones without muddy mid-grey flashes.

---

## 3. Materials, Geometry & Surface Policy

### 3.1 Two Tactile Materials (`surface-policy.py`)
| Parameter | Dark Polarity | Light Polarity | Applied To |
|---|---|---|---|
| **Washi surface** opacity (`WASHI_ALPHA`) | `0.88–0.92` | `0.82–0.86` | Sheets, Launcher, Key guide, Polkit prompt, Cards, Picker dialog |
| **Shoji veil** opacity (`VEIL_ALPHA`) | `0.78–0.83` | `0.72–0.77` | Top Bar, Toasts, OSD, Kitty, Yazi, Zen chrome, Picker ribbon |
| Paper grain (`GRAIN_OPACITY`) | `0.028` subtle warm fibre | `0.035` fine washi fibre | Qt6 `.frag.qsb` procedural noise shader on Washi/Shoji surfaces |
| Hyprland blur | `variant = haze`, `size = 5–7`, `passes = 3`, `noise = 0.018` | `variant = haze`, `size = 6–8`, `passes = 3`, `noise = 0.016` | Diffuses wallpaper evenly like light through rice paper |
| Surface hairline | **Removed** (no 1 px white top specular line) | **Removed** | Replaced by `1 px` soft tinted edge (`border` at `16–24%` alpha) and a whisper-subtle (`~4.5%`) diffused natural-light wash from the top corner of **Washi surfaces** |
| Shadow opacity | `0.42` (`range 22`, `offset y +4`) | `0.16` (`range 24`, `offset y +4`) | Soft layered-paper depth |
| Lock/Login/Power veil (`SCRIM_ALPHA`) | `0.36` deep ink haze | `0.44` warm paper wash | Guarantees serif clock legibility over any wallpaper/screenshot |

### 3.2 Organic Geometry Tokens
- **Hyprland windows (`appearance.lua`)**:
  - `rounding = 15`, `rounding_power = 3.3` (continuous superellipse / squircle).
  - `gaps_in = 8`, `gaps_out = 14`.
  - `border_size = 1` (replaces `2 px` 45° gradient): active border = subtle `border_active` (`~45%` alpha), inactive border = `border` (`~14%` alpha).
  - `dim_inactive = true`, `dim_strength = 0.06` (**Zen Focus Veil**: unfocused windows settle gently into quiet stillness without turning dark).
  - `shadow`: `enabled = true`, `range = 22`, `render_power = 3`, `offset = { 0, 4 }`, soft polarity-scaled alpha.
- **Quickshell (`Theme.qml`)**:
  - `barHeight = 40`, `sheetWidth = 412`, `inset = 20`, `sectionGap = 16`, `headerGap = 14`, `gap = 10`, `tightGap = 6`.
  - Radii (visually harmonised with squircle curvature): `sheetRadius = 18`, `cardRadius = 12`, `controlRadius = 10`, `markRadius = 6`, `windowRadius = 15`.
  - **Double-Paper Optical Rim**: Washi surfaces combine a whisper-soft inner warm paper rim (`1 px` top sheen) with feathered hue-tinted ambient shadow, and zero background floral/leaf graphics or decorative rules.
  - Cards inside sheets drop repeating `1 px` borders in favour of a quiet tonal step (`surface` on `background`) and delicate `1 px` ink dividers (`foreground` at `6%` alpha).

---

## 4. Motion & Transition Choreography — *Silk & Breath*

Every curve in the desktop is critically or gently damped — zero rubbery bounces, zero rigid `linear` ramps.

### 4.1 Quickshell Springs (`Spring.qml`, unit mass)
| Spring | Stiffness `k` | Damping `c` | Damping Ratio `ζ` | Purpose |
|---|---:|---:|---:|---|
| `glide` | `210` | `29` | `1.00` | Sheet resize, workspace pebble bloom, centrepiece expansion, slider settle, page push |
| `bloom` | `240` | `29` | `0.94` | Sheet, Launcher, Polkit & Picker ribbon entrances |
| `reveal` | `170` | `26` | `1.00` | Toggles, ink-wash reveals, hover settles |
| `press` | `420` | `41` | `1.00` | Tactile ceramic depress (`scale 0.975`) |
| `morph` | `280` | `33` | `0.99` | Play/pause & glyph transitions |

*(Removed: `bounce {k:520, c:13}`.)*

### 4.2 Hyprland & Wallpaper Choreography (`animations.lua`, `theme-update`)
- `silkWindow`: spring `mass = 1, stiffness = 200, dampening = 28` → `windows`, `windowsIn` (`popin 93%`), `windowsOut` (`popin 94%`, replacing `linear`).
- `silkWorkspace`: spring `mass = 1, stiffness = 340, dampening = 36` → `workspacesIn/Out` (`slide`, replacing abrupt `stiffness = 700`).
- `breathEase`: cubic-bezier `(0.22, 1.0, 0.36, 1.0)` → `layersIn/Out`, `fadeIn/Out`, `hyprlock` fade & password reveal (zero `linear`).
- **Transition clock (`awww`)**: unified `--transition-type fade --transition-duration 1.25 --transition-bezier 0.22,1.0,0.36,1.0` (optional centered `grow` with the same ease-out curve), synced to OKLab colour interpolation in Quickshell and Zen.

---

## 5. Typography, Iconography & Organic Assets

### 5.1 Three-Role Quiet Botanical Typography ([ADR-0015](../theme/.config/theme/docs/adr/0015-three-role-poetic-typography.md))
All candidates support crisp Vietnamese diacritics (`fcitx5` + Unikey `VI`). **Productivity discipline**: high-frequency working chrome (Bar clock/date, Launcher, Control Centre, Files, Notifications, Terminal) stays strictly upright, crisp Sans & Mono for instant scanning — **Editorial Serif** is reserved exclusively for calm, low-frequency display moments (never ornamental italics on the bar or dense controls):

| Role | Primary Choice | Fallback (Installed) | Visual Board Alternatives | Used For |
|---|---|---|---|---|
| **Editorial Serif Display** | `Lora` (Regular/Medium, restrained) | `Noto Serif` / `Noto Serif Display` | `Newsreader` (A), `Cormorant Garamond` (B) | Lock/Login clocks, Power farewell, Calendar hero date, Lyrics |
| **Humanist Sans UI** | `Be Vietnam Pro` | `Inter` | `Plus Jakarta Sans` (A), `Inter` (B) | Bar, Sheets, Launcher, Files, GTK/Qt/Zen/VSCodium chrome |
| **Organic Mono** | `Maple Mono` | `JetBrains Mono` | `JetBrains Mono` (B) | Kitty, Neovim, VSCodium editor, numeric readouts, timestamps, file sizes |

### 5.2 Icons & Cursor
- **UI Host Icons (Phosphor v2.1.1)**:
  - Resting: **`light`** weight (delicate ink stroke).
  - **On / Selected**: **`duotone`** weight (fine outline + 20% ink-wash interior tint, rendered via `Image + MultiEffect` in `SymbolIcon.qml` to preserve dual-layer alpha).
- **Desktop / Application Icons**: **`Colloid`** (`Colloid` light + `Colloid-Dark`, squircle pebble geometry, folder colour synced to nearest **Seed** hue on wallpaper change, replacing geometric `Papirus`).
- **Cursor**: **`Bibata-Modern` native Hyprcursor** (crisp vector scaling at 144 Hz), switching **`Bibata-Modern-Classic`** (deep ink on Light polarity) ↔ **`Bibata-Modern-Ice`** (soft ivory on Dark polarity).
- **Sample Wallpapers**: Retain the 3 CC0 repo wallpapers (`lofoten-aurora`, `budapest-chain-bridge-night`, `wilderness-valley`) for repository portability; test extensively against real light/dark paintings and misty landscapes via the Visual Board.

---

## 6. Surface-by-Surface UI/UX Blueprint

### 6.1 Borderless Shoji Top Bar (`Bar.qml` & `BarPreview.qml`)
- **Structure**: Single continuous, edge-to-edge **Shoji veil** strip (`40 px` tall) flush at the top edge — zero floating boxes, using a **feathered mist bottom edge (*Ma*)** rather than a hard straight border line.
- **Left Zone**:
  - **Workspace indicator**: clean round dots and a balanced full-pill active capsule (`radius = height / 2`, zero irregular distortion) blooming smoothly on `springs.glide` with a faint ambient accent glow.
  - **System pulse**: four slender vertical ink stems reflecting CPU, GPU, MEM and DSK load without permanent `%` numbers; colour shifts only on `warning`/`critical` **Severity**; hovering shows exact figures in a **Hint** and clicking opens the **4-Ring System sheet**.
- **Living Centrepiece (Middle Zone)**:
  - *At rest*: crisp upright `HH : mm` (breathing colon) paired with a short locale date (`Tue 8`), clicking opens **Calendar sheet**.
  - *While media plays*: expands effortlessly along `springs.glide` into a graceful horizontal ribbon weaving a **dual-phase breathing silk wave** (in **ArtTone**) + current track title or single-line synced **Lyrics** right at centre stage; clicking the time opens Calendar, clicking the media phrase opens **Media sheet**.
- **Right Zone**:
  - Recording red dot + timer (only while recording), `VI`/`EN` **Input method** in calm typography, **Control cluster** (mic when active, audio, network, battery in Phosphor `light`), notification bell with subtle unread dot, and quiet power glyph.

### 6.2 Apps Launcher (`LauncherView.qml`)
- **Notebook Washi Sheet**: Centred `800 px` **Washi surface** (`sheetRadius: 18`) floating over a gentle translucent screen dim (`14–22%`).
- **Unboxed Ruled Search Field**: No heavy card frame around search — generous input text resting on a single hairline ink rule beneath, with the active **Mode** (`Apps`, `Files`, `Clipboard`, `Emoji`) set on the left as a soft paper stamp.
- **Ink-Wash Selection**: Replaces bright `1.35×` neon blur glow with a soft `12%` tinted ink wash, subtle `1.04×` elevation on `springs.bloom`, and only a faint warm halo behind app icons.
- **Four Cohesive Modes**:
  - *Apps*: airy **5-column** grid (`48 px` Colloid icons, generous padding).
  - *Files (`/`) *: clean editorial index rows — title ink left, muted directory path right.
  - *Clipboard (`Super+V`)*: 3-column borderless paper masonry cards separated by subtle tonal contrast and soft shadow.
  - *Emoji (`Super+.`)*: crisp grid headed by small italic **Editorial Serif** category titles.

### 6.3 Wallpaper Picker (`PickerView.qml`)
- **Full-Screen Gallery**: Selected wallpaper fills the screen with OKLab crossfade; top displays the live **Borderless Shoji Top Bar** (`BarPreview.qml`) recoloured to that wallpaper's **Semantic palette** and **Polarity** before applying.
- **Gallery Ribbon**: Compact floating **Shoji veil** tray along the bottom edge (rather than a full-width boxed slab). The focused thumbnail **elevates gently** (`scale 1.08`, `y -6 px`, soft shadow) instead of a rigid 2 px white box; neighbouring thumbnails quiet slightly.
- **Poetic Metadata & Type-to-Filter**: Replaces long filenames and rectangular swatch bars with **4–5 organic ink drops** showing the wallpaper's hue families + a delicate **☀ Light / ☾ Dark** polarity cue. The search field remains hidden until the user types or presses `/` so browsing feels like an exhibition.

### 6.4 Sheets, Polkit Prompt, OSD, Key Guide & Capture
- **Unified Washi Sheets (`412 px`, `inset 20 px`)**: Soft borderless tonal cards, Phosphor `light`/`duotone` glyphs, smooth pill sliders.
  - **Media & Lyrics**: **Ambient cover** breathing behind a **Shoji veil**; **Lyrics** set in **Editorial Serif** (`17–18 px`) with the active line in full ink and surrounding lines fading gently like diluted ink.
  - **Calendar**: Large **Editorial Serif** date hero above a spacious month grid, with today marked by a clean **Ensō ink ring** (`1.6 px` accent ring + soft `14%` tint wash) rather than a heavy solid disc.
  - **System**: Redesigned for instant, clutter-free legibility — a top row of **4 organic circular ring gauges** (`CPU · GPU · MEM · DSK`, thin rounded-cap arcs showing all 4 percentages at a single glance) paired with **one switchable detail card** below (device name, smooth cubic-spline ink history curve with soft wash fill, and 3 crisp readouts). Clicking any ring morphs the detail card without switching blind tabs.
  - **Control Centre & Notifications**: Preserve the proven Stack layout and per-app collapsible stacks, refined with borderless tonal cards, subtle **Karesansui still-water ink ripples** from the touch point on primary toggles/tiles, dewdrop slider tips, and softer switches.
- **Polkit Prompt (S22)**: Centred `400 px` **Washi surface** dialog with subtle Editorial Serif heading, app/action summary, single-line ruled password input and tactile action buttons.
- **OSD & Toasts**: Slim bottom-centre **Shoji veil** pill for volume/brightness/profile; top-right **Shoji veil** toast cards sliding aside smoothly around open sheets.
- **Key Guide & Capture/Annotator**: KeyCaps styled as subtle ceramic/paper keys (no harsh outline); Capture & Annotator pills adopt squircle geometry, `light`/`duotone` icons and `Silk & Breath` motion.

### 6.5 Lock Screen (Hyprlock), Login Screen (SDDM) & Power Overlay
- **Unified Editorial Display**: `hyprlock.conf` and `sddm-wallust-sync/sddm-theme/Main.qml` mirror one another verbatim — light-weight **Editorial Serif** clock (`Lora`, pure typography and negative space with **zero ornamental rules or floral motifs**) above the weekday & date. **Power overlay** uses the same clean Editorial Serif farewell above five quiet circular **Shoji veil** switches with a fine hold-to-confirm ink ring.
- **Polarity-Adaptive Radial Aperture Veil**: Replaces hardcoded `brightness = 0.82` darkening with a soft radial **Shoji veil** (slightly calmer behind centre typography, gently clearer toward the wallpaper edges; warm paper wash in Light, deep night veil in Dark) guaranteeing legible display typography over any wallpaper or active-window screenshot.
- **Organic Password Field**: Drops the heavy `3 px` outline in favour of a refined `1 px` soft-bordered **Washi** pill that rests quietly until hovered or typed into, revealing on `breathEase` with smoothly blooming password dots.

---

## 7. Consumer Parity Matrix (18 App Consumers)

| Tier | Consumers | Polarity Strategy & Key Changes |
|---|---|---|
| **A — Seamless Live** (6) | Hyprland, fcitx5, zathura, Yazi, Neovim, Keyboard RGB | Add `polarity` & `on_*` roles; lower Hyprland shadow alpha in Light; remove dark hairline in `fcitx5-panel.svg`; emit `vim.o.background = "${polarity}"` in Neovim. |
| **B — Full Parity after Wiring** (10) | Quickshell, kitty (+Starship/fzf/bat), VSCodium, GTK3/4/libadwaita, Desktop Icons (`Colloid`), Kvantum/LXQt portal, Zen Browser, Hyprlock, SDDM, Polkit (via Quickshell) | Bidirectional `readableAccent` + OKLab blend + `ArtTone` polarity refresh in Quickshell; dual VSCodium themes (`Wallust Dark`/`Light`) with `window.autoDetectColorScheme`; `adw-gtk3` light + GTK4 `@media (prefers-color-scheme)` CSS vars; manage `org.gnome.desktop.interface color-scheme` & `icon-theme` live; tokenize Kvantum SVG; higher Light veil opacity for Kitty & Zen; adaptive veil scrim for Hyprlock & SDDM. |
| **C — Bidirectional via Custom Theme Overrides** (2) | Spotify (Spicetify), Discord (BetterDiscord) | Upgraded during Layer 3 from fixed-dark so **all 18 consumers** follow bidirectional Light & Dark polarity ([ADR-0013 addendum](../theme/.config/theme/docs/adr/0013-polarity-from-wallpaper-with-fixed-dark-consumers.md)): polarity-aware Spicetify `text` tokens + full `.encore-dark-theme` overrides for Spotify, and a clean native-variable Washi/Shoji theme replacing `TranslucencePlus` for Discord. |

---

## 8. Interactive Visual Board & Next Phase

Open [`docs/visual-board/index.html`](./visual-board/index.html) in a browser to inspect and fine-tune every piece of this specification interactively before refactoring code:
- **Live Wallpaper & Polarity Engine**: Switch between built-in Light, Mid-tone and Dark scenes, or **drag & drop any wallpaper from `~/Pictures/Wallpapers/`** to run the exact bidirectional OKLCH interpreter in real time.
- **Live Calibration Controls**: Adjust the OKLCH Polarity threshold, Washi/Shoji opacity, haze blur and paper-grain intensity, switch the 3-level **Zen / Botanical Lab** (`Minimal` · `Quiet Botanical` · `Zen Organic` — zero background floral/leaf graphics; testing feathered *Ma* bar edge fade, double-paper optical rims, *Karesansui* still-water click ripples, dual-phase breathing silk audio wave, *Ensō* brush-ring today marker on Calendar, radial aperture Lock scrim, Zen Focus Veil on unfocused windows, and granulation-ring pigment drops), and compare **Font Presets C / A / B** side-by-side on Vietnamese & English text.
- **Interactive Surface Gallery**: Inspect and click through the **Borderless Shoji Top Bar + Living Centrepiece**, **Control Centre & Media/Lyrics Sheets**, **Notebook Launcher**, **Gallery Wallpaper Picker**, **Lock/Login Screen** (horizontal vs. stacked serif clock), and a live **Silk & Breath Spring Playground**.
