--!strict
--[[
	World: builds Mega Ball Drop's playable space (owner: world-builder). design/contract.md §5 anchors.

	World.Build(): Model   idempotent: returns workspace.World if it exists. Everything static is anchored.
		workspace.World
		  Machine        the cabinet + board (World/Machine)
		  Stairs         west switchbacks + deck bridges        Slide      east helix + run-out + catch pad
		  BallPile       at Layout.Pile.Center, with the pile sign and orange floor arrows to the stairs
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
	local signPos = Geo.PileCenter + Vector3.new(-Geo.PileRadius - 3, 11, 2)
	NeonSign.new(pile, CFrame.lookAt(signPos, Vector3.new(0, signPos.Y, 60)), Content.Signs.Pile, {
		name = "PileSign",
		width = 12,
		height = 4.4,
		color = C.Stairs,
		postHeight = 8.8,
		lit = true,
	}, KT)
	-- orange floor chevrons leading from the pile to the stair foot ("go up this way")
	local foot = Vector3.new((Geo.Stairs.x0 + Geo.Stairs.laneSplit) / 2, 0, Geo.Stairs.southZ1 + 2)
	local from = Geo.PileCenter + Vector3.new(-Geo.PileRadius - 3, 0, 2)
	local dir = Vector3.new(foot.X - from.X, 0, foot.Z - from.Z)
	local len = dir.Magnitude
	for i = 1, 3 do
		local p = from + dir.Unit * (len * (i - 0.5) / 3)
		local cf = CFrame.lookAt(Vector3.new(p.X, 0.12, p.Z), Vector3.new(foot.X, 0.12, foot.Z))
		for _, s in { -1, 1 } do
			Util.deco(pile, {
				Name = "Arrow",
				Size = Vector3.new(1.2, 0.2, 5),
				CFrame = cf * CFrame.new(s * 1.6, 0, 1) * CFrame.Angles(0, math.rad(s * 35), 0),
				Color = C.Stairs,
				Material = Theme.Materials.Default,
			})
		end
	end
	-- a "climb" sign hanging under the first south landing, over the stair foot
	local climbPos = Vector3.new(foot.X, 12.2, Geo.Stairs.southZ1 + 0.6)
	NeonSign.new(pile, CFrame.lookAt(climbPos, climbPos + Vector3.new(0, 0, 1)), Content.Onboarding.Climb, {
		name = "ClimbSign",
		width = 9.5,
		height = 2.6,
		color = C.Stairs,
		arrow = "Down",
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
