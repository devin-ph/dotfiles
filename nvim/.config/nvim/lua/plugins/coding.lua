-- Typing: a quiet completion menu (words from open files, paths) and auto-closed pairs.
return {
  {
    "saghen/blink.cmp",
    version = "1.*", -- release tags ship the prebuilt fuzzy matcher
    event = "InsertEnter",
    opts = {
      -- Tab / Shift-Tab move through the menu, Enter takes the chosen item. Nothing is
      -- chosen until Tab is pressed, so Enter on its own is still a new line.
      keymap = {
        preset = "enter",
        ["<Tab>"] = { "select_next", "fallback" },
        ["<S-Tab>"] = { "select_prev", "fallback" },
      },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        list = { selection = { preselect = false, auto_insert = false } },
        menu = {
          border = "rounded",
          scrollbar = false,
          draw = { columns = { { "kind_icon" }, { "label", gap = 1 }, { "source_name" } } },
        },
        documentation = { auto_show = false },
        ghost_text = { enabled = false },
      },
      signature = { enabled = false },
      sources = { default = { "path", "buffer" } },
      cmdline = { enabled = false }, -- the command line stays plain Vim
      fuzzy = { implementation = "prefer_rust_with_warning" },
    },
  },

  {
    "nvim-mini/mini.pairs",
    event = "InsertEnter",
    opts = { modes = { insert = true, command = false, terminal = false } },
  },
}
