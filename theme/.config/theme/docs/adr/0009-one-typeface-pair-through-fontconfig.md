# One typeface pair, Inter and JetBrains Mono, set through fontconfig

The desktop uses two typefaces: Inter for interface text and JetBrains Mono for monospace. Noto Color Emoji draws emoji and Noto is the fallback for CJK. Before this, Quickshell used Inter while GTK, the lock screen and the login screen used Noto Sans, so text changed face from one surface to the next. A fontconfig file makes the pair the defaults for `sans-serif`, `monospace` and `emoji`. Programs that ask for a generic family follow it with no setting of their own, including Qt apps and VSCodium's interface.

## Consequences

- Consumers that name a family themselves (GTK's settings, hyprlock, the login screen, kitty) name the same pair. Their sizes follow Quickshell's type scale, checked side by side in screenshots.
- A new consumer adds no font setting unless its toolkit ignores fontconfig.
- As in the UI host, Inter Display sets the large figures: the lock and login screens' clock, day and date.
- Interface text is the UI host's label size, 13 px (9.75 pt): GTK and the input method's candidate panel. GTK on Wayland reads its font from GSettings, not `settings.ini`, so `gtk/hook` copies it there.
