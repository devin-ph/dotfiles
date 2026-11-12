-- The look and the motion: dashboard, notifications, smooth scrolling, indent guides,
-- the status line, the cursor smear.
-- Every animation eases out (outQuad) in about 150–180 ms: it shows where things went, then
-- gets out of the way. Held keys (a long <C-d> run) switch to a short linear step so
-- repeated scrolling never lags behind the keyboard.
local icons = require("ui.icons")
local prose = { markdown = true, text = true, gitcommit = true, typst = true, tex = true, rst = true }

return {
  -- One icon provider for everything (also stands in for nvim-web-devicons).
  {
    "nvim-mini/mini.icons",
    lazy = true,
    opts = {},
    init = function()
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },

  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {
      bigfile = { enabled = true },
      quickfile = { enabled = true },
      input = { enabled = true },
      statuscolumn = { enabled = true, folds = { open = false, git_hl = false } },
      notifier = { enabled = true, timeout = 3000, style = "compact", margin = { top = 1, right = 1 } },
      scroll = {
        enabled = true,
        animate = { duration = { step = 10, total = 150 }, easing = "outQuad" },
        animate_repeat = { delay = 80, duration = { step = 4, total = 30 }, easing = "linear" },
      },
      animate = { duration = 16, easing = "outQuad", fps = 120 },
      indent = {
        enabled = true,
        indent = { char = "│", only_scope = false },
        scope = { char = "│", underline = false },
        animate = { style = "out", easing = "outQuad", duration = { step = 12, total = 180 } },
        filter = function(buf)
          return vim.bo[buf].buftype == "" and not prose[vim.bo[buf].filetype] and vim.g.snacks_indent ~= false
        end,
      },
      styles = {
        notification = { border = "rounded", wo = { wrap = true, winblend = 0 } },
        notification_history = { border = "rounded", width = 0.7, height = 0.7 },
        input = { border = "rounded", relative = "cursor", row = -3, col = 0, width = 50 },
      },
      dashboard = {
        width = 52,
        preset = {
          header = table.concat({
            "███╗   ██╗██╗   ██╗██╗███╗   ███╗",
            "████╗  ██║██║   ██║██║████╗ ████║",
            "██╔██╗ ██║██║   ██║██║██╔████╔██║",
            "██║╚██╗██║╚██╗ ██╔╝██║██║╚██╔╝██║",
            "██║ ╚████║ ╚████╔╝ ██║██║ ╚═╝ ██║",
            "╚═╝  ╚═══╝  ╚═══╝  ╚═╝╚═╝     ╚═╝",
          }, "\n"),
          -- The letters are the Space layer's (config/keymaps.lua): f here is Space f anywhere.
          keys = {
            { icon = icons.file .. " ", key = "f", desc = "Find file", action = ":lua Snacks.picker.files()" },
            { icon = icons.search .. " ", key = "g", desc = "Search text", action = ":lua Snacks.picker.grep()" },
            { icon = icons.history .. " ", key = "r", desc = "Recent files", action = ":lua Snacks.picker.recent()" },
            { icon = icons.folder .. " ", key = "e", desc = "Browse files", action = ":Yazi" },
            { icon = icons.plus .. " ", key = "n", desc = "New file", action = ":ene | startinsert" },
            { icon = icons.lazy .. " ", key = "l", desc = "Plugins", action = ":Lazy" },
            { icon = icons.quit .. " ", key = "q", desc = "Quit", action = ":qa" },
          },
        },
        sections = {
          { section = "header", padding = 2 },
          { section = "keys", gap = 0, padding = 2 },
          {
            icon = icons.history .. " ",
            title = "Recent",
            section = "recent_files",
            cwd = true,
            limit = 5,
            indent = 2,
            padding = 2,
          },
          { section = "startup" },
        },
      },
    },
    config = function(_, opts)
      require("snacks").setup(opts)
      -- With no claimed formats the picker would not preview images: tell it which it can.
      local previewable = { "png", "jpg", "jpeg", "gif", "webp", "avif", "bmp", "tiff", "heic" }
      Snacks.image.supports_file = function(file)
        return vim.tbl_contains(previewable, vim.fn.fnamemodify(file, ":e"):lower())
      end
    end,
  },

  -- The status line, laid out like yazi's (yazi/init.lua):
  --   MODE  name ● 3/12                 n next · N previous · Esc clear   12/340
  -- Only the mode block has a background; its colours are in lua/lualine/themes/wallust.lua.
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    init = function()
      -- Until lualine loads, keep the bottom line empty instead of flashing the default one.
      vim.g.lualine_laststatus = vim.o.laststatus
      vim.o.statusline = " "
    end,
    opts = function()
      -- Vim's many mode names fold into the five worth telling apart.
      local label = {
        n = "NORMAL",
        i = "INSERT",
        v = "VISUAL",
        V = "VISUAL",
        ["\22"] = "VISUAL",
        s = "VISUAL",
        S = "VISUAL",
        c = "COMMAND",
        R = "REPLACE",
        r = "NORMAL",
        t = "TERMINAL",
      }
      local function is_file() return vim.bo.buftype == "" end
      local ui = require("ui.highlights")
      local function colour(role)
        return function() return { fg = (ui.colors or ui.palette())[role] } end
      end
      -- While a search is lit: where the cursor stands among the matches, "3/12".
      local function searching() return vim.v.hlsearch == 1 and vim.fn.getreg("/") ~= "" end
      local function match_position()
        local ok, count = pcall(vim.fn.searchcount, { maxcount = 999, timeout = 100 })
        if not ok or not count.total or count.total == 0 then return "" end
        return count.current .. "/" .. (count.incomplete == 2 and "999+" or count.total)
      end
      -- The keys that make sense right now, in quiet text; empty otherwise (as in yazi).
      local function hints()
        local mode = vim.fn.mode():sub(1, 1)
        if mode == "v" or mode == "V" or mode == "\22" then return "y copy · d cut · c change · > indent · Esc done" end
        if mode == "n" and searching() then return "n next · N previous · Esc clear" end
        return ""
      end
      return {
        options = {
          theme = "wallust",
          globalstatus = true,
          component_separators = "",
          section_separators = "",
          disabled_filetypes = { statusline = { "snacks_dashboard" } },
        },
        sections = {
          lualine_a = { { function() return label[vim.fn.mode():sub(1, 1)] or "NORMAL" end } },
          lualine_b = {},
          lualine_c = {
            -- Only real files have a name worth showing (not pickers, terminals, yazi).
            {
              "filename",
              cond = is_file,
              padding = { left = 2, right = 1 },
              path = 1,
              symbols = { modified = " ●", readonly = " " .. icons.lock, unnamed = "untitled", newfile = " new" },
            },
            { match_position, cond = searching, color = colour("warn"), padding = { left = 1, right = 1 } },
          },
          lualine_x = { { hints, color = colour("muted"), padding = { left = 1, right = 2 } } },
          lualine_y = {},
          lualine_z = { { function() return vim.fn.line(".") .. "/" .. vim.fn.line("$") end, padding = { left = 1, right = 2 } } },
        },
        extensions = { "lazy", "quickfix" },
      }
    end,
    config = function(_, opts)
      vim.o.laststatus = vim.g.lualine_laststatus
      -- lualine re-reads its theme file on every ColorScheme, after ui/highlights.lua has
      -- refreshed the palette, so a new wallpaper rebuilds lua/lualine/themes/wallust.lua.
      require("lualine").setup(opts)
    end,
  },

  -- The cursor leaves a short smear when it jumps, so the eye follows it. Off in insert mode,
  -- where typing should feel instant. Stiff enough to land within ~150 ms like the rest.
  {
    "sphamba/smear-cursor.nvim",
    event = "VeryLazy",
    opts = {
      smear_insert_mode = false,
      stiffness = 0.8,
      trailing_stiffness = 0.55,
      damping = 0.9,
      distance_stop_animating = 0.5,
      never_draw_over_target = true,
    },
    config = function(_, opts)
      local smear, ui = require("smear_cursor"), require("ui.highlights")
      -- Normal has no background (the glass), so the smear blends against the real one,
      -- and follows it when the wallpaper changes.
      opts.transparent_bg_fallback_color = ui.palette().bg
      smear.setup(opts)
      vim.api.nvim_create_autocmd("User", {
        pattern = "UiHighlights",
        callback = function() smear.transparent_bg_fallback_color = ui.colors.bg end,
      })
    end,
  },
}
