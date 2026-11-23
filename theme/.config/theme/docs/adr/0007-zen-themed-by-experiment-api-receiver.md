# Zen follows the theme live through a local experiment-API receiver

Zen is themed by a small privileged extension that receives the semantic palette over a local socket and sets Zen's own workspace gradient, so Zen animates the change itself; a chrome stylesheet covers the rest on-launch. This needs unsigned experiment extensions enabled, accepted because the browser-theme API (Pywalfox-style) is ignored by much of Zen's UI, and stylesheet-only theming cannot change live. A missing receiver is a silent skip, never a failed theme request.

## Consequences

- The receiver (`~/.local/share/zen-receiver/`) is installed permanently as an unsigned add-on in the profile's `extensions/` dir by `~/.local/bin/install-zen-receiver`. Zen honours these preferences because its build does not hard-require signing (`MOZ_REQUIRE_SIGNING` is off), so the installer sets them in the profile's `user.js`:
  - `xpinstall.signatures.required = false`: install an unsigned add-on. This applies to every add-on of that profile, which is the accepted cost of this decision.
  - `extensions.experiments.enabled = true`: let an add-on that is not Mozilla-signed use `experiment_apis`.
  - `extensions.autoDisableScopes = 14`: do not leave an add-on dropped into the profile dir (scope 1) disabled until the user approves it.
  - `toolkit.legacyUserProfileCustomizations.stylesheets = true`: load `chrome/userChrome.css`, which imports `theme-generated/zen-colors.css`.
- Zen's internals are not a stable API. The receiver checks for the functions it uses and answers `zen-api-incompatible` when they are missing, which the updater shows as a warning. It never pins a Zen version.
- _Amended 2026-11-23:_ The receiver and its installer moved from the theme into the `zen` config, whose hook runs the installer; the theme keeps the template, the consumer and the `zen` reload. This ADR also listed `extensions.startupScanScopes = 1`, which the installer never set: a new profile starts the receiver at its first launch without it (tested on Zen 1.23.2b).
