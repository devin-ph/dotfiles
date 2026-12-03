# The palette is built from the wallpaper's hue families, ranked by area, and Wallust is gone

The interpreter reads the wallpaper itself, as the screen shows it, and groups its pixels into hue families. Each family carries the share of the image it covers. Families are ranked by area × chroma. The first family is the seed: it becomes the accent and tints the grounds. The next families fill accent_alt, border_active, selection and extracted_1…6 at their own chroma. Status roles keep their anchored hues (ADR-0001). We did this because Wallust's palette carries no area, so the theme followed details instead of the picture. Picking the most chromatic of its colours turned a blue beach red. On the sword wallpaper, its `fastresize` extraction dropped a red that covers half the image and kept a green from 0.05% of the pixels. Its `check_contrast` also cost up to a third of the chroma, which the interpreter's own guarantees make redundant.

## Considered Options

On 2026-12-03 a prototype compared four rules on eleven of the user's wallpapers (A today, B one seed with a tonal ladder, C B with grounds tinted twice as strongly, D this). The user chose D by eye. B and C tie every role to the seed, which flattens wallpapers that really have two or three colours. Other Wallust backends (`wal`, `kmeans`) kept the red but still say nothing about area.

## Consequences

The grounds no longer follow the wallpaper's darkest colour: the background sits at L 0.19 in the seed's hue. A muted wallpaper with no family of chroma 0.04 takes its faint tint (from 0.015) as the seed, rather than going grey. A wallpaper with a single family gets tones of the seed: an analogous accent_alt, a darker border_active and a paler selection. Families are found by a greedy hue grouping, so two families about 25° apart can merge or split between near-identical images; the same file always gives the same palette.
