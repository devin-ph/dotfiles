-- Plugins: lazy.nvim, pinned by lazy-lock.json (keep it with the config).
-- A missing plugin is installed from the lock on start; nothing checks for updates in the
-- background. Update by hand with :Lazy update, then keep the new lock.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "--branch=stable",
    "https://github.com/folke/lazy.nvim.git",
    lazypath,
  })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({ { "Failed to clone lazy.nvim:\n", "ErrorMsg" }, { out } }, true, {})
    return
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = { { import = "plugins" } },
  defaults = { lazy = true },
  install = { missing = true, colorscheme = { "wallust", "habamax" } },
  checker = { enabled = false },
  rocks = { enabled = false }, -- no plugin here needs luarocks
  change_detection = { notify = false },
  ui = { border = "rounded", backdrop = 100, title = " lazy " },
  performance = {
    rtp = {
      -- netrw: yazi browses directories (yazi.nvim); gx is vim.ui.open since 0.10.
      disabled_plugins = { "gzip", "netrwPlugin", "rplugin", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
