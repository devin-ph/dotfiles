# VSCodium is themed by a generated extension and changes on launch

The theme pipeline writes VSCodium's colour theme into a small local extension: the interface colours from the semantic palette, and the syntax colours from the same roles as Neovim's wallust colour scheme, so code reads alike in both editors. VSCodium is an on-launch consumer: a running window shows the new theme after Reload Window or the next launch.

## Considered Options

- `workbench.colorCustomizations` in `settings.json`: it would change live, but `settings.json` is a repo file linked into `$HOME`. Every activation would rewrite a tracked file and mix generated colours into the user's settings.
- A marketplace theme that reads Wallust's output: rejected, it themes from the raw palette, which no consumer sees (ADR-0001).
