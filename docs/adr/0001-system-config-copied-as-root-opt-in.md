# The system config is copied as root, and only installed when asked for

Settings that live outside `$HOME` and are read by root (udev rules, pacman hooks, systemd units, the login greeter's `sddm.conf.d` file) go in one config, `system`. Its files are copied with `sudo install` (owner root, mode 644), never symlinked, and only `./install system` installs them. A plain `./install` leaves it out. The other configs are symlinked because the repo is the source of truth, but the repo is writable by the user: a link from `/etc` into it would let any process running as the user change what root executes (a udev `RUN`, a pacman hook).

## Considered Options

- Symlink `/etc` files into the repo, like every other config: rejected for the reason above.
- Write them by hand on each machine: rejected, because they drift with no record of why they exist. Moving `10-greeter.conf` into the repo (ADR-0003) is the first case.

## Consequences

- `install` treats `system` specially. It links nothing: its hook copies the files. It is not part of "every config". `--status` diffs each installed copy against the repo, because a copy can never be "this repo's symlink".
- An edit in the repo reaches `/etc` only after `./install system` runs again.
- Nothing in it is executable, scripts included: a unit or pacman hook runs a script through its interpreter (`python3 -I /usr/local/libexec/…`).
- A program's own settings file that the program rewrites (Timeshift's `timeshift.json`) is not copied: the hook merges the settings that matter into it.
- `install` needs root beyond `pacman`, but only for this config, and only when it is named.
