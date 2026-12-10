--!strict
--[[
	Models/Machine rev 4: the 10-floor arcade tower and every piece on its board (owner: world-builder).
	All pieces are built IN PLACE in world space from Models/Geo (= the frozen Layout), so they line up with the sim.

	buildCabinet(opts?): Model "Cabinet"       body, back panel, 2 towers, Pink trim, crown (roof, 6 chase bulbs with
	                                           attribute Chase), Glass (y 0..272), Fountain, Signs (TitleSign,
	                                           JackpotSign), RingTracks (Track_<k>: faint gem lines on the back wall).
	                                           Pivot (0, 0, BoardZ). World lifts its children into Machine.
	buildPegs(opts?): Model "Pegs"             Peg_<id> x148 (Cylinder O1.6 x 6, axis Z), attribute PegId
	buildKickers(opts?): Model "Kickers"       Kicker_<id> x24 slanted capsules, attribute PegId
	buildBins(opts?): Model "Bins"             Bin_<1..11> (back slab y 0..6, attributes Bin, Mult; SurfaceGui
	                                           "ValueGui" > TextLabel "Value"), BinFloor strips, Model "Dividers",
	                                           Part "BinLabels" (tilted plinth strip; SurfaceGui "LabelGui" >
	                                           TextLabel "Value_<i>"). The client writes "x7.5" into both.
	buildJackpotBin(opts?): Model "JackpotBin" PrimaryPart "Cup" (invisible, the cup centre (0, 9, BoardZ));
	                                           PointLight + BillboardGui "JackpotLabel"
	buildGemRing(k, opts?): Model "Ring_<k>"   PrimaryPart "Ring" (faint window at (0, ringY(k), BoardZ));
	                                           12 "Segment" blocks (9 x 5 oval, tube 0.6) in Theme.Gems[k]; Obsidian and
	                                           Stardust add 12 Neon "Inner" blocks; BillboardGui "Nameplate" > "Text";
	                                           Sparkles on Ring for Diamond / Stardust. Attributes Ring = k, Gem.
	                                           CanCollide/CanQuery off. Client: Moonstone pulse, Rainbow hue cycle.
	buildDropRail(k, opts?): Model "DropRail_<k>"   Deck_<k> (attribute Deck), the gem-colour Neon Edge across the
	                                           deck and both bridges, tracks, end stops, a glass front guard + rail and
	                                           an invisible Barrier (x -67..67)
	buildFloorBand(k, opts?): Model "FloorBand_<k>"   2 tower-face name boards ("4 · EXTRA HIGH") under the bridges
	buildFloorBanner(k, opts?): Model "FloorBanner_<k>"   FloorSign_<k>_<W|E> (Kit NeonSign on each deck landing's
	                                           back rail, facing the arriving climbers) and, for k >= 2,
	                                           Lock_<k>_<W|E> (Neon Pink bar across the bridge at rider-chest height;
	                                           child NeonSign "LockSign" "SPEED n"; visual only, the client hides it once unlocked)
	opts: { anchored: boolean? } (default false: welded, unanchored). World passes anchored = true.
]]

local Shared = script.Parent.Parent
local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)
local Elements = require(script.Parent.Elements)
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

