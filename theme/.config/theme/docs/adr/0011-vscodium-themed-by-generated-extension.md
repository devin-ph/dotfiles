# VSCodium is themed by a generated extension, which it watches

The theme pipeline writes VSCodium's colour theme into a small local extension: the interface colours from the semantic palette, and the syntax colours from the same roles as Neovim's wallust colour scheme, so code reads alike in both editors. VSCodium is an on-launch consumer: a running window shows the new theme after Reload Window or the next launch.

## Considered Options

- `workbench.colorCustomizations` in `settings.json`: it would change live, but `settings.json` is a repo file linked into `$HOME`. Every activation would rewrite a tracked file and mix generated colours into the user's settings.
- A marketplace theme that reads Wallust's output: rejected, it themes from the raw palette, which no consumer sees (ADR-0001).

_Amended 2026-11-23:_ VSCodium changes live, at the midpoint phase, not on launch. The extension's theme contribution sets `_watch`, a flag VS Code uses while a theme is being developed: VSCodium then watches the theme file and recolours every open window when it changes, a moment after the rename that commits it (tested on VSCodium 1.143). The flag is undocumented. If a later VSCodium drops it, nothing breaks: the theme is read at launch and on Reload Window, as first planned. The extension is `dotfiles.wallust`, in `~/.vscode-oss/extensions/`: `install` links its `package.json`, and `vscodium/hook` links its theme file to the generated one and lists the extension in `extensions.json`, since VSCodium ignores a folder that file does not list.
