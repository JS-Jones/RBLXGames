--!strict
--[[
	Game/Character: the pigeon StarterCharacter, its Look, collision groups and spawning (contract §4.1).

	Character.registerGroups()   Pigeons (no pigeon-pigeon), Solid (world), Look (collides with nothing)
	Character.buildStarter()     StarterPlayer.StarterCharacter: HumanoidRootPart (2.6 cube, invisible, friction 0)
	                             + Humanoid (no limbs, RequiresNeck false, BreakJointsOnDeath false, JumpPower 0)
	Character.look(): Model      "Look" = Shared.Models.Pigeon.build (mesh when Status_Pigeon is "mesh", else its
	                             part fallback; a primitive pigeon if Models is missing). Nodes Body / Head / WingL /
	                             WingR / Tail; joints are Motor6Ds inside Body named by node (Models.Pigeon.pose works
	                             on the Look), plus Motor6D "RootJoint" (root -> Body) inside Body
	Character.dress(char)        replace the Look (the player's locked look: attrs Bird / Hat, set by Game/Lobby)
	Character.redressAll()       after Status_Pigeon flips      Character.redress(player)   after a look change
	Character.onCharacter(h, char, place: (h) -> CFrame)   rig settings, groups, Look, place, network owner
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Assets = require(script.Parent.Assets)

local Character = {}

-- joint pivots in model space (feet origin, facing -Z), from assets/pigeon/out/pivots.json
Character.Joints = {
	Head = Vector3.new(0, 2.75, -1.1),
	WingL = Vector3.new(-1.0, 2.3, -0.5),
	WingR = Vector3.new(1.0, 2.3, -0.5),
	Tail = Vector3.new(0, 2.1, 1.75),
}

local function reg(name: string)
	local ok, has = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, name)
	if ok and not has then
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, name)
	end
end

function Character.registerGroups()
	for _, g in { "Pigeons", "Solid", "Look" } do
		reg(g)
	end
	pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Pigeons", "Pigeons", false)
	for _, other in { "Default", "Pigeons", "Solid", "Look" } do
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Look", other, false)
	end
end

function Character.buildStarter()
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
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

local function prim(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, pos: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.Material = Theme.Materials.Default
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

-- the primitive pigeon (last resort): node names match the mesh, Theme.Pigeon.Parts colours
local function primitive(): Model
	local P = Theme.Pigeon.Parts
	local m = Instance.new("Model")
	m.Name = "Look"
	local body = ellipsoid(m, "Body", Vector3.new(2.6, 2.8, 4.2), Vector3.new(0, 1.7, 0.1), P.Body)
	local head = ellipsoid(m, "Head", Vector3.new(1.9, 1.9, 2.0), Vector3.new(0, 3.5, -1.7), P.Body)
	ellipsoid(m, "WingL", Vector3.new(3.0, 0.5, 2.5), Vector3.new(-2.3, 2.3, 0), P.WingBar)
	ellipsoid(m, "WingR", Vector3.new(3.0, 0.5, 2.5), Vector3.new(2.3, 2.3, 0), P.WingBar)
	ellipsoid(m, "Tail", Vector3.new(2.0, 0.5, 2.3), Vector3.new(0, 2.0, 2.7), P.TailTip)
	-- details welded to their node
	local function deco(node: BasePart, d: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0 = node
		w.Part1 = d
		w.Parent = d
	end
	deco(body, ellipsoid(m, "Chest", Vector3.new(2.2, 2.0, 1.6), Vector3.new(0, 2.0, -1.2), P.Chest))
	deco(head, ellipsoid(m, "Neck", Vector3.new(1.95, 0.8, 1.9), Vector3.new(0, 2.85, -1.5), P.NeckTeal))
	deco(head, prim(m, "Beak", Enum.PartType.Block, Vector3.new(0.5, 0.4, 0.9), Vector3.new(0, 3.35, -2.95), P.Beak))
	for _, sx in { -1, 1 } do
		deco(head, prim(m, "Eye", Enum.PartType.Ball, Vector3.new(0.55, 0.55, 0.55), Vector3.new(0.6 * sx, 3.75, -2.3), P.Eye))
		deco(head, prim(m, "Pupil", Enum.PartType.Ball, Vector3.new(0.28, 0.28, 0.28), Vector3.new(0.72 * sx, 3.78, -2.45), P.Pupil))
		deco(body, prim(m, "Foot", Enum.PartType.Block, Vector3.new(0.4, 0.3, 0.8), Vector3.new(0.6 * sx, 0.15, -0.2), P.Feet))
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function models(): any
	local m = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mod = m and m:FindFirstChild("Pigeon")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok then
			return res
		end
	end
	return nil
end

function Character.look(bird: string?, hat: string?): Model
	local P = models()
	local m: Model? = nil
	if P then
		local opts = { skin = bird or Theme.Pigeon.DefaultSkin, hat = hat, mesh = Assets.status("Pigeon") == "mesh", anchored = false }
		local ok, res = pcall(P.build, opts)
		if ok and typeof(res) == "Instance" and res:IsA("Model") and res:FindFirstChild("Body") then
			m = res
		end
	end
	local look = m or primitive()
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

function Character.dress(char: Model)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local old = char:FindFirstChild("Look")
	if old then
		old:Destroy()
	end
	local player = Players:GetPlayerFromCharacter(char)
	local function str(k: string): string?
		local v = player and player:GetAttribute(k)
		return if type(v) == "string" and v ~= "" then v else nil
	end
	local m = Character.look(str("Bird"), str("Hat"))
	local body = m:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		m:Destroy()
		return
	end
	-- model space -> rig: the Look's feet sit LookDrop below the root centre
	m:PivotTo(CFrame.new())
	local bodyModel = body.CFrame
	local rootModel = CFrame.new(0, Config.Flight.LookDrop, 0) -- the root centre in model space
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

function Character.redress(player: Player)
	local c = player.Character
	if c and c:FindFirstChild("HumanoidRootPart") then
		Character.dress(c)
	end
end

function Character.redressAll()
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and c:FindFirstChild("HumanoidRootPart") then
			Character.dress(c)
		end
	end
end

function Character.onCharacter(_h: any, char: Model, place: CFrame?)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
	if not root or not root:IsA("BasePart") then
		return
	end
	root.CollisionGroup = "Pigeons"
	root.Transparency = 1
	if hum and hum:IsA("Humanoid") then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.UseJumpPower = true
		hum.JumpPower = 0
		hum.PlatformStand = true
	end
	Character.dress(char)
	if place then
		char:PivotTo(place)
	end
	-- network ownership needs the character in the workspace and unanchored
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
