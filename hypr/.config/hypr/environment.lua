---------------------
---- ENVIRONMENT ----
---------------------

-- One cursor everywhere (~/.config/theme/tools/install-icons-and-cursor). Hyprland finds no
-- hyprcursor version of it and falls back to the XCursor theme, the one XWayland, GTK and Qt
-- apps load, so every surface draws the same cursor.
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE", "24")
-- Every Qt app draws with Kvantum, whose theme follows the wallpaper (~/.config/Kvantum).
hl.env("QT_STYLE_OVERRIDE", "kvantum")
-- Qt has no icon theme of its own here (no platform theme names one): use the GTK one, whose
-- folder colour follows the accent.
hl.env("QT_QPA_SYSTEM_ICON_THEME", "Papirus-Dark")
-- gnome-keyring's SSH agent (gcr-ssh-agent.socket, enabled by hypr/hook): ssh and git in a terminal
-- ask it for keys, unlocked with the keyring at login. The socket sets the same path in systemd's
-- environment itself, so it is not exported below.
local runtime = os.getenv("XDG_RUNTIME_DIR")
if runtime then hl.env("SSH_AUTH_SOCK", runtime .. "/gcr/ssh") end

-- Apps started by systemd or D-Bus activation get the same session environment.
local exported = { "QT_STYLE_OVERRIDE", "QT_QPA_SYSTEM_ICON_THEME",
                   "XCURSOR_THEME", "XCURSOR_SIZE", "HYPRCURSOR_THEME", "HYPRCURSOR_SIZE" }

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
