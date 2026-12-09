--!strict
--[[
	Models/Machine: the giant arcade cabinet and every piece on its board (owner: world-builder).
	All pieces are built IN PLACE in world space from Models/Geo (Layout + contract §5-§6), so they line up with the
	sim. Each model's pivot is set explicitly (see each builder); World places them without re-pivoting.

	buildCabinet(opts?): Model "Cabinet"        pivot (0, 0, BoardZ) = the base under the board. Children that World
	                                            lifts into Machine: Glass, Signs (TitleSign, JackpotSign), Fountain.
	buildPegs(opts?): Model "Pegs"              Peg_<id> cylinders (axis Z, Ø1.6 x 6), attribute PegId
	buildKickers(opts?): Model "Kickers"        Kicker_<id> slanted bars, attribute PegId
	buildBins(opts?): Model "Bins"              Bin_<1..11>: the bin's coloured back slab (y 0..6, the part the client
	                                            flashes), attribute Bin, SurfaceGui "ValueGui" > TextLabel "Value";
	                                            Model "Dividers" (Neon Pink)
	buildJackpotBin(opts?): Model "JackpotBin"  PrimaryPart "Cup" (invisible, centred on the cup at (0, 9, BoardZ),
	                                            so the pivot is the cup centre); PointLight + BillboardGui "JackpotLabel"
	buildGoldRing(opts?): Model "GoldRing"      PrimaryPart "Ring" (faint gold window, centred at (0, 34, BoardZ)),
	                                            12 Neon "Segment" blocks (9 x 5 oval, tube 0.6), and "RingGuide"
	                                            (the gold lane stripe on the back wall; it moves with the ring)
	buildDropRail(deck, opts?): Model "DropRail_<d>"   Deck_<d> slab, tracks, end stops, front rail + barrier, and
	                                            on decks 2-3 Lock_<d> (Part; its posts and NeonSign "LockSign" are
	                                            its children) plus the deck's NeonSign "DeckSign_<d>"
	opts: { anchored: boolean? } (default false: welded, unanchored). World passes anchored = true.
]]

local Shared = script.Parent.Parent
local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local KT = Mk.KitTheme

local Machine = {}

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function facingSouth(pos: Vector3): CFrame
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1))
end

local function setPivot(m: Model, primary: BasePart, pivot: CFrame)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(pivot)
	m.PrimaryPart = primary
end

-- Cabinet --------------------------------------------------------------------------------------------------------

function Machine.buildCabinet(opts: Opts?): Model
	local Z = Geo.BoardZ
	local W = Geo.HalfW -- 55
	local TOP = Geo.Top -- 121
	local m = model("Cabinet")
	local plinth = Mk.block(m, "Plinth", Vector3.new(140, 1, 20), CFrame.new(0, -0.5, Z - 4), C.Cabinet)
	Mk.block(m, "Body", Vector3.new(134, TOP, 7), CFrame.new(0, TOP / 2, Z - 9.5), C.Cabinet)
	Mk.block(m, "BackPanel", Vector3.new(W * 2, TOP, 3), CFrame.new(0, TOP / 2, Z - 4.5), C.Backboard)
	for _, s in { -1, 1 } do
		Mk.block(m, "Tower", Vector3.new(12, TOP, 9), CFrame.new(s * (W + 6), TOP / 2, Z - 1.5), C.Cabinet)
		Mk.neon(m, "Trim", Vector3.new(3, TOP + 3, 1), CFrame.new(s * (W + 1.5), (TOP + 3) / 2, Z + 3.5), C.Pink)
	end
	-- crown: a deep violet box, a pink neon brow, a cap lip, a wedge roof behind the title and 6 chase bulbs
	Mk.block(m, "Crown", Vector3.new(134, 7, 16), CFrame.new(0, TOP + 3.5, Z - 5), C.Cabinet)
	Mk.neon(m, "Trim", Vector3.new(W * 2 + 6, 3, 1), CFrame.new(0, TOP + 1.5, Z + 3.5), C.Pink)
	Mk.block(m, "CrownCap", Vector3.new(138, 1.5, 18), CFrame.new(0, TOP + 7.75, Z - 5), C.Pink)
	-- the wedge's slope faces the plaza: its tall side is at the back
	Mk.wedge(
		m,
		"Roof",
		Vector3.new(134, 8, 12),
		CFrame.new(0, TOP + 12.5, Z - 8) * CFrame.Angles(0, math.pi, 0),
		C.Cabinet
	)
	for i = 0, 5 do
		local x = -55 + i * 22
		local b = Mk.ball(m, "ChaseBulb", 2.6, CFrame.new(x, TOP + 5, Z + 3.2), if i % 2 == 0 then C.Pink else C.Gold, M.Neon, false)
		b.CastShadow = false
		b:SetAttribute("Chase", i + 1)
	end
	-- glass front (keeps players off the board; the camera sees through)
	local glass = Mk.block(m, "Glass", Vector3.new(W * 2, TOP, 1), CFrame.new(0, TOP / 2, Z + 3.5), Theme.GlassFront.Color, M.Glass)
	glass.Transparency = Theme.GlassFront.Transparency
	glass.CastShadow = false
	-- ticket fountain anchor on the crown
	local fountain = Mk.block(m, "Fountain", Vector3.new(2, 2, 2), CFrame.new(0, TOP + 9, Z + 4), C.Gold, nil, false)
	fountain.Transparency = 1
	-- signs
	local signs = model("Signs")
	signs.Parent = m
	Mk.NeonSign.new(signs, facingSouth(Vector3.new(0, TOP + 16, Z + 3)), Content.Signs.Marquee, {
		name = "TitleSign",
		width = 86,
		height = 13,
		depth = 1.5,
		color = C.Gold,
		lit = true,
	}, KT)
	Mk.NeonSign.new(signs, facingSouth(Vector3.new(-(W + 6), 18, Z + 4.7)), Content.Signs.Jackpot, {
		name = "JackpotSign",
		width = 10.5,
		height = 7,
		depth = 0.6,
		color = C.Gold,
		lit = false,
		restTransparency = 0.5,
	}, KT)
	setPivot(m, plinth, CFrame.new(0, 0, Z))
	return Mk.finish(m, plinth, opts)
