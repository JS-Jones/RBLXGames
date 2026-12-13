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
		       carpet skip skipTip stations   (+ zones thumb, jump when touch; + ladder on phones)
		group: "deck" (only on a deck: drop, dropHint, busy) and "ground" (never on a deck: skip, skipTip, stations);
		       "slot" members (skip, skipTip, stations) are exclusive with each other (slide / station never at once).
		       The coil toggles and CARPET (directly under them, owner patch 3) are always on screen for owners.
		       Phones (patch 5): "fall" (ladder: the combo ladder during your own drop) vs "calm" (HudLayout.FallHidden:
		       the STORE / INVITE / DAILY / GOALS / STARTER rows, hidden while your drop falls).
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
HudLayout.PhoneLabelW = 80 -- the height map's floor-name column on phones (HeightMap reads it)
HudLayout.PhoneTrackW = 60 -- the height map's track on phones
-- Owner patch 5: on phones these hide while your own drop falls (Hud), and Fall/Tally's combo ladder takes their place
HudLayout.FallHidden = { "store", "invite", "daily", "goals", "starter" }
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
	local M = if small then 5 else 8
	local edge = if small then 8 else 12
	local top = if small then 4 else 8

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

	-- Left block (owner patch 4): stats, then STORE + INVITE, then DAILY + GOALS + STARTER as their own row below.
	-- Phones: a compact stats panel (one line per stat) so both rows stay above the thumbstick.
	-- Owner patch 5 ("phone layout can be scaled down some more"): phones ~17% smaller again, touch targets >= 40 px
	local bh = if small then 40 else 56
	local sh = if small then math.max(40, math.min(44, thumbTop - top - 8 - bh - 6 - bh)) else 112
	r.stats = R(edge, top, if small then 146 else 210, sh)
	local ya = r.stats.y + r.stats.h + 8 -- the corner tags (R$, +10%) poke 8 px above the row
	local bw = if small then 48 else 70
	r.store = R(edge, ya, bw, bh)
	r.invite = R(edge + bw + M, ya, bw, bh)
	local yb = ya + bh + M
	r.daily = R(edge, yb, bw, bh)
	r.goals = R(edge + bw + M, yb, if small then 58 else 96, bh)
	r.starter = R(r.goals.x + r.goals.w + M, yb, if small then 96 else 150, bh)
	-- Owner patch 5: on phones your own drop's combo ladder (Fall/Tally, a 4 + 3 grid) takes the left rows' place while
	-- they hide (group "fall" vs "calm": never on screen together)
	if small then
		r.ladder = R(edge, ya, r.starter.x + r.starter.w - edge, yb + bh - ya)
	end

	-- Centre top: Tickets and the Hype bar (phones: smaller)
	local tw0 = if small then 128 else 200
	r.tickets = R(cx - tw0 / 2, top, tw0, if small then 40 else 54)
	r.hype = R(cx - tw0 / 2, r.tickets.y + r.tickets.h + 2, tw0, if small then 8 else 14)

	-- Top-right: UPGRADES and SHOP (phones: side by side, so the map keeps its height)
	if small then
		r.shop = R(w - edge - 82, top, 82, 40)
		r.upgrades = R(r.shop.x - M - 82, top, 82, 40)
	else
		r.upgrades = R(w - edge - 160, top, 160, 56)
		r.shop = R(w - edge - 160, r.upgrades.y + 64, 160, 56)
	end
	local cornerBottom = r.shop.y + r.shop.h

	-- The height map: flush to the right edge, centred vertically, as tall as the corner buttons allow
	local labelW = if small then HudLayout.PhoneLabelW else 110
	local trackW = if small then HudLayout.PhoneTrackW else TRACK_W
	local mapLeft = w - trackW - MAP_GAP - labelW
	local topLimit = cornerBottom + M + 22 -- "TOP" sits 22 px above the track
	local scale = if touch then 0.6 else 0.52
	local mh = math.min(scale * g, 2 * (g / 2 - topLimit))
	if touch and small then
		mh = math.min(mh, 2 * ((g - 90) - M - g / 2)) -- end above the phone jump button
	end
	mh = math.max(120, mh)
	r.map = R(w - trackW, g / 2 - mh / 2, trackW, mh)
	r.mapFoot = R(mapLeft, r.map.y - 22, w - mapLeft, mh + 22)
	local mapBottom = r.map.y + r.map.h

	-- Events (pill, next, FEVER, effect chips), the coil toggles, CARPET and the ability
	local toggleVertical = false
	if small then
		-- Phones (owner patch 4: keep the centre clear): one right column just left of the map, top to bottom:
		-- event pill, next event, FEVER, coil toggles + CARPET, effect chips + ability. DROP under it.
		-- the column stays right of the centre zone (the middle 24%): on narrow phones it may touch the map's labels
		local zoneRight = w * 0.62
		local xr = mapLeft - M
		if xr - zoneRight < 92 then
			xr = mapLeft
		end
		local ds = if g < 330 then 72 else 76
		r.drop = R(xr - ds, g - 8 - ds, ds, ds)
		local pw = math.min(128, xr - (cx + 60 + M), math.floor(xr - zoneRight)) -- leaves the objective >= 120 px
		local wide = xr - pw >= r.hype.x + r.hype.w + M
		local y = if wide then cornerBottom + M else r.hype.y + r.hype.h + M
		local ph, nh, fh, gap = 26, 16, 22, 2
		if pw < 124 then
			ph, nh, fh = 22, 13, 18
		elseif not wide then
			ph, nh, fh = 24, 13, 20
		end
		r.eventPill = R(xr - pw, y, pw, ph)
		y += ph + gap
		r.eventNext = R(xr - pw, y, pw, nh)
		y += nh + gap
		r.fever = R(xr - pw, y, pw, fh)
		y += fh + gap
		if pw >= 124 then
			r.toggles = R(xr - 124, y, 82, 40)
			r.carpet = R(xr - 40, y, 40, 40)
			y += 40 + gap
			r.ability = R(xr - 40, y, 40, 40)
			r.chips = R(xr - pw, y, pw - 40 - 4, 40)
		else
			-- narrow phones (667-800 px): two 40 px buttons per row; the effect chips move to the top band between
			-- the stats panel and Tickets
			r.toggles = R(xr - pw, y, pw, 40)
			y += 40 + gap
			local half = math.max(40, math.floor((pw - 4) / 2))
			r.carpet = R(xr - pw, y, half, 40)
			r.ability = R(xr - half, y, half, 40)
			local cl = r.stats.x + r.stats.w + M
			r.chips = R(cl, top, r.tickets.x - M - cl, 40)
		end
		local hintX = (if r.thumb then r.thumb.x + r.thumb.w else 0) + M
		r.dropHint = R(hintX, g - 8 - 36, r.drop.x - M - hintX, 36)
		r.busy = R(hintX, r.dropHint.y - 4 - 30, r.drop.x - M - hintX, 30)
	else
		local xr = mapLeft - M
		local pw = 250
		local y0 = if xr - pw < r.tickets.x + r.tickets.w + M then ya else top
		r.eventPill = R(xr - pw, y0, pw, 34)
		r.eventNext = R(xr - pw, y0 + 36, pw, 22)
		r.fever = R(xr - pw, y0 + 60, pw, 32)
		r.chips = R(xr - pw, y0 + 94, pw, 44)
		r.toggles = R(xr - (2 * 76 + 6), y0 + 144, 2 * 76 + 6, 56)
		r.carpet = R(r.toggles.x, r.toggles.y + r.toggles.h + 6, r.toggles.w, 56) -- owner patch 3: right under the coils
		-- DROP: the bottom-right corner, under the map and clear of the jump button
		local ds = 132
		local dx = w - 40 - ds
		if r.jump then
			dx = math.min(dx, r.jump.x - M - ds)
		end
		local dy = math.max(mapBottom + M, g - 60 - ds)
		if dy + ds > g - 8 then
			-- no room under the map: left of it
			dx = mapLeft - M - ds
			dy = g - 24 - ds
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

	-- The objective line: centred under the Hype bar, as wide as the neighbours allow (240..520)
	do
		local oy = r.hype.y + r.hype.h + (if small then 4 else 6)
		local oh = if small then 24 else 34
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
		local sth = if small then 60 else 72
		r.stations = R(mid - sw2 / 2, g - 8 - sth, sw2, sth)
		local skw, skh = if small then 124 else 150, if small then 46 else 56
		r.skip = R(mid - skw / 2, g - (if small then 8 else 28) - skh, skw, skh)
		local tw = math.min(340, hi - lo)
		local tx = mid - tw / 2
		local tth = if small then 22 else 26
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
	if r.ladder then
		group.ladder = "fall"
		for _, n in HudLayout.FallHidden do
			group[n] = "calm"
		end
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
				or (ga == "fall" and gb == "calm")
				or (ga == "calm" and gb == "fall")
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
	-- patch 5: kit buttons carry a 44 px minimum; phone rects may be 40 px (still >= 40 px touch targets)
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
