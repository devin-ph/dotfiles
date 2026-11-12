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

-- Apps started by systemd or D-Bus activation get the same session environment.
local exported = { "QT_STYLE_OVERRIDE", "QT_QPA_SYSTEM_ICON_THEME",
                   "XCURSOR_THEME", "XCURSOR_SIZE", "HYPRCURSOR_THEME", "HYPRCURSOR_SIZE" }
hl.on("hyprland.start", function ()
   hl.exec_cmd("dbus-update-activation-environment --systemd " .. table.concat(exported, " "))
end)
