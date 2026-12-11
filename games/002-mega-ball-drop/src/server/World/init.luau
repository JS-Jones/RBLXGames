--!strict
--[[
	World rev 8: builds Mega Ball Drop's playable space (owner: world-builder). design/contract.md §5 anchors.
	rev 8: no Jump Pads or Jacks; board elements, floor gates, metal deck rails, climb scenery (trees, Rooftops, Summit).

	World.Build(): Model   idempotent: returns workspace.World if it exists. Everything static is anchored.
		workspace.World
		  Machine        the 10-floor tower + board (World/Machine)
		  Stairs         Model with W and E: mirrored straight switchbacks, landings and bridges at every floor
		  Slide          the pink helix east of the east stairs (Entries.Entry_<k>), run-out and CatchPad by the Pile
		  BallPile       at Layout.Pile.Center, with its sign; ClimbSign_<W|E> over both stair feet
		  UpgradeBooth   the kit CollectionStand, moved and renamed (KitPrompt KitAction = "Upgrades")
		  Gym            Station_<1..12> (Stand + TrainPrompt) and the yard signs (World/Gym)
		  AbilityStand   Violet Kit-style stand beside the booth (KitPrompt KitAction = "Shop", Tab = "abilities")
		  Offers         rev 10 plaza purchase pieces (World/Offers): pass signs, Ticket Booth, Daily Deal, Starter kiosk,
		                 Carpet sign, VIP rope; each a prompt with KitAction = "Passes" (+ Pass / PassKey / ProductKey / Tab)
		  KitLobby       the kit plaza: Spawn, ShopStand, BoardWall.BoardFace
		  Scenery        lawn, edge barriers, trees (tall ones reach Treetops), lamps, hills, low clouds, Rooftops
		  Backdrop       Halo, Summit (crown arch + TOP Beacon); Moon, planets, stars and clouds are client-side (rev 8)
		Attributes HeroCamera (CFrame: the store thumbnail angle), PartCount.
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
local Backdrop = require(script.Backdrop)
local Gym = require(script.Gym)
local Offers = require(script.Offers)

local Geo = Models.Geo
local C = Theme.Colors
local KT = Util.theme(Theme)

local World = {}

local ANCHORED = { anchored = true }

local function buildPile(world: Model)
	local pile = Models.buildBallPile(ANCHORED)
	pile:PivotTo(CFrame.new(Geo.PileCenter))
	-- the pile sign on posts on the pile's WEST side, facing the plaza (review F8: at the south-west it sat between the
	-- Pile Home / the spawn walk and their default third-person camera, which popped inside it)
	local signPos = Geo.PileCenter + Vector3.new(-(Geo.PileRadius + 3), 11, 2)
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
	buildPile(world)
	Gym.Build(world)
	Offers.Build(world)
	Backdrop.Build(world)

	-- the owner's plaza layout (Models/Anchors.OwnerPivots): set every listed model's pivot exactly (parents first)
	local pivots = Geo.Anchors.OwnerPivots
	local function setPivot(name: string)
		local inst = world:FindFirstChild(name, true)
		if inst and (inst:IsA("Model") or inst:IsA("BasePart")) then
			(inst :: any):PivotTo(pivots[name])
		end
	end
	setPivot("BallPile")
	for name in pivots do
		if name ~= "BallPile" then
			setPivot(name)
		end
	end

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
