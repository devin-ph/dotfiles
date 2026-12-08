---------------------
---- ENVIRONMENT ----
---------------------

local HOME = os.getenv("HOME") or ""
local CONFIG = os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")

local function read_generated_token(filename, validator, fallback)
    local file = io.open(CONFIG .. "/theme-generated/" .. filename, "r")
    if not file then return fallback end
    local value = file:read("*l")
    file:close()
    if type(value) == "string" then
        value = value:match("^%s*(.-)%s*$")
        if value ~= "" and validator(value) then
            return value
        end
    end
    return fallback
end

local VALID_CURSORS = {
    ["Bibata-Modern-Classic"] = true,
    ["Bibata-Modern-Ice"] = true,
}

-- Polarity-matched Bibata-Modern cursor (Classic on Light, Ice on Dark).
-- XCURSOR_THEME is intentionally left unset so XCursor/XWayland/GTK apps follow gsettings and
-- ~/.local/share/icons/default/index.theme across live Light/Dark polarity switches; HYPRCURSOR_THEME
-- seeds Hyprland at startup and yields to live `hyprctl setcursor` calls from theme-update.
local initial_cursor = read_generated_token("cursor-theme", function(v)
    return VALID_CURSORS[v] == true
end, "Bibata-Modern-Classic")

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", initial_cursor)
hl.env("HYPRCURSOR_SIZE", "24")

-- Every Qt app draws with Kvantum, whose theme follows the wallpaper (~/.config/Kvantum).
-- GTK_THEME is left unset so live gsettings color-scheme & gtk-theme polarity switches take effect.
hl.env("QT_STYLE_OVERRIDE", "kvantum")

-- Qt has no platform theme here: seed its system icon theme from the active Colloid variant
-- (polarity + folder hue) rather than hardcoding a dark-only theme, falling back to Colloid.
local initial_icon_theme = read_generated_token("icon-theme", function(v)
    return v:match("^Colloid[%a%-]*$") ~= nil
end, "Colloid")
hl.env("QT_QPA_SYSTEM_ICON_THEME", initial_icon_theme)

-- gnome-keyring's SSH agent (gcr-ssh-agent.socket, enabled by hypr/hook): ssh and git in a terminal
-- ask it for keys, unlocked with the keyring at login. The socket sets the same path in systemd's
-- environment itself, so it is not exported below.
local runtime = os.getenv("XDG_RUNTIME_DIR")
if runtime then hl.env("SSH_AUTH_SOCK", runtime .. "/gcr/ssh") end

-- Apps started by systemd or D-Bus activation get the same session environment.
-- Cursor theme name is omitted here so live polarity switches via gsettings / default/index.theme
-- are not pinned to the login polarity.
local exported = { "QT_STYLE_OVERRIDE", "QT_QPA_SYSTEM_ICON_THEME",
                   "XCURSOR_SIZE", "HYPRCURSOR_SIZE" }

local M = {}

-- Set a variable for Hyprland, the apps it starts, and systemd and D-Bus ones too.
-- local.lua uses it: require("environment").session_env(name, value).
function M.session_env(name, value)
    hl.env(name, value)
    table.insert(exported, name)
end

-- The polkit agent is a systemd unit, so it starts only once the export is done: started
-- alongside it, it came up without these variables.
hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd " .. table.concat(exported, " ")
                .. "; systemctl --user start hyprpolkitagent")
end)

return M
