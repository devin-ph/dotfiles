-- The wallpaper colour scheme. theme-update writes it to theme-generated/neovim-colors.lua
-- (template: wallust/semantic-templates/neovim-colors.lua); init.lua reloads it on change.
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
dofile(config_home .. "/theme-generated/neovim-colors.lua")
