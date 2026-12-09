--!strict
--[[
	World rev 4: builds Mega Ball Drop's playable space (owner: world-builder). design/contract.md §5 anchors.

	World.Build(): Model   idempotent: returns workspace.World if it exists. Everything static is anchored.
		workspace.World
		  Machine        the 10-floor tower + board (World/Machine)
		  Stairs         Model with W and E: mirrored straight switchbacks, landings and bridges at every floor
		  Slide          the pink helix east of the east stairs (Entries.Entry_<k>), run-out and CatchPad by the Pile
		  Pads           Pad_<W|E>_<0..10>: Super Jump pads (Part, attributes Floor, Side) at Layout.Pads
		  BallPile       at Layout.Pile.Center, with its sign; ClimbSign_<W|E> over both stair feet
		  UpgradeBooth   the kit CollectionStand, moved and renamed (KitPrompt KitAction = "Upgrades")
		  Gym            Station_<1..12> (Stand + TrainPrompt) and the yard signs (World/Gym)
		  AbilityStand   Violet Kit-style stand beside the booth (KitPrompt KitAction = "Shop", Tab = "abilities")
		  JumpSign_<W|E> unlit "SUPER JUMP" signs over the ground pads
		  KitLobby       the kit plaza: Spawn, ShopStand, BoardWall.BoardFace
		  Scenery        lawn, edge barriers, trees, lamps, hills, low clouds
		  Backdrop       Clouds, Moon, Planets, Stars, Halo (World/Backdrop)
		Attributes HeroCamera (CFrame: the store thumbnail angle), PartCount.
	World.partCount(): number   parts under workspace.World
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

local Sky = require(script.Sky)
local MachineWorld = require(script.Machine)
local Plaza = require(script.Plaza)
local Scenery = require(script.Scenery)
local Backdrop = require(script.Backdrop)
local Gym = require(script.Gym)

local Geo = Models.Geo
local C = Theme.Colors
local KT = Util.theme(Theme)

local World = {}

local ANCHORED = { anchored = true }

local function buildPile(world: Model)
	local pile = Models.buildBallPile(ANCHORED)
	pile:PivotTo(CFrame.new(Geo.PileCenter))
	-- the pile sign on posts at the pile's south-west, facing the plaza
	local signPos = Geo.PileCenter + Vector3.new(-3, 11, Geo.PileRadius + 3)
	NeonSign.new(pile, CFrame.lookAt(signPos, Vector3.new(0, signPos.Y, 70)), Content.Signs.Pile, {
		name = "PileSign",
		width = 12,
		height = 4.4,
		color = C.Stairs,
		postHeight = 8.8,
		lit = true,
	}, KT)
	pile.Parent = world
	-- a "climb" arch over each stair foot, facing the plaza
	local A = Geo.Anchors
	for _, side in { "W", "E" } do
		local sx = A.sideSign(side)
		local pos = Vector3.new(sx * math.abs(A.FootX), 9.5, A.FootZ + 1)
		NeonSign.new(world, CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)), Content.Onboarding.Climb, {
			name = "ClimbSign_" .. side,
			width = 10.4,
			height = 2.8,
			color = C.Stairs,
			postHeight = 8.1,
			arrow = "Up",
			lit = true,
		}, KT)
	end
end

local function buildPads(world: Model)
	local root = Instance.new("Model")
	root.Name = "Pads"
	for _, side in { "W", "E" } do
		for f = 0, Models.Geo.FloorCount do
			local at: Vector3 = Layout.Pads[side][f]
			local pad = Models.buildSuperJumpPad(ANCHORED)
			pad:PivotTo(CFrame.new(at))
			local part = pad.PrimaryPart :: BasePart
			-- the contract anchor is a Part: the disc carries the name and attributes, its glow ring is a child
			part.Name = "Pad_" .. side .. "_" .. f
			part:SetAttribute("Floor", f)
			part:SetAttribute("Side", side)
			for _, child in pad:GetChildren() do
				if child ~= part and child:IsA("BasePart") then
					child.Parent = part
				end
			end
			part.Parent = root
			pad:Destroy()
		end
	end
	root.Parent = world
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") then
		return existing
	end
	Sky.Apply()

	local world = Instance.new("Model")
	world.Name = "World"

	-- the poster (store thumbnail): low from the plaza's south-west, the whole tower rising through its floor
	-- stripes, the west stairs zig-zagging up beside it, the bins and the Pile at its feet
	local eye = Vector3.new(-90, 12, 165)
	local target = Vector3.new(-5, 88, -60)
	Scenery.Build(world, { eye, target })
	Plaza.Build(world)
	MachineWorld.Build(world)
	local stairs = Instance.new("Model")
	stairs.Name = "Stairs"
	Models.buildStairs("W", ANCHORED).Parent = stairs
	Models.buildStairs("E", ANCHORED).Parent = stairs
	stairs.Parent = world
	Models.buildSlide(ANCHORED).Parent = world
	buildPads(world)
	buildPile(world)
	Gym.Build(world)
	Backdrop.Build(world)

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
