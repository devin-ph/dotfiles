-- The tab row: every open file is a tab, numbered like yazi's folder tabs and drawn with the
-- same colours (TabLineSel / TabLine, set by the wallpaper theme). It shows only when two or
-- more files are open. Tab / Shift-Tab move along it, Space x closes one (config/keymaps.lua).
local M = {}
local api = vim.api

local function listed()
  return vim.tbl_filter(function(buf) return vim.bo[buf].buflisted end, api.nvim_list_bufs())
end

function M.render()
  local current, parts = api.nvim_get_current_buf(), {}
  for i, buf in ipairs(listed()) do
    local name = vim.fn.fnamemodify(api.nvim_buf_get_name(buf), ":t")
    if name == "" then name = "untitled" end
    if vim.bo[buf].modified then name = name .. " ●" end
    parts[#parts + 1] = string.format(
      "%%%d@v:lua.require'ui.tabline'.click@%s %d %s %%X",
      buf,
      buf == current and "%#TabLineSel#" or "%#TabLine#",
      i,
      name:gsub("%%", "%%%%")
    )
  end
  return table.concat(parts) .. "%#TabLineFill#"
end

function M.click(buf) api.nvim_set_current_buf(buf) end

function M.setup()
  vim.o.tabline = "%!v:lua.require'ui.tabline'.render()"
  local function update() vim.o.showtabline = #listed() > 1 and 2 or 0 end
  api.nvim_create_autocmd({ "BufAdd", "BufDelete", "BufEnter", "BufWipeout", "VimEnter" }, {
    group = api.nvim_create_augroup("UserTabline", { clear = true }),
    callback = function() vim.schedule(update) end,
  })
  update()
end

return M
