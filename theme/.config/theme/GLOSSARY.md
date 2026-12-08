# Desktop Theme System

The system that derives one coherent look for the whole Hyprland desktop from the current wallpaper, and carries every themed surface from the old look to the new one as a single, seamless change.

## Language

### Colour

**Wallpaper**:
The image the user has chosen as the desktop background; the sole input from which a **Semantic palette** and its **Polarity** are derived.
_Avoid_: background (that word is a role), image

**Polarity**:
Whether a **Semantic palette** is light or dark, derived solely from the **Wallpaper**'s perceptual brightness.
_Avoid_: mode (that belongs to the launcher), colour scheme, theme variant

**Hue family**:
The wallpaper's pixels of one hue, with the share of the image they cover. Families, ranked by area × chroma, are all that is read from the wallpaper; never shown to a consumer.
_Avoid_: raw palette, wallust colours, colour16, dominant colour

**Seed**:
The first-ranked hue family: the accent, and the hue the background and foreground roles lean toward.
_Avoid_: source colour, main colour, primary

**Semantic palette**:
The complete set of **Roles** derived from one **Wallpaper**'s **Hue families** and **Polarity**, with its readability guarantees already met.
_Avoid_: theme, colorscheme, colours

**Role**:
A named colour with a single meaning in the semantic palette, such as `background`, `surface`, `accent`, `selection` or `error`.
_Avoid_: token, variable, colour slot

**On-role**:
The role meant for content drawn on top of another role, such as `on_accent` or `on_selection`, chosen so that pairing is always readable.
_Avoid_: foreground-of, text colour, contrast colour

**Status role**:
A role that carries state rather than identity (`error`, `warning`, `success`, `info`). Its hue is anchored to the meaning and only tinted by the wallpaper, so a status never looks like the accent.
_Avoid_: state colour, alert colour

**Surface policy**:
The translucency, haze blur and paper-grain levels derived alongside the **Semantic palette** and **Polarity** for **Washi surfaces** and **Shoji veils**.
_Avoid_: opacity settings, transparency, glass policy

### Change

**Theme request**:
One ask to apply a wallpaper and its derived theme to the desktop.
_Avoid_: update, run, job

**Superseded request**:
A theme request that a newer theme request replaced before it became visible. It is dropped, never applied.
_Avoid_: cancelled, stale

**Preview**:
A fully built and validated theme for a wallpaper that is never shown on the desktop.
_Avoid_: dry run, test build

**Activation**:
The moment a built theme becomes the desktop's visible theme, from the start of the wallpaper transition to the last consumer changing.
_Avoid_: apply, deploy, reload

**Transition clock**:
The shared start time, duration and easing curve of one activation. Every animating consumer follows it.
_Avoid_: animation timer, fade

**Phase**:
When a consumer changes during an activation: **animate** (interpolates along the transition clock), **midpoint** (switches at once near the visual middle), **post** (slow work after the transition), **on-launch** (picks up the theme the next time it starts).
_Avoid_: stage, step, priority

**Rollback**:
Returning every consumer to the previous theme when an activation cannot complete.
_Avoid_: undo, revert

**Generation**:
An immutable, published copy of the theme for a consumer that must not change under a running reader (Kvantum, the login screen).
_Avoid_: version, snapshot (that word means a backup)

### Desktop

**Consumer**:
Any application or surface that displays the **Semantic palette**, declared once with its **Phase** and how it is told to change.
_Avoid_: target, app, client, integration

**Fixed-dark consumer**:
A **Consumer** whose own toolkit cannot render a stable light interface (Spotify, Discord), so it stays dark while still taking its accent and tint from the **Semantic palette**.
_Avoid_: dark-only app, unsupported consumer, exception

**UI host**:
The single shell process (Quickshell) that draws the bar, OSD, notifications, launcher, wallpaper picker, control centre, capture tools and polkit prompt, so they share one **Semantic palette**, **Polarity** and animation engine.
_Avoid_: bar, shell, widgets

**Washi surface**:
A tactile, high-opacity matte panel with fine paper grain and soft ambient shadow used for sheets, cards, overlays and work surfaces, following the **Semantic palette** and **Surface policy**.
_Avoid_: glass surface, island, card, popup background

**Shoji veil**:
A softly translucent, hazy panel that lets the **Wallpaper**'s diffused light breathe through without hard edges, used for the bar, toasts, ambient cover and airy overlays.
_Avoid_: frosted glass, glass surface, transparent bar

**Login screen**:
The greeter shown before the session starts (SDDM). It mirrors the **Lock screen** and shows the last activated **Wallpaper**, **Polarity** and **Semantic palette**.
_Avoid_: greeter theme, display manager

**Lock screen**:
The screen that hides the running session (hyprlock). Deliberately not part of the UI host.
_Avoid_: lockscreen widget, session lock UI
