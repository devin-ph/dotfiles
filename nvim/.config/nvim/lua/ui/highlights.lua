-- Derived highlights. The wallust colour scheme only defines the base groups; every plugin
-- group here is computed from them after each ColorScheme, so a new wallpaper repaints the
-- whole interface and the template stays small. Base group → palette role:
--   Cursor.fg = background · CursorLine.bg = background_alt · NormalFloat.bg = surface
--   Normal.fg = foreground · Comment = muted · Constant = bright · Type = accent
--   Function = accent_bright · Statement = accent_alt · WinSeparator = border
--   FloatBorder = border_active · Visual = selection · Diagnostic* = status colours
-- Text groups stay without a background: kitty's glass shows through, as in the shell.
local M = {}
local api = vim.api

local function get(name) return api.nvim_get_hl(0, { name = name, link = false }) end
local function hex(n) return n and string.format("#%06x", n) or nil end

local function rgb(c)
  c = c:gsub("#", "")
  return tonumber(c:sub(1, 2), 16), tonumber(c:sub(3, 4), 16), tonumber(c:sub(5, 6), 16)
end

--- `fg` laid over `bg` at `alpha` (0..1), as #rrggbb.
function M.blend(fg, bg, alpha)
  local r1, g1, b1 = rgb(fg)
  local r2, g2, b2 = rgb(bg)
  local function mix(a, b) return math.floor(a * alpha + b * (1 - alpha) + 0.5) end
  return string.format("#%02x%02x%02x", mix(r1, r2), mix(g1, g2), mix(b1, b2))
end

local function luma(c)
  local r, g, b = rgb(c)
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
end

local function fallback_on(fill, bg, fg)
  return math.abs(luma(bg) - luma(fill)) >= math.abs(luma(fg) - luma(fill)) and bg or fg
end

--- The palette roles read back from the current colour scheme (works for any scheme).
function M.palette()
  local raw = vim.g.colors_name == "wallust" and type(vim.g.wallust_palette) == "table" and vim.g.wallust_palette or {}
  local normal, float = get("Normal"), get("NormalFloat")
  local fg = raw.foreground or hex(normal.fg) or "#d0d0d0"
  local bg = raw.background or hex(get("Cursor").fg) or hex(normal.bg) or "#1c1c1c"
  local function fg_of(name, fallback) return hex(get(name).fg) or fallback end
  local p = {
    polarity = raw.polarity or vim.o.background or "dark",
    fg = fg,
    bg = bg,
    bg_alt = raw.background_alt or hex(get("CursorLine").bg) or M.blend(fg, bg, 0.04),
    surface = raw.surface or hex(float.bg) or M.blend(fg, bg, 0.07),
    surface_alt = raw.surface_alt,
    muted = raw.foreground_muted or fg_of("Comment", M.blend(fg, bg, 0.6)),
    bright = raw.foreground_bright or fg_of("Constant", fg),
    accent = raw.accent or fg_of("Type", fg),
    accent_bright = raw.accent_bright or fg_of("Function", fg),
    accent_alt = raw.accent_alt or fg_of("Statement", fg),
    border = raw.border or fg_of("WinSeparator", M.blend(fg, bg, 0.3)),
    border_active = raw.border_active or fg_of("FloatBorder", M.blend(fg, bg, 0.5)),
    selection = raw.selection or hex(get("Visual").bg) or M.blend(fg, bg, 0.3),
    error = raw.error or fg_of("DiagnosticError", "#e06c75"),
    warn = raw.warning or fg_of("DiagnosticWarn", "#e5c07b"),
    info = raw.info or fg_of("DiagnosticInfo", "#61afef"),
    hint = fg_of("DiagnosticHint", "#56b6c2"),
    ok = raw.success or fg_of("DiagnosticOk", "#98c379"),
  }
  p.surface_alt = p.surface_alt or M.blend(p.fg, p.surface, 0.07)
  p.on_selection = raw.on_selection or hex(get("Visual").fg) or fallback_on(p.selection, bg, fg)
  p.on_accent = raw.on_accent or hex(get("TabLineSel").fg) or fallback_on(p.accent, bg, fg)
  p.on_accent_alt = raw.on_accent_alt or fallback_on(p.accent_alt, bg, fg)
  p.on_error = raw.on_error or fallback_on(p.error, bg, fg)
  p.on_warning = raw.on_warning or fallback_on(p.warn, bg, fg)
  p.on_success = raw.on_success or fallback_on(p.ok, bg, fg)
  p.on_info = raw.on_info or fallback_on(p.info, bg, fg)
  return p