end

-- Pegs and kickers -----------------------------------------------------------------------------------------------

function Machine.buildPegs(opts: Opts?): Model
	local m = model("Pegs")
	local first: BasePart? = nil
	for _, p in Geo.pegs() do
		local part = Mk.cyl(
			m,
			"Peg_" .. p.id,
			6,
			Geo.PegDiameter,
			CFrame.new(p.x, p.y, Geo.BoardZ) * CFrame.Angles(0, math.pi / 2, 0),
			C.Peg,
			M.Default,
			false
		)
		part:SetAttribute("PegId", p.id)
		first = first or part
	end
	assert(first, "no pegs")
	setPivot(m, first, CFrame.new(0, 0, Geo.BoardZ))
	return Mk.finish(m, first, opts)
end

function Machine.buildKickers(opts: Opts?): Model
	local m = model("Kickers")
	local first: BasePart? = nil
	for _, k in Geo.kickers() do
		local a, b = Vector3.new(k.ax, k.ay, Geo.BoardZ), Vector3.new(k.bx, k.by, Geo.BoardZ)
		local d = b - a
		local cf = CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
		local part = Mk.block(m, "Kicker_" .. k.id, Vector3.new(d.Magnitude + k.r * 2, k.r * 2, 6), cf, C.Peg, M.Default, false)
		part:SetAttribute("PegId", k.id)
		first = first or part
	end
	assert(first, "no kickers")
	setPivot(m, first, CFrame.new(0, 0, Geo.BoardZ))
	return Mk.finish(m, first, opts)
end

-- Bins -----------------------------------------------------------------------------------------------------------

local function multText(v: number): string
	local s = if v == math.floor(v) then string.format("%d", v) else string.format("%.1f", v)
	return string.format(Content.Fall.Bin, s)
end

