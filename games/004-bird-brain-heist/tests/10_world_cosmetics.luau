--!strict
-- World-builder: the Hangar Deck lobby anchors + budget, and every cosmetic model (birds x hats, turret skins, shells,
-- trails, poofs) on the part fallback AND on the uploaded meshes (Models.Mesh.load).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Models = require(RS.Shared.Models) :: any
local World = require(SSS.Server.World) :: any

test("Hangar Deck: anchors, booths, pedestals, budget", function()
	local w = World.Build({ meshes = false })
	local L = w:FindFirstChild("Lobby")
	expect(L ~= nil, "Lobby")
	for _, n in { "Spawn", "PodiumAnchor", "Balcony", "ReadyPad", "Booths", "Pedestals", "BoardWall", "TurretBoard" } do
		expect(L:FindFirstChild(n) ~= nil, "missing Lobby." .. n)
	end
	local tabs = { BirdCoop = "bird", HatRack = "hat", TrailStand = "trail", Armory = "turret", SupplyDrop = "robux" }
	for b, tab in tabs do
		local m = L.Booths:FindFirstChild(b)
		expect(m ~= nil and m:GetAttribute("ShopTab") == tab, "booth " .. b)
		local tt = L.Pedestals:FindFirstChild(b) and L.Pedestals[b]:FindFirstChild("Turntable")
		expect(tt ~= nil and tt.Anchored, "turntable " .. b)
	end
	local pp = L.ReadyPad:FindFirstChildOfClass("ProximityPrompt")
	expect(pp ~= nil and pp:GetAttribute("KitAction") == "Ready", "ready prompt")
	expect(L.BoardWall.BoardFace:GetAttribute("KitBoardFace") == true, "board face")
	local n, lobbyN = 0, 0
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			if d:IsDescendantOf(L) then
				lobbyN += 1
			end
		end
	end
	print("world parts", n, "lobby parts", lobbyN)
	expect(n < 6000, "parts " .. n)
	task.wait(2.5) -- previews swap in (World.Build wires them)
	local shown = 0
	for _, p in L.Pedestals:GetChildren() do
		for _, c in p:GetChildren() do
			if c:IsA("Model") then
				shown += 1
			end
		end
	end
	expect(shown >= 5, "previews shown " .. shown)
end)

local function checkBird(m: Model, bird: string, hat: string?)
	expect(m.PrimaryPart ~= nil, bird .. " primary")
	expect(m:GetAttribute("Bird") == bird, bird .. " attr Bird " .. tostring(m:GetAttribute("Bird")))
	expect(m:GetAttribute("Hat") == (hat or ""), bird .. " attr Hat")
	if hat then
		expect(m:FindFirstChild("Hat") ~= nil, bird .. " + " .. hat .. " has Hat")
	end
	local head = m:FindFirstChild("Head")
	expect(head and head:FindFirstChild("HatAttach"), bird .. " HatAttach")
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			expect(not d.CanCollide and not d.CanQuery and d.Massless, bird .. " part flags " .. d.Name)
		end
	end
end

test("every bird x hat, part fallback", function()
	for _, b in Models.Looks.Order.bird do
		for _, h in Models.Looks.Order.hat do
			local m = Models.Pigeon.build({ bird = b, hat = h, mesh = false })
			checkBird(m, b, h)
			m:Destroy()
		end
	end
	local legacy = Models.Pigeon.build("Classic")
	expect(legacy:GetAttribute("Bird") == "CityPigeon", "Classic alias")
end)

test("meshes load (Plain, Helmet, turret skins) and dress the birds", function()
	for _, k in Models.Mesh.AllKeys do
		local m = Models.Mesh.load(k, 2)
		expect(m ~= nil, "mesh " .. k)
	end
	for _, b in Models.Looks.Order.bird do
		local m = Models.Pigeon.build(b, "MindHelmet")
		checkBird(m, b, "MindHelmet")
		expect(m:GetAttribute("Source") == "mesh", b .. " mesh")
		expect(m.Hat:GetAttribute("Source") == "mesh", "helmet mesh")
		m:Destroy()
	end
	for _, s in Models.Looks.Order.turret do
		local t = Models.Turret.build({ skin = s })
		expect(t:GetAttribute("Skin") == s, "skin attr " .. s)
		expect(t:GetAttribute("SkinSource") == "mesh", s .. " source " .. tostring(t:GetAttribute("SkinSource")))
		t:Destroy()
	end
end)

test("shells, trails, poofs", function()
	for _, s in Models.Looks.Order.shell do
		local m = Models.Shells.build(s)
		expect(m.PrimaryPart ~= nil and m:GetAttribute("Shell") == s, "shell " .. s)
		local ext = m:GetExtentsSize()
		expect(ext.Magnitude < Models.Shells.Radius * 2 * 2.2, "shell size " .. s .. " " .. tostring(ext))
		m:Destroy()
	end
	local p = Models.Pigeon.build({ bird = "CityPigeon", mesh = false })
	for _, t in Models.Looks.Order.trail do
		local tr = Models.Cosmetics.trail(p, t)
		expect(#tr == 2, "trail " .. t)
	end
	p.Parent = workspace
	for _, k in Models.Looks.Order.poof do
		local d = Models.Cosmetics.poof(workspace, k, Vector3.new(0, 50, 0))
		expect(#d:GetChildren() > 0, "poof " .. k)
	end
	p:Destroy()
end)
