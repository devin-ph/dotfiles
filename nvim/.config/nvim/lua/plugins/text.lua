-- Reading and writing text: markdown drawn in place (headings, lists, tables, code),
-- CSV/TSV laid out in columns, #rrggbb colours painted in their colour. Prose options (wrap,
-- spell, no numbers) are in config/autocmds.lua.
local icons = require("ui.icons")

return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    opts = {
      render_modes = { "n", "c", "t" }, -- raw text while typing, rendered while reading
      anti_conceal = { enabled = true },
      heading = {
        sign = false,
        icons = vim.tbl_map(function(i) return i .. " " end, icons.headings),
        width = "block",
        left_pad = 1,
        right_pad = 2,
        min_width = 30,
      },
      code = {
        sign = false,
        width = "block",
        left_pad = 2,
        right_pad = 4,
        min_width = 50,
        border = "thin",
        language_name = true,
      },
      dash = { icon = "─", width = "full" },
      bullet = { icons = { "●", "○", "◆", "◇" } },
      checkbox = {
        unchecked = { icon = icons.unchecked .. " " },
        checked = { icon = icons.checked .. " ", scope_highlight = "@markup.strikethrough" },
        custom = { todo = { raw = "[-]", rendered = icons.todo .. " ", highlight = "RenderMarkdownTodo" } },
      },
      quote = { icon = "▎" },
      pipe_table = { preset = "round", cell = "padded" },
      link = { image = icons.image .. " ", hyperlink = icons.link .. " " },
      win_options = { conceallevel = { rendered = 3 } },
    },
  },

  {
    "hat0uma/csvview.nvim",
    ft = { "csv", "tsv" },
    cmd = { "CsvViewEnable", "CsvViewToggle" },
    opts = {
      view = { display_mode = "border", header_lnum = 1 },
      parser = { comments = { "#", "//" } },
    },
    config = function(_, opts)
      require("csvview").setup(opts)
      local function enable(buf) require("csvview").enable(buf) end
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "csv", "tsv" },
        callback = function(ev) enable(ev.buf) end,
      })
      if vim.tbl_contains({ "csv", "tsv" }, vim.bo.filetype) then enable(0) end
    end,
  },

  -- Colours written as #rrggbb are painted in their colour, in every file type (kitty.conf,
  -- rasi, CSS, Lua...).
  {
    "nvim-mini/mini.hipatterns",
    event = { "BufReadPost", "BufNewFile" },
    opts = function()
      local hi = require("mini.hipatterns")
      return { highlighters = { hex_color = hi.gen_highlighter.hex_color() } }
    end,
  },
}
