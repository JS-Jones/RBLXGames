--!strict
-- 10_models: Mortimer and the prop skins build with their fallbacks, pose on the shared rig without errors in every
-- expression, then swap in the real meshes (LoadAsset on this server) with every node present.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local IK = require(RS.Shared.Sim.IK)
local Props = require(RS.Shared.Sim.Props)
local Mesh = require(RS.Shared.Models.Mesh)
local Mortimer = require(RS.Shared.Models.Mortimer)
local Chair = require(RS.Shared.Models.Chair)
local Table = require(RS.Shared.Models.Table)
local Fork = require(RS.Shared.Models.Fork)

local function poses(r: any): { any }
	local out = {}
	for _, t in { Vector3.new(4, 4, 1.5), Vector3.new(-2, 1, 0.3), Vector3.new(6, 0.6, 2), Vector3.new(0, 6, 0.3) } do
		table.insert(out, IK.solve(r, IK.clampTarget(r, t), t))
	end
	return out
end

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e4
end

test("Mortimer builds and poses (fallback)", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	local b = Mortimer.Build(f)
	expect(#b.model:GetChildren() >= #Mortimer.Nodes, "every node has a part")
	local r = IK.rig(Config)
	for _, e in Mortimer.Expressions do
		b:SetExpression(e)
		for _, p in poses(r) do
			b:Pose(p)
		end
	end
	b:SetHolding(true)
	b:SetTalk(1)
	b:SetArm(1, { shoulder = r.hip + Vector3.new(0, 2.5, -2.55), elbow = r.hip + Vector3.new(-2, 2.5, -2.55), hand = r.hip + Vector3.new(-4, 2.5, -2.55) })
	b:Pose(poses(r)[1])
	for _, p in b.model:GetChildren() do
		if p:IsA("BasePart") then
			expect(finite(p.Position), p.Name .. " finite")
			expect(p.Anchored and not p.CanCollide, p.Name .. " is a visual")
		end
	end
	for name, kind in Mortimer.PokeParts do
		local p = b.model:FindFirstChild(name) :: BasePart
		expect(p ~= nil and p.CanQuery and p:GetAttribute("Poke") == kind, name .. " pokeable")
	end
	f:Destroy()
end)

test("prop skins build (fallback)", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	for _, M in { Chair, Table, Fork } do
		local m = (M :: any).Build(CFrame.new(0, 40, 0), f)
		expect(m.PrimaryPart ~= nil, m.Name .. " primary")
	end
	f:Destroy()
end)

test("meshes load and swap in", function()
	for _, pack in Mesh.Packs do
		local m = Mesh.loadNow(pack)
		expect(m ~= nil, pack .. " loaded (status " .. Mesh.Status(pack) .. ")")
	end
	local f = Instance.new("Folder")
	f.Parent = workspace
	local b = Mortimer.Build(f)
	task.wait(0.3)
	expect(b.mesh, "Mortimer swapped to meshes")
	local tris = 0
	local r = IK.rig(Config)
	b:Pose(poses(r)[2])
	local src = Mesh.get("Mortimer") :: Model
	local body = src:FindFirstChild("Body") :: MeshPart
	print("MORTIMER body size", body.Size, "meshsize", body.MeshSize, "has SA", body:FindFirstChildOfClass("SurfaceAppearance") ~= nil)
	local fork = Props.Build("Fork", CFrame.new(0, 30, 10), f)
	local skin = Fork.Skin(fork)
	task.wait(0.3)
	expect(skin:GetAttribute("Meshes") == true, "fork skin meshes")
	local tines = skin:FindFirstChild("Tines") :: BasePart
	local tipX = (fork:GetPivot():PointToObjectSpace(tines.Position + tines.CFrame.XVector * tines.Size.X / 2)).X
	print("FORK tip x", tipX, "ForkLen", Config.ForkLen)
	expect(math.abs(tipX - Config.ForkLen) < 0.3, "fork skin matches Config.ForkLen")
	local tb = Props.Build("Table", CFrame.new(20, 30, 0), f)
	Table.Skin(tb)
	local ch = Props.Build("Chair", CFrame.new(-20, 30, 0), f)
	Chair.Skin(ch)
	task.wait(0.3)
	expect((tb:FindFirstChild("Skin") :: Model):GetAttribute("Meshes") == true, "table skin")
	expect((ch:FindFirstChild("Skin") :: Model):GetAttribute("Meshes") == true, "chair skin")
	print("TRIS", tris)
	f:Destroy()
end)