function Machine.buildBins(opts: Opts?): Model
	local m = model("Bins")
	local first: BasePart? = nil
	for _, b in Geo.bins() do
		local slab = Mk.block(
			m,
			"Bin_" .. b.i,
			Vector3.new(9.4, 6, 0.6),
			CFrame.new(b.x, 3, Geo.BackZ + 0.3),
			Theme.Bins[b.i],
			M.Default,
			false
		)
		slab:SetAttribute("Bin", b.i)
		slab:SetAttribute("Mult", b.mult)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "ValueGui"
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Brightness = 2
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		local t = Instance.new("TextLabel")
		t.Name = "Value"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, 0.62)
		t.Position = UDim2.fromScale(0.03, 0.05)
		t.Font = Theme.UI.Font
		t.TextScaled = true
		t.Text = multText(b.mult)
		t.TextColor3 = C.Flash
		local stroke = Instance.new("UIStroke")
		stroke.Color = C.Backboard
		stroke.Thickness = 3
		stroke.Parent = t
		t.Parent = gui
		gui.Parent = slab
		-- a coloured floor strip so each bin reads as a cup from the plaza
		Mk.block(m, "BinFloor", Vector3.new(9.4, 0.4, 6), CFrame.new(b.x, 0.2, Geo.BoardZ), Theme.Bins[b.i], M.Default, false)
		first = first or slab
	end
	local dividers = model("Dividers")
	dividers.Parent = m
	for _, x in Geo.dividers() do
		Mk.neon(dividers, "Divider", Vector3.new(0.8, 6, 6), CFrame.new(x, 3, Geo.BoardZ), C.Pink)
	end
	assert(first, "no bins")
	setPivot(m, first, CFrame.new(0, 0, Geo.BoardZ))
	return Mk.finish(m, first, opts)
end

-- Jackpot Bin ----------------------------------------------------------------------------------------------------

function Machine.buildJackpotBin(opts: Opts?): Model
	local cup = Config.Cup or {}
	local open: number = cup.Opening or 7
	local outer: number = cup.Outer or 9
	local y0: number = cup.WallBottom or 7
	local y1: number = cup.WallTop or 11
	local cy: number = cup.Y or 9
	local Z = Geo.BoardZ
	local wall = (outer - open) / 2
	local m = model("JackpotBin")
	local core = Mk.block(m, "Cup", Vector3.new(outer, y1 - y0, 5), CFrame.new(0, cy, Z), Theme.Jackpot.Body, M.Default, false)
	core.Transparency = 1
	Mk.block(m, "Floor", Vector3.new(outer, 1, 5), CFrame.new(0, y0 - 0.5, Z), Theme.Jackpot.Body, M.Default, false)
	for _, s in { -1, 1 } do
		local x = s * (open / 2 + wall / 2)
		Mk.block(m, "Wall", Vector3.new(wall, y1 - y0, 5), CFrame.new(x, (y0 + y1) / 2, Z), Theme.Jackpot.Body, M.Default, false)
		Mk.neon(m, "Rim", Vector3.new(wall + 0.4, 0.5, 5.4), CFrame.new(x, y1 + 0.25, Z), Theme.Jackpot.Rim)
	end
	Mk.neon(m, "Lip", Vector3.new(outer + 0.2, 0.4, 0.3), CFrame.new(0, y0 - 0.2, Z + 2.6), Theme.Jackpot.Rim)
	Mk.Util.light(core, Theme.Jackpot.Light, Theme.Jackpot.LightRange, 2)
	local bb = Instance.new("BillboardGui")
	bb.Name = "JackpotLabel"
	bb.Size = UDim2.new(9, 0, 3.2, 0)
	bb.StudsOffset = Vector3.new(0, 5, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.Text = (string.split(Content.Signs.Jackpot, "\n"))[1]
	t.TextColor3 = C.Gold
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Backboard
	stroke.Thickness = 3
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = core
	m.PrimaryPart = core
	return Mk.finish(m, core, opts)
end

-- Gold Ring ------------------------------------------------------------------------------------------------------

function Machine.buildGoldRing(opts: Opts?): Model
	local R = Theme.Ring
	local Z = Geo.BoardZ
	local y: number = (Config.Ring and Config.Ring.Y) or 34
	local width: number = (Config.Ring and Config.Ring.Width) or R.Width
	local a = width / 2 - R.Tube / 2
	local b = R.MaxHeight / 2 - R.Tube / 2
	local m = model("GoldRing")
	local window = Mk.neon(m, "Ring", Vector3.new(width - 1.6, R.MaxHeight - 1.6, 0.2), CFrame.new(0, y, Z), C.Gold, 0.88)
	for i = 0, R.Segments - 1 do
		local t0 = i / R.Segments * math.pi * 2
		local t1 = (i + 1) / R.Segments * math.pi * 2
		local p0 = Vector3.new(a * math.cos(t0), y + b * math.sin(t0), Z)
		local p1 = Vector3.new(a * math.cos(t1), y + b * math.sin(t1), Z)
		local d = p1 - p0
		Mk.neon(
			m,
			"Segment",
			Vector3.new(d.Magnitude + R.Tube * 0.5, R.Tube, R.Depth),
			CFrame.new((p0 + p1) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)),
			C.Gold
		)
	end
	-- the lane guide: a faint gold stripe on the back wall from just above the ring up to the top deck's rail
	local top = Geo.deckY(3) - 2
	local y0 = y + R.MaxHeight / 2 + 1
	Mk.neon(m, "RingGuide", Vector3.new(1.4, top - y0, 0.2), CFrame.new(0, (top + y0) / 2, Geo.BackZ + 0.15), C.Gold, R.GuideTransparency)
	return Mk.finish(m, window, opts)
