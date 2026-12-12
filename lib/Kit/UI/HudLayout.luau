--!strict
--[[
	Lib.Kit.UI.HudLayout (Kit v2): a HUD layout manager so always-on panels never overlap, on any screen. Generalised
	from game 002's HudLayout (owner: "re-organise the UI so nothing overlaps"). compute / overlaps / check are PURE
	(no services, no Instances): QA tests them headlessly on phone, tablet and desktop sizes.

	Slot = { name, anchor, w, h, order?, row?, group?, phone = { w, h }?, hideOnPhone? }
		anchor: "TL" | "TC" | "TR" | "L" | "R" | "BL" | "BC" | "BR"   (top-left ... bottom-right; L / R = middle)
		Slots on one anchor stack in `order` (top anchors downward, bottom anchors upward, L / R centred as a column).
		row = true: sits to the side of the previous slot on the same anchor (a button row) when it fits.
		group: slots in the SAME group are never on screen together (modes: one at a time); opts.exclusive adds
		       pairs of groups that never show together. Such a slot right after its partner on one anchor
		       overlays it (same spot) instead of taking new space, and they never count as overlapping.
		L / R (middle) slots are centred in the band left free between that side's top and bottom corners.
		phone: the size used on phones (short side <= 500 px); hideOnPhone drops the slot there.
	HudLayout.compute(slots, w, h, opts?): Layout
		w, h: the GUI area in px (ScreenGui with IgnoreGuiInset = false: below Roblox's top bar).
		opts = { touch = false, small = (short side <= 500), gap = 8, edge = 12 (8 on phones),
		         safe = { left, right, top, bottom }? (notch / rounded-corner insets in px),
		         exclusive = { { "groupA", "groupB" } }? (pairs of groups never shown together) }
		Touch: the thumbstick zone (bottom-left 40% x 50%) and the jump button (bottom-right) are reserved; bottom
		anchors sit above them and they count in overlaps().
		Layout = { rects = { [name]: Rect }, zones = { [name]: Rect }, w, h, small, touch, hidden = { name } }
		Rect = { x, y, w, h }  (px, origin top-left)
	HudLayout.overlaps(layout, slots?, opts?): { string }   every pair that can be on screen together and intersects
	                                    ("a x b"), slots vs touch zones included; plus "name offscreen". Empty = clean.
	HudLayout.Devices: { { name, w, h, touch, small } }   phone (landscape), small phone, tablet, desktop, 4K
	HudLayout.check(slots, opts?): { string }   overlaps() on every device; each problem prefixed "device: "
	HudLayout.hits(a, b): boolean
	Client only:
	HudLayout.bind(gui: GuiObject, name, slots, opts?)   places gui at its rect now and whenever the ScreenGui resizes
	                                    (AnchorPoint 0, 0; Position / Size in offset px)
]]

export type Rect = { x: number, y: number, w: number, h: number }
export type Slot = { [string]: any }
export type Layout = {
	rects: { [string]: Rect },
	zones: { [string]: Rect },
	w: number,
	h: number,
	small: boolean,
	touch: boolean,
	hidden: { string },
	groups: { [string]: string },
}

local HudLayout = {}

local function R(x: number, y: number, w: number, h: number): Rect
	return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
end

function HudLayout.hits(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local ANCHORS = { "TL", "TC", "TR", "BL", "BC", "BR", "L", "R" } -- L / R last: they fit between the corners

-- two slots are never on screen together: the same group (modes), or an exclusive pair of groups
local function apart(ga: string?, gb: string?, opts: { [string]: any }?): boolean
	if not ga or not gb then
		return false
	end
	if ga == gb then
		return true
	end
	for _, pair in (opts and opts.exclusive) or {} do
		if (pair[1] == ga and pair[2] == gb) or (pair[1] == gb and pair[2] == ga) then
			return true
		end
	end
	return false
end

function HudLayout.compute(slots: { Slot }, w: number, h: number, opts: { [string]: any }?): Layout
	local o = opts or {}
	local small = if o.small ~= nil then o.small else math.min(w, h + 58) <= 500
	local touch = o.touch == true
	local gap = o.gap or (if small then 6 else 8)
	local edge = o.edge or (if small then 8 else 12)
	local safe = o.safe or {}
	local left, right = edge + (safe.left or 0), w - edge - (safe.right or 0)
	local top = math.max(4, edge - 4 + (safe.top or 0))
	local bottom = h - edge - (safe.bottom or 0)
	local zones: { [string]: Rect } = {}
	if touch then
		zones.thumb = if small then R(0, h * 0.5, w * 0.4, h * 0.5) else R(0, h * 0.55, w * 0.35, h * 0.45)
		zones.jump = if small then R(w - 95, h - 90, 70, 70) else R(w - 170, h - 140, 120, 120)
	end
	-- bottom anchors sit above the touch zones on their side
	local bottomOf = { L = bottom, C = bottom, R = bottom }
	if touch then
		bottomOf.L = math.min(bottom, zones.thumb.y - gap)
		bottomOf.R = math.min(bottom, zones.jump.y - gap)
	end
	local by: { [string]: { Slot } } = {}
	local hidden = {}
	local groups: { [string]: string } = {}
	local index: { [Slot]: number } = {}
	for i, s in slots do
		if small and s.hideOnPhone then
			table.insert(hidden, s.name)
		else
			local a = if table.find(ANCHORS, s.anchor) then s.anchor else "TL"
			by[a] = by[a] or {}
			table.insert(by[a], s)
			index[s] = i
			if s.group then
				groups[s.name] = s.group
			end
		end
	end
	local rects: { [string]: Rect } = {}
	-- the free vertical band on each side once the corners are placed (for the L / R middle anchors)
	local usedTop = { L = top, R = top }
	local usedBottom = { L = bottomOf.L, R = bottomOf.R }
	for _, a in ANCHORS do
		local list = by[a]
		if not list then
			continue
		end
		table.sort(list, function(x, y)
			return (x.order or index[x]) < (y.order or index[y])
		end)
		local sizes = {}
		for _, s in list do
			local sw, sh = s.w, s.h
			if small and s.phone then
				sw, sh = s.phone.w or sw, s.phone.h or sh
			end
			table.insert(sizes, { w = sw, h = sh })
		end
		local vert = if #a == 2 then string.sub(a, 1, 1) else "M"
		local horiz = if #a == 2 then string.sub(a, 2, 2) else a
		local maxRowW = if horiz == "C" then right - left else (right - left) / 2
		-- rows: a slot, plus following row = true slots that fit; a slot in the same group as the previous one
		-- (never on screen together) overlays it instead of taking new space
		local rows: { { idx: { number }, w: number, h: number, overlay: { [number]: number } } } = {}
		for i, s in list do
			local cur = rows[#rows]
			local sz = sizes[i]
			local prev = list[i - 1]
			if cur and prev and apart(s.group, prev.group, o) then
				table.insert(cur.idx, i)
				cur.overlay[i] = i - 1
				cur.h = math.max(cur.h, sz.h)
			elseif s.row and cur and cur.w + gap + sz.w <= maxRowW then
				table.insert(cur.idx, i)
				cur.w += gap + sz.w
				cur.h = math.max(cur.h, sz.h)
			else
				table.insert(rows, { idx = { i }, w = sz.w, h = sz.h, overlay = {} })
			end
		end
		local totalH = 0
		for k, rw in rows do
			totalH += rw.h + (if k > 1 then gap else 0)
		end
		local y: number
		if vert == "T" then
			y = top
		elseif vert == "B" then
			y = bottomOf[horiz] - totalH
		else
			local t0, b0 = usedTop[horiz] or top, usedBottom[horiz] or bottom
			y = (t0 + b0) / 2 - totalH / 2
		end
		local yStart = y
		for _, rw in rows do
			local x: number
			if horiz == "L" then
				x = left
			elseif horiz == "R" then
				x = right - rw.w
			else
				x = w / 2 - rw.w / 2
			end
			local placedX: { [number]: number } = {}
			for _, i in rw.idx do
				local sz = sizes[i]
				local ry = if vert == "B" then y + rw.h - sz.h else y
				local ov = rw.overlay[i]
				if ov then
					local px = placedX[ov]
					local rx = if horiz == "R" then px + sizes[ov].w - sz.w else px
					rects[list[i].name] = R(rx, ry, sz.w, sz.h)
					placedX[i] = px
				else
					placedX[i] = x
					rects[list[i].name] = R(x, ry, sz.w, sz.h)
					x += sz.w + gap
				end
			end
			y += rw.h + gap
		end
		if vert == "T" and (horiz == "L" or horiz == "R") then
			usedTop[horiz] = math.max(usedTop[horiz], yStart + totalH + gap)
		elseif vert == "B" and (horiz == "L" or horiz == "R") then
			usedBottom[horiz] = math.min(usedBottom[horiz], yStart - gap)
		end
	end
	return { rects = rects, zones = zones, w = w, h = h, small = small, touch = touch, hidden = hidden, groups = groups }
end

local function exclusive(L: Layout, a: string, b: string, opts: { [string]: any }?): boolean
	return apart(L.groups[a], L.groups[b], opts)
end

function HudLayout.overlaps(L: Layout, _slots: { Slot }?, opts: { [string]: any }?): { string }
	local out = {}
	local names = {}
	for n in L.rects do
		table.insert(names, n)
	end
	table.sort(names)
	for i, a in names do
		local ra = L.rects[a]
		if ra.x < 0 or ra.y < 0 or ra.x + ra.w > L.w or ra.y + ra.h > L.h then
			table.insert(out, a .. " offscreen")
		end
		for j = i + 1, #names do
			local b = names[j]
			if HudLayout.hits(ra, L.rects[b]) and not exclusive(L, a, b, opts) then
				table.insert(out, a .. " x " .. b)
			end
		end
		local zn = {}
		for z in L.zones do
			table.insert(zn, z)
		end
		table.sort(zn)
		for _, z in zn do
			if HudLayout.hits(ra, L.zones[z]) then
				table.insert(out, a .. " x " .. z)
			end
		end
	end
	return out
end

HudLayout.Devices = {
	{ name = "phone", w = 844, h = 390 - 58, touch = true, small = true },
	{ name = "smallPhone", w = 667, h = 375 - 58, touch = true, small = true },
	{ name = "tablet", w = 1024, h = 768 - 58, touch = true, small = false },
	{ name = "desktop", w = 1920, h = 1080 - 58, touch = false, small = false },
	{ name = "laptop", w = 1366, h = 768 - 58, touch = false, small = false },
}

function HudLayout.check(slots: { Slot }, opts: { [string]: any }?): { string }
	local out = {}
	for _, d in HudLayout.Devices do
		local o = table.clone(opts or {})
		o.touch = d.touch
		o.small = d.small
		local L = HudLayout.compute(slots, d.w, d.h, o)
		for _, p in HudLayout.overlaps(L, slots, o) do
			table.insert(out, d.name .. ": " .. p)
		end
	end
	return out
end

function HudLayout.bind(gui: GuiObject, name: string, slots: { Slot }, opts: { [string]: any }?)
	local UserInputService = game:GetService("UserInputService")
	local function apply()
		local sg = gui:FindFirstAncestorOfClass("ScreenGui")
		if not sg then
			return
		end
		local size = sg.AbsoluteSize
		local o = table.clone(opts or {})
		if o.touch == nil then
			o.touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		end
		local L = HudLayout.compute(slots, size.X, size.Y, o)
		local r = L.rects[name]
		if not r then
			gui.Visible = false
			return
		end
		gui.AnchorPoint = Vector2.zero
		gui.Position = UDim2.fromOffset(r.x, r.y)
		gui.Size = UDim2.fromOffset(r.w, r.h)
	end
	task.defer(function()
		local sg = gui:FindFirstAncestorOfClass("ScreenGui")
		if sg then
			sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
		end
		apply()
	end)
end

return HudLayout
