-------------------
---- AUTOSTART ----
-------------------

local home = os.getenv("HOME")

hl.on("hyprland.start", function () 
   hl.exec_cmd("awww-daemon & " .. home .. "/.local/bin/wallpaper-restore")
   -- The polkit agent starts in environment.lua, once the session environment reaches systemd.
   -- EasyEffects with the microphone chain, when the easyeffects config is installed.
   local easyeffects = home .. "/.local/bin/easyeffects-login"
   hl.exec_cmd("[ -x " .. easyeffects .. " ] && exec " .. easyeffects)
   hl.exec_cmd("fcitx5 -d")
   hl.exec_cmd('/usr/bin/quickshell -n -d -p "' .. home .. '/.config/quickshell"')
   -- The clipboard history the launcher lists (Super+V): every text and image copied, the newest
   -- 200 kept on disk by cliphist.
   hl.exec_cmd("wl-paste --type text --watch cliphist -max-items 200 store")
   hl.exec_cmd("wl-paste --type image --watch cliphist -max-items 200 store")
   -- Only locks before sleep: hypridle.conf has no idle listener (theme ADR-0008).
   hl.exec_cmd("hypridle")
   -- Mounts USB drives as they are plugged in. No tray: its notifications are UI host toasts.
   hl.exec_cmd("udiskie --automount --notify --no-tray")
end)
