--!strict
--[[
	World: builds Rumbletooth Valley and the Ghost Rex pinball table (owner: environment-artist).

	World.Build(): Model
		Builds workspace.World once and returns it; later calls return the existing model (idempotent).
		Applies Theme.Lighting.Base to Lighting (one Atmosphere named "Atmosphere").
		Contents (design/contract.md section 9):
			World.Anchors     TableOrigin, Spawn (SpawnLocation), CharacterPark, HubCameraA/B, IntroPath (Cam1..Cam3),
			                  NestRoom, NestEntry, NestEgg1..3, NestCamera, PodiumSpot1..3
			World.Table       the playfield and its named pieces (FlipperL/R, BumperL/R, NestSkull, SlingL/R, Plunger,
			                  LaneR1/O/A/R2, KickbackL/R, PotionPad_*, TarPit, SpineRamp, RampArrow, RexSkullGate)
			World.Boards      BoardLive, BoardGlobal, BoardJackpot, BoardCycle
			World.Podium, World.Nest (NestRoom + Egg1..3), World.Rim, World.Valley, World.OldBones (far landmark),
			                  World.Haunts (AmbientGhost-tagged ledge ghosts),
			                  World.Overlook
		Attributes: HeroCamera (the store/review hero shot), HeroCameraAlt.
	World.PartCount(): number   -- BaseParts under workspace.World (0 if not built)
]]

local Util = require(script.Util)
local Sky = require(script.Sky)
local Valley = require(script.Valley)
local TableBuilder = require(script.Table)
local Rim = require(script.Rim)
local Rooms = require(script.Rooms)
local Landmark = require(script.Landmark)
local Haunts = require(script.Haunts)
local Lamps = require(script.Lamps)
local NeonSigns = require(script.NeonSigns)
local Lobby = require(script.Lobby)

local Layout = Util.Layout

local World = {}

local function anchorPart(parent: Instance, name: string, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = Util.Theme.Colors.Bone
	p.Parent = parent
	return p
end

local function look(eye: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(eye, target)
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") then
		return existing
	end

	Sky.Apply()

	local world = Instance.new("Model")
	world.Name = "World"

	Valley.Build(world)
	Landmark.Build(world)
	local tbl = TableBuilder.Build(world)
	Lamps.Build(tbl)
	NeonSigns.Build(tbl)
	local rim = Rim.Build(world)
	local rooms = Rooms.Build(world)
	local lobby = Lobby.Build(world, world:FindFirstChild("Rim") :: Model)
	Haunts.Build(world)

	-- Anchors (contract 9)
	local anchors = Instance.new("Folder")
	anchors.Name = "Anchors"
	anchors.Parent = world

	anchorPart(anchors, "TableOrigin", Util.Config.Table.Origin)

	local spawn = lobby.spawn -- the terrace spawn (GDD 26.3); the Overlook one is disabled
	spawn.Name = "Spawn"
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.Parent = anchors

	anchorPart(anchors, "CharacterPark", rooms.park)

	local hubTarget = Layout.toWorld(0, 150, 0)
	anchorPart(anchors, "HubCameraA", look(Layout.toWorld(-50, 360, 70), hubTarget))
	anchorPart(anchors, "HubCameraB", look(Layout.toWorld(50, 360, 70), hubTarget))

	local intro = Instance.new("Folder")
	intro.Name = "IntroPath"
	intro.Parent = anchors
	anchorPart(intro, "Cam1", look(Layout.toWorld(-60, 430, 120), Layout.toWorld(0, 200, 0)))
	anchorPart(intro, "Cam2", look(Layout.toWorld(-30, 300, 70), Layout.toWorld(-66, 257, 36)))
	anchorPart(intro, "Cam3", look(Layout.toWorld(20, 150, 45), Layout.toWorld(0, 228, 8)))

	anchorPart(anchors, "NestRoom", rooms.nest.centre)
	anchorPart(anchors, "NestEntry", rooms.nest.entry)
	for i, cf in rooms.nest.eggs do
		anchorPart(anchors, "NestEgg" .. i, cf)
	end
	anchorPart(anchors, "NestCamera", rooms.nest.camera)

	for i, cf in rim.podiumSpots do
		anchorPart(anchors, "PodiumSpot" .. i, cf)
	end

	-- Hero shots. style.md asks for eye (75, -45, h 60) -> (-5, 175, 0); render_map's 70 degree HORIZONTAL field of
	-- view crops the Tar Pit and the Rim from that eye, so the eye pulls back and up along the same line of sight.
	world:SetAttribute("HeroCamera", look(Layout.toWorld(55, -125, 108), Layout.toWorld(-5, 190, 0) + Vector3.new(0, 14, 0)))
	world:SetAttribute("HeroCameraAlt", look(Layout.toWorld(-135, 300, 105), Layout.toWorld(10, 120, 0)))

	-- Everything static is anchored
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end

	world.Parent = workspace
	return world
end

function World.PartCount(): number
	local world = workspace:FindFirstChild("World")
	if not world then
		return 0
	end
	local n = 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return World
