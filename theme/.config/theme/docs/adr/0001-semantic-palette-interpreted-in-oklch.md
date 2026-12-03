# Consumers only see a semantic palette, interpreted in OKLCH with hue-anchored status roles

Wallust's raw palette is never handed to a consumer; an interpreter turns it into roles whose readability pairs (on-roles, foreground on surfaces) are guaranteed by construction, so validators become regression checks instead of reasons to abort a theme request. Interpretation happens in OKLCH because sRGB/HSV mixing produced uneven lightness, and status roles are anchored to fixed hues (only tinted toward the accent) because picking them from the raw palette made `error` identical to `accent` and `warning` near-white whenever the wallpaper lacked those hues.

## Considered Options

- Keep picking status colours from the raw palette with fallbacks: rejected, the fallback *was* the accent.
- Hardcode status colours per consumer (what Waybar/Quickshell did): rejected, the same state looked different in every app.

Since ADR-0012 the interpreter's input is the wallpaper's hue families, not Wallust's palette.
