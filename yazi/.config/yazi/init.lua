-- The frame is rounded, like every float in Neovim (plugin pinned in package.toml).
require("full-border"):setup({ set = "rounded" })

-- Space r (recent folders) reads zoxide's list; yazi feeds it as folders are visited.
require("zoxide"):setup({ update_db = true })

-- The status line, laid out like Neovim's (nvim/lua/plugins/ui.lua):
--   MODE  name 3/12  [3 selected · 2 copied]        y copy · x cut · d trash   4/27
-- Size, permissions and the percentage are dropped; the size is already in the list.
-- The quiet text on the right says which keys make sense right now, and is empty otherwise.
local function muted(text) return ui.Span(text):style(th.status.perm_sep) end

--- Where the hovered file stands among the matches of the last find (/): "3/12", or nil.
local function match_position(file)
	local found = file and file:found()
	if not found then return nil end
	return string.format("%d/%s", found[1] + 1, found[2] >= 100 and "99+" or found[2])
end

function Status:mode()
	local mode = self._tab.mode
	local label = (mode.is_select or mode.is_unset) and "VISUAL" or "NORMAL"
	return ui.Line({ ui.Span(" " .. label .. " "):style(self:style().main), ui.Span(" ") })
end

function Status:name()
	local spans = {}
	local h = self._current.hovered
	if h then spans[#spans + 1] = ui.Span(" " .. ui.printable(h.name)) end

	local position = match_position(h)
	if position then spans[#spans + 1] = ui.Span("  " .. position):style(th.mgr.find_keyword) end

	local notes = {}
	local selected, yanked = #self._tab.selected, #cx.yanked
	if selected > 0 then notes[#notes + 1] = selected .. " selected" end
	if yanked > 0 then notes[#notes + 1] = yanked .. (cx.yanked.is_cut and " cut" or " copied") end
	if #notes > 0 then spans[#spans + 1] = muted("   " .. table.concat(notes, " · ")) end
	return ui.Line(spans)
end

function Status:hints()
	local mode = self._tab.mode
	local text
	if mode.is_select or mode.is_unset then
		text = "y copy · x cut · d trash · Esc done"
	elseif #self._tab.selected > 0 then
		text = "y copy · x cut · d trash · Space m rename · Esc clear"
	elseif #cx.yanked > 0 then
		text = "p paste here · Y cancel"
	elseif match_position(self._current.hovered) then
		text = "n next · N previous · Esc clear"
	end
	return text and muted(text .. "  ") or ""
end

function Status:position()
	local cursor, length = self._current.cursor, #self._current.files
	return ui.Line(string.format(" %d/%d  ", math.min(cursor + 1, length), length))
end

Status:children_add("hints", 2500, Status.RIGHT)
Status:children_remove(2, Status.LEFT) -- size
Status:children_remove(4, Status.RIGHT) -- permissions
Status:children_remove(5, Status.RIGHT) -- percentage
