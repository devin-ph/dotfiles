---------------------
---- KEYBINDINGS ----
---------------------

-- Every key bind has a description, "Group: what it does". The UI host's Key guide (Super+/) reads
-- them live from `hyprctl binds -j` and lists each under its group: Launch, Windows, Workspaces,
-- Capture & recording or System. Binds of one group with the same modifiers and description
-- make one row of the guide (H J K L, 1…0), so related keys share a description.
--
-- A key opens only what the bar does not (docs/adr/0006): sheets open from their bar control.
-- Keys that change a level or drive media are outside that rule.

local home = os.getenv("HOME")
local bin = home .. "/.local/bin/"
local terminal = "kitty"
-- The UI host's keyboard surfaces. ui-host-toggle restarts a UI host that is down, and notifies
-- if it cannot start.
local toggle = bin .. "ui-host-toggle "

-- A function that binds keys in one group of the Key guide.
local function group(name)
    return function(keys, description, action, opts)
        local options = { description = name .. ": " .. description }
        for k, v in pairs(opts or {}) do options[k] = v end
        hl.bind(keys, action, options)
    end
end

local launch = group("Launch")
local windows = group("Windows")
local workspaces = group("Workspaces")
local capture = group("Capture & recording")
local system = group("System")

-- Launch
launch("SUPER + T",         "Terminal",          hl.dsp.exec_cmd(terminal))
launch("SUPER + E",         "File manager",      hl.dsp.exec_cmd(terminal .. " --class yazi -e yazi"))
launch("SUPER + R",         "Launcher",          hl.dsp.exec_cmd(toggle .. "launcher"))
launch("SUPER + V",         "Clipboard history", hl.dsp.exec_cmd(toggle .. "launcher clipboard"))
launch("SUPER + period",    "Emoji",             hl.dsp.exec_cmd(toggle .. "launcher emoji"))
launch("SUPER + W",         "Wallpaper picker",  hl.dsp.exec_cmd(toggle .. "picker"))
launch("SUPER + SHIFT + W", "Random wallpaper",  hl.dsp.exec_cmd(bin .. "wallpaper-random"))

-- The drop-down terminal: one kitty, of class drop-down-terminal, which rules.lua puts on the
-- special workspace "drop-down", floating at the top centre. The key shows or hides that workspace
-- over the open one, so the terminal keeps its state while hidden; the first press, or the first
-- since it was closed, starts it (a second press while kitty starts does nothing).
local drop_down_class = "drop-down-terminal"
local drop_down_started = 0
launch("SUPER + grave", "Drop-down terminal", function()
    if #hl.get_windows({ class = drop_down_class }) > 0 then
        hl.dispatch(hl.dsp.workspace.toggle_special("drop-down"))
    elseif os.time() - drop_down_started > 2 then
        drop_down_started = os.time()
        hl.exec_cmd(terminal .. " --class " .. drop_down_class)
    end
end)

-- Windows
windows("SUPER + Q", "Close the window", hl.dsp.window.close())
windows("SUPER + F", "Fullscreen",       hl.dsp.window.fullscreen({ mode = 0 }))
-- Floating windows start centred at 70% of the screen.
windows("SUPER + Space", "Float or tile the window", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    local w = hl.get_active_window()
    local mon = hl.get_active_monitor()
    if w == nil or not w.floating or mon == nil then return end
    local width, height = math.floor(mon.width * 0.7), math.floor(mon.height * 0.7)
    hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false }))
    hl.dispatch(hl.dsp.window.move({
        x = (mon.x or 0) + math.floor((mon.width - width) / 2),
        y = (mon.y or 0) + math.floor((mon.height - height) / 2),
        relative = false,
    }))
end)

