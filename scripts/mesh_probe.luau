-- Mesh pipeline probe (design: games/003-vacuum-champ/design/mesh-pipeline.md). Edit the ids in the test at the bottom.
-- Run: python3 scripts/luau_test.py games/003-vacuum-champ --slot 5 scripts/mesh_probe.luau
local InsertService = game:GetService("InsertService")
local function dump(id)
	local t0 = os.clock()
	local ok, model = pcall(function() return InsertService:LoadAsset(id) end)
	print(("LoadAsset(%d) ok=%s in %.2fs"):format(id, tostring(ok), os.clock() - t0))
	if not ok then print("  err: " .. tostring(model)) return end
	local function walk(inst, depth)
		local line = string.rep("  ", depth) .. inst.ClassName .. " '" .. inst.Name .. "'"
		if inst:IsA("BasePart") then
			line ..= (" size=%s pos=%s color=%s mat=%s anchored=%s"):format(tostring(inst.Size), tostring(inst.Position), tostring(inst.Color), inst.Material.Name, tostring(inst.Anchored))
		end
		if inst:IsA("MeshPart") then
			line ..= (" MeshId=%s TextureID=%s MeshSize=%s"):format(inst.MeshId, inst.TextureID, tostring(inst.MeshSize))
			local ok2, n = pcall(function() return inst:GetAttribute("x") end)
		end
		if inst:IsA("SurfaceAppearance") then
			line ..= (" ColorMap=%s"):format(inst.ColorMap)
		end
		print(line)
		for _, c in inst:GetChildren() do walk(c, depth + 1) end
	end
	walk(model, 1)
	for _, p in model:GetDescendants() do
		if p:IsA("MeshPart") then
			print(("  [%s] Collision=%s Render=%s DoubleSided=%s HasSA=%s"):format(p.Name, p.CollisionFidelity.Name, p.RenderFidelity.Name, tostring(p.DoubleSided), tostring(p:FindFirstChildOfClass("SurfaceAppearance") ~= nil)))
		end
	end
	model.Parent = workspace
end
test("load meshes", function()
	dump(139455046610966)
	dump(120298335440387)
	dump(129106835100570)
end)
