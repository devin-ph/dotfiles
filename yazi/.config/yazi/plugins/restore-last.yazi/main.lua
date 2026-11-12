--- u: bring back what was trashed last, the file manager's undo.
--- Reads the freedesktop trash (~/.local/share/Trash/info), takes the newest deletion and
--- everything trashed within two seconds of it (one `d` on a selection), and restores those
--- with `gio trash --restore`. Pressing u again steps further back.

local function seconds(stamp)
	local y, mo, d, h, mi, s = stamp:match("(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
	if not y then return nil end
	return os.time({ year = y, month = mo, day = d, hour = h, min = mi, sec = s })
end

local function uri(name)
	return "trash:///" .. name:gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end)
end

local function notify(content, level)
	ya.notify({ title = "Trash", content = content, timeout = 4, level = level or "info" })
end

local function entry()
	local data = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")
	local out = Command("sh")
		:arg({ "-c", 'grep -H "^DeletionDate=" "$1"/*.trashinfo 2>/dev/null', "sh", data .. "/Trash/info" })
		:stdout(Command.PIPED)
		:output()
	if not out or out.stdout == "" then return notify("The trash is empty") end

	local items, newest = {}, 0
	for line in out.stdout:gmatch("[^\n]+") do
		local name, stamp = line:match("([^/]+)%.trashinfo:DeletionDate=(.+)$")
		local at = stamp and seconds(stamp)
		if name and at then
			items[#items + 1] = { name = name, at = at }
			if at > newest then newest = at end
		end
	end

	local restored, failed = {}, 0
	for _, item in ipairs(items) do
		if item.at >= newest - 2 then
			local status = Command("gio"):arg({ "trash", "--restore", uri(item.name) }):stderr(Command.NULL):status()
			if status and status.success then
				restored[#restored + 1] = item.name
			else
				failed = failed + 1
			end
		end
	end

	if #restored == 0 then
		return notify("Could not restore (something with that name is already there)", "warn")
	end
	local text = #restored == 1 and ("Restored " .. restored[1]) or ("Restored " .. #restored .. " items")
	notify(failed > 0 and (text .. ", " .. failed .. " failed") or text)
end

return { entry = entry }
