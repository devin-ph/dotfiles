# Washi & Shoji Veil materials and a borderless top bar replace dark glass islands

The desktop adopts two tactile, organic materials — high-opacity **Washi surfaces** with fine paper grain and soft ambient shadows for sheets, overlays and work windows, paired with translucent **Shoji veils** using diffused `haze` blur for the top bar, toasts, translucent windows and lock/login scrims — while replacing the three floating bar islands with one continuous, borderless **Shoji veil** strip carrying a **Living centrepiece** (time at rest, expanding softly for media and lyrics) and an organic **System pulse** on the left. Window corners move to continuous squircles with quiet 1 px borders, wide soft shadows, restrained ink harmony instead of per-module rainbow tones, and critically-damped motion without mechanical bounces or linear curves.

## Considered Options

- **Keep dark translucent glass and three floating bar islands**: rejected; crisp 1 px specular glass slabs, permanent monospace `%` hardware readouts, 2 px gradient borders and boxed floating islands felt mechanical and constructed rather than natural and poetic.
- **Pure opaque matte paper with zero transparency**: rejected; the user still values wallpaper atmosphere softly breathing through translucent windows and the bar, which `Shoji veil` preserves without looking harsh or glassy.
- **Asymmetric floating pebble islands or split top/bottom dock**: rejected; floating boxed shapes felt less natural along the top edge than one continuous borderless veil, and a bottom dock consumes vertical space on a 15-inch 1080p display.

## Consequences

- `glass-policy.py` evolves into a polarity-aware **Surface policy** balancing haze blur, subtle noise grain and separate Dark/Light translucency floors so light translucent surfaces never wash into muddy mid-grey over dark regions.
- `Bar.qml` and `BarPreview.qml` both move to the borderless **Shoji veil** layout, and `Palette.js` transitions colours in OKLab so Light↔Dark activations stay smooth instead of passing through dull grey.
- Desktop icons and UI host iconography shift toward softer forms (Phosphor `light` resting / `duotone` active, `Colloid` Light/Dark icons, and `Bibata-Modern` native Hyprcursor switching Classic/Ice by polarity).
