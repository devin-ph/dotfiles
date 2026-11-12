-- Neovim as a file editor, not an IDE: config files, notes, CSV. Code lives in a separate IDE.
-- Vim's own keys come first; a plugin stays only if it makes plain editing nicer and is used.
--
-- The order is the design:
--   leader first (every mapping reads it), then options, then the derived highlights
--   (they must listen before the first ColorScheme), then plugins, then the wallpaper
--   theme (its ColorScheme paints everything above), then plain mappings, the tab row
--   and autocmds.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options")
require("ui.highlights").setup()
require("config.lazy")
require("config.theme")
require("config.keymaps")
require("ui.tabline").setup()
require("config.autocmds")