end

-- Drop Rails (one per deck) --------------------------------------------------------------------------------------

local DECK_SIGN = { "DeckLow", "DeckMid", "DeckTop" }

function Machine.buildDropRail(deck: number, opts: Opts?): Model
	local Y = Geo.deckY(deck)
	local z0, z1, zc = Geo.DeckZ0, Geo.DeckZ1, Geo.DeckZ
	local W = Geo.HalfW
	local railX: number = (Config.Rail and Config.Rail.XMax) or 50
	local m = model("DropRail_" .. deck)
	local slab = Mk.block(m, "Deck_" .. deck, Vector3.new(W * 2, 1, z1 - z0), CFrame.new(0, Y - 0.5, zc), C.Cabinet)
	slab:SetAttribute("Deck", deck)
	Mk.neon(m, "Edge", Vector3.new(W * 2, 0.5, 0.4), CFrame.new(0, Y - 0.6, z1 + 0.2), C.Pink)
	for _, dz in { -2.5, 2.5 } do
		Mk.block(m, "Track", Vector3.new(railX * 2 + 4, 0.5, 0.8), CFrame.new(0, Y + 0.25, zc + dz), C.Metal, M.Metal, false)
	end
	for _, s in { -1, 1 } do
		Mk.block(m, "EndStop", Vector3.new(1.6, 2.4, 7), CFrame.new(s * (railX + 3), Y + 1.2, zc), C.Pink, M.Default, false)
	end
	-- front guard: a metal hand rail on posts plus an invisible barrier
	Mk.block(m, "Rail", Vector3.new(W * 2, 0.6, 0.6), CFrame.new(0, Y + 3.2, z1 - 0.3), C.Metal, M.Metal, false)
	for x = -W + 1, W - 1, 18 do
		Mk.block(m, "RailPost", Vector3.new(0.5, 3, 0.5), CFrame.new(x, Y + 1.5, z1 - 0.3), C.Metal, M.Metal, false)
	end
	local barrier = Mk.block(m, "Barrier", Vector3.new(W * 2, 8, 0.5), CFrame.new(0, Y + 4, z1 + 0.25), C.Metal)
	barrier.Transparency = 1
	barrier.CastShadow = false
	-- the deck's name sign on the west tower front, just below the deck
	Mk.NeonSign.new(m, facingSouth(Vector3.new(-(W + 6), Y - 5.5, Geo.BoardZ + 4.7)), Content.Signs[DECK_SIGN[deck]], {
		name = "DeckSign_" .. deck,
		width = 10.5,
		height = 5,
		color = C.Stairs,
		lit = true,
	}, KT)
	-- lock bar at the deck's west entry (decks 2-3); visual only, the client hides it once unlocked
	if deck >= 2 then
		local need = (Config.Decks and Config.Decks[deck] and Config.Decks[deck].Speed) or (if deck == 2 then 5 else 12)
		local lock = Mk.block(m, "Lock_" .. deck, Vector3.new(0.8, 0.8, z1 - z0), CFrame.new(-W - 1, Y + 3, zc), C.Pink, M.Neon, false)
		lock.CastShadow = false
		for _, z in { z0 + 0.4, z1 - 0.4 } do
			Mk.block(lock, "LockPost", Vector3.new(0.8, 6, 0.8), CFrame.new(-W - 1, Y + 3, z), C.Pink, M.Default, false)
		end
		local signPos = Vector3.new(-W - 1.5, Y + 7.2, zc)
		Mk.NeonSign.new(lock, CFrame.lookAt(signPos, signPos - Vector3.new(1, 0, 0)), string.format(Content.Signs.DeckLocked, need), {
			name = "LockSign",
			width = 7.5,
			height = 2.6,
			color = C.Pink,
			lit = true,
		}, KT)
	end
	setPivot(m, slab, CFrame.new(0, Y, zc))
	return Mk.finish(m, slab, opts)
end

return Machine
