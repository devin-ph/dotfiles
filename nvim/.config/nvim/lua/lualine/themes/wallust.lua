-- lualine theme from the wallpaper palette (ui/highlights.lua). The line sits on the glass (no
-- background); only the mode block is filled, in the mode's colour. yazi's mode block uses the
-- same roles (NORMAL on accent, VISUAL on accent_alt). Rebuilt after each ColorScheme.
local ui = require("ui.highlights")
local c = ui.colors or ui.palette()

local function line(mode_colour, text_colour)
  return {
    a = { fg = text_colour or c.bg, bg = mode_colour, gui = "bold" },
    b = { fg = c.fg, bg = "NONE" },
    c = { fg = c.fg, bg = "NONE" },
    x = { fg = c.muted, bg = "NONE" },
    y = { fg = c.muted, bg = "NONE" },
    z = { fg = c.fg, bg = "NONE" },
  }
end
local inactive = {
  a = { fg = c.muted, bg = "NONE" },
  b = { fg = c.muted, bg = "NONE" },
  c = { fg = c.muted, bg = "NONE" },
}

return {
  normal = line(c.accent, c.on_accent),
  insert = line(c.ok, c.on_success),
  visual = line(c.accent_alt, c.on_accent_alt),
  replace = line(c.error, c.on_error),
  command = line(c.warn, c.on_warning),
  terminal = line(c.ok, c.on_success),
  inactive = inactive,
}
