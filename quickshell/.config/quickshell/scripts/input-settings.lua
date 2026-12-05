-- Settings' Input page reads Hyprland through this file (InputDevices.qml), run inside Hyprland:
--   hyprctl repl 'return dofile("<this file>")'
-- It changes nothing and returns one line of JSON:
--   options     the input options in force: input.lua's, then settings.lua's, then local.lua's;
--   pointers    the pointer devices Hyprland has now, by name;
--   file        what settings.lua sets ({input, devices}), read in a sandbox; absent without it;
--   loaded      whether this config load took settings.lua in;
--   autoreload  whether Hyprland reloads by itself once a file it loaded changes.

local path = (os.getenv("HOME") or "") .. "/.config/hypr/settings.lua"

local function encode(value)
    local kind = type(value)
    if kind == "table" then
        local out = {}
        if value[1] ~= nil then
            for _, item in ipairs(value) do out[#out + 1] = encode(item) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        for key, item in pairs(value) do
            if type(key) == "string" then out[#out + 1] = encode(key) .. ":" .. encode(item) end
        end
        return "{" .. table.concat(out, ",") .. "}"
    elseif kind == "string" then
        return '"' .. value:gsub('[%c"\\]', function (c) return string.format("\\u%04x", c:byte()) end) .. '"'
    elseif kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then return "null" end
        return tostring(value)
    elseif kind == "boolean" then
        return tostring(value)
    end
    return "null"
end

local options = {}
for _, key in ipairs({ "repeat_delay", "repeat_rate", "sensitivity", "accel_profile", "natural_scroll",
                       "scroll_factor", "touchpad.natural_scroll", "touchpad.scroll_factor",
                       "touchpad.tap_to_click", "touchpad.disable_while_typing" }) do
    options[key] = hl.get_config("input." .. key)
end

local pointers = {}
for _, device in ipairs(hl.get_devices()) do
    if device.type == "pointer" and device.name then pointers[#pointers + 1] = device.name end
end

local file
local exists = io.open(path)
if exists then
    exists:close()
    file = { input = {}, devices = {} }
    local chunk = loadfile(path, "t", {
        hl = {
            config = function (config) file.input = config.input or file.input end,
            device = function (spec) file.devices[#file.devices + 1] = spec end,
        },
    })
    if not (chunk and pcall(chunk)) then file = { input = {}, devices = {}, broken = true } end
end

return encode({
    options = options,
    pointers = pointers,
    file = file,
    loaded = package.loaded["settings"] ~= nil,
    autoreload = not hl.get_config("misc.disable_autoreload"),
})
