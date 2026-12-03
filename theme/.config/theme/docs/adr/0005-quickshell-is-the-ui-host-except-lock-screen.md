# Quickshell is the single UI host; the lock screen stays hyprlock

Bar, OSD, notifications/control centre, launcher, wallpaper picker and audio mixer move into Quickshell so they share one palette, one animation engine and one transition clock, replacing Waybar, SwayNC, Rofi and the themed pavucontrol. The lock screen is the explicit exception: it is security-critical, hyprlock is mature, and a shell crash must never be able to weaken it; it only follows the semantic palette and glass policy.

## Consequences

- Each replaced app is removed only after its Quickshell replacement is verified. pavucontrol stays installed as a fallback for the mixer.
- _Amended 2026-11-22:_ Rofi is no longer installed. When the UI host is down, `ui-host-toggle` starts it and sends a notification if it cannot, so no second launcher is kept.
- _Amended 2026-12-01:_ the mixer is now the control centre's Output and Input panels, and notifications have their own sheet beside the control centre (repo `docs/adr/0008`). pavucontrol stays as those panels' full tool.
- _Amended 2026-12-02:_ `Super+Tab` asks the UI host to lock (`ui-host-lock`), so its layers leave the screen before hyprlock screenshots it. hyprlock is still what locks; when the UI host does not answer within a second, `ui-host-lock` runs hyprlock itself.
- _Amended 2026-12-03:_ Settings' Sound page replaces pavucontrol, which is no longer needed; the Output and Input panels' Sound settings… opens it (repo `docs/adr/0009`).
