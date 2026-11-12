-- Getting to files: the picker (Space f / g / r / b), yazi as the file browser (-), and the
-- table of keys that shows after Space.
local icons = require("ui.icons")

return {
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        prompt = " " .. icons.prompt .. " ",
        layout = { preset = "default", cycle = true },
        matcher = { frecency = true },
        formatters = { file = { filename_first = true, truncate = 60 } },
        win = {
          input = { keys = { ["<Esc>"] = { "close", mode = { "n", "i" } } } },
        },
        sources = { files = { hidden = true } },
      },
      -- Images show inline in markdown and in picker previews. Opening an image file hands it
      -- to the desktop (config/autocmds.lua), so snacks claims no file types itself.
      image = { enabled = true, formats = {} },
    },
  },

  -- The file browser is yazi itself, in a floating window: the same program, keys and look as
  -- on the desktop (Super+E). - or Space e opens it at the current file; Enter opens the choice
  -- (several selected files become tabs); q closes it. `nvim some/dir` opens it too.
  {
    "mikavilpas/yazi.nvim",
    lazy = false, -- it must own directory buffers from the first `nvim .`
    dependencies = { { "nvim-lua/plenary.nvim", lazy = true } },
    -- Image previews: Neovim's terminal drops kitty's image escapes, so yazi in here asks
    -- `ueberzugpp` to draw instead. The real one cannot place its overlay on a Lua-configured
    -- Hyprland; this directory holds a stand-in of that name which draws on the kitty window.
    init = function()
      local shim = vim.fs.joinpath(vim.fs.dirname(vim.fn.stdpath("config")), "yazi/scripts/nvim-images")
      vim.env.PATH = shim .. ":" .. vim.env.PATH
    end,
    opts = {
      open_for_directories = true,
      floating_window_scaling_factor = 0.9,
      -- yazi draws its own rounded frame (full-border), so the float adds none.
      yazi_floating_window_border = "none",
      -- No extra keys inside the float: yazi's keymap.toml is the only key table.
      keymaps = false,
      hooks = {
        yazi_opened_multiple_files = function(chosen_files)
          for _, file in ipairs(chosen_files) do
            vim.cmd.edit(vim.fn.fnameescape(file))
          end
        end,
      },
    },
    keys = {
      { "-", "<cmd>Yazi<cr>", desc = "Browse files (yazi)" },
      { "<leader>e", "<cmd>Yazi<cr>", desc = "Browse files" },
    },
  },

  -- The key table: Space shows the shared layer (config/keymaps.lua), and Vim's own prefixes
  -- (g, z, d, y, c, ", ', ...) show what can follow after a short pause. Typing at normal
  -- speed never sees it.
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "helix",
      delay = 400,
      win = { border = "rounded" },
      icons = { mappings = false, separator = "→" },
      spec = { { "<leader>", group = "Shortcuts" } },
    },
  },
}
