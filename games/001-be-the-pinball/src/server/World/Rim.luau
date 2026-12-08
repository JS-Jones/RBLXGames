--!strict
--[[
	World/Rim: the back cliff behind the top rail (owner: environment-artist).
	A sheer Stone face, a level terrace at world y 104 holding the Podium, the cliff boards, the Marquee, Ranger Pip's
	signs and the ValleyArch, and the cliff rising behind with fossil arches and dead trees (style.md "The Rim").

	Rim.Build(world: Model): { podiumSpots: { CFrame } }
	Rim.TERRACE_Y
	Rim.point(x, y): Vector3       world point on the terrace top at table (x, y)
]]

local Util = require(script.Parent.Util)
local Signs = require(script.Parent.Signs)
local Valley = require(script.Parent.Valley)

local Theme = Util.Theme
local Layout = Util.Layout
local C = Theme.Colors
local M = Theme.Materials

local Rim = {}

Rim.TERRACE_Y = 104
local TY = Rim.TERRACE_Y
local X0, X1 = -178, 190
Rim.X0, Rim.X1 = X0, X1

-- World point on a level surface at world height wy above table (x, y).
local function levelPoint(x: number, y: number, wy: number): Vector3
	-- world y = 30 + cos8 * h + sin8 * y  ->  solve h, then take the world point
	local tilt = math.rad(Util.Config.Table.TiltDeg)
	local origin = Util.Config.Table.Origin.Position
	local h = (wy - origin.Y - math.sin(tilt) * y) / math.cos(tilt)
	return Layout.toWorld(x, y, h)
end

function Rim.point(x: number, y: number): Vector3
	return levelPoint(x, y, TY)
end

