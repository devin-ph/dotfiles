# Sheets open from the bar; the keyboard path is the launcher

No key opens a sheet: a sheet opens only from its bar control, and the keyboard path to what a sheet does is the launcher (its modes and `>` commands). Surfaces that are not on the bar keep their own keys: the launcher and its modes, the wallpaper picker, the capture overlay, the Key guide and the drop-down terminal. One exception: the power overlay, opened from the bar's power control, also opens with `Super+Escape`. Keys that change a level or drive media (volume, brightness, playerctl, the Fn keys) are outside this rule.

Each surface has one obvious way in, and the key set stays small enough to remember: keys go only to what the bar does not offer, and the launcher reaches the rest by name. The power overlay is the exception because ending the session should not depend on the bar.

## Consequences

- A new key needs a surface that is not on the bar, or a change to this ADR. Anything a sheet can do from the keyboard (a performance profile, do not disturb) becomes a launcher `>` command instead.
- The launcher's log out, reboot and power off commands open the power overlay at that switch. They do not act directly, so hold to confirm still applies.
- _Amended 2026-12-02:_ the launcher has no commands any more (theme ADR-0010): its modes are apps, the clipboard history and emoji. What a sheet does is reached from its bar control only, and the power overlay's switches from the overlay itself (`Super+Escape`). The rule on keys is unchanged.
- _Amended 2026-12-03:_ the launcher also has a files mode, reached by typing `/` in apps, with no key of its own.
- _Amended 2026-12-05:_ the power button opens the power overlay too, by default; Settings' Power page may make it sleep, power off or do nothing instead. It is a button, not a key, so it stays out of the Key guide.
