--!strict
-- 31_mesh: the fork mesh pack (MeshIds.Fork) loads, metals get a SurfaceAppearance, Fork.build uses it.
local RS = game:GetService("ReplicatedStorage")
local Models = require(RS.Shared.Models)
test("fork mesh pack loads and builds with mesh nodes", function()
	local f = Models.Mesh.load("Fork")
	expect(f ~= nil, "pack loaded")
	local names = {}
	for _, c in (f :: Folder):GetChildren() do
		local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
		table.insert(names, c.Name .. (if sa then "(SA)" else "") .. string.format(" %.2f,%.2f,%.2f", c.Size.X, c.Size.Y, c.Size.Z))
	end
	print(table.concat(names, " | "))
	local m = Models.Fork.build(2)
	expect(m:GetAttribute("Source") == "mesh", "mesh source")
	m.Parent = workspace
	Models.Fork.pose(m, CFrame.new(0, 5, 0), Vector3.new(0, 3, -10), 0.5)
	local tipPart = nil
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Head" then tipPart = p end
	end
	expect(tipPart ~= nil, "head")
	print("head bbox min z", (tipPart :: BasePart).Position.Z - (tipPart :: BasePart).Size.Z / 2)
end)

test("cake mesh pack loads; whole and splat build from meshes with the base on the pivot", function()
	expect(Models.Mesh.load("Cake") ~= nil, "cake pack loaded")
	for _, k in { "Strawberry", "Choc", "Splat" } do
		local c = Models.Cake.build(k)
		expect(c:GetAttribute("Source") == "mesh", "mesh " .. k)
		c:PivotTo(CFrame.new(0, 40, 0))
		local cf, size = c:GetBoundingBox()
		expect(math.abs(cf.Position.Y - size.Y / 2 - 40) < 0.15, "base on pivot " .. k)
		c:Destroy()
	end
end)

test("cafe pack dresses the world: painted cloth, plates, chairs; contract anchors untouched; under budget", function()
	local World = require(game.ServerScriptService.Server.World)
	local w = World.Build()
	expect(Models.Mesh.load("Cafe") ~= nil, "cafe pack loaded")
	World.Dress()
	expect(w:GetAttribute("Dressed") == true, "dressed")
	for _, t in World.Tables() do
		local look = t:FindFirstChild("Look")
		expect(look ~= nil and look:FindFirstChild("Cloth") ~= nil, "cloth " .. t.Name)
		expect(look and (look :: any):FindFirstChild("Chair1") and (look :: any):FindFirstChild("Chair2"), "chairs")
		for _, n in { "Origin", "Seat1", "Seat2", "Plate1", "Plate2", "Top" } do
			expect(t:FindFirstChild(n) ~= nil, n .. " kept")
		end
		local cloth = (look :: any).Cloth :: BasePart
		local o = (t.PrimaryPart :: BasePart).Position
		expect(math.abs(cloth.Position.Y + cloth.Size.Y / 2 - o.Y) < 0.05, "cloth top at Origin")
	end
	local n = 0
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			expect(d.Anchored, "anchored " .. d:GetFullName())
		end
	end
	print("dressed world parts", n)
	expect(n <= 6000, "budget")
end)