local function fallbackBoard(width: number, height: number, trim: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Board"
	local frame = Util.part(m, {
		Name = "Frame",
		Size = Vector3.new(width + 4, height + 4, 2),
		CFrame = CFrame.new(0, (height + 4) / 2, 0),
		Color = C.Stone,
		Material = M.Stone,
	})
	Util.part(m, {
		Name = "Face",
		Size = Vector3.new(width, height, 0.6),
		CFrame = CFrame.new(0, (height + 4) / 2, 1.1) * CFrame.Angles(0, math.pi, 0),
		Color = C.Bark,
		Material = M.Bone,
	})
	Util.part(m, {
		Name = "Cap",
		Size = Vector3.new(width + 6, 1.2, 3),
		CFrame = CFrame.new(0, height + 4.6, 0.3),
		Color = C.Bone,
		Material = M.Bone,
	})
	for _, s in { -1, 1 } do
		Util.part(m, {
			Name = "Trim",
			Size = Vector3.new(0.6, height, 0.4),
			CFrame = CFrame.new(s * (width / 2 + 1.2), (height + 4) / 2, 1.2),
			Color = trim,
			Material = M.Glow,
			CastShadow = false,
		})
	end
	m.PrimaryPart = frame
	m.WorldPivot = CFrame.new()
	return m
end

local function board(parent: Instance, name: string, kind: string, width: number, height: number, base: Vector3): Model
	local m = Util.model("Board", kind, width, height)
		or fallbackBoard(width, height, if kind == "Jackpot" then C.Crown else C.Glow)
	m.Name = name
	Util.placeLocal(m, CFrame.new(base))
	local face = m:FindFirstChild("Face", true)
	if face and face:IsA("BasePart") then
		Util.orientFront(m, face, Vector3.new(0, 0, 1))
	end
	m.Parent = parent
	return m
end

local function fallbackPodium(): Model
	local m = Instance.new("Model")
	m.Name = "Podium"
	local steps = { { 0, 14, C.Gold }, { -18, 10, C.Silver }, { 18, 7, C.Bronze } }
	local first: BasePart? = nil
	for i, s in steps do
		local x, h, col = s[1], s[2], s[3]
		local step = Util.part(m, {
			Name = "Step" .. i,
			Size = Vector3.new(16, h - 1, 16),
			CFrame = CFrame.new(x, (h - 1) / 2, 0),
			Color = C.Stone,
			Material = M.Stone,
		})
		local top = Util.part(m, {
			Name = "Top" .. i,
			Size = Vector3.new(17, 1, 17),
			CFrame = CFrame.new(x, h - 0.5, 0),
			Color = C.Bone,
			Material = M.Bone,
		})
		Util.part(m, {
			Name = "Strip" .. i,
			Size = Vector3.new(14, 1, 0.4),
			CFrame = CFrame.new(x, h - 2.5, 8.1),
			Color = col,
			Material = M.Glow,
			CastShadow = false,
		})
		local att = Instance.new("Attachment")
		att.Name = "Anchor" .. i
		att.Position = Vector3.new(0, 0.5, 0)
		att.Parent = top
		first = first or step
	end
	m.PrimaryPart = first
	m.WorldPivot = CFrame.new()
	return m
end

function Rim.Build(world: Model): { podiumSpots: { CFrame } }
	local rim = Instance.new("Model")
	rim.Name = "Rim"
	rim.Parent = world
	local rng = Random.new(2024)

	local zFront = Layout.toWorld(0, 322, 0).Z
	local zBack = Rim.point(0, 372).Z
	-- Sheer face + terrace
	Util.wbox(rim, X0, X1, -6, TY - 2.5, zFront, zBack - 2, C.StoneDark, M.Stone, "RimFace")
	Util.wbox(rim, X0, X1, TY - 2.6, TY, zFront - 1.5, zBack - 2, C.Stone, M.Stone, "Terrace")
	Util.wbox(rim, X0, X1, TY - 3, TY + 0.6, zFront + 0.4, zFront - 1.8, C.StoneLight, M.Stone, "TerraceLip")

	-- The back cliff, rising to about h 90, in stepped strata
	local segs = 7
	local segW = (X1 - X0) / segs
	for i = 0, segs - 1 do
		local xa = X0 + i * segW - 2
		local xb = xa + segW + 4
		local top = 160 + rng:NextNumber(-6, 18)
		if i == 3 then
			top = 166 -- behind the boards and the Marquee
		end
		local z0, z1 = zBack - 1, zBack - 78
		Util.wbox(rim, xa, xb, -6, top - 30, z0, z1, C.StoneDark, M.Stone, "BackCliff", rng:NextNumber(-2, 2))
		Util.wbox(rim, xa + 2, xb - 2, top - 31, top, z0 - 3, z1, C.Stone, M.Stone, "BackCliff", rng:NextNumber(-3, 3))
		Util.wbox(rim, xa + 3.5, xb - 3.5, top - 0.5, top + 2.5, z0 - 4, z1 + 4, C.StoneLight, M.Stone, "BackCliffCap", rng:NextNumber(-3, 3))
		-- a dead tree on most cliff tops
		if i ~= 3 then
			local tx = (xa + xb) / 2 + rng:NextNumber(-12, 12)
			Valley.tree(rim, Vector3.new(tx, top + 2.2, z0 - 20 + rng:NextNumber(-6, 6)), rng:NextNumber(24, 36), 400 + i, rng:NextNumber(-6, 6))
		end
	end

	-- Cliff boards (contract 9): workspace.World.Boards
	local boards = Instance.new("Model")
	boards.Name = "Boards"
	boards.Parent = world
	local backZ = zBack - 1
	-- a dark backing slab ties the centre boards to the cliff face
	Util.wbox(rim, -44, 44, Layout.toWorld(0, 372, 44).Y, Layout.toWorld(0, 372, 90).Y, backZ + 3, backZ - 2, C.StoneDark, M.Stone, "BoardBacking")
	local cyc = Layout.toWorld(0, 372, 48)
	board(boards, "BoardCycle", "Cycle", 70, 9, Vector3.new(0, cyc.Y, backZ + 4))
	local jack = Layout.toWorld(0, 372, 61.5)
	local jackpot = board(boards, "BoardJackpot", "Jackpot", 70, 22, Vector3.new(0, jack.Y, backZ + 4))
	for _, spec in { { "BoardLive", "Live", -70 }, { "BoardGlobal", "Top", 70 } } do
		local p = Rim.point(spec[3] :: number, 352)
		Util.wbox(rim, p.X - 20, p.X + 20, TY - 1, TY + 6, p.Z - 4, p.Z + 4, C.Stone, M.Stone, "BoardPlinth")
		board(boards, spec[1] :: string, spec[2] :: string, 40, 30, Vector3.new(p.X, TY + 6, p.Z))
	end

	-- The Marquee on top of the jackpot frame
	local jackTop = jackpot:GetBoundingBox()
	local _, jackSize = jackpot:GetBoundingBox()
	local marqueeBase = Vector3.new(0, jackTop.Position.Y + jackSize.Y / 2 + 0.5, backZ + 4)
	local viewer = Layout.toWorld(0, 0, 60)
	Signs.make(rim, "Marquee", "Marquee", 90, 18, "Marquee", CFrame.lookAt(marqueeBase, Vector3.new(viewer.X, marqueeBase.Y, viewer.Z)), viewer)

	-- The Podium at table (0, 345), facing down-table
	local podium = Util.model("Podium") or fallbackPodium()
	podium.Name = "Podium"
	local pp = Rim.point(0, 345)
	Util.placeLocal(podium, CFrame.new(pp))
	podium.Parent = world
	local spots: { CFrame } = {}
	for i = 1, 3 do
		local att = podium:FindFirstChild("Anchor" .. i, true)
		local pos: Vector3
		if att and att:IsA("Attachment") then
			pos = att.WorldPosition
		else
			local fx = ({ 0, -18, 18 })[i]
			local fh = ({ 14, 10, 7 })[i]
			pos = pp + Vector3.new(fx, fh, 0)
		end
		spots[i] = CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1))
	end

	-- Two fossil arches framing the Podium, and ferns along the terrace
	for _, s in { -1, 1 } do
		local p = Rim.point(s * 44, 356)
		Valley.arch(rim, CFrame.new(p - Vector3.new(0, 1, 0)) * CFrame.Angles(0, math.rad(s * 12), 0), 34)
	end
	for _ = 1, 8 do
		local x = rng:NextNumber(-150, 160)
		if x > -60 and math.abs(x) > 34 and math.abs(math.abs(x) - 70) > 24 then -- x < -60 is the lobby
			Valley.fern(rim, Rim.point(x, rng:NextNumber(326, 334)), rng:NextNumber(4, 8), rng:NextNumber(0, 360))
		end
	end

	-- Ranger Pip's signs and the ValleyArch
	local tableCentre = Layout.toWorld(0, 120, 0)
	local function faceTable(p: Vector3): CFrame
		return CFrame.lookAt(p, Vector3.new(tableCentre.X, p.Y, tableCentre.Z))
	end
	local feed = Rim.point(-40, 326) -- clear of the lobby cluster (World/Lobby)
	Signs.make(rim, "PipFeedSign", "PipFeed", 18, 9, "Ranger", faceTable(feed), tableCentre)
	local prints = Rim.point(122, 333)
	Signs.make(rim, "PipPrintsSign", "PipPrints", 18, 9, "Ranger", faceTable(prints), tableCentre)
	local potions = Valley.ledgePoint(Valley.LEFT, 2, 122, 0.5)
	Signs.make(rim, "PipPotionsSign", "PipPotions", 16, 8, "Ranger", faceTable(potions), tableCentre)

	-- The ValleyArch: Models.Sign "Stone" is itself an arch (a lintel on two pillars); the fallback adds pillars
	local archC = Rim.point(-148, 350)
	local archFace = CFrame.lookAt(archC, archC + Vector3.new(0, 0, 10))
	if Util.Models and Util.Models.Sign then
		Signs.make(rim, "ValleyArch", "ValleyArch", 44, 12, "Stone", archFace, archC + Vector3.new(0, 20, 200))
	else
		for _, dx in { -21, 21 } do
			Util.wbox(rim, archC.X + dx - 3, archC.X + dx + 3, TY - 1, TY + 30, archC.Z - 3, archC.Z + 3, C.Stone, M.Stone, "ArchPillar")
		end
		Signs.make(rim, "ValleyArch", "ValleyArch", 50, 11, "Stone", archFace + Vector3.new(0, 30, 0), archC + Vector3.new(0, 36, 200))
	end

	return { podiumSpots = spots }
end

return Rim
