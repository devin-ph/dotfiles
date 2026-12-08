-- The wallpaper colour scheme. theme-update writes it to theme-generated/neovim-colors.lua
-- (template: wallust/semantic-templates/neovim-colors.lua); init.lua reloads it on change.
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local theme_path = config_home .. "/theme-generated/neovim-colors.lua"

-- Clear any prior palette and align vim.o.background with the file's polarity before applying
-- highlights so Neovim's built-in defaults and plugins adapt cleanly to Light and Dark.
vim.g.wallust_palette = nil
local file = io.open(theme_path, "r")
if file then
  local head = file:read(1024) or ""
  file:close()
  local polarity = head:match('polarity%s*=%s*"(light)"') or head:match('polarity%s*=%s*"(dark)"')
  vim.o.background = polarity or "dark"
end

local p = dofile(theme_path)
if type(p) == "table" then
  vim.g.wallust_palette = p
end
