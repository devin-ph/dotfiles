-------------------
---- AUTOSTART ----
-------------------

local home = os.getenv("HOME")

hl.on("hyprland.start", function () 
   hl.exec_cmd(home .. "/.local/bin/awww-daemon & " .. home .. "/.local/bin/wallpaper-restore")
   hl.exec_cmd("systemctl --user start hyprpolkitagent")
   hl.exec_cmd("easyeffects --gapplication-service")
   hl.exec_cmd("fcitx5 -d")
   hl.exec_cmd('/usr/bin/quickshell -n -d -p "' .. home .. '/.config/quickshell"')
--   hl.exec_cmd("hypridle")
end)