local directions = {
    { key = "H", name = "left",  x = -40, y = 0 },
    { key = "J", name = "down",  x = 0,   y = 40 },
    { key = "K", name = "up",    x = 0,   y = -40 },
    { key = "L", name = "right", x = 40,  y = 0 },
}
for _, d in ipairs(directions) do
    windows("SUPER + " .. d.key,         "Focus the next window that way", hl.dsp.focus({ direction = d.name }))
    windows("SUPER + SHIFT + " .. d.key, "Move the window that way",       hl.dsp.window.move({ direction = d.name }))
    windows("SUPER + CTRL + " .. d.key,  "Resize the window", function()
        hl.dispatch(hl.dsp.window.resize({ x = d.x, y = d.y, relative = true }))
    end, { repeating = true })
end

windows("SUPER + mouse:272", "Move the window with the mouse",   hl.dsp.window.drag(),   { mouse = true })
windows("SUPER + mouse:273", "Resize the window with the mouse", hl.dsp.window.resize(), { mouse = true })

-- Workspaces
for i = 1, 10 do
    local key = tostring(i % 10)
    workspaces("SUPER + " .. key,         "Go to workspace 1–10",             hl.dsp.focus({ workspace = i }))
    workspaces("SUPER + SHIFT + " .. key, "Move the window there and follow", hl.dsp.window.move({ workspace = i }))
    workspaces("SUPER + CTRL + " .. key,  "Move the window there, stay here", hl.dsp.window.move({ workspace = i, follow = false }))
end
workspaces("SUPER + mouse_down", "Scroll through the workspaces", hl.dsp.focus({ workspace = "e+1" }))
workspaces("SUPER + mouse_up",   "Scroll through the workspaces", hl.dsp.focus({ workspace = "e-1" }))

-- Capture & recording: the UI host's capture overlay (Capture.qml), capturing or recording.
capture("Print",         "Capture a region, window or screen", hl.dsp.exec_cmd(bin .. "ui-host-call capture open"))
capture("SHIFT + Print", "Record a region, window or screen; again to stop",
        hl.dsp.exec_cmd(bin .. "ui-host-call capture record"))

-- System
system("SUPER + Tab",    "Lock",          hl.dsp.exec_cmd(bin .. "ui-host-lock"))
system("SUPER + Escape", "Power overlay", hl.dsp.exec_cmd(toggle .. "power"))
system("SUPER + slash",  "Key guide",     hl.dsp.exec_cmd(toggle .. "keyguide"))

-- Levels and media, also on the lock screen.
local level = { locked = true, repeating = true }
system("XF86AudioLowerVolume",  "Change the volume",     hl.dsp.exec_cmd(bin .. "volume-control down"),       level)
system("XF86AudioRaiseVolume",  "Change the volume",     hl.dsp.exec_cmd(bin .. "volume-control up"),         level)
system("XF86AudioMute",         "Mute",                  hl.dsp.exec_cmd(bin .. "volume-control mute"),       level)
system("XF86AudioMicMute",      "Mute the microphone",   hl.dsp.exec_cmd(bin .. "volume-control mic-mute"),   level)
system("XF86MonBrightnessDown", "Change the brightness", hl.dsp.exec_cmd(bin .. "brightness-control down"),   level)
system("XF86MonBrightnessUp",   "Change the brightness", hl.dsp.exec_cmd(bin .. "brightness-control up"),     level)

local media = { locked = true }
system("XF86AudioPlay",  "Play or pause",           hl.dsp.exec_cmd("playerctl play-pause"), media)
system("XF86AudioPause", "Play or pause",           hl.dsp.exec_cmd("playerctl play-pause"), media)
system("XF86AudioPrev",  "Previous or next track",  hl.dsp.exec_cmd("playerctl previous"),   media)
system("XF86AudioNext",  "Previous or next track",  hl.dsp.exec_cmd("playerctl next"),       media)

-- The power button and the lid are not keys, so they have no description and stay out of the Key
-- guide. Settings' Power page chooses what they do; the UI host takes them from logind only while
-- that differs from logind's own (power off, sleep), so with the UI host down these do nothing and
-- logind acts.
local call = bin .. "ui-host-call power "
hl.bind("XF86PowerOff",          hl.dsp.exec_cmd(call .. "button"),     { locked = true })
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd(call .. "lid true"),   { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd(call .. "lid false"),  { locked = true })
