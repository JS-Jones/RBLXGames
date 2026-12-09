--!strict
--[[
	World: builds Mega Ball Drop's playable space (owner: world-builder). design/contract.md §5 anchors.

	World.Build(): Model   idempotent: returns workspace.World if it exists. Everything static is anchored.
		workspace.World
		  Machine        the cabinet + board (World/Machine)
		  Stairs         west switchbacks + deck bridges        Slide      east helix + run-out + catch pad
		  BallPile       at Models.Anchors.Pile.Center (= Layout.Pile), with its sign and the CLIMB arch over the stair foot
		  UpgradeBooth   the kit CollectionStand, moved and renamed (KitPrompt KitAction = "Upgrades")
		  KitLobby       the kit plaza: Spawn, ShopStand (M2 skins), BoardWall.BoardFace
		  Scenery        lawn, edge barriers, trees, lamps, hills, clouds
		Attribute HeroCamera (CFrame): the store thumbnail angle.
	World.partCount(): number   parts under workspace.World
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local KitWorld = ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World")
local Util: any = require(KitWorld:WaitForChild("Util") :: ModuleScript)
local NeonSign: any = require(KitWorld:WaitForChild("NeonSign") :: ModuleScript)

local Sky = require(script.Sky)
local MachineWorld = require(script.Machine)
local Plaza = require(script.Plaza)
local Scenery = require(script.Scenery)

local Geo = Models.Geo
local C = Theme.Colors
local KT = Util.theme(Theme)

local World = {}

local ANCHORED = { anchored = true }

local function buildPile(world: Model)
	local pile = Models.buildBallPile(ANCHORED)
	pile:PivotTo(CFrame.new(Geo.PileCenter))
	-- the pile sign on posts at the pile's west side (out of the spawn's sightline to the bins), facing the plaza
	local signPos = Geo.PileCenter + Vector3.new(-Geo.PileRadius - 3, 11, 0)
	NeonSign.new(pile, CFrame.lookAt(signPos, Vector3.new(0, signPos.Y, 60)), Content.Signs.Pile, {
		name = "PileSign",
		width = 12,
		height = 4.4,
		color = C.Stairs,
		postHeight = 8.8,
		lit = true,
	}, KT)
	-- a "climb" arch over the stair foot, facing the Pile
	local A = Geo.Anchors
	local climbPos = Vector3.new(A.FootX, 9.5, A.FootZ + 0.5)
	NeonSign.new(pile, CFrame.lookAt(climbPos, climbPos + Vector3.new(0, 0, 1)), Content.Onboarding.Climb, {
		name = "ClimbSign",
		width = 10.4,
		height = 2.8,
		color = C.Stairs,
		postHeight = 8.1,
		lit = true,
	}, KT)
	pile.Parent = world
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") then
		return existing
	end
	Sky.Apply()

	local world = Instance.new("Model")
	world.Name = "World"

	-- the poster (store thumbnail): from the plaza's south-west, the whole machine, the stairs, the slide and the bin row
	local eye = Vector3.new(-118, 26, 150)
	local target = Vector3.new(4, 70, -58)
	Scenery.Build(world, { eye, target })
	Plaza.Build(world)
	MachineWorld.Build(world)
	Models.buildStairs(ANCHORED).Parent = world
	Models.buildSlide(ANCHORED).Parent = world
	buildPile(world)

	world:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))
	world:SetAttribute("PartCount", Util.countParts(world))

	world.Parent = workspace
	return world
end

function World.partCount(): number
	local w = workspace:FindFirstChild("World")
	return if w then Util.countParts(w) else 0
end

return World
