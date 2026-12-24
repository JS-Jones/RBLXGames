--!strict
--[[
	Game/Character: the pigeon StarterCharacter, its Look, collision groups and spawning (contract §4.1; copied from
	game 004). The client owns the root's physics; the server only teleports it.

	Character.registerGroups()   Birds (no bird-bird), Solid (world), Look (collides with nothing)
	Character.buildStarter()     StarterPlayer.StarterCharacter: HumanoidRootPart (RootSize cube, invisible) + Humanoid
	Character.look(opts): Model  "Look" = Shared.Models.Pigeon.build(opts) (world-builder: postie cap, satchel, leg
	                             tubes, sprout) when present, else a primitive postie pigeon. Nodes Body / Head / WingL /
	                             WingR / Tail; joints are Motor6Ds in Body named by node, plus "RootJoint" (root -> Body)
	                             opts = { skin?, tubes = 1..3, fledgling = boolean, mesh = boolean }
	Character.dress(char, opts)  replace the Look        Character.redress(player, opts)
	Character.onCharacter(h, char, place: CFrame, opts)  rig settings, groups, Look, place, network owner
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Assets = require(script.Parent.Assets)

local Character = {}

export type LookOpts = { skin: string?, tubes: number?, fledgling: boolean?, mesh: boolean? }

-- joint pivots in model space (feet origin, facing -Z), from game 004 assets/pigeon/out/pivots.json
Character.Joints = {
	Head = Vector3.new(0, 2.75, -1.1),
	WingL = Vector3.new(-1.0, 2.3, -0.5),
	WingR = Vector3.new(1.0, 2.3, -0.5),
	Tail = Vector3.new(0, 2.1, 1.75),
}

local C = Theme.Colors :: any

local function reg(name: string)
	local ok, has = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, name)
	if ok and not has then
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, name)
	end
end

function Character.registerGroups()
	for _, g in { "Birds", "Solid", "Look" } do
		reg(g)
	end
	pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Birds", "Birds", false)
	for _, other in { "Default", "Birds", "Solid", "Look" } do
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Look", other, false)
	end
end

function Character.buildStarter()
	if StarterPlayer:FindFirstChild("StarterCharacter") then
		return
	end
	local m = Instance.new("Model")
	m.Name = "StarterCharacter"
	local s = Config.Flight.RootSize
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(s, s, s)
	root.Transparency = 1
	root.CanCollide = true
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Parent = m
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 0
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.UseJumpPower = true
	hum.JumpPower = 0
	hum.AutoJumpEnabled = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = m
	m.PrimaryPart = root
	m.Parent = StarterPlayer
end

