# Dotfiles

The configs worth keeping from this Arch + Hyprland desktop, arranged so another Arch machine can install them. Theme terms (palette, activation, consumer, phase) live in `theme/GLOSSARY.md`; UI host terms (bar, island, sheet) in `quickshell/GLOSSARY.md`.

## Language

**Config**:
One program's settings as a top-level directory of this repo, named after the program (`btop`, `quickshell`, `hypr`). Removing the directory removes that program from the desktop.
_Avoid_: package, module, feature, dotfile (for the directory)

**Package**:
Something pacman or an AUR helper installs. A config lists the packages it needs; a package belongs to the config that needs it, not to whatever program replaced it.
_Avoid_: dependency, app

**System config**:
The one config whose files live outside `$HOME` and are owned by root. It is copied, never linked, and installed only when named.
_Avoid_: root config, etc config, system files

## Relationships

- A **Config** lists the **Packages** it needs; several configs may list the same package (NetworkManager is needed by quickshell's Wi-Fi panel and Network page, not by `nmtui`).
- The **System config** is the only **Config** a plain install leaves out.
- A **Config** may be a theme **consumer** (it has an entry in `wallust/consumers.toml`); most are not.
