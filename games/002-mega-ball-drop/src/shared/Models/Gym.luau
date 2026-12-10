--!strict
--[[
	Models/Gym rev 4: the training-yard stations and the Abilities stand (owner: world-builder). style.md model list.
	Every builder returns a Model built at the origin: base on y = 0, FRONT = local -Z (a station's user faces -Z;
	a stand's customers stand on its -Z side), PrimaryPart set, welded, unanchored unless opts.anchored.

	buildTreadmill(opts?)    "Treadmill"   6 W x 4.6 H x 10 L. PrimaryPart "Stand" = the belt (top y 1.0).
	                         Orange rails + console, an orange Neon "Glow" speed strip on each deck side.
	buildGymStation(opts?)   "GymStation"  8 W x 7 H x 5 D overhead-press rack. PrimaryPart "Stand" = the mat (top y 0.4);
	                         Pink uprights + crossbeam, a Metal "Bar" (y 6.2) on the uprights, 2 Pink Ball "Weight"s,
	                         a Pink Neon "Glow" strip on the front edge.
	buildJacksMat(opts?)     "JacksMat"    6 x 6 Mint disc. PrimaryPart "Stand" (top y 0.4), white Neon "Glow" ring,
	                         a floating Mint "Sign" Block on its south side (text: Content.Signs.Jacks line 2) and a Pink "Lock" Block
	                         ("SPEED n" = Jump's unlock level). Locked look (client): Stand 0.6 transparent, Lock shown;
	                         unlocked: hide Lock (Transparency 1, its LockGui disabled).
	buildAbilityStand(opts?) "AbilityStand" 14 W x 9.5 H x 8 D, the Kit ShopStand shape in Violet: PrimaryPart "Counter",
	                         CounterTop, Kick, Violet Neon "Trim", posts, Back, two awning Wedges, and 5 "Pedestal"
	                         Cylinders on the counter, each holding a gem-coloured "Orb" Ball. The prompt and the sign are
	                         added by World (Kit NeonSign "ABILITIES").
	buildSupersizePad(opts?) "SupersizePad" 12 O x ~11 H prestige landmark: PrimaryPart "Pad" (Gold disc, top y 0.8),
	                         white Neon "Rim", Gold "Pedestal", a giant pearl Mega Ball "Statue" (O7) with a ring of 8 Gold
	                         Neon "Halo" blocks. World renames the Pad to the contract's SupersizePad Part.
	buildHypeMeter(opts?)    "HypeMeter"   4 W x 60 H x 4 D: Backboard "Plinth", "Back" panel and side "Rail"s, a Pink Neon
	                         "Fill" (3 x 58 x 2, bottom at y 1.5; the client scales it from the bottom), Gold Neon "Cap".
	                         PrimaryPart "Plinth". Front = local -Z.
	opts: { anchored: boolean? }   Station glow parts are all named "Glow" (a client may brighten them while in use).
]]

local Shared = script.Parent.Parent
local Mk = require(script.Parent.Mk)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local Util = Mk.Util

local Gym = {}

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function pivotAtOrigin(primary: BasePart)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(CFrame.new())
end

local function line(s: string, i: number): string
	local parts = string.split(s, "\n")
	return parts[i] or parts[1]
end

-- Treadmill (Speed) -------------------------------------------------------------------------------------------------

function Gym.buildTreadmill(opts: Opts?): Model
	local m = model("Treadmill")
	local orange = Theme.Stats.Speed
	Mk.block(m, "Deck", Vector3.new(6, 0.6, 10), CFrame.new(0, 0.3, 0), C.Backboard)
	local belt = Mk.block(m, "Stand", Vector3.new(4.2, 0.4, 8.4), CFrame.new(0, 0.8, 0.4), C.Cabinet)
	for _, sx in { -1, 1 } do
		Mk.block(m, "Upright", Vector3.new(0.5, 3.8, 0.5), CFrame.new(sx * 2.6, 2.5, -4.5), orange)
		Mk.block(m, "Rail", Vector3.new(0.45, 0.45, 3.6), CFrame.new(sx * 2.6, 3.9, -2.9), orange)
		local strip = Mk.neon(m, "Glow", Vector3.new(0.3, 0.2, 9.6), CFrame.new(sx * 2.75, 0.62, 0), orange)
		strip.CastShadow = false
	end
	-- the console, tilted toward the runner
	Mk.block(
		m,
		"Console",
		Vector3.new(5.6, 1.4, 0.8),
		CFrame.new(0, 4.4, -4.5) * CFrame.Angles(math.rad(-25), 0, 0),
		C.Backboard
	)
	pivotAtOrigin(belt)
	return Mk.finish(m, belt, opts)
end

-- Gym station (Strength) ----------------------------------------------------------------------------------------------

function Gym.buildGymStation(opts: Opts?): Model
	local m = model("GymStation")
	local pink = Theme.Stats.Strength
	Mk.block(m, "Base", Vector3.new(8, 0.3, 5), CFrame.new(0, 0.15, 0), C.Backboard)
	local mat = Mk.block(m, "Stand", Vector3.new(4, 0.1, 3.6), CFrame.new(0, 0.35, 0), C.Cabinet)
	for _, sx in { -1, 1 } do
		Mk.block(m, "Upright", Vector3.new(0.8, 6.4, 0.8), CFrame.new(sx * 3, 3.5, 1.4), pink)
		Mk.ball(m, "Weight", 1.7, CFrame.new(sx * 4.1, 6.2, 0.8), pink, M.Default, false)
	end
	Mk.block(m, "Crossbeam", Vector3.new(6.8, 0.7, 0.8), CFrame.new(0, 7.05, 1.4), pink)
	Mk.cyl(m, "Bar", 8.2, 0.35, CFrame.new(0, 6.2, 0.8), C.Metal, M.Metal, false)
	local glow = Mk.neon(m, "Glow", Vector3.new(8, 0.2, 0.3), CFrame.new(0, 0.4, -2.35), pink)
	glow.CastShadow = false
	pivotAtOrigin(mat)
	return Mk.finish(m, mat, opts)
end

-- Jumping-jacks mat (Jump) --------------------------------------------------------------------------------------------

function Gym.buildJacksMat(opts: Opts?): Model
	local m = model("JacksMat")
	local mint = Theme.Stats.Jump
	local pad = Util.cylinder(m, {
		Name = "Stand",
		Height = 0.4,
		Diameter = 6,
		CFrame = CFrame.new(0, 0.2, 0),
		Color = mint,
		Material = M.Default,
	}, true)
	local ring = Util.cylinder(m, {
		Name = "Glow",
		Height = 0.25,
		Diameter = 6.6,
		CFrame = CFrame.new(0, 0.125, 0),
		Color = C.Flash,
		Material = M.Neon,
	}, false)
	ring.CastShadow = false
	-- the floating sign behind the user (south), readable from the plaza; text on both faces
	local sign = Mk.block(m, "Sign", Vector3.new(4.6, 1.5, 0.4), CFrame.new(0, 6.6, 3.6), mint, M.Default, false)
	local signText = string.upper(line(Content.Signs.Jacks, 2))
	Util.text(sign, "Sign", signText, C.Text, Enum.NormalId.Back, Mk.KitTheme)
	Util.text(sign, "SignFront", signText, C.Text, Enum.NormalId.Front, Mk.KitTheme)
	local lock = Mk.block(m, "Lock", Vector3.new(3.6, 1, 0.3), CFrame.new(0, 5.3, 3.6), C.Pink, M.Default, false)
	local lockText = string.format(Content.Signs.DeckLocked, Config.Floors[2].Speed)
	Util.text(lock, "Lock", lockText, C.Text, Enum.NormalId.Back, Mk.KitTheme)
	Util.text(lock, "LockFront", lockText, C.Text, Enum.NormalId.Front, Mk.KitTheme)
	pivotAtOrigin(pad)
	return Mk.finish(m, pad, opts)
end

-- Abilities stand ----------------------------------------------------------------------------------------------------

-- gem colours for the 5 ability orbs (never Gold: gold is value)
local ORB_GEMS = { 2, 3, 5, 6, 7 }

function Gym.buildAbilityStand(opts: Opts?): Model
	local m = model("AbilityStand")
	local violet = C.Violet
	local counter = Mk.block(m, "Counter", Vector3.new(14, 4, 4), CFrame.new(0, 2, 0), violet)
	Mk.block(m, "CounterTop", Vector3.new(15, 0.6, 5), CFrame.new(0, 4.3, -0.2), C.Backboard)
	Mk.block(m, "Kick", Vector3.new(14.2, 0.8, 4.2), CFrame.new(0, 0.4, 0), C.Backboard)
	local trim = Mk.neon(m, "Trim", Vector3.new(14.2, 0.4, 0.3), CFrame.new(0, 3.3, -2.05), violet)
	trim.CastShadow = false
	for _, sx in { -1, 1 } do
		Mk.block(m, "Post", Vector3.new(1.2, 11.4, 1.2), CFrame.new(sx * 7, 5.7, 3), C.Cabinet)
	end
	Mk.block(m, "Back", Vector3.new(14, 7, 0.6), CFrame.new(0, 7.8, 3.1), C.Backboard)
	-- the awning: two Wedges (a WedgePart is tall at +Z) meeting at a ridge at z 0.6 over the counter
	Mk.wedge(
		m,
		"Awning",
		Vector3.new(17, 1.6, 4.5),
		CFrame.new(0, 12.2, -1.65),
		violet,
		M.Default,
		false
	)
	Mk.wedge(
		m,
		"Awning",
		Vector3.new(17, 1.6, 3),
		CFrame.new(0, 12.2, 2.1) * CFrame.Angles(0, math.rad(180), 0),
		violet,
		M.Default,
		false
	)
	Mk.block(m, "AwningBase", Vector3.new(17, 0.4, 7.5), CFrame.new(0, 11.2, -0.15), C.Backboard, M.Default, false)
	-- 5 pedestals with gem orbs along the counter
	for i = 1, 5 do
		local x = (i - 3) * 2.8
		Util.cylinder(m, {
			Name = "Pedestal",
			Height = 1,
			Diameter = 1.4,
			CFrame = CFrame.new(x, 5.1, 0.6),
			Color = C.Backboard,
			Material = M.Default,
		}, false)
		local gem = Theme.Gems[ORB_GEMS[i]]
		local orb = Mk.ball(m, "Orb", 1.4, CFrame.new(x, 6.3, 0.6), gem.Color, M.Neon, false)
		orb.CastShadow = false
	end
	pivotAtOrigin(counter)
	return Mk.finish(m, counter, opts)
end

-- Supersize pad (prestige) --------------------------------------------------------------------------------------------

function Gym.buildSupersizePad(opts: Opts?): Model
	local m = model("SupersizePad")
	local pad = Util.cylinder(m, {
		Name = "Pad",
		Height = 0.8,
		Diameter = 12,
		CFrame = CFrame.new(0, 0.4, 0),
		Color = C.Gold,
		Material = M.Default,
	}, true)
	local rim = Util.cylinder(m, {
		Name = "Rim",
		Height = 0.5,
		Diameter = 13,
		CFrame = CFrame.new(0, 0.25, 0),
		Color = C.Flash,
		Material = M.Neon,
	}, false)
	rim.CastShadow = false
	Util.cylinder(m, {
		Name = "Pedestal",
		Height = 3.4,
		Diameter = 3,
		CFrame = CFrame.new(0, 2.5, 0),
		Color = C.Gold,
		Material = M.Default,
	}, true)
	Mk.ball(m, "Statue", 7, CFrame.new(0, 7.6, 0), C.MegaBall, Theme.Ball.Material, false)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local h = Mk.neon(
			m,
			"Halo",
			Vector3.new(2.6, 0.5, 0.5),
			CFrame.new(0, 7.6, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -5),
			C.Gold
		)
		h.CastShadow = false
	end
	pivotAtOrigin(pad)
	return Mk.finish(m, pad, opts)
end

-- Hype Meter ------------------------------------------------------------------------------------------------------------

function Gym.buildHypeMeter(opts: Opts?): Model
	local m = model("HypeMeter")
	local plinth = Mk.block(m, "Plinth", Vector3.new(6, 1.5, 6), CFrame.new(0, 0.75, 0), C.Backboard)
	Mk.block(m, "Back", Vector3.new(4, 60, 1), CFrame.new(0, 31.5, 1.5), C.Backboard)
	for _, sx in { -1, 1 } do
		Mk.block(m, "Rail", Vector3.new(0.6, 60, 4), CFrame.new(sx * 2.3, 31.5, 0), C.Backboard)
	end
	local fill = Mk.neon(m, "Fill", Vector3.new(3, 58, 2), CFrame.new(0, 1.5 + 29, 0), C.Pink)
	fill.CastShadow = false
	local cap = Mk.neon(m, "Cap", Vector3.new(5.2, 1, 4.6), CFrame.new(0, 62, 0), C.Gold)
	cap.CastShadow = false
	pivotAtOrigin(plinth)
	return Mk.finish(m, plinth, opts)
end

-- rev 8 (GDD §13.1, QA-32): the plaza GOALS board. A 30 x 18 Backboard face on 2 Cabinet posts with a Gold Neon frame,
-- a SurfaceGui "GoalsGui" (Title + Row_1..6, read-only: what you can work toward; the client may overwrite the rows)
-- on the front. PrimaryPart "Face"; World adds the NeonSign "GOALS" on top and the prompt (KitAction = "Goals").
-- Base on y = 0, front = local -Z.
function Gym.buildGoalsBoard(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "GoalsBoard"
	local W, H, y0 = 30, 18, 6
	for _, s in { -1, 1 } do
		Mk.block(m, "Post", Vector3.new(2, y0 + H, 2), CFrame.new(s * (W / 2 - 1), (y0 + H) / 2, 0.8), C.Cabinet)
	end
	local face = Mk.block(m, "Face", Vector3.new(W, H, 1), CFrame.new(0, y0 + H / 2, 0), C.Backboard)
	for _, dy in { -H / 2, H / 2 } do
		local f = Mk.neon(m, "Frame", Vector3.new(W + 0.6, 0.6, 1.2), CFrame.new(0, y0 + H / 2 + dy, 0), C.Gold)
		f.CastShadow = false
	end
	for _, dx in { -W / 2, W / 2 } do
		local f = Mk.neon(m, "Frame", Vector3.new(0.6, H, 1.2), CFrame.new(dx, y0 + H / 2, 0), C.Gold)
		f.CastShadow = false
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "GoalsGui"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = face
	local function text(name: string, t: string, y: number, h: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0.05, y)
		l.Size = UDim2.fromScale(0.9, h)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = t
		l.TextColor3 = color
		local st = Instance.new("UIStroke")
		st.Color = C.Backboard
		st.Thickness = 3
		st.Parent = l
		l.Parent = gui
		return l
	end
	local G = Content.Goals
	text("Title", string.upper(G.TabDaily) .. " + " .. string.upper(G.TabMilestones), 0.04, 0.13, C.Gold)
	local T = G.Tracks
	local floor2 = string.upper(Content.Floors[2] or Config.Floors[2].Name)
	local rows = {
		{ string.format(T.drops, "100"), C.Peg },
		{ string.format(T.rings, "50"), C.Gold },
		{ string.format(T.floors, floor2), Theme.GemAccent(2) },
		{ string.format(T.strength, 10), C.Pink },
		{ string.format(T.speed, 10), C.Stairs },
		{ string.format(T.jackpots, "1"), C.Pink },
	}
	for i, r in rows do
		text("Row_" .. i, "•  " .. r[1], 0.2 + (i - 1) * 0.125, 0.105, r[2])
	end
	face.PivotOffset = face.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, face, opts)
end

return Gym
