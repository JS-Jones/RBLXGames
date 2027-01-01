--!strict
-- 12_prudence: Prudence builds with her fallbacks, poses on the shared rig in every expression (talking, holding,
-- a driven arm), every part is a finite, anchored visual, her poke parts are tagged, then her meshes swap in.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local IK = require(RS.Shared.Sim.IK)
local Mesh = require(RS.Shared.Models.Mesh)
local Prudence = require(RS.Shared.Models.Prudence)
local Mortimer = require(RS.Shared.Models.Mortimer)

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

local function exercise(b: any, r: any)
	for _, e in Prudence.Expressions do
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
end

test("Prudence builds and poses (fallback)", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	local b = Prudence.Build(f)
	expect(b.model.Name == "Prudence", "model name")
	expect(#b.model:GetChildren() >= #Prudence.Nodes, "every node has a part")
	for _, n in { "Body", "Head", "Muzzle", "Quills", "Glasses", "LidL", "LidR", "BrowL", "BrowR", "ShinL", "ShinR" } do
		expect(b.model:FindFirstChild(n) ~= nil, n .. " present")
	end
	exercise(b, IK.rig(Config))
	for name, kind in Prudence.PokeParts do
		local p = b.model:FindFirstChild(name) :: BasePart
		expect(p ~= nil and p.CanQuery and p:GetAttribute("Poke") == kind, name .. " pokeable")
	end
	f:Destroy()
end)

test("Prudence shares Mortimer's rig: same arms, legs and seat", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	local r = IK.rig(Config)
	local a, m = Prudence.Build(f), Mortimer.Build(f)
	local p = poses(r)[2]
	a:Pose(p)
	m:Pose(p)
	for _, n in { "UpperR", "LowerR", "TipR", "UpperL", "TipL", "ThighL", "ShinR" } do
		local pa, pm = a.model:FindFirstChild(n) :: BasePart, m.model:FindFirstChild(n) :: BasePart
		expect(pa ~= nil and pm ~= nil, n .. " on both")
		expect((pa.CFrame.Position - pm.CFrame.Position).Magnitude < 0.6, n .. " rides the same joint")
	end
	f:Destroy()
end)

test("Prudence meshes load and swap in", function()
	local m = Mesh.loadNow("Prudence")
	expect(m ~= nil, "Prudence loaded (status " .. Mesh.Status("Prudence") .. ")")
	local f = Instance.new("Folder")
	f.Parent = workspace
	local b = Prudence.Build(f)
	task.wait(0.3)
	expect(b.mesh, "Prudence swapped to meshes")
	for _, n in Prudence.Nodes do
		expect((b.model:FindFirstChild(n) :: Instance):IsA("MeshPart"), n .. " is a mesh")
	end
	exercise(b, IK.rig(Config))
	f:Destroy()
end)
