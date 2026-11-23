# Neovim is a text editor; code is written in VSCodium

Neovim is kept for text, notes and configuration: markdown, shell, Lua, Python scripts, TOML, YAML and the like, edited from the terminal. Projects with a language server, a debugger or a build are opened in VSCodium. So Neovim gets no LSP, completion engine or debugger, and growing it into an IDE is not a goal.

## Consequences

- Treesitter installs parsers only for the files Neovim edits. C, C++, Rust, JavaScript, JSDoc, TypeScript, TSX, SCSS, Make, query and rasi are dropped. `html` stays, because markdown injects it.
- The cursor has one motion effect: kitty's `cursor_trail`, which every terminal program gets. `smear-cursor.nvim` is removed, because the two effects would draw on top of each other inside kitty.
- Code file types open in VSCodium. Text, configuration files, markdown and CSV stay on Neovim.

_Amended 2026-11-23:_ which program opens a file by default, set by file type in `xdg/.config/mimeapps.list`. Code types open in VSCodium, shell scripts among them; text, markdown, CSV and configuration formats (JSON, XML, YAML, TOML, and Lua, which here configures Hyprland and Neovim) open in Neovim, and HTML in the browser. This changes only the default: Neovim still edits a script or a Python file from the terminal, as above. Yazi applies the same split by file name in its `[open]` rules, so it also catches the extensions the MIME database calls plain text (`.jsx`, `.bash`), and keeps Neovim second in its menu. Neovim's desktop entry runs in a terminal, which GIO cannot find on its own (kitty is not on its list), so `xdg-terminal-exec` picks kitty for it.
