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
