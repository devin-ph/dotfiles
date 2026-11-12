--- Space b: the open tabs as a list; press a tab's number to go there.

local names = ya.sync(function()
	local list = {}
	for i = 1, math.min(#cx.tabs, 9) do
		list[i] = cx.tabs[i].name
	end
	return list
end)

local function entry()
	local cands = {}
	for i, name in ipairs(names()) do
		cands[i] = { on = tostring(i), desc = name }
	end
	local picked = ya.which({ cands = cands })
	if picked then ya.emit("tab_switch", { picked - 1 }) end
end

return { entry = entry }
