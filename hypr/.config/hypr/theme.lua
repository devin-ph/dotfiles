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
    polarity = "dark",
    active_border = "rgba(8c8c8c73)",
    inactive_border = "rgba(4d4d4d2e)",
    shadow = "rgba(0d0d0d6b)",
    shadow_range = 22,
    blur_enabled = true,
    blur_variant = "haze",
    blur_size = 6,
    blur_passes = 3,
    blur_noise = 0.018,
    blur_vibrancy = 0.16,
    transition = {
        duration_ms = 1250,
        bezier = { { 0.22, 1.0 }, { 0.36, 1.0 } },
    },
    spotify_opacity = 0.85,
}

-- The border animation outside theme changes (animations.lua applies it).
M.border_animation = { leaf = "border", enabled = true, speed = 4.2, bezier = "breathEase" }

-- The transition clock's curve; must match theme-update's (palette.json transition.bezier).
M.clock_curve = "themeClock"
M.clock_points = { { 0.22, 1.0 }, { 0.36, 1.0 } }

-- Hyprland 0.57.2 decoration:blur:variant OptionMap values (Render::eBlurType).
local HYPRLAND_BLUR_VARIANTS = {
    kawase = "kawase",
    frost = "frost",
    ripple = "ripple",
    drops = "drops",
    water = "water",
    fluid_jar = "fluid_jar",
    prism = "prism",
    heat_shimmer = "heat_shimmer",
    acrylic = "acrylic",
    aurora = "aurora",
    haze = "haze",
    -- Surface-policy manual alias mapped to Hyprland's Dual Kawase provider.
    gaussian = "kawase",
}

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

local function is_polarity(value)
    return value == "light" or value == "dark"
end

local function is_blur_size(value)
    return math.type(value) == "integer" and value >= 1 and value <= 12
end

local function is_blur_passes(value)
    return math.type(value) == "integer" and value >= 1 and value <= 5
end

local function is_blur_noise(value)
    return type(value) == "number" and value >= 0.0 and value <= 0.25
end

local function is_blur_vibrancy(value)
    return type(value) == "number" and value >= 0.0 and value <= 1.0
end

local function is_shadow_range(value)
    return math.type(value) == "integer" and value >= 1 and value <= 100
end

local function is_opacity(value)
    return type(value) == "number" and value >= 0.4 and value <= 1.0
end

local function is_bezier_points(value)
    if type(value) ~= "table" or #value ~= 2 then return false end
    for i = 1, 2 do
        local pt = value[i]
        if type(pt) ~= "table" or type(pt[1]) ~= "number" or type(pt[2]) ~= "number" then
            return false
        end
    end
    return true
end

local function is_transition(value)
    if type(value) ~= "table" then return false end
    local ok_dur = value.duration_ms == nil
        or (type(value.duration_ms) == "number" and value.duration_ms >= 0 and value.duration_ms <= 10000)
    local ok_bez = value.bezier == nil or is_bezier_points(value.bezier)
    return ok_dur and ok_bez
