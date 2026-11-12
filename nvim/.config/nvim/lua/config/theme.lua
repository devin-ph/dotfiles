-- Wallpaper theme: the colour scheme "wallust" (colors/wallust.lua) loads the file theme-update
-- writes at the transition midpoint. It is reapplied when the file's content changes, seen by
-- a file watcher (so unfocused editors follow too) and on focus; no remote client or socket.
-- Every ColorScheme also repaints the plugin groups derived from it (ui/highlights.lua).
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local theme_dir = config_home .. "/theme-generated"
local theme_name = "neovim-colors.lua"
local theme_path = theme_dir .. "/" .. theme_name
local loaded_theme
local function reload_theme(force)
  -- A colour scheme chosen by hand is left alone (:ThemeReload brings the wallpaper's back).
  if not force and loaded_theme and vim.g.colors_name ~= "wallust" then return end
  local file = io.open(theme_path, "r")
  if not file then return end
  local content = file:read("*a")
  file:close()
  if not force and content == loaded_theme then return end
  local ok, err = pcall(vim.cmd.colorscheme, "wallust")
  if ok then
    loaded_theme = content
  else
    vim.notify("Failed to load theme: " .. tostring(err), vim.log.levels.WARN)
  end
end
vim.api.nvim_create_user_command("ThemeReload", function() reload_theme(true) end, {})
vim.api.nvim_create_autocmd("FocusGained", {
  group = vim.api.nvim_create_augroup("WallpaperTheme", { clear = true }),
  callback = function() reload_theme(false) end,
})
-- theme-update replaces the file by rename, so watch the directory. Bursts of events settle
-- for a few ms first (debounce), well within the ~100 ms an unfocused editor has to follow.
local watcher, settle = vim.uv.new_fs_event(), vim.uv.new_timer()
if watcher and settle then
  local ok = watcher:start(theme_dir, {}, function(err, name)
    if err or (name and name ~= theme_name) then return end
    settle:stop()
    settle:start(20, 0, vim.schedule_wrap(function() reload_theme(false) end))
  end)
  if not ok then
    watcher:close()
    settle:close()
  end
end
reload_theme(false)
