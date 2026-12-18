--!strict
--[[
	Models/Board: the cliff board and the Drop Ledge (owner: world-builder; contract §2.3, style.md "The drop").
	Geometry from Shared/Anchors.Board (= Layout.Board): ball plane z 9, panel face z 5.5, pegs z 6..12, front pane
	z 12.5..13.5, playfield x -60..60, y 0..252.

	Board.build(opts?): Model "Board"   WORLD-SCALE, built in place (pivot = world origin). Children:
	        Panel (dark back panel, x -60..60, z 0..5.5, y 0..250), Frame (Model: Left, Right, Top, Bottom; Gold),
	        FrontPane (invisible collider z 12.5..13.5), SlotLid (invisible collider over the ball slot at deck
	        height, so nobody falls between the panel and the pane), Buttresses (faceted Cliff), Border (Marble inner
	        border + Gold row ticks, flush, non-colliding), Plinth (Marble bin plinth with a Gold lip, the plaza, 2
	        lamps), and empty Models Pegs, Kickers, Bins, BinLabels, Sockets (World fills them). Parts: ~65.
	Board.socket(parent, i): BasePart   a flush ghost socket ring (0.2 thick, non-colliding; NOT peg-shaped) for the
	        next unbought row; World moves them.
	Board.peg(kind, slot, parent): BasePart   a peg or element body at slot { id, x, y, row?, el?, ... } named
	        Peg_<id>, attributes PegId, Row, Element ("Peg" or the element kind). Non-colliding (the sim collides).
	Board.kicker(k, parent): BasePart   a side kicker capsule k { id, ax, ay, bx, by, r } named Kicker_<id> (Gold).
	Board.ledge(opts?): Model "Ledge"   WORLD-SCALE: Deck (Marble, x -62..62, z 0..6, top y 250), DropLine (Gate
	        Neon strip on the lip; the client lights the best lane), Gold waist rail on Metal posts, end rails,
	        a "DROP HERE" sign. Parts: ~17.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Elements = require(script.Parent.Elements)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local TB = Mk.Theme.Board
local TL = Mk.Theme.Ledge
local B = Anchors.Board
local G = Anchors.Ground

local Board = {}

local function invisible(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

function Board.build(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Board"
	local L, R = B.Left, B.Right
	local W = R - L
	local panel = Mk.block(m, "Panel", Vector3.new(W, G, B.Panel), CFrame.new(0, G / 2, B.Panel / 2), TB.Panel, TB.PanelMaterial or M.Marble)
	-- a Marble inner border inside the gold frame (flush on the panel face, no collision: the sim owns the balls),
	-- with Gold row ticks (every row a thin tick, every RowTickEvery rows a long one: rows read as levels)
	local border = Instance.new("Model")
	border.Name = "Border"
	border.Parent = m
	local bw = TB.BorderWidth or 4
	for _, s in { -1, 1 } do
		Mk.quiet(Mk.block(border, "Side", Vector3.new(bw, G - 2, 0.2), CFrame.new(s * (R - bw / 2), G / 2 + 1, B.Panel + 0.1), TB.Border, M.Marble, false))
		for k = 1, B.Rows do
			local long = (k - 1) % (TB.RowTickEvery or 8) == 0
			local y = B.Row1Y - B.RowStep * (k - 1)
			Mk.quiet(Mk.block(border, "Tick", Vector3.new(if long then bw else bw * 0.5, if long then 0.6 else 0.35, 0.2), CFrame.new(s * (R - (if long then bw / 2 else bw * 0.25)), y, B.Panel + 0.2), TB.RowTick, M.Default, false))
		end
	end
	Mk.quiet(Mk.block(border, "Top", Vector3.new(W, bw, 0.2), CFrame.new(0, G - bw / 2, B.Panel + 0.1), TB.Border, M.Marble, false))
	-- the bin plinth (lit Marble, Gold lip) and a small Marble plaza at the cliff foot
	local plinth = Instance.new("Model")
	plinth.Name = "Plinth"
	plinth.Parent = m
	Mk.block(plinth, "Plinth", Vector3.new(W + 2 * TB.FrameWidth + 4, 1.4, 12), CFrame.new(0, -0.3, B.Pane + 6), TB.Border, M.Marble)
	Mk.block(plinth, "Lip", Vector3.new(W + 2 * TB.FrameWidth + 4, 0.8, 0.8), CFrame.new(0, 0.6, B.Pane + 12), TB.Frame, M.Default)
	Mk.block(plinth, "Plaza", Vector3.new(160, 1, 34), CFrame.new(0, -0.6, B.Pane + 29), C.MarbleAlt, M.Marble)
	for _, s in { -1, 1 } do
		local post = Mk.Util.cylinder(plinth, { Name = "Lamp", Height = 10, Diameter = 0.8, CFrame = CFrame.new(s * 70, 5, B.Pane + 16), Color = C.Steel, Material = M.Metal }, true)
		local cap = Mk.neon(plinth, "LampCap", Vector3.new(1.6, 1.2, 1.6), CFrame.new(s * 70, 10.6, B.Pane + 16), C.Gold)
		Mk.quiet(cap)
		local l = Mk.Util.light(cap, C.Gold, 40, 1.2)
		l.Name = "Glow"
		post.Name = "Lamp"
	end
	-- the gold frame: the sides close the ball slot from the panel to past the pane
	local frame = Instance.new("Model")
	frame.Name = "Frame"
	frame.Parent = m
	local fw = TB.FrameWidth
	local depth = B.Pane + 1.5
	for _, s in { -1, 1 } do
		Mk.block(frame, if s < 0 then "Left" else "Right", Vector3.new(fw, G, depth), CFrame.new(s * (R + fw / 2), G / 2, depth / 2), TB.Frame, M.Default)
	end
	Mk.block(frame, "Top", Vector3.new(W + 2 * fw, 3, 2), CFrame.new(0, G - 1.5, B.Pane + 1), TB.Frame, M.Default)
	Mk.block(frame, "Bottom", Vector3.new(W + 2 * fw, 3.5, 2), CFrame.new(0, -0.25, B.Pane + 1.5), TB.Frame, M.Default)
	-- invisible colliders: the front pane and the lid over the slot (deck height)
	local pane = Mk.block(m, "FrontPane", Vector3.new(W, G, 1), CFrame.new(0, G / 2, B.Pane + 0.5), C.Board, M.Default)
	invisible(pane)
	local lid = Mk.block(m, "SlotLid", Vector3.new(W, 1, B.Pane - 6), CFrame.new(0, G - 0.5, (6 + B.Pane) / 2), C.Board, M.Default)
	invisible(lid)
	-- faceted Cliff buttresses either side (tops stay below the plot so nobody walks out onto them)
	local but = Instance.new("Model")
	but.Name = "Buttresses"
	but.Parent = m
	local x0 = R + fw
	for _, s in { -1, 1 } do
		local steps = { { w = 18, d = 13, y0 = 0, y1 = 96 }, { w = 15, d = 11, y0 = 96, y1 = 176 }, { w = 12, d = 9, y0 = 176, y1 = 244 } }
		for _, st in steps do
			local cx = s * (x0 + st.w / 2)
			Mk.block(but, "Rock", Vector3.new(st.w, st.y1 - st.y0, st.d), CFrame.new(cx, (st.y0 + st.y1) / 2, st.d / 2), TB.Buttress, M.Rock)
			-- a sloped cap on each step (rock read, no flat ledges)
			Mk.ramp(but, "Facet", Vector3.new(cx, st.y1, st.d), Vector3.new(cx, st.y1 + 6, 0.5), st.w, C.CliffLight, M.Rock)
		end
		-- the flared foot
		Mk.ramp(but, "Foot", Vector3.new(s * (x0 + 30), 0, 6.5), Vector3.new(s * (x0 + 18), 50, 6.5), 13, C.CliffDark, M.Rock)
	end
	for _, name in { "Pegs", "Kickers", "Bins", "BinLabels", "Sockets" } do
		local f = Instance.new("Model")
		f.Name = name
		f.Parent = m
	end
	Mk.pivotAt(m, panel, CFrame.new())
	return Mk.finish(m, panel, opts)
end

function Board.peg(kind: string?, slot: any, parent: Instance): BasePart
	local el = if kind == nil or kind == "" or kind == "Peg" then "Peg" else kind
	local body: BasePart
	if el == "Peg" then
		local pc = TB.Peg
		body = Mk.cyl(parent, "Peg_" .. tostring(slot.id), pc.Length, pc.Diameter, CFrame.new(slot.x, slot.y, B.Z) * CFrame.Angles(0, math.pi / 2, 0), pc.Color, pc.Material, false)
		Mk.quiet(body)
	else
		body = Elements.build(parent, { id = slot.id, x = slot.x, y = slot.y, el = el, ax = slot.ax, ay = slot.ay, bx = slot.bx, by = slot.by, dir = slot.dir })
	end
	body.Name = "Peg_" .. tostring(slot.id)
	body:SetAttribute("PegId", slot.id)
	body:SetAttribute("Row", slot.row or math.floor((tonumber(slot.id) or 0) / 100))
	body:SetAttribute("Element", el)
	return body
end

function Board.socket(parent: Instance, i: number): BasePart
	local p = Mk.cyl(parent, "Socket_" .. i, 0.2, 2.6, CFrame.new(0, -20, B.Panel + 0.1) * CFrame.Angles(0, math.pi / 2, 0), TB.Frame, M.Default, false)
	Mk.quiet(p)
	p.Transparency = 0.55
	return p
end

function Board.kicker(k: any, parent: Instance): BasePart
	local a = Vector3.new(k.ax, k.ay, B.Z)
	local b = Vector3.new(k.bx, k.by, B.Z)
	local d = b - a
	local cf = CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
	local r = k.r or 0.6
	local part = Mk.block(parent, "Kicker_" .. tostring(k.id), Vector3.new(d.Magnitude + r * 2, r * 2, 6), cf, TB.Peg.Color, M.Default, false)
	Mk.quiet(part)
	part:SetAttribute("PegId", k.id)
	part:SetAttribute("Element", "Kicker")
	return part
end

function Board.ledge(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Ledge"
	local L = Anchors.Ledge
	local x0, x1 = L.minX, L.maxX
	local W = x1 - x0
	local deck = Mk.block(m, "Deck", Vector3.new(W, 1, L.lipZ), CFrame.new((x0 + x1) / 2, G - 0.5, L.lipZ / 2), TL.Deck, M.Marble)
	local line = Mk.neon(m, "DropLine", Vector3.new(W, 0.2, 1), CFrame.new((x0 + x1) / 2, G + 0.05, L.lipZ - 0.9), TL.DropLine)
	Mk.quiet(line)
	-- waist rail on the lip (x -62..62) and short end rails back to the railed cliff edge
	local railZ = L.lipZ - 0.3
	local n = 8
	for i = 0, n do
		local x = x0 + W * i / n
		Mk.Util.cylinder(m, { Name = "Post", Height = 3.5, Diameter = 0.7, CFrame = CFrame.new(x, G + 1.75, railZ), Color = TL.Post, Material = M.Metal }, true)
	end
	Mk.block(m, "Rail", Vector3.new(W + 0.8, 0.5, 0.5), CFrame.new((x0 + x1) / 2, G + 3.5, railZ), TL.Rail, M.Default)
	for _, x in { x0, x1 } do
		Mk.Util.cylinder(m, { Name = "Post", Height = 3.5, Diameter = 0.7, CFrame = CFrame.new(x, G + 1.75, 0.3), Color = TL.Post, Material = M.Metal }, true)
		Mk.block(m, "EndRail", Vector3.new(0.5, 0.5, L.lipZ), CFrame.new(x, G + 3.5, L.lipZ / 2), TL.Rail, M.Default)
		Mk.block(m, "EndRail", Vector3.new(0.4, 0.4, L.lipZ), CFrame.new(x, G + 1.6, L.lipZ / 2), TL.Post, M.Metal)
	end
	-- "DROP HERE" sign hung on the rail, facing the plot
	local sign = Mk.block(m, "Sign", Vector3.new(9, 1.6, 0.3), CFrame.new(0, G + 2.5, railZ - 0.45), TL.Sign, M.Default)
	Mk.surface(sign, Enum.NormalId.Front, { Content.Signs.Ledge }, { C.Gold })
	Mk.pivotAt(m, deck, CFrame.new())
	return Mk.finish(m, deck, opts)
end

return Board
