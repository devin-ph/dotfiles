# Idle dim/lock/screen-off is intentionally disabled; the session locks before sleep

Nothing happens when the session is idle: no dimming, no lock, no screen-off. The session locks only on demand and before sleep. This is the user's choice, not an oversight: do not add idle listeners as a "fix".

_Amended 2026-11-22:_ hypridle runs again, but only for its `general` block. Its `before_sleep_cmd` locks the session before a suspend or a lid close, so waking always shows the lock screen. It has no `listener`, so idle still does nothing. Before this, hypridle was not started at all, and waking from sleep went straight back to an unlocked session.