local function style(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CollisionGroup = "Look"
end

local function prim(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, pos: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ellipsoid(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3): Part
	local p = prim(parent, name, Enum.PartType.Block, size, pos, color)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
	return p
end

local function weld(node: BasePart, d: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = node
	w.Part1 = d
	w.Parent = d
end

-- the primitive postie pigeon (until the world-builder's Models.Pigeon exists): node names match the mesh
local function primitive(opts: LookOpts): Model
	local slate = C.PigeonSlate or Color3.fromRGB(104, 116, 150)
	local m = Instance.new("Model")
	m.Name = "Look"
	local body = ellipsoid(m, "Body", Vector3.new(2.6, 2.8, 4.2), Vector3.new(0, 1.7, 0.1), slate)
	local head = ellipsoid(m, "Head", Vector3.new(1.9, 1.9, 2.0), Vector3.new(0, 3.5, -1.7), slate)
	ellipsoid(m, "WingL", Vector3.new(3.0, 0.5, 2.5), Vector3.new(-2.3, 2.3, 0), slate:Lerp(C.Ink, 0.25))
	ellipsoid(m, "WingR", Vector3.new(3.0, 0.5, 2.5), Vector3.new(2.3, 2.3, 0), slate:Lerp(C.Ink, 0.25))
	ellipsoid(m, "Tail", Vector3.new(2.0, 0.5, 2.3), Vector3.new(0, 2.0, 2.7), slate:Lerp(C.Ink, 0.4))
	weld(body, ellipsoid(m, "Chest", Vector3.new(2.2, 2.0, 1.6), Vector3.new(0, 2.0, -1.2), slate:Lerp(C.Cream, 0.35)))
	weld(head, ellipsoid(m, "Neck", Vector3.new(1.95, 0.8, 1.9), Vector3.new(0, 2.85, -1.5), C.SeaTeal))
	weld(head, prim(m, "Beak", Enum.PartType.Block, Vector3.new(0.5, 0.4, 0.9), Vector3.new(0, 3.35, -2.95), C.HawkBeak))
	for _, sx in { -1, 1 } do
		weld(head, prim(m, "Eye", Enum.PartType.Ball, Vector3.new(0.55, 0.55, 0.55), Vector3.new(0.6 * sx, 3.75, -2.3), Color3.new(1, 1, 1)))
		weld(head, prim(m, "Pupil", Enum.PartType.Ball, Vector3.new(0.28, 0.28, 0.28), Vector3.new(0.72 * sx, 3.78, -2.45), C.Ink))
		weld(body, prim(m, "Foot", Enum.PartType.Block, Vector3.new(0.4, 0.3, 0.8), Vector3.new(0.6 * sx, 0.15, -0.2), C.Toast))
	end
	-- postie kit: cap (crown + brim + badge), satchel, leg tubes, sprout
	local PG = Theme.Pigeon
	weld(head, ellipsoid(m, "CapCrown", Vector3.new(1.9, 0.8, 1.9), Vector3.new(0, 4.35, -1.65), PG.Cap.Crown))
	weld(head, prim(m, "CapBrim", Enum.PartType.Block, Vector3.new(1.4, 0.18, 0.9), Vector3.new(0, 4.05, -2.6), PG.Cap.Brim))
	weld(head, prim(m, "CapBadge", Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, 4.4, -2.55), PG.Cap.Badge))
	weld(body, prim(m, "Satchel", Enum.PartType.Block, Vector3.new(1.8, 0.9, 1.6), Vector3.new(0, 3.15, 0.5), PG.Satchel.Bag))
	local tubes = math.clamp(opts.tubes or 1, 1, 3)
	local spots = { Vector3.new(0.6, 0.6, -0.2), Vector3.new(-0.6, 0.6, -0.2), Vector3.new(0.95, 2.9, 0.9) }
	for k = 1, tubes do
		local t = prim(m, "Tube" .. k, Enum.PartType.Cylinder, Vector3.new(1.0, 0.35, 0.35), spots[k], PG.LegTube.Tube, PG.LegTube.Material)
		t.CFrame = CFrame.new(spots[k]) * CFrame.Angles(0, 0, math.rad(90))
		weld(body, t)
		weld(body, prim(m, "TubeCap" .. k, Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), spots[k] + Vector3.new(0, 0.55, 0), PG.LegTube.CapEmpty))
	end
	if opts.fledgling then
		weld(head, prim(m, "Sprout", Enum.PartType.Cylinder, Vector3.new(0.7, 0.15, 0.15), Vector3.new(0, 5.0, -1.5), PG.Fledgling.Stem))
		weld(head, ellipsoid(m, "SproutLeaf", Vector3.new(0.7, 0.15, 0.4), Vector3.new(0.3, 5.3, -1.5), PG.Fledgling.Sprout))
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function models(): any
	local mm = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mod = mm and mm:FindFirstChild("Pigeon")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok then
			return res
		end
	end
	return nil
end

function Character.look(opts: LookOpts?): Model
	local o = opts or {}
	local P = models()
	local m: Model? = nil
	if P and type(P.build) == "function" then
		local args = {
			bird = o.skin or Theme.Pigeon.DefaultSkin,
			postie = true,
			tubes = o.tubes or 1,
			sprout = o.fledgling == true,
			mesh = Assets.status("Pigeon") == "mesh",
			anchored = false,
		}
		local ok, res = pcall(P.build, args)
		if ok and typeof(res) == "Instance" and res:IsA("Model") and res:FindFirstChild("Body") then
			m = res
		end
	end
	local look = m or primitive(o)
	look.Name = "Look"
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			style(d)
		end
	end
	return look
end

local function motor(name: string, p0: BasePart, p1: BasePart, pivotModel: CFrame, p0Model: CFrame, p1Model: CFrame): Motor6D
	local j = Instance.new("Motor6D")
	j.Name = name
	j.Part0 = p0
	j.Part1 = p1
	j.C0 = p0Model:Inverse() * pivotModel
	j.C1 = p1Model:Inverse() * pivotModel
	j.Parent = p1
	return j
end

function Character.dress(char: Model, opts: LookOpts?)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local old = char:FindFirstChild("Look")
	if old then
		old:Destroy()
	end
	local m = Character.look(opts)
	local body = m:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		m:Destroy()
		return
	end
	m:PivotTo(CFrame.new())
	local bodyModel = body.CFrame
	local rootModel = CFrame.new(0, Config.Flight.LookDrop, 0)
	motor("Body", root, body, rootModel, rootModel, bodyModel).Name = "RootJoint"
	for node, pivot in Character.Joints do
		local p = m:FindFirstChild(node)
		if p and p:IsA("BasePart") and not body:FindFirstChild(node) then
			motor(node, body, p, CFrame.new(pivot), bodyModel, p.CFrame).Parent = body
		end
	end
	m:PivotTo(root.CFrame * rootModel:Inverse())
	m.Parent = char
end

function Character.redress(player: Player, opts: LookOpts?)
	local c = player.Character
	if c and c:FindFirstChild("HumanoidRootPart") then
		Character.dress(c, opts)
	end
end

function Character.onCharacter(_h: any, char: Model, place: CFrame?, opts: LookOpts?)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") then
		return
	end
	root.CollisionGroup = "Birds"
	root.Transparency = 1
	if hum and hum:IsA("Humanoid") then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.UseJumpPower = true
		hum.JumpPower = 0
		hum.PlatformStand = true
	end
	Character.dress(char, opts)
	if place then
		char:PivotTo(place)
	end
	task.spawn(function()
		local t0 = os.clock()
		while not char:IsDescendantOf(workspace) and os.clock() - t0 < 5 do
			task.wait(0.1)
		end
		local player = Players:GetPlayerFromCharacter(char)
		if player and not root.Anchored then
			pcall(root.SetNetworkOwner, root, player)
		end
	end)
end

return Character
