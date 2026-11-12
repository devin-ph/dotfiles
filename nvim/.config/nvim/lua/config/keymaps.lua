-- Mappings that belong to no plugin (plugin mappings live with their plugin spec).
-- Few on purpose: Vim's defaults stay as they are.
local map = function(mode, lhs, rhs, desc, opts)
  vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", { desc = desc, silent = true }, opts or {}))
end

-- Wrapped lines move by screen line unless a count is given (5j still jumps 5 real lines).
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", "Down", { expr = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", "Up", { expr = true })

-- Esc also clears the search highlight.
map({ "n", "i", "s" }, "<Esc>", function()
  vim.cmd.nohlsearch()
  return "<Esc>"
end, "Escape and clear search", { expr = true })

-- Search results open folds.
map({ "n", "x", "o" }, "n", "'Nn'[v:searchforward].'zv'", "Next match", { expr = true })
map({ "n", "x", "o" }, "N", "'nN'[v:searchforward].'zv'", "Previous match", { expr = true })

-- Indenting a selection keeps it selected.
map("x", "<", "<gv", "Indent left")
map("x", ">", ">gv", "Indent right")

-- Tabs. Every open file is a tab in the row at the top (ui/tabline.lua); yazi uses the same
-- three keys for its folder tabs. <C-i> is mapped to itself so jump-forward survives: the
-- terminal (kitty) tells it apart from Tab.
map("n", "<Tab>", "<cmd>bnext<cr>", "Next tab")
map("n", "<S-Tab>", "<cmd>bprevious<cr>", "Previous tab")
map("n", "<C-i>", "<C-i>", "Jump forward")

-- The one split: two files side by side (Space v). Ctrl+h / Ctrl+l step between the halves,
-- short for <C-w>h and <C-w>l, which still work.
map("n", "<C-h>", "<C-w>h", "Left half")
map("n", "<C-l>", "<C-w>l", "Right half")

-- The Space layer: the same table as in yazi (yazi/keymap.toml). A shortcut is here only when
-- Vim's own way takes three keys or more, or there is none; the native way keeps working.
local function picker(name)
  return function() Snacks.picker[name]() end
end
map("n", "<leader>f", picker("files"), "Find file by name")
map("n", "<leader>g", picker("grep"), "Search text in files")
map("n", "<leader>r", picker("recent"), "Recent files")
map("n", "<leader>b", picker("buffers"), "Open tabs")
map("n", "<leader>?", picker("keymaps"), "All keys")
map("n", "<leader>n", "<cmd>enew<cr>", "New file")
map("n", "<leader>v", "<cmd>vsplit<cr>", "Split side by side")
map("n", "<leader>a", "ggVG", "Select all")

-- Save. A file without a name asks for one first.
map("n", "<leader>w", function()
  if vim.api.nvim_buf_get_name(0) == "" then
    vim.api.nvim_feedkeys(":saveas ", "n", false)
  else
    vim.cmd.write()
  end
end, "Save")

-- Find and replace in the whole file: the word under the cursor (or the selection) is filled
-- in as what to find, and the cursor waits where the replacement goes.
local function replace(text)
  local find = vim.fn.escape(text, [[/\]]):gsub("\n", [[\n]])
  local left = vim.api.nvim_replace_termcodes("<Left><Left>", true, false, true)
  vim.api.nvim_feedkeys(":%s/\\V" .. find .. "//g" .. left, "n", false)
end
map("n", "<leader>s", function() replace(vim.fn.expand("<cword>")) end, "Find and replace")
map("x", "<leader>s", function()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  replace(lines[1] or "")
end, "Find and replace the selection")

map("n", "<leader>y", function()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" then return vim.notify("This file has no path yet", vim.log.levels.WARN) end
  vim.fn.setreg("+", path)
  vim.notify("Copied " .. vim.fn.fnamemodify(path, ":~"))
end, "Copy file path")

-- Close what the cursor is in: one half of a split, otherwise the tab. Unsaved changes ask.
map("n", "<leader>x", function()
  if #vim.api.nvim_tabpage_list_wins(0) > 1 and vim.bo.buftype == "" then
    local shown = 0
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.api.nvim_win_get_config(win).relative == "" then shown = shown + 1 end
    end
    if shown > 1 then return vim.cmd.close() end
  end
  Snacks.bufdelete()
end, "Close tab or half")

-- Quit everything; unsaved files ask first ('confirm').
map("n", "<leader>q", "<cmd>confirm qall<cr>", "Quit")
