local RS = game:GetService("ReplicatedStorage")
local World = require(game.ServerScriptService.Server.World)
local Models = require(RS.Shared.Models)
local Layout = require(RS.Shared.Layout)
test("fallbacks build headless (before packs)", function()
	local w = World.Build()
	expect(w.Roost:FindFirstChild("PostOffice"), "post office")
	for i = 1, 12 do expect(w.Roost:FindFirstChild("Plot" .. i), "plot " .. i) end
	local c = Models.Goods.crate("Fish", { anchored = true })
	print("crate before packs:", c:GetAttribute("Source"))
end)
test("packs load, meshes swap in", function()
	local secs, ok = Models.Scenery.loadAll()
	print(("loadAll %.2fs"):format(secs), ok.Gear, ok.Folk, ok.Nature, ok.Sky, ok.Roost)
	expect(ok.Roost and ok.Nature and ok.Sky and ok.Gear, "packs")
	World.Sky.upgrade(workspace.World)
	local pending, meshes = 0, 0
	for _, d in workspace.World.Roost:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Pending") then pending += 1 end
		if d:IsA("MeshPart") then meshes += 1 end
	end
	print("roost pending", pending, "roost meshes", meshes)
	expect(pending == 0, "all roost pieces upgraded")
	local po = workspace.World.Roost.PostOffice
	local m = po:FindFirstChild("PostOffice", true)
	print("PO mesh at", m and m.Position, "PO pivot", po:GetPivot().Position, "counter", Layout.Roost.counter.Position)
	-- spots dressed
	local dressed, windows = 0, 0
	for _, d in workspace.World:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Kind") == "window" and string.sub(d.Name, 1, 5) == "Spot_" then
			windows += 1
			if d:GetAttribute("Mesh") then dressed += 1 end
		end
	end
	print("window spots", windows, "dressed", dressed)
	expect(dressed == windows and windows > 0, "spots dressed")
	local fig, spot = Models.Townsfolk.find("GrannyPip")
	Models.Townsfolk.open(spot, 1)
	local sh = spot:FindFirstChild("ShutterL")
	print("shutter class", sh and sh.ClassName, sh and sh.Color)
	-- tiers
	for n = 1, 4 do
		local t = Models.Roost.setTier(workspace.World.Roost["Plot" .. n], n)
		local mp = t:FindFirstChildWhichIsA("MeshPart", true)
		print("tier", n, mp and mp.Name, mp and mp.Size)
		expect(mp ~= nil, "tier mesh " .. n)
	end
	-- crate
	local c = Models.Goods.crate("Cheese", { anchored = true })
	local p = c.PrimaryPart
	print("crate", c:GetAttribute("Source"), p.ClassName, p.Size, c:GetPivot().Position, p.Position)
	expect(c:GetAttribute("Source") == "mesh", "mesh crate")
	expect((c:GetPivot().Position - (p.Position - Vector3.new(0, 0.6, 0))).Magnitude < 0.01, "pivot at base centre")
	-- pigeon
	local pg = Models.Pigeon.build({})
	print("pigeon gear mesh", pg:GetAttribute("GearMesh"), pg.Body:FindFirstChild("TowerAttach") ~= nil, pg:FindFirstChild("CapCrown") and pg.CapCrown.ClassName, pg:FindFirstChild("Satchel") and pg.Satchel.ClassName)
	expect(pg:GetAttribute("GearMesh") == true, "dressed pigeon")
	Models.Pigeon.setLetters(pg, "100")
	Models.Pigeon.setTubes(pg, 2)
	local npc = Models.Pigeon.build({ bird = "Dove", npc = true })
	print("npc gear mesh", npc:GetAttribute("GearMesh"), npc.CapCrown.ClassName, npc.Satchel.ClassName)
	local crag = workspace.World.Solid.HawkCrag
	print("crag mesh", crag:GetAttribute("Mesh"), crag:FindFirstChild("Rock") and crag.Rock.Size)
	local parts = 0
	for _, d in workspace.World:GetDescendants() do if d:IsA("BasePart") then parts += 1 end end
	print("world parts after upgrade", parts)
end)
