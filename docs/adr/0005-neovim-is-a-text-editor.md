# Neovim is a text editor; code is written in VSCodium

Neovim is kept for text, notes and configuration: markdown, shell, Lua, Python scripts, TOML, YAML and the like, edited from the terminal. Projects with a language server, a debugger or a build are opened in VSCodium. So Neovim gets no LSP, completion engine or debugger, and growing it into an IDE is not a goal.

## Consequences

- Treesitter installs parsers only for the files Neovim edits. C, C++, Rust, JavaScript, JSDoc, TypeScript, TSX, SCSS, Make, query and rasi are dropped. `html` stays, because markdown injects it.
- The cursor has one motion effect: kitty's `cursor_trail`, which every terminal program gets. `smear-cursor.nvim` is removed, because the two effects would draw on top of each other inside kitty.
- Code file types open in VSCodium. Text, configuration files, markdown and CSV stay on Neovim.