end

local function groups(p)
  local blend = M.blend
  local tint = function(c, a) return blend(c, p.bg, a) end
  local on_surface = function(c, a) return blend(c, p.surface, a) end
  local heading = { p.accent_bright, p.accent_alt, p.accent, p.info, p.ok, p.muted }

  local g = {
    -- Gaps in the base scheme.
    StatusLine = { fg = p.fg }, -- transparent, like the buffer above it
    StatusLineNC = { fg = p.muted },
    WinBar = { fg = p.muted },
    WinBarNC = { fg = p.muted },
    FloatFooter = { fg = p.muted, bg = p.surface },
    NonText = { fg = p.border },
    Whitespace = { fg = p.border },
    Conceal = { fg = p.muted },
    MatchParen = { fg = p.accent_bright, bg = tint(p.accent_bright, 0.18), bold = true },
    QuickFixLine = { bg = p.bg_alt, bold = true },
    Added = { fg = p.ok },
    Changed = { fg = p.warn },
    Removed = { fg = p.error },
    SpellBad = { undercurl = true, sp = p.error },
    SpellCap = { undercurl = true, sp = p.warn },
    SpellRare = { undercurl = true, sp = p.info },
    SpellLocal = { undercurl = true, sp = p.hint },
    PmenuKind = { fg = p.accent, bg = p.surface },
    PmenuExtra = { fg = p.muted, bg = p.surface },
    PmenuMatch = { fg = p.accent_bright, bg = p.surface, bold = true },

    -- Markdown (treesitter captures; render-markdown builds on these).
    ["@markup.strong"] = { bold = true },
    ["@markup.italic"] = { italic = true },
    ["@markup.strikethrough"] = { strikethrough = true, fg = p.muted },
    ["@markup.quote"] = { fg = p.muted, italic = true },
    ["@markup.list"] = { fg = p.accent },
    ["@markup.raw"] = { fg = p.accent_alt },
    ["@markup.link"] = { fg = p.accent_bright },
    ["@markup.link.label"] = { fg = p.accent_bright },
    ["@markup.link.url"] = { fg = p.info, underline = true },

    -- snacks: picker, dashboard, indent, notifier, input, dim.
    SnacksPickerBorder = { fg = p.border_active, bg = p.surface },
    -- Titles are coloured words on the frame, the same in every pane.
    SnacksPickerTitle = { fg = p.accent_bright, bg = p.surface, bold = true },
    SnacksPickerBoxTitle = { fg = p.accent_bright, bg = p.surface, bold = true },
    SnacksPickerInputTitle = { fg = p.accent_bright, bg = p.surface, bold = true },
    SnacksPickerPreviewTitle = { fg = p.accent_alt, bg = p.surface, bold = true },
    SnacksPickerListTitle = { fg = p.accent, bg = p.surface, bold = true },
    SnacksPickerInputBorder = { fg = p.accent, bg = p.surface },
    SnacksPickerPrompt = { fg = p.accent_alt },
    SnacksPickerMatch = { fg = p.accent_bright, bold = true },
    SnacksPickerDir = { fg = p.muted },
    SnacksPickerTotals = { fg = p.muted },
    SnacksPickerListCursorLine = { bg = p.surface_alt },
    SnacksPickerPreviewCursorLine = { bg = on_surface(p.accent_bright, 0.16) }, -- keeps the syntax colours
    SnacksPickerSelected = { fg = p.accent_alt },
    SnacksDashboardHeader = { fg = p.muted },
    SnacksDashboardIcon = { fg = p.accent },
    SnacksDashboardKey = { fg = p.accent_alt, bold = true },
    SnacksDashboardDesc = { fg = p.fg },
    SnacksDashboardFile = { fg = p.fg },
    SnacksDashboardDir = { fg = p.muted },
    SnacksDashboardFooter = { fg = p.muted, italic = true },
    SnacksDashboardSpecial = { fg = p.accent_alt },
    SnacksDashboardTitle = { fg = p.accent, bold = true },
    SnacksIndent = { fg = tint(p.fg, 0.07) },
    SnacksIndentScope = { fg = tint(p.accent, 0.6) },
    SnacksIndentChunk = { fg = tint(p.accent, 0.6) },
    SnacksInputBorder = { fg = p.accent, bg = p.surface },
    SnacksInputTitle = { fg = p.accent_bright, bg = p.surface, bold = true },
    SnacksInputIcon = { fg = p.accent_bright },
    LazyButton = { fg = p.fg, bg = p.surface_alt },
    LazyButtonActive = { fg = p.on_accent, bg = p.accent, bold = true },
    LazyH1 = { fg = p.on_accent, bg = p.accent, bold = true },

    -- blink.cmp: a calm menu with a tinted selection, not a solid block.
    BlinkCmpMenu = { fg = p.fg, bg = p.surface },
    BlinkCmpMenuBorder = { fg = p.border_active, bg = p.surface },
    BlinkCmpMenuSelection = { bg = on_surface(p.accent_bright, 0.2), bold = true },
    BlinkCmpLabelMatch = { fg = p.accent_bright, bold = true },
    BlinkCmpLabelDetail = { fg = p.muted },
    BlinkCmpLabelDescription = { fg = p.muted },
    BlinkCmpKind = { fg = p.accent },
    BlinkCmpKindFunction = { fg = p.accent_bright },
    BlinkCmpKindMethod = { fg = p.accent_bright },
    BlinkCmpKindKeyword = { fg = p.accent_alt },
    BlinkCmpKindSnippet = { fg = p.ok },
    BlinkCmpKindText = { fg = p.muted },
    BlinkCmpSource = { fg = p.muted },

    -- render-markdown: coloured headings on a faint band, quiet code blocks.
    RenderMarkdownCode = { bg = tint(p.fg, 0.05) },
    RenderMarkdownCodeBorder = { bg = tint(p.fg, 0.08) },
    RenderMarkdownCodeInline = { fg = p.accent_alt, bg = tint(p.fg, 0.08) },
    RenderMarkdownBullet = { fg = p.accent },
    RenderMarkdownChecked = { fg = p.ok },
    RenderMarkdownUnchecked = { fg = p.muted },
    RenderMarkdownTodo = { fg = p.warn },
    RenderMarkdownQuote = { fg = p.border_active },
    RenderMarkdownDash = { fg = p.border },
    RenderMarkdownLink = { fg = p.accent_bright },
    RenderMarkdownTableHead = { fg = p.accent },
    RenderMarkdownTableRow = { fg = p.border },
    RenderMarkdownTableFill = { fg = p.border },

    -- csvview: columns told apart by colour.
    CsvViewDelimiter = { fg = p.border },
    CsvViewHeaderLine = { fg = p.accent_bright, bold = true },

    -- which-key: the table of keys, a float like the others.
    WhichKey = { fg = p.accent_bright, bold = true },
    WhichKeyDesc = { fg = p.fg },
    WhichKeyGroup = { fg = p.accent_alt },
    WhichKeySeparator = { fg = p.border },
    WhichKeyNormal = { fg = p.fg, bg = p.surface },
    -- The frame has no background of its own, so the rounded corners are not squared off by
    -- a filled cell behind them.
    WhichKeyBorder = { fg = p.border_active },
    WhichKeyTitle = { fg = p.accent_bright, bold = true },

    -- yazi in its float paints its own background and frame.
    YaziFloat = { fg = p.fg, bg = p.bg },
  }

  for level, colour in pairs({ Error = p.error, Warn = p.warn, Info = p.info, Debug = p.muted, Trace = p.border_active }) do
    g["SnacksNotifierIcon" .. level] = { fg = colour }
    g["SnacksNotifierTitle" .. level] = { fg = colour, bold = true }
    g["SnacksNotifierBorder" .. level] = { fg = on_surface(colour, 0.65), bg = p.surface }
    g["SnacksNotifier" .. level] = { fg = p.fg, bg = p.surface }
  end
  for i, colour in ipairs(heading) do
    g["@markup.heading." .. i] = { fg = colour, bold = true }
    g["RenderMarkdownH" .. i] = { fg = colour, bold = true }
    g["RenderMarkdownH" .. i .. "Bg"] = { fg = colour, bg = tint(colour, 0.2), bold = true }
  end
  return g
end

function M.apply()
  M.colors = M.palette()
  for name, spec in pairs(groups(M.colors)) do
    api.nvim_set_hl(0, name, spec)
  end
  -- Plugins with their own theme tables (the status line) rebuild from M.colors.
  api.nvim_exec_autocmds("User", { pattern = "UiHighlights", modeline = false })
end

function M.setup()
  local group = api.nvim_create_augroup("UiHighlights", { clear = true })
  api.nvim_create_autocmd("ColorScheme", { group = group, callback = M.apply })
  -- Some plugins define their groups only when they load; paint once more after startup.
  api.nvim_create_autocmd("User", { group = group, pattern = "VeryLazy", once = true, callback = M.apply })
end

return M
