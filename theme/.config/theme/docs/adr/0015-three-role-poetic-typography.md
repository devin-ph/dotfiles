# Three-role quiet botanical typography: Lora, Be Vietnam Pro and Maple Mono

The desktop uses three complementary typefaces with complete Vietnamese diacritic support, balanced for daily productivity: **`Be Vietnam Pro`** (warm, upright Humanist Sans) for all everyday interface chrome (bar, sheets, launcher, files, GTK, Qt, Zen and VSCodium chrome), **`Maple Mono`** (soft Organic Mono) for terminals, code and numeric readouts, and **`Lora`** (grounded Editorial Serif) strictly for calm, low-frequency display moments (lock and login clocks, power-overlay farewells, calendar hero dates and synced lyrics). High-frequency working surfaces avoid ornamental serif or italic styling so scanning stays effortless. Fontconfig maps generic `serif`, `sans-serif` and `monospace` aliases to these faces (with `Noto Serif`, `Inter`, `JetBrains Mono`, `Noto` CJK and `Noto Color Emoji` fallbacks).

## Considered Options

- **One typeface pair: Inter and JetBrains Mono everywhere (dropped ADR-0009)**: we used Inter + Inter Display + JetBrains Mono to eliminate font drift across toolkits, and dropped it because uniform neo-grotesque bold figures on the lock screen, lyrics and farewells felt overly clinical against the Washi & Shoji aesthetic.
- **High-contrast or ornamental serif (`Cormorant Garamond`, `Newsreader`) across metadata and bar labels**: rejected as default because decorative serifs and italics across active chrome feel overly stylised and hurt fast scanning during work; both remain available as live comparison presets on the visual board.
- **All-sans soft typography without any serif**: rejected; keeping a calm, sturdy serif (`Lora`) strictly on non-working display surfaces delivers organic warmth without ever interfering with productivity.

## Consequences

- `fontconfig/fonts.conf` adds an explicit `serif` binding alongside `sans-serif`, `monospace` and `emoji`, and `Theme.qml`, `hyprlock.conf` and `sddm-wallust-sync/sddm-theme/Main.qml` all name the same three roles.
- Non-official fonts (`Lora`, `Be Vietnam Pro`, `Maple Mono`) are provisioned through the theme/fontconfig install flow (AUR or pinned release assets) with installed system fallbacks (`Noto Serif`, `Inter`, `JetBrains Mono`) always configured in fontconfig.