end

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
-- replaced by the neutral grey fallback, with a warning. Newer optional fields default cleanly
-- when loading an older generated file (before live theme-update regenerates it).
-- Returns (theme, warning or nil).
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

    -- Polarity (optional in legacy files; defaults to "dark").
    if generated.polarity == nil then
        theme.polarity = M.fallback.polarity
    elseif is_polarity(generated.polarity) then
        theme.polarity = generated.polarity
    else
        theme.polarity = M.fallback.polarity
        bad[#bad + 1] = "polarity"
    end
    local is_light = theme.polarity == "light"

    -- Active border: quiet 1 px solid colour (gracefully flattens legacy gradient tables).
    if is_colour(generated.active_border) then
        theme.active_border = generated.active_border
    elseif is_gradient(generated.active_border) then
        theme.active_border = generated.active_border.colors[1]
    else
        theme.active_border = M.fallback.active_border
        bad[#bad + 1] = "active_border"
    end

    if is_colour(generated.inactive_border) then
        theme.inactive_border = generated.inactive_border
    else
        theme.inactive_border = M.fallback.inactive_border
        bad[#bad + 1] = "inactive_border"
    end

    if is_colour(generated.shadow) then
        theme.shadow = generated.shadow
    else
        theme.shadow = M.fallback.shadow
        bad[#bad + 1] = "shadow"
    end

    -- Polarity-scaled shadow range (22 Dark / 24 Light when absent in legacy files).
    local default_shadow_range = is_light and 24 or 22
    if generated.shadow_range == nil then
        theme.shadow_range = default_shadow_range
    elseif is_shadow_range(generated.shadow_range) then
        theme.shadow_range = generated.shadow_range
    else
        theme.shadow_range = default_shadow_range
        bad[#bad + 1] = "shadow_range"
    end

    -- Diffused Shoji haze blur parameters (validated against Hyprland 0.57.2 options).
    theme.blur_enabled = true
    if generated.blur_variant == nil then
        theme.blur_variant = M.fallback.blur_variant
    elseif generated.blur_variant == "none" then
        theme.blur_enabled = false
        theme.blur_variant = nil
    elseif type(generated.blur_variant) == "string" and HYPRLAND_BLUR_VARIANTS[generated.blur_variant] then
        theme.blur_variant = HYPRLAND_BLUR_VARIANTS[generated.blur_variant]
    else
        theme.blur_variant = M.fallback.blur_variant
        bad[#bad + 1] = "blur_variant"
    end

    if is_blur_size(generated.blur_size) then
        theme.blur_size = generated.blur_size
    else
        theme.blur_size = M.fallback.blur_size
        bad[#bad + 1] = "blur_size"
    end

    if is_blur_passes(generated.blur_passes) then
        theme.blur_passes = generated.blur_passes
    else
        theme.blur_passes = M.fallback.blur_passes
        bad[#bad + 1] = "blur_passes"
    end

    local default_noise = is_light and 0.016 or 0.018
    if generated.blur_noise == nil then
        theme.blur_noise = default_noise
    elseif is_blur_noise(generated.blur_noise) then
        theme.blur_noise = generated.blur_noise
    else
        theme.blur_noise = default_noise
        bad[#bad + 1] = "blur_noise"
    end

    local default_vibrancy = is_light and 0.10 or 0.16
    if generated.blur_vibrancy == nil then
        theme.blur_vibrancy = default_vibrancy
    elseif is_blur_vibrancy(generated.blur_vibrancy) then
        theme.blur_vibrancy = generated.blur_vibrancy
    else
        theme.blur_vibrancy = default_vibrancy
        bad[#bad + 1] = "blur_vibrancy"
    end

    if generated.transition == nil then
        theme.transition = M.fallback.transition
    elseif is_transition(generated.transition) then
        theme.transition = {
            duration_ms = generated.transition.duration_ms or M.fallback.transition.duration_ms,
            bezier = generated.transition.bezier or M.clock_points,
        }
    else
        theme.transition = M.fallback.transition
        bad[#bad + 1] = "transition"
    end

    if is_opacity(generated.spotify_opacity) then
        theme.spotify_opacity = generated.spotify_opacity
    else
        theme.spotify_opacity = M.fallback.spotify_opacity
        bad[#bad + 1] = "spotify_opacity"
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
    local blur = {
        enabled = theme.blur_enabled ~= false,
        size = theme.blur_size,
        passes = theme.blur_passes,
        noise = theme.blur_noise,
        vibrancy = theme.blur_vibrancy,
    }
    if blur.enabled and theme.blur_variant then
        blur.variant = theme.blur_variant
    end
    return {
        general = {
            col = {
                active_border = theme.active_border,
                inactive_border = theme.inactive_border,
            },
        },
        decoration = {
            shadow = {
                color = theme.shadow,
                range = theme.shadow_range,
            },
            blur = blur,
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

function M.define_clock_curve(points)
    hl.curve(M.clock_curve, { type = "bezier", points = points or M.clock_points })
    theme_clock_curve_defined = true
end

-- Hold the border fade to `duration_ms` on the clock's curve, then restore the usual one.
-- A newer theme change takes over the restore, so an older timer never cuts it short.
local function retime_border(duration_ms, bezier_points)
    if bezier_points or not theme_clock_curve_defined then
        M.define_clock_curve(bezier_points)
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
        local bezier = theme.transition and theme.transition.bezier or M.clock_points
        local ok, problem = pcall(retime_border, duration, bezier)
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
