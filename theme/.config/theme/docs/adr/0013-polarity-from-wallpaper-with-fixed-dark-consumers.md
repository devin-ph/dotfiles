# Polarity follows the wallpaper alone, with fixed-dark exceptions for dark-only toolkits

Each wallpaper determines its own **Polarity** (`light` or `dark`) from its perceptual brightness in OKLCH, with no separate manual toggle or time-of-day override: picking a bright or dark wallpaper is already the user's choice, and the wallpaper picker previews the resulting polarity live before activation. Every consumer whose toolkit supports stable light rendering (16 of 18 apps, including Quickshell, Hyprland, GTK, Qt/Kvantum, Papirus/desktop icons, Zen, kitty, Neovim, VSCodium, Yazi, Zathura, fcitx5, Hyprlock and SDDM) switches polarity together. Spotify (Spicetify) and Discord (BetterDiscord) remain **Fixed-dark consumers**: they keep a calm dark ground while still taking their accent and tint from the semantic palette.

## Considered Options

- **Always dark (dropped ADR-0002)**: we did this first so bright wallpapers had their background lightness capped rather than flipping to light, and dropped it because the desktop moved toward a lighter, organic paper aesthetic where bright wallpapers should breathe in light polarity.
- **Circadian auto-override and manual toggle**: rejected; adding a sunset-to-sunrise dark override or a control-centre polarity switch breaks the invariant that the wallpaper is the sole input and adds hidden state the user did not want.
- **Force light CSS onto Spotify and Discord**: rejected after auditing both; Spotify ships no light mode (hundreds of hardcoded `.encore-dark-theme` colours and dark-only blend modes) and `TranslucencePlus` hardcodes `.theme-dark` across nearly seven thousand lines on top of Discord's hashed-class churn, so forcing light polarity would cause recurring contrast failures.

## Consequences

- `palette-interpreter.py` derives both light and dark OKLCH tonal ramps with bidirectional contrast guarantees, and adds missing on-roles (`on_warning`, `on_success`, `on_accent_alt`) so light consumers never place near-white backgrounds as text on mid-tone fills.
- `theme-update` manages the desktop `org.gnome.desktop.interface color-scheme` portal key alongside theme files so GTK4/libadwaita, Zen and VSCodium's dual-theme setup switch cleanly.
- Lock and login screens apply a soft polarity-aware wash/scrim behind their typography so dark display text stays legible over any wallpaper or screenshot in light polarity.

## Update (Layer 3 Visual Review)

During Layer 3 visual review, Spotify and Discord were upgraded from fixed-dark exceptions to **full bidirectional Light & Dark polarity**, bringing all 18 desktop consumers into polarity parity:

- **Spotify (Spicetify)**: `spotify-text.ini` and `spotify-text.css` now bind live polarity tokens (`${background}`, `${surface}`, `${foreground}`, `${accent}`, `${on_accent}`, etc.), remove dark-only blend modes (`mix-blend-mode: difference`, `background-blend-mode: color-dodge`), and override Spotify's `.encore-dark-theme`, `.encore-base-set`, `.encore-inverted-light-set`, and `.encore-bright-accent-set` custom properties so text, icons, controls, modals, and lyrics hold `>= 4.5:1` contrast in both Light and Dark.
- **Discord (BetterDiscord)**: the ~7,000-line dark-only vendored `TranslucencePlus` stylesheet was replaced with a self-contained ~350-line native-variable Washi & Shoji theme (`discord.theme.css`) targeting both classic and modern Discord semantic tokens across `.theme-dark`/`.theme-light`/`.theme-darker`/`.theme-midnight`, with single-plane Shoji translucency (`VEIL_ALPHA`) and elevated Washi surfaces (`WASHI_ALPHA`).
- `palette-interpreter.py` continues emitting `dark_*` tokens for backwards compatibility and Hue-accurate folder matching (`dark_accent`).
