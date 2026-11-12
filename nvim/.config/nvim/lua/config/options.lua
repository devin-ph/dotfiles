local o = vim.opt
local icons = require("ui.icons")

-- Clipboard is shared with the desktop. Set after startup: probing wl-copy costs ~10 ms.
vim.schedule(function() o.clipboard = "unnamedplus" end)
o.termguicolors = true

-- Gutter. Code gets relative numbers (absolute on the cursor line and in insert mode);
-- prose turns numbers off (config/autocmds.lua).
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.cursorlineopt = "number,line"

-- Screen. One global status line, the command line at the bottom only while typing (built-in ui2;
-- messages show briefly in a small window, then fade),
-- no mode text (the status line shows it), rounded floats everywhere.
o.laststatus = 3
o.cmdheight = 0
require("vim._core.ui2").enable({ msg = { targets = "msg", msg = { timeout = 3000 } } })
o.showmode = false
o.ruler = false
o.winborder = "rounded"
o.pumheight = 12
o.scrolloff = 8
o.sidescrolloff = 8
o.smoothscroll = true
o.splitright = true
o.splitbelow = true
o.splitkeep = "screen"
o.list = true
o.listchars = { tab = "  ", trail = "·", nbsp = "␣" }
o.fillchars =
  { eob = " ", fold = " ", foldopen = icons.fold_open, foldclose = icons.fold_closed, foldsep = " ", diff = "╱" }
o.shortmess:append({ I = true, c = true, C = true, W = true, s = true })

-- Long lines. Code does not wrap; prose does, at word boundaries (config/autocmds.lua).
o.wrap = false
o.linebreak = true
o.breakindent = true
o.breakindentopt = "list:-1"

-- Editing.
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.shiftround = true
o.virtualedit = "block"
o.ignorecase = true
o.smartcase = true
o.inccommand = "split"
o.confirm = true
o.undofile = true
o.updatetime = 200
o.timeoutlen = 400
o.jumpoptions = "view"
o.formatoptions = "jcroqlnt"
o.grepprg = "rg --vimgrep --smart-case"
o.spelllang = { "en" }
o.spelloptions = "camel"

-- Folds come from treesitter and start open; the fold line keeps its syntax colours.
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldtext = ""
o.foldlevel = 99
o.foldlevelstart = 99
