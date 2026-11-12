----------------------
-------- THEME -------
----------------------
-- Window borders, shadow and blur from the generated palette
-- (theme-generated/hyprland-colors.lua, written by theme-update).
--
-- Two ways in, one mapping (M.settings):
--   * a config load: appearance.lua calls hl.config(theme.settings(theme.load()));
--   * a live theme change, without a config reload: theme-update runs
--       hyprctl eval 'dofile("<this file>").apply({ colors = "<generated file>", duration_ms = N })'
--     at the transition clock start. dofile, not require: require caches per config load, and
--     the live path must read this file and the generated colours afresh.
--
-- A changed border colour fades through the "border" animation. During a theme change that
-- leaf is retimed to the rest of the transition clock (N ms on the clock's curve), so borders
-- finish with the wallpaper; a timer then puts back M.border_animation.

local M = {}

local HOME = os.getenv("HOME") or ""
local CONFIG = os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")
local STATE = os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")

M.generated = CONFIG .. "/theme-generated/hyprland-colors.lua"
M.log = STATE .. "/theme/update.log"

-- Used when the generated palette can't be read: neutral grey, so a failure shows as grey
-- (and a warning in the theme log) rather than passing for a theme.
M.fallback = {
    active_border = { colors = { "rgba(8c8c8cee)" }, angle = 45 },
    inactive_border = "rgba(4d4d4daa)",
    shadow = "rgba(0d0d0dee)",
    blur_size = 4,
    blur_passes = 3,
    spotify_opacity = 0.8,
}

-- The border animation outside theme changes (animations.lua applies it).
M.border_animation = { leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" }

-- The transition clock's curve; must match theme-update's (palette.json transition.bezier).
M.clock_curve = "themeClock"
M.clock_points = { { 0, 0 }, { 1, 1 } }

local function is_colour(value)
    return type(value) == "string" and value:match("^rgba%(%x%x%x%x%x%x%x%x%)$") ~= nil
end

local function is_gradient(value)
    if type(value) ~= "table" or type(value.colors) ~= "table" or #value.colors == 0 then
        return false
    end
    for _, colour in ipairs(value.colors) do
        if not is_colour(colour) then return false end
    end
    return value.angle == nil or type(value.angle) == "number"
end

local function is_count(value)
    return math.type(value) == "integer" and value >= 1 and value <= 10
end

local function is_opacity(value)
    return type(value) == "number" and value >= 0.4 and value <= 1.0
end

local CHECKS = {
    active_border = is_gradient,
    inactive_border = is_colour,
    shadow = is_colour,
    blur_size = is_count,
    blur_passes = is_count,
    spotify_opacity = is_opacity,
}
local FIELDS = { "active_border", "inactive_border", "shadow", "blur_size", "blur_passes", "spotify_opacity" }

function M.warn(message)
    local line = os.date("%Y-%m-%d %H:%M:%S") .. " Hyprland theme: " .. message
    print(line)
    local file = io.open(M.log, "a")
    if file then
        file:write("\n" .. line .. "\n")
        file:close()
    end
end

-- The palette from `path` (default: the generated file). Anything unreadable or invalid is
-- replaced by the neutral grey fallback, with a warning. Returns (theme, warning or nil).
function M.load(path)
    path = path or M.generated
    local ok, generated = pcall(dofile, path)
    if not ok or type(generated) ~= "table" then
        local reason = ok and "it does not return a table" or tostring(generated)
        local warning = "generated colours unreadable (" .. reason .. "); using the neutral grey fallback"
        M.warn(warning)
        return M.fallback, warning
    end
    local theme, bad = {}, {}
    for _, field in ipairs(FIELDS) do
        if CHECKS[field](generated[field]) then
            theme[field] = generated[field]
        else
            theme[field] = M.fallback[field]
            bad[#bad + 1] = field
        end
    end
    if #bad > 0 then
        local warning = path .. ": missing or invalid " .. table.concat(bad, ", ")
            .. "; using the neutral grey fallback for them"
        M.warn(warning)
        return theme, warning
    end
    return theme, nil
end

-- The compositor options a palette sets.
function M.settings(theme)
    return {
        general = {
            col = {
                active_border = theme.active_border,
                inactive_border = theme.inactive_border,
            },
        },
        decoration = {
            shadow = { color = theme.shadow },
            blur = { size = theme.blur_size, passes = theme.blur_passes },
        },
    }
end

-- Spotify's glass. Its client cannot draw a transparent background, so unlike kitty and Discord
-- (native alpha, buffer opacity 1.0) the whole window is faded here, by the glass policy's
-- GLASS_SPOTIFY_ALPHA. Fullscreen stays opaque.
function M.spotify_rule(theme)
    local alpha = string.format("%.2f", theme.spotify_opacity)
    hl.window_rule({
        name = "spotify-glass",
        match = { class = "^[Ss]potify$" },
        opacity = alpha .. " override " .. alpha .. " override 1.0 override",
    })
end

function M.define_clock_curve()
    hl.curve(M.clock_curve, { type = "bezier", points = M.clock_points })
    theme_clock_curve_defined = true
end

-- Hold the border fade to `duration_ms` on the clock's curve, then restore the usual one.
-- A newer theme change takes over the restore, so an older timer never cuts it short.
local function retime_border(duration_ms)
    if not theme_clock_curve_defined then
        M.define_clock_curve()
    end
    hl.animation({ leaf = "border", enabled = true, speed = duration_ms / 100, bezier = M.clock_curve })
    local token = {}
    theme_border_token = token
    theme_border_timer = hl.timer(function()
        if theme_border_token == token then
            hl.animation(M.border_animation)
            theme_border_token = nil
        end
    end, { timeout = math.ceil(duration_ms) + 100, type = "oneshot" })
end

-- Live theme change (hyprctl eval). opts.colors: the generated file; opts.duration_ms: what
-- is left of the transition clock (0 or absent: the usual border animation).
function M.apply(opts)
    opts = opts or {}
    local theme, warning = M.load(opts.colors)
    local duration = tonumber(opts.duration_ms) or 0
    if duration >= 50 then
        local ok, problem = pcall(retime_border, duration)
        if not ok then
            M.warn("border animation not retimed (" .. tostring(problem) .. ")")
        end
    end
    hl.config(M.settings(theme))
    local ok, problem = pcall(M.spotify_rule, theme)
    if not ok then
        M.warn("Spotify opacity not updated (" .. tostring(problem) .. ")")
    end
    return warning or "ok"
end

return M
