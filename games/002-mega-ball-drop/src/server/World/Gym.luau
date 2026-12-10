--!strict
--[[
	World/Gym: the training yard, the Abilities stand and the plaza stands (owner: world-builder).
	rev 8: Jump is removed: no Jumping Jacks stations (Layout ids 9-12 are skipped) and no SUPER JUMP signs.
	Positions come from Models/Anchors (mirrored into Layout.Stations), so the server and the world agree.

	Gym.Build(world)
	  World.Gym                Model: Station_<1..8> + Signs (YardSign, RowSign_Run / _Lift)
	    Station_<id>           Model (attributes StationId, Kind = "Run" | "Lift"), PrimaryPart "Stand"
	                           (attribute StationId). Stand holds ProximityPrompt "TrainPrompt" (attribute StationId,
	                           HoldDuration 0.5, RequiresLineOfSight false); the server connects Triggered.
	                           Stand top centre = Layout.Stations[id].pos; Stand.CFrame.LookVector = the facing (north).
	  World.AbilityStand       Model (attributes KitAction = "Shop", Tab = "abilities"); its Counter holds
	                           ProximityPrompt "KitPrompt" (same attributes). NeonSign "AbilitySign" on top.
	  World.SupersizePad       Part (Gold disc; attribute KitAction = "Supersize") with ProximityPrompt "SupersizePrompt"
	                           (KitAction = "Supersize"); the pedestal, pearl statue, halo and NeonSign are its children
	  World.GoalsBoard         Model (KitAction = "Goals"): Face with SurfaceGui "GoalsGui" and ProximityPrompt "KitPrompt"
	                           (KitAction "Goals", "Open GOALS"), NeonSign "GoalsSign"; west plaza, facing the spawn
	  World.HypeMeter          Model: Plinth, Back, Rails, Neon "Fill" (client scales it), Cap, NeonSign "HypeSign"
	  World.PassStand          Model (KitAction = "Passes"): Counter with ProximityPrompt "KitPrompt" (KitAction "Passes"),
	                           Pass_<Key> display tiles (attributes Pass, KitAction), the 3 item pedestals, NeonSign "PassSign"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Layout: any = require(Shared:WaitForChild("Layout") :: ModuleScript)
local KitWorld = ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World")
local Util: any = require(KitWorld:WaitForChild("Util") :: ModuleScript)
local NeonSign: any = require(KitWorld:WaitForChild("NeonSign") :: ModuleScript)

local C = Theme.Colors
local KT = Util.theme(Theme)
local A = Models.Geo.Anchors

local Gym = {}

local ANCHORED = { anchored = true }

local KINDS = {
	Run = { build = "buildTreadmill", sign = Content.Signs.Treadmill, color = Theme.Stats.Speed },
	Lift = { build = "buildGymStation", sign = Content.Signs.Gym, color = Theme.Stats.Strength },
}

local function firstLine(s: string): string
	return string.split(s, "\n")[1]
end

local function station(parent: Instance, id: number, kind: string, pos: Vector3)
	local k = KINDS[kind]
	local m: Model = Models[k.build](ANCHORED)
	local stand = m.PrimaryPart :: BasePart
	-- pos is the Stand's top centre; every station stands on the plaza (its pivot = its base centre at y 0)
	m:PivotTo(CFrame.new(pos.X, 0, pos.Z))
	m.Name = "Station_" .. id
	m:SetAttribute("StationId", id)
	m:SetAttribute("Kind", kind)
	stand:SetAttribute("StationId", id)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TrainPrompt"
	prompt.ActionText = Content.Prompts.Train
	prompt.ObjectText = firstLine(k.sign)
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("StationId", id)
	prompt.Parent = stand
	m.Parent = parent
end

local function buildYard(world: Model)
	local gym = Instance.new("Model")
	gym.Name = "Gym"
	for id, s in Layout.Stations do
		-- rev 8: Jump is removed, so the Jumping Jacks row (Layout ids 9-12) is not built
		if s.kind ~= "Jacks" then
			station(gym, id, s.kind, s.pos)
		end
	end

	local signs = Instance.new("Model")
	signs.Name = "Signs"
	signs.Parent = gym
	local spawnAt = Vector3.new(0, 0, 75)
	-- rev 9: two yards either side of the spawn (Run west, Lift east). A plaque at each row's inner end (toward the
	-- spawn) and the yard title high over each row's north edge (walk under it), angled at the spawn.
	for i, row in A.GymRows do
		local xs = row.xs
		local x0, x1 = math.min(xs[1], xs[#xs]), math.max(xs[1], xs[#xs])
		local inner = if math.abs(x0) < math.abs(x1) then x0 - 8 * math.sign(x1) else x1 + 8 * math.sign(-x0)
		local pos = Vector3.new(inner, 3.6, row.z)
		NeonSign.new(signs, CFrame.lookAt(pos, Vector3.new(spawnAt.X, pos.Y, spawnAt.Z)), KINDS[row.kind].sign, {
			name = "RowSign_" .. row.kind,
			width = 8,
			height = 2.8,
			color = KINDS[row.kind].color,
			postHeight = 2.2,
			lit = true,
		}, KT)
		local tpos = Vector3.new((x0 + x1) / 2, 12.5, row.z - 7.5)
		NeonSign.new(signs, CFrame.lookAt(tpos, Vector3.new(tpos.X * 0.6, tpos.Y, spawnAt.Z + 20)), Content.Signs.TrainingYard, {
			name = if i == 1 then "YardSign" else "YardSign_" .. row.kind,
			width = 18,
			height = 4.4,
			color = C.Peg,
			postHeight = 10.3,
			lit = true,
		}, KT)
	end
	gym.Parent = world
end

local function buildAbilityStand(world: Model)
	local m: Model = Models.buildAbilityStand(ANCHORED)
	m:PivotTo(A.AbilityStand)
	local title = Content.Signs.Abilities or (Content.Buttons.Ability .. "\n" .. Content.Buttons.Shop)
	local counter = m.PrimaryPart :: BasePart
	local prompt = Util.prompt(counter, Content.Prompts.Abilities or Content.Buttons.Shop, firstLine(title), "Shop", 10)
	prompt:SetAttribute("Tab", "abilities")
	m:SetAttribute("KitAction", "Shop")
	m:SetAttribute("Tab", "abilities")
	NeonSign.new(m, A.AbilityStand * CFrame.new(0, 15.6, -1), title, {
		name = "AbilitySign",
		width = 14,
		height = 3.6,
		color = C.Violet,
		lit = true,
	}, KT)
	m.Name = "AbilityStand"
	m.Parent = world
end

local function buildSupersize(world: Model)
	local m: Model = Models.buildSupersizePad(ANCHORED)
	m:PivotTo(A.SupersizePad)
	local pad = m.PrimaryPart :: BasePart
	local title = Content.Signs.SupersizePad
	local prompt = Util.prompt(pad, Content.Prompts.Supersize, firstLine(title), "Supersize", 12)
	prompt.Name = "SupersizePrompt"
	-- the contract anchor is a Part: the pad carries the name, the rest of the landmark hangs under it
	pad.Name = "SupersizePad"
	pad:SetAttribute("KitAction", "Supersize")
	for _, child in m:GetChildren() do
		if child ~= pad then
			child.Parent = pad
		end
	end
	pad.Parent = world
	m:Destroy()
	NeonSign.new(pad, A.SupersizePad * CFrame.new(0, 15, 0), title, {
		name = "SupersizeSign",
		width = 13,
		height = 4,
		color = C.Gold,
		lit = true,
	}, KT)
end

local function buildHype(world: Model)
	local m: Model = Models.buildHypeMeter(ANCHORED)
	m:PivotTo(A.HypeMeter)
	NeonSign.new(m, A.HypeMeter * CFrame.new(0, 66, 0), Content.Signs.Hype, {
		name = "HypeSign",
		width = 9,
		height = 3,
		color = C.Pink,
		lit = true,
	}, KT)
	m.Parent = world
end

local function buildPassStand(world: Model)
	local m: Model = Models.buildPassStand(ANCHORED)
	m:PivotTo(A.PassStand)
	local title = Content.Robux.StandSign
	local counter = m.PrimaryPart :: BasePart
	Util.prompt(counter, Content.Robux.Title, firstLine(title), "Passes", 10)
	m:SetAttribute("KitAction", "Passes")
	NeonSign.new(m, A.PassStand * CFrame.new(0, 14.2, -0.6), title, {
		name = "PassSign",
		width = 15,
		height = 3.8,
		color = C.Gold,
		lit = true,
	}, KT)
	m.Parent = world
end

-- rev 8 (QA-32): the plaza GOALS board; its prompt (KitAction = "Goals") opens the client's Goals panel
local function buildGoals(world: Model)
	local m: Model = Models.buildGoalsBoard(ANCHORED)
	m:PivotTo(A.GoalsBoard)
	local face = m.PrimaryPart :: BasePart
	local G = Content.Goals
	-- the face hangs 14..32 up: the reach covers players standing below it
	Util.prompt(face, G.OpenPrompt, G.Button, "Goals", 28)
	m:SetAttribute("KitAction", "Goals")
	NeonSign.new(m, A.GoalsBoard * CFrame.new(0, 35.6, 0), G.BoardSign, {
		name = "GoalsSign",
		width = 18,
		height = 4.4,
		color = C.Gold,
		lit = true,
	}, KT)
	m.Parent = world
end

function Gym.Build(world: Model)
	buildGoals(world)
	buildPassStand(world)
	buildSupersize(world)
	buildHype(world)
	buildYard(world)
	buildAbilityStand(world)
end

return Gym