local function stroke(t: TextLabel, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = C.Backboard
	s.Thickness = thickness
	s.Parent = t
end

local function label(parent: Instance, name: string, text: string, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = parent
	return t
end

local function surface(part: BasePart, name: string, pps: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.Parent = part
	return gui
end

local function floorName(k: number): string
	return string.upper(Content.Floors[k] or Config.Floors[k].Name)
end

-- 1000 -> "1K", 2.5e6 -> "2.5M" (the gate signs; the Kit's Format lives on the client)
local function short(n: number): string
	for _, u in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local div = u[1] :: number
		if n >= div then
			local v = n / div
			return (if v == math.floor(v) then string.format("%d", v) else string.format("%.1f", v)) .. (u[2] :: string)
		end
	end
	return string.format("%d", n)
end

local function multText(v: number): string
	local s = if v == math.floor(v) then string.format("%d", v) else string.format("%.1f", v)
	return string.format(Content.Fall.Bin, s)
end

-- Cabinet --------------------------------------------------------------------------------------------------------

function Machine.buildCabinet(opts: Opts?): Model
	local Z = Geo.BoardZ -- -60
	local W = Geo.HalfW -- 55
	local TOP = Geo.Top -- 272
	local m = model("Cabinet")
	local plinth = Mk.block(m, "Plinth", Vector3.new(140, 1, 20), CFrame.new(0, -0.5, Z - 4), C.Cabinet)
	Mk.block(m, "Body", Vector3.new(134, TOP, 7), CFrame.new(0, TOP / 2, Z - 9.5), C.Cabinet)
	Mk.block(m, "BackPanel", Vector3.new(W * 2, TOP, 3), CFrame.new(0, TOP / 2, Z - 4.5), C.Backboard)
	for _, s in { -1, 1 } do
		Mk.block(m, "Tower", Vector3.new(12, TOP, 9), CFrame.new(s * (W + 6), TOP / 2, Z - 1.5), C.Cabinet)
		-- the Pink frame round the playfield, slightly proud of the tower face
		Mk.neon(m, "Trim", Vector3.new(3, TOP + 3, 0.6), CFrame.new(s * (W + 1.5), (TOP + 3) / 2, Geo.GlassZ - 0.2), C.Pink)
	end
	-- crown: a deep violet box, a Pink neon brow, a cap lip, a wedge roof behind the title and 6 chase bulbs
	Mk.block(m, "Crown", Vector3.new(134, 7, 16), CFrame.new(0, TOP + 3.5, Z - 5), C.Cabinet)
	Mk.neon(m, "Trim", Vector3.new(W * 2 + 6, 3, 0.6), CFrame.new(0, TOP + 1.5, Geo.GlassZ - 0.2), C.Pink)
	Mk.block(m, "CrownCap", Vector3.new(138, 1.5, 18), CFrame.new(0, TOP + 7.75, Z - 5), C.Pink)
	Mk.wedge(m, "Roof", Vector3.new(134, 8, 12), CFrame.new(0, TOP + 12.5, Z - 8) * CFrame.Angles(0, math.pi, 0), C.Cabinet)
	for i = 0, 5 do
		local x = -55 + i * 22
		local b = Mk.ball(m, "ChaseBulb", 2.6, CFrame.new(x, TOP + 5, Geo.GlassZ + 0.4), if i % 2 == 0 then C.Pink else C.Gold, M.Neon, false)
		b.CastShadow = false
		b:SetAttribute("Chase", i + 1)
	end
	-- the front pane, full height: an INVISIBLE collider (rev 8, style.md: no Glass material anywhere; semi-transparent
	-- panes hid every semi-transparent part behind them). The Pink trim frame shows the edge.
	local glass = Mk.block(m, "Glass", Vector3.new(W * 2, TOP, 0.5), CFrame.new(0, TOP / 2, Geo.GlassZ - 0.25), Theme.GlassFront.Color, M.Default)
	glass.Transparency = 1
	glass.CastShadow = false
	-- each shaft's top edge: a solid gem-colour Neon stripe across the back panel, so the floors read as bands
	for k = 2, Geo.FloorCount do
		local st = Mk.neon(m, "ShaftStripe", Vector3.new(W * 2, Theme.ShaftStripe, 0.3), CFrame.new(0, Geo.deckY(k) - 1.6, Geo.BackZ + 0.15), Theme.GemAccent(k))
		st.CastShadow = false
	end
	-- ticket fountain anchor on the crown
	local fountain = Mk.block(m, "Fountain", Vector3.new(2, 2, 2), CFrame.new(0, TOP + 20, Geo.GlassZ + 2), C.Gold, nil, false)
	fountain.Transparency = 1
	-- ring tracks: a faint gem line on the back wall at each ring's height, over the ring's travel
	local tracks = model("RingTracks")
	tracks.Parent = m
	local reach = Config.Rings.XMax + Config.Rings.Radius
	for k = 1, Geo.FloorCount do
		local t = Mk.neon(tracks, "Track_" .. k, Vector3.new(reach * 2, 0.3, 0.2), CFrame.new(0, Geo.ringY(k), Geo.BackZ + 0.1), Theme.GemAccent(k))
		t.CastShadow = false
	end
	-- signs
	local signs = model("Signs")
	signs.Parent = m
	Mk.NeonSign.new(signs, facingSouth(Vector3.new(0, TOP + 16, Geo.GlassZ + 0.5)), Content.Signs.Marquee, {
		name = "TitleSign",
		width = 86,
		height = 13,
		depth = 1.5,
		color = C.Gold,
		lit = true,
	}, KT)
	Mk.NeonSign.new(signs, facingSouth(Vector3.new(-(W + 6.5), 18, Geo.GlassZ + 0.35)), Content.Signs.Jackpot, {
		name = "JackpotSign",
		width = 10,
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
	-- rev 8: every Layout slot (31 rows, same density on every floor). A slot holds a peg or an element (Models/
	-- Elements); slots cleared round the Vortex ("gone") are skipped; each Portal entry also builds its blue exit.
	for _, p in Geo.Layout.Pegs do
		if p.gone then
			continue
		end
		local part: BasePart
		if p.el == nil or p.el == "Peg" then
			part = Mk.cyl(m, "Peg_" .. p.id, 6, Geo.PegDiameter, CFrame.new(p.x, p.y, Geo.BoardZ) * CFrame.Angles(0, math.pi / 2, 0), C.Peg, M.Default, false)
			part:SetAttribute("PegId", p.id)
		else
			part = Elements.build(m, p)
			if p.el == "Portal" and p.exit then
				Elements.buildPortalExit(m, p)
			end
		end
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

function Machine.buildBins(opts: Opts?): Model
	local m = model("Bins")
	local first: BasePart? = nil
	-- the plinth label strip in front of the glass, leaning back so it reads from the plaza
	local strip = Mk.block(
		m,
		"BinLabels",
		Vector3.new(Geo.HalfW * 2, 2.6, 0.6),
		CFrame.new(0, 1.1, Geo.GlassZ + 1.4) * CFrame.Angles(math.rad(-35), 0, 0),
		C.Backboard,
		M.Default,
		false
	)
	local stripGui = surface(strip, "LabelGui", 24)
	for _, b in Geo.bins() do
		local slab = Mk.block(m, "Bin_" .. b.i, Vector3.new(9.4, 6, 0.6), CFrame.new(b.x, 3, Geo.BackZ + 0.3), Theme.Bins[b.i], M.Default, false)
		slab:SetAttribute("Bin", b.i)
		slab:SetAttribute("Mult", b.mult)
		local gui = surface(slab, "ValueGui", 30)
		local t = label(gui, "Value", multText(b.mult), C.Flash)
		t.Size = UDim2.fromScale(0.94, 0.62)
		t.Position = UDim2.fromScale(0.03, 0.05)
		stroke(t, 3)
		Mk.block(m, "BinFloor", Vector3.new(9.4, 0.4, 6), CFrame.new(b.x, 0.2, Geo.BoardZ), Theme.Bins[b.i], M.Default, false)
		-- the matching plinth label (strip local x runs -55..55 like the board)
		local v = label(stripGui, "Value_" .. b.i, multText(b.mult), Theme.Bins[b.i])
		v.Size = UDim2.fromScale(9 / (Geo.HalfW * 2), 0.9)
		v.Position = UDim2.fromScale((b.x - 4.5 + Geo.HalfW) / (Geo.HalfW * 2), 0.05)
		stroke(v, 2)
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
	local cup = Config.Cup
	local open: number = cup.Opening
	local outer: number = cup.Outer
	local y0: number = cup.WallBottom
	local y1: number = cup.WallTop
	local Z = Geo.BoardZ
	local wall = (outer - open) / 2
	local m = model("JackpotBin")
	local core = Mk.block(m, "Cup", Vector3.new(outer, y1 - y0, 5), CFrame.new(0, cup.Y, Z), Theme.Jackpot.Body, M.Default, false)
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
	local t = label(bb, "Text", (string.split(Content.Signs.Jackpot, "\n"))[1], C.Gold)
	stroke(t, 3)
	bb.Parent = core
	return Mk.finish(m, core, opts)
end

-- Gem Rings ------------------------------------------------------------------------------------------------------

local function oval(m: Model, name: string, y: number, a: number, b: number, tube: number, depth: number, n: number, color: Color3, material: Enum.Material, transparency: number)
	local Z = Geo.BoardZ
	for i = 0, n - 1 do
		local t0 = i / n * math.pi * 2
		local t1 = (i + 1) / n * math.pi * 2
		local p0 = Vector3.new(a * math.cos(t0), y + b * math.sin(t0), Z)
		local p1 = Vector3.new(a * math.cos(t1), y + b * math.sin(t1), Z)
		local d = p1 - p0
		local p = Mk.block(
			m,
			name,
			Vector3.new(d.Magnitude + tube * 0.5, tube, depth),
			CFrame.new((p0 + p1) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)),
			color,
			material,
			false
		)
		p.Transparency = transparency
		p.CastShadow = false
		p:SetAttribute("Seg", i + 1)
	end
end

function Machine.buildGemRing(k: number, opts: Opts?): Model
	local R = Theme.Ring
	local gem = Theme.Gems[k]
	local accent = Theme.GemAccent(k)
	local y = Geo.ringY(k)
	local width: number = R.Width
	local a = width / 2 - R.Tube / 2
	local b = R.MaxHeight / 2 - R.Tube / 2
	local m = model("Ring_" .. k)
	m:SetAttribute("Ring", k)
	m:SetAttribute("Gem", Content.Rings[k] or gem.Name)
	local window = Mk.neon(m, "Ring", Vector3.new(width - 1.6, R.MaxHeight - 1.6, 0.2), CFrame.new(0, y, Geo.BoardZ), accent, 1)
	window.CastShadow = false
	local rest = 0 -- rev 8: rings are ALWAYS solid (the "transparent rings" bug)
	oval(m, "Segment", y, a, b, R.Tube, R.Depth, R.Segments, gem.Color, gem.Material, rest)
	if gem.Inner then
		oval(m, "Inner", y, a - 0.5, b - 0.5, 0.35, R.Depth + 0.2, R.Segments, gem.Inner, M.Neon, 0)
	end
	if gem.Sparkles then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = if gem.SparkleColors then gem.SparkleColors[2] else gem.Color
		sp.Parent = window
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "Nameplate"
	bb.Size = UDim2.new(8, 0, 2, 0)
	bb.StudsOffset = Vector3.new(0, -(R.MaxHeight / 2 + 1.4), 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 250
	local t = label(bb, "Text", string.upper(Content.Rings[k] or gem.Name), accent)
	stroke(t, 2)
	bb.Parent = window
	return Mk.finish(m, window, opts)
end

-- Decks and Drop Rails (one per floor) ---------------------------------------------------------------------------

function Machine.buildDropRail(k: number, opts: Opts?): Model
	local Y = Geo.deckY(k)
	local z0, z1, zc = Geo.DeckZ0, Geo.DeckZ1, Geo.DeckZ
	local W = Geo.HalfW
	local outer = Geo.Stairs.XInner -- 67: the bridges reach the stair landings
	local railX: number = Config.Rail.XMax
	local m = model("DropRail_" .. k)
	local slab = Mk.block(m, "Deck_" .. k, Vector3.new(W * 2, 1, z1 - z0), CFrame.new(0, Y - 0.5, zc), C.Cabinet)
	slab:SetAttribute("Deck", k)
	-- one gem stripe across the deck and both bridges: the floor's colour band, read from the plaza
	local edge = Mk.neon(m, "Edge", Vector3.new(outer * 2, 1, 0.4), CFrame.new(0, Y - 0.5, z1 + 0.2), Theme.GemAccent(k))
	edge.CastShadow = false
	for _, dz in { -2.5, 2.5 } do
		Mk.block(m, "Track", Vector3.new(railX * 2 + 4, 0.5, 0.8), CFrame.new(0, Y + 0.25, zc + dz), C.Metal, M.Metal, false)
	end
	for _, s in { -1, 1 } do
		Mk.block(m, "EndStop", Vector3.new(1.2, 1.4, 6.4), CFrame.new(s * (railX + 2.6), Y + 0.7, zc), C.Pink, M.Default, false)
	end
	-- front guard (rev 8): solid Metal rails (top and mid) on posts, open between so the board stays in view, plus
	-- the invisible barrier on this outer edge (deck and bridges)
	Mk.block(m, "Rail", Vector3.new(outer * 2, 0.5, 0.6), CFrame.new(0, Y + 2.85, z1 - 0.3), C.Metal, M.Metal)
	Mk.block(m, "MidRail", Vector3.new(outer * 2, 0.4, 0.4), CFrame.new(0, Y + 1.5, z1 - 0.3), C.Metal, M.Metal)
	for i = 0, 8 do
		local x = -outer + 0.3 + i * (outer * 2 - 0.6) / 8
		Mk.block(m, "Post", Vector3.new(0.5, 2.6, 0.5), CFrame.new(x, Y + 1.3, z1 - 0.3), C.Metal, M.Metal)
	end
	-- 16 tall: above the Jump Coil's 10.8-stud jump, below the next deck (>= 23.5 up)
	local barrier = Mk.block(m, "Barrier", Vector3.new(outer * 2, 16, 0.5), CFrame.new(0, Y + 8, z1 + 0.25), C.Metal)
	barrier.Transparency = 1
	barrier.CastShadow = false
	setPivot(m, slab, CFrame.new(0, Y, zc))
	return Mk.finish(m, slab, opts)
end

-- Floor bands (tower-face name boards) ---------------------------------------------------------------------------

function Machine.buildFloorBand(k: number, opts: Opts?): Model
	local Y = Geo.deckY(k)
	local m = model("FloorBand_" .. k)
	local first: BasePart? = nil
	for _, s in { -1, 1 } do
		local board = Mk.block(m, "TowerSign", Vector3.new(10.4, 4.4, 0.4), CFrame.new(s * 61, Y - 4.2, Geo.GlassZ + 0.2), C.Backboard, M.Default, false)
		-- the gem-colour Neon frame (top and bottom bars)
		for _, dy in { -2.35, 2.35 } do
			local fr = Mk.neon(m, "Frame", Vector3.new(10.8, 0.3, 0.5), CFrame.new(s * 61, Y - 4.2 + dy, Geo.GlassZ + 0.2), Theme.GemAccent(k))
			fr.CastShadow = false
		end
		local gui = surface(board, "SignGui", 24)
		local name = label(gui, "Name", string.format("%d · %s", k, floorName(k)), C.Flash)
		name.Size = UDim2.fromScale(0.94, 0.5)
		name.Position = UDim2.fromScale(0.03, 0.06)
		stroke(name, 2)
		local mult = label(gui, "Mult", multText(Config.Floors[k].Mult), C.Gold)
		mult.Size = UDim2.fromScale(1, 0.36)
		mult.Position = UDim2.fromScale(0, 0.58)
		stroke(mult, 2)
		first = first or board
	end
	assert(first, "empty model")
	setPivot(m, first :: BasePart, CFrame.new(0, Y, Geo.GlassZ))
	return Mk.finish(m, first :: BasePart, opts)
end

-- Floor gates (rev 8: floors are BOUGHT) --------------------------------------------------------------------------

-- Lock_<k>_<side> (Model, PrimaryPart "Gate"): a frame of 3 Neon Gold bars across the bridge (the deck entry) between
-- two Cabinet posts, and a Backboard sign over it facing the arriving climber: "TREETOPS" (white) / "1K TICKETS"
-- (Gold). Visual only (the server checks ownership); the client adds the UNLOCK prompt and bursts it once bought.
function Machine.buildFloorGate(parent: Instance, k: number, side: string): Model
	local Y = Geo.deckY(k)
	local S = Geo.Stairs
	local sx = if side == "W" then -1 else 1
	local f = Config.Floors[k]
	local x = sx * (S.XInner - 5)
	local z0, z1 = Geo.DeckZ0, Geo.DeckZ1
	local span = z1 - z0
	local g = model("Lock_" .. k .. "_" .. side)
	g:SetAttribute("Floor", k)
	g:SetAttribute("Side", side)
	g:SetAttribute("Cost", f.Cost)
	local gate: BasePart? = nil
	for i, dy in { 1.2, 2.6, 4 } do
		local bar = Mk.neon(g, if i == 2 then "Gate" else "Bar", Vector3.new(0.6, 0.6, span - 1.6), CFrame.new(x, Y + dy, Geo.DeckZ), C.Gold)
		bar.CastShadow = false
		bar.CanCollide = false
		if i == 2 then
			gate = bar
		end
	end
	for _, z in { z0 + 0.4, z1 - 0.4 } do
		Mk.block(g, "GatePost", Vector3.new(0.8, 7.6, 0.8), CFrame.new(x, Y + 3.8, z), C.Cabinet, M.Default, false)
	end
	local sign = Mk.block(g, "GateSign", Vector3.new(0.4, 2.8, span), CFrame.new(x, Y + 6.2, Geo.DeckZ), C.Backboard, M.Default, false)
	local gui = surface(sign, "GateGui", 24)
	-- the face toward the stairs (outward): west gates face -X (Left), east gates +X (Right)
	gui.Face = if sx < 0 then Enum.NormalId.Left else Enum.NormalId.Right
	local name = label(gui, "Name", floorName(k), C.Flash)
	name.Size = UDim2.fromScale(0.94, 0.5)
	name.Position = UDim2.fromScale(0.03, 0.04)
	stroke(name, 2)
	local cost = label(gui, "Cost", short(f.Cost) .. " TICKETS", C.Gold)
	cost.Size = UDim2.fromScale(0.94, 0.4)
	cost.Position = UDim2.fromScale(0.03, 0.56)
	stroke(cost, 2)
	g.PrimaryPart = gate
	g.Parent = parent
	return g
end

-- Floor banners (landing name signs) and locks -------------------------------------------------------------------

function Machine.buildFloorBanner(k: number, opts: Opts?): Model
	local Y = Geo.deckY(k)
	local S = Geo.Stairs
	local f = Config.Floors[k]
	local m = model("FloorBanner_" .. k)
	local color = Theme.GemAccent(k)
	local multS = if f.Mult == math.floor(f.Mult) then string.format("%d", f.Mult) else tostring(f.Mult)
	local text = string.format(Content.Signs.Floor, string.format("%d · %s", k, floorName(k)), multS)
	local first: BasePart? = nil
	for _, side in { "W", "E" } do
		local sx = if side == "W" then -1 else 1
		-- the board stands on the landing's back rail (top at Y + 3)
		local pos = Vector3.new(sx * (S.XInner + S.XOuter) / 2, Y + 5.6, S.DeckZ0 + 0.25)
		local sign = Mk.NeonSign.new(m, facingSouth(pos), text, {
			name = "FloorSign_" .. k .. "_" .. side,
			width = 15,
			height = 5,
			color = color,
			lit = true,
		}, KT)
		sign.model:SetAttribute("Floor", k)
		sign.model:SetAttribute("Side", side)
		first = first or sign.board
		if k >= 2 then
			Machine.buildFloorGate(m, k, side)
		end
	end
	assert(first, "empty model")
	setPivot(m, first :: BasePart, CFrame.new(0, Y, Geo.DeckZ))
	return Mk.finish(m, first :: BasePart, opts)
end

return Machine
