# One transition clock drives an activation; consumers change in phases, wallpaper first

An activation starts the wallpaper transition first and stamps its start time, duration and easing into the semantic palette output; animate-phase consumers interpolate along that clock, midpoint-phase consumers switch at once near the visual middle, and post-phase work (Kvantum, login screen, icons) runs after the transition and never blocks it. The updater deliberately waits between commits instead of finishing as fast as possible, because finishing fast made the bar change before the wallpaper moved and window borders change after it.

## Consequences

- Starting the wallpaper before committing any file means a failed wallpaper change needs no rollback.
- GTK4/libadwaita apps, Qt/Kvantum apps and Zen's chrome stylesheet are on-launch consumers: toolkit limits, not bugs. Do not try to force them live with restarts.
