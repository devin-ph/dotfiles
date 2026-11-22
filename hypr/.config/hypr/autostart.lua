-------------------
---- AUTOSTART ----
-------------------

local home = os.getenv("HOME")

hl.on("hyprland.start", function () 
   hl.exec_cmd("awww-daemon & " .. home .. "/.local/bin/wallpaper-restore")
   hl.exec_cmd("systemctl --user start hyprpolkitagent")
   -- Optional: its presets are this machine's, not in the repo.
   hl.exec_cmd("command -v easyeffects >/dev/null && exec easyeffects --gapplication-service")
   hl.exec_cmd("fcitx5 -d")
   hl.exec_cmd('/usr/bin/quickshell -n -d -p "' .. home .. '/.config/quickshell"')
   -- Only locks before sleep: hypridle.conf has no idle listener (theme ADR-0008).
   hl.exec_cmd("hypridle")
end)
