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

return Gym
