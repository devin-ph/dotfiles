-------------------
---- AUTOSTART ----
-------------------

local home = os.getenv("HOME")

hl.on("hyprland.start", function () 
   -- exec_cmd runs a program, not a shell line: no &, && or tests in here.
   hl.exec_cmd("awww-daemon")
   hl.exec_cmd(home .. "/.local/bin/kroma library restore")
   -- Native Polkit authentication prompt (S22) runs inside Quickshell (Polkit.qml / PolkitWindow.qml).
   -- EasyEffects with the microphone chain, when the easyeffects config is installed.
   local easyeffects = home .. "/.local/bin/easyeffects-login"
   local installed = io.open(easyeffects)
   if installed then installed:close(); hl.exec_cmd(easyeffects) end
   hl.exec_cmd("fcitx5 -d")
   hl.exec_cmd('/usr/bin/quickshell -n -d -p "' .. home .. '/.config/quickshell"')
   -- The clipboard history the launcher lists (Super+V): every text and image copied, the newest
   -- 200 kept on disk by cliphist.
   hl.exec_cmd("wl-paste --type text --watch cliphist -max-items 200 store")
   hl.exec_cmd("wl-paste --type image --watch cliphist -max-items 200 store")
   -- Only locks before sleep: hypridle.conf has no idle listener (theme ADR-0008).
   hl.exec_cmd("hypridle")
   -- Optional OpenRGB SDK server for instant (~20ms) mouse-rgb sync when installed.
   local openrgb = io.open("/usr/bin/openrgb")
   if openrgb then openrgb:close(); hl.exec_cmd("openrgb --server") end
   -- Mounts USB drives as they are plugged in. No tray: its notifications are UI host toasts.
   hl.exec_cmd("udiskie --automount --notify --no-tray")
end)
