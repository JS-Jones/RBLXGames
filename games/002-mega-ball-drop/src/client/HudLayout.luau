--!strict
--[[
	HudLayout: where every always-on HUD element sits, for any screen (owner 2026-12-11: "re organize the UI so they
	don't overlap ... without changing them"). PURE: compute() and overlaps() use no services or Instances, so QA runs
	them headless (tests/90_ui_layout.luau). Only positions and sizes live here; looks stay in each module.

	Coordinates: pixels inside a ScreenGui with IgnoreGuiInset = false (below Roblox's top bar), origin top-left.

	HudLayout.compute(w, g, touch, small): Layout
		w, g   the GUI area (g = screen height - top bar inset, 58 on current clients)
		touch  touch controls on screen (thumbstick + jump button zones are kept clear)
		small  a phone (screen's short side <= 500)
		Layout = { rects = { [name]: Rect }, group = { [name]: string? }, overlay = {}, small, touch,
		           toggleVertical: boolean, mapLabelW: number }
		Rect = { x, y, w, h }
		Names: stats store invite daily goals starter tickets hype objective upgrades shop
		       eventPill eventNext fever chips toggles map mapFoot ability drop dropHint busy
		       carpet skip skipTip stations   (+ zones thumb, jump when touch; no starter on phones: patch 5)
		group: "deck" (only on a deck: drop, dropHint, busy) and "ground" (never on a deck: skip, skipTip, stations);
		       "slot" members (skip, skipTip, stations) are exclusive with each other (slide / station never at once).
		       The coil toggles and CARPET (directly under them, owner patch 3) are always on screen for owners.
	HudLayout.overlaps(L): { string }   every pair that can be on screen together and intersects ("a x b"),
	                                    including touch-control zones; empty = clean
	HudLayout.bind(obj, name, apply?)   client only: places obj at the rect (AnchorPoint 0,0) now and whenever its
	                                    ScreenGui resizes; apply(obj, rect, L) replaces the default placement
	HudLayout.current(): Layout?         the last layout computed by bind
	Owner patch 4 (phones were crowded): STORE + INVITE, then DAILY + GOALS + STARTER as their own row below them (all
	sizes); phones get smaller rects (compact stats, 150 px Tickets, 96 px UPGRADES / SHOP, 84-88 px DROP) and one
	right column left of the map (event pill, next, FEVER, coil toggles + CARPET, chips + ability) so the screen centre
	stays clear (tests/90_ui_layout.luau checks the middle 24% x 34% on every phone, 667 px and up). Narrow phones
	(< 146 px of column) put the effect chips in the top band between the stats and Tickets.
	Owner patch 5: everything closer to the edges (the ~17% phone scale-down was reverted after v111: patch 4 sizes), the event pill + next event right under UPGRADES / SHOP (all sizes), no STARTER
	slot on phones (the offer stays in the STORE) and a name-less phone height map under the pill, above the jump button.
	Transient overlays (modals, toasts, banners, the floor ribbon, the fall tally, the upsell card, tooltips, the BUY
	card) are deliberately on top and not part of the check.
]]

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = {
	rects: { [string]: Rect },
	group: { [string]: string },
	small: boolean,
	touch: boolean,
	toggleVertical: boolean,
	mapLabelW: number,
	w: number,
	g: number,
}

local HudLayout = {}

HudLayout.Inset = 58
HudLayout.PhoneLabelW = 0 -- owner patch 5: no floor names on the phone height map (HeightMap reads it)
HudLayout.PhoneTrackW = 72 -- the height map's track on phones (patch 4 size)
local TRACK_W = 72
local MAP_GAP = 6

local function R(x: number, y: number, w: number, h: number): Rect
	return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
end

local function hits(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
HudLayout.hits = hits

function HudLayout.compute(w: number, g: number, touch: boolean, small: boolean): Layout
	local r: { [string]: Rect } = {}
	local group: { [string]: string } = {}
	local cx = w / 2
	-- Owner patch 5: everything closer to the screen edges (all devices, mostly phones). The patch 5 ~17% phone
	-- scale-down was reverted on v111 (owner: "revert the scale to the last iteration"): patch 4 sizes, 44 px targets.
	local M = if small then 6 else 8
	local edge = if small then 4 else 6
	local top = if small then 2 else 4

	-- Touch-control zones (Roblox's TouchGui): the jump button and the thumbstick's resting area
	if touch then
		if small then
			r.jump = R(w - 95, g - 90, 70, 70)
		else
			r.jump = R(w - 170, g - 140, 120, 120)
		end
		r.thumb = R(0, g * 0.5, w * 0.4, g * 0.5)
	end
	local thumbTop = if r.thumb then r.thumb.y else g

	-- Left block (owner patch 4): stats, then STORE + INVITE, then DAILY + GOALS (+ STARTER, not on phones: patch 5)
	-- as their own row below. Phones: a compact stats panel (one line per stat) so both rows stay above the thumbstick.
	local bh = if small then 44 else 56
	local sh = if small then math.max(40, math.min(52, thumbTop - top - 8 - bh - 6 - bh)) else 112
	r.stats = R(edge, top, if small then 172 else 210, sh)
	local ya = r.stats.y + r.stats.h + 8 -- the corner tags (R$, +10%) poke 8 px above the row
	local bw = if small then 54 else 70
	r.store = R(edge, ya, bw, bh)
	r.invite = R(edge + bw + M, ya, bw, bh)
	local yb = ya + bh + M
	r.daily = R(edge, yb, bw, bh)
	r.goals = R(edge + bw + M, yb, if small then 66 else 96, bh)
	if not small then
		r.starter = R(r.goals.x + r.goals.w + M, yb, 150, bh)
	end

	-- Centre top: Tickets and the Hype bar (phones: smaller)
	local tw0 = if small then 150 else 200
	r.tickets = R(cx - tw0 / 2, top, tw0, if small then 44 else 54)
	r.hype = R(cx - tw0 / 2, r.tickets.y + r.tickets.h + 2, tw0, if small then 10 else 14)

	-- Top-right: UPGRADES and SHOP (phones: side by side, so the map keeps its height)
	if small then
		r.shop = R(w - edge - 96, top, 96, 44)
		r.upgrades = R(r.shop.x - M - 96, top, 96, 44)
	else
		r.upgrades = R(w - edge - 160, top, 160, 56)
		r.shop = R(w - edge - 160, r.upgrades.y + 64, 160, 56)
	end
	local cornerBottom = r.shop.y + r.shop.h

	-- Owner patch 5: the server-event pill (and the next event under it) right under UPGRADES / SHOP
	do
		local pw = if small then r.shop.x + r.shop.w - r.upgrades.x else r.shop.w
		local ph = if small then 24 else 34
		local nh = if small then 14 else 22
		r.eventPill = R(w - edge - pw, cornerBottom + M, pw, ph)
		r.eventNext = R(w - edge - pw, r.eventPill.y + ph + 2, pw, nh)
	end
	local eventBottom = r.eventNext.y + r.eventNext.h

	-- The height map: flush to the right edge, under the event pill. Phones (patch 5): no floor names, so it hugs the
	-- edge, and it ends above the jump button; bigger screens: centred vertically with the floor names on its left.
	local labelW = if small then HudLayout.PhoneLabelW else 110
	local trackW = if small then HudLayout.PhoneTrackW else TRACK_W
	local mapLeft = w - trackW - MAP_GAP - labelW
	local topLimit = eventBottom + M + 22 -- "TOP" sits 22 px above the track
	if small then
		local bottom = if r.jump then r.jump.y - M else g - 8
		local mh = math.max(60, math.min(0.6 * g, bottom - topLimit))
		r.map = R(w - trackW, topLimit, trackW, mh)
	else
		local scale = if touch then 0.6 else 0.52
		local mh = math.max(120, math.min(scale * g, 2 * (g / 2 - topLimit)))
		r.map = R(w - trackW, g / 2 - mh / 2, trackW, mh)
	end
	r.mapFoot = R(mapLeft, r.map.y - 22, w - mapLeft, r.map.h + 22)
	local mapBottom = r.map.y + r.map.h

	-- FEVER, the effect chips, the coil toggles, CARPET and the ability
	local toggleVertical = false
	if small then
		-- Phones (owner patch 4: keep the centre clear): one right column just left of the map, under the event pill:
		-- FEVER, coil toggles + CARPET, effect chips + ability. DROP under it.
		local zoneRight = w * 0.62
		local xr = mapLeft - M
		local ds = if g < 330 then 84 else 88
		local dr = if r.jump then math.min(xr, r.jump.x - M) else xr -- the name-less map is narrow: clear the jump button
		r.drop = R(dr - ds, g - 2 - ds, ds, ds) -- hugs the bottom edge (patch 5) so it clears the column above
		local pw = math.min(152, xr - (cx + 60 + M), math.floor(xr - zoneRight)) -- leaves the objective >= 120 px
		local y = eventBottom + M
		local fh, gap = if pw < 146 then 20 else 22, 2
		r.fever = R(xr - pw, y, pw, fh)
		y += fh + gap
		if pw >= 146 then
			r.toggles = R(xr - 146, y, 96, 44)
			r.carpet = R(xr - 46, y, 46, 44)
			y += 44 + gap
			r.ability = R(xr - 46, y, 46, 44) -- 44 tall: ends above the phone jump button
			r.chips = R(xr - pw, y, pw - 46 - 4, 44)
		else
			-- narrow phones: two 44 px buttons per row; the effect chips move to the top band between the stats panel
			-- and Tickets
			r.toggles = R(xr - pw, y, pw, 44)
			y += 44 + gap
			local half = math.max(44, math.floor((pw - 4) / 2))
			r.carpet = R(xr - pw, y, half, 44)
			r.ability = R(xr - half, y, half, 44)
			local cl = r.stats.x + r.stats.w + M
			r.chips = R(cl, top, r.tickets.x - M - cl, 44)
		end
		local hintX = (if r.thumb then r.thumb.x + r.thumb.w else 0) + M
		r.dropHint = R(hintX, g - 8 - 36, r.drop.x - M - hintX, 36)
		r.busy = R(hintX, r.dropHint.y - 4 - 30, r.drop.x - M - hintX, 30)
	else
		local xr = mapLeft - M
		local pw = 250
		local y0 = if xr - pw < r.tickets.x + r.tickets.w + M then ya else top
		r.fever = R(xr - pw, y0, pw, 32)
		r.chips = R(xr - pw, y0 + 34, pw, 44)
		r.toggles = R(xr - (2 * 76 + 6), y0 + 84, 2 * 76 + 6, 56)
		r.carpet = R(r.toggles.x, r.toggles.y + r.toggles.h + 6, r.toggles.w, 56) -- owner patch 3: right under the coils
		-- DROP: the bottom-right corner, under the map and clear of the jump button
		local ds = 132
		local dx = w - 24 - ds
		if r.jump then
			dx = math.min(dx, r.jump.x - M - ds)
		end
		local dy = math.max(mapBottom + M, g - 40 - ds)
		if dy + ds > g - 8 then
			-- no room under the map: left of it
			dx = mapLeft - M - ds
			dy = g - 16 - ds
		end
		if dx + ds > mapLeft and dy < mapBottom then
			dx = mapLeft - M - ds
		end
		r.drop = R(dx, dy, ds, ds)
		local ar = math.min(r.drop.x + r.drop.w, mapLeft - M)
		r.ability = R(ar - 72, r.drop.y - 12 - 72, 72, 72)
		-- the deck hints sit left of DROP, along its bottom
		r.dropHint = R(r.drop.x - M - 260, r.drop.y + r.drop.h - 36, 260, 36)
		r.busy = R(r.drop.x - M - 260, r.dropHint.y - 4 - 32, 260, 32)
	end

	-- The objective line: centred under the Hype bar, as wide as the neighbours allow (240..520). Hidden after the
	-- guide chain (owner patch 5), still a slot for the tutorial and guide steps.
	do
		local oy = r.hype.y + r.hype.h + (if small then 4 else 6)
		local oh = if small then 28 else 34
		local band = R(0, oy, w, oh)
		local left, right = 0, w
		for name, rr in r do
			if name ~= "map" and name ~= "mapFoot" and name ~= "thumb" and hits(band, rr) then
				if rr.x + rr.w <= cx then
					left = math.max(left, rr.x + rr.w + M)
				elseif rr.x >= cx then
					right = math.min(right, rr.x - M)
				end
			end
		end
		right = math.min(right, mapLeft - M)
		local half = math.min(cx - left, right - cx)
		local ow = math.max(120, math.min(520, 0.5 * w, 2 * half))
		r.objective = R(cx - ow / 2, oy, ow, oh)
	end

	-- The bottom slot (one at a time: SKIP on the slide, the station card)
	do
		local lo = if r.thumb then r.thumb.x + r.thumb.w + M else 0
		local hi = w
		if r.jump then
			hi = r.jump.x - M
		end
		local mid = (lo + hi) / 2
		if not touch then
			mid = cx
		end
		local sw2 = math.min(380, hi - lo)
		local sth = 72
		r.stations = R(mid - sw2 / 2, g - 8 - sth, sw2, sth)
		local skw, skh = 150, 56
		r.skip = R(mid - skw / 2, g - (if small then 8 else 28) - skh, skw, skh)
		local tth = 26
		local tw = math.min(340, hi - lo)
		local tx = mid - tw / 2
		local ty = r.skip.y - 6 - tth
		-- keep the tip clear of the right column (carpet / ability / chips) and the map: it ends left of them
		for _, n in { "carpet", "ability", "chips", "mapFoot" } do
			local o = r[n]
			if o and o.y + o.h > ty and o.y < ty + tth then
				if o.x - M - tx < 120 then
					tx = math.min(tx, lo)
				end
				tw = math.min(tw, o.x - M - tx)
			end
		end
		r.skipTip = R(tx, ty, tw, tth)
	end

	for _, n in { "drop", "dropHint", "busy" } do
		group[n] = "deck"
	end
	for _, n in { "skip", "skipTip", "stations" } do
		group[n] = "ground"
	end
	return {
		rects = r,
		group = group,
		small = small,
		touch = touch,
		toggleVertical = toggleVertical,
		mapLabelW = labelW,
		w = w,
		g = g,
	}
end

local SLOT = { skip = true, skipTip = true, stations = true }

-- Pairs that can be on screen together and intersect (and anything leaving the screen).
function HudLayout.overlaps(L: Layout): { string }
	local out = {}
	local names = {}
	for n in L.rects do
		table.insert(names, n)
	end
	table.sort(names)
	for i, a in names do
		local ra = L.rects[a]
		if a ~= "thumb" and a ~= "jump" and a ~= "map" then
			if ra.x < 0 or ra.y < 0 or ra.x + ra.w > L.w or ra.y + ra.h > L.g or ra.w <= 0 or ra.h <= 0 then
				table.insert(out, a .. " off-screen")
			end
		end
		for j = i + 1, #names do
			local b = names[j]
			local ga, gb = L.group[a], L.group[b]
			local pair = a .. "|" .. b
			local skip = (ga == "deck" and gb == "ground")
				or (ga == "ground" and gb == "deck")
				or (SLOT[a] and SLOT[b] and pair ~= "skip|skipTip" and pair ~= "skipTip|skip")
				or pair == "map|mapFoot"
				or pair == "mapFoot|map"
				or ((a == "thumb" or a == "jump") and (b == "thumb" or b == "jump"))
			if not skip and hits(ra, L.rects[b]) then
				table.insert(out, a .. " x " .. b)
			end
		end
	end
	return out
end

-- Client binding ------------------------------------------------------------------------------------------------------
local current: Layout? = nil
local binds: { { obj: GuiObject, name: string, apply: ((GuiObject, Rect, Layout) -> ())? } } = {}
local watched: { [Instance]: boolean } = {}

function HudLayout.current(): Layout?
	return current
end

local function layoutFor(gui: Instance): Layout?
	local sg = gui:FindFirstAncestorWhichIsA("ScreenGui")
	if not sg then
		return nil
	end
	local size = sg.AbsoluteSize
	if size.X < 10 or size.Y < 10 then
		return nil
	end
	local UIS = game:GetService("UserInputService")
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else size
	local touch = UIS.TouchEnabled
	local small = math.min(vp.X, vp.Y) <= 500
	local L = HudLayout.compute(size.X, size.Y, touch, small)
	current = L
	return L
end

local function place(b: { obj: GuiObject, name: string, apply: ((GuiObject, Rect, Layout) -> ())? })
	local L = layoutFor(b.obj)
	local rect = L and L.rects[b.name]
	if not L or not rect then
		return
	end
	if b.apply then
		b.apply(b.obj, rect, L)
	else
		b.obj.AnchorPoint = Vector2.zero
		b.obj.Position = UDim2.fromOffset(rect.x, rect.y)
		b.obj.Size = UDim2.fromOffset(rect.w, rect.h)
	end
	-- kit buttons and the objective carry a minimum size: never larger than the rect HudLayout gives them
	local sc = b.obj:FindFirstChildOfClass("UISizeConstraint")
	if sc and (sc.MinSize.X > rect.w or sc.MinSize.Y > rect.h) then
		sc.MinSize = Vector2.new(math.min(sc.MinSize.X, rect.w), math.min(sc.MinSize.Y, rect.h))
	end
end

function HudLayout.bind(obj: GuiObject, name: string, apply: ((GuiObject, Rect, Layout) -> ())?)
	local b = { obj = obj, name = name, apply = apply }
	table.insert(binds, b)
	local function go()
		place(b)
	end
	task.defer(go)
	local sg = obj:FindFirstAncestorWhichIsA("ScreenGui")
	if sg and not watched[sg] then
		watched[sg] = true
		sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			for _, bb in binds do
				if bb.obj:FindFirstAncestorWhichIsA("ScreenGui") == sg then
					place(bb)
				end
			end
		end)
	end
	obj.AncestryChanged:Connect(function()
		if obj.Parent then
			task.defer(go)
		end
	end)
end

return HudLayout
