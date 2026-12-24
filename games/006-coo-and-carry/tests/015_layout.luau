--!strict
-- 015 Layout against World (contract §6): every built anchor sits within 0.5 studs of its Layout position, groundY
-- matches the built terrain (raycast, +-2 studs), isSea agrees with the build, World.Build is idempotent, the World
-- carries its named folders and streaming modes, and the part budget holds.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Layout = require(RS.Shared.Layout) :: any
local World = require(SSS.Server.World) :: any

local world = World.Build()

local function topOf(p: BasePart): Vector3
	local cf, s = p.CFrame, p.Size
	local half = 0.5 * (math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z)
	return p.Position + Vector3.new(0, half, 0)
end
local function near(a: Vector3, b: Vector3, tol: number, what: string)
	expect((a - b).Magnitude <= tol, string.format("%s: built %s vs Layout %s", what, tostring(a), tostring(b)))
end

test("World.Build is idempotent", function()
	local again = World.Build()
	expect(again == world, "second Build returned a different World")
	local n = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			n += 1
		end
	end
	expect(n == 1, "one workspace.World, got " .. n)
end)

test("named folders and streaming modes", function()
	for _, name in { "Solid", "Sea", "Impostors", "Towns", "Roost", "Intro", "Ribbons", "Thermals", "PodiumAnchor", "Spawn" } do
		expect(world:FindFirstChild(name) ~= nil, "missing World." .. name)
	end
	local P = Enum.ModelStreamingMode.Persistent
	expect((world.Solid :: any).Ground.ModelStreamingMode == P, "Ground Persistent")
	expect((world.Solid :: any).Scarecrow.ModelStreamingMode == P, "Scarecrow Persistent")
	expect((world.Solid :: any).CheeseMountain.ModelStreamingMode == P, "CheeseMountain Persistent")
	expect((world :: any).Sea.ModelStreamingMode == P, "Sea Persistent")
	expect((world :: any).Impostors.ModelStreamingMode == P, "Impostors Persistent")
	for _, id in Layout.TownOrder do
		expect((world :: any).Impostors:FindFirstChild(id) ~= nil, "impostor " .. id)
	end
	expect((world :: any).Towns.Crumbsby.ModelStreamingMode == Enum.ModelStreamingMode.Default, "Crumbsby Default")
	expect((world :: any).Towns.Crumbsby.Stall.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, "Stall Atomic")
	for i = 1, 12 do
		expect((world :: any).Roost:FindFirstChild("Plot" .. i) ~= nil, "Plot" .. i)
	end
end)

test("every static part is anchored and the budget holds", function()
	local n = 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			expect(d.Anchored, d:GetFullName() .. " not anchored")
		end
	end
	expect(n <= 5100, "world parts " .. n .. " > 5,100")
	print("[015] world parts", n)
end)

test("Crumbsby pads sit on their Layout anchors", function()
	local t = Layout.Towns.Crumbsby
	local town = (world :: any).Towns.Crumbsby
	near(topOf(town.Stall.Perch), t.stall.Position, 0.5, "stall perch")
	near(topOf(town.Chute.Perch), t.chute.Position, 0.5, "chute rim")
	near(topOf(town.Board.Perch), t.board.Position, 0.5, "board ridge")
	near(town.BellFrame.Bell.Position, t.bell.Position, 0.5, "bell")
	near(town.Pile:GetPivot().Position, t.pile.Position, 0.5, "pile")
	for good, pos in t.bubbles do
		near(town["Bubble_" .. good]:GetPivot().Position, pos, 0.5, "bubble " .. good)
	end
	near((world :: any).PodiumAnchor.Position, t.podium.Position, 0.5, "podium anchor")
end)

test("Crumbsby recipient spots and Pip's window", function()
	local town = (world :: any).Towns.Crumbsby
	for _, id in { "GrannyPip", "BakerCrumble" } do
		local r = Layout.Recipients[id]
		local spot = town["Spot_" .. id]
		near(spot:GetPivot().Position, r.spot.Position, 0.5, id .. " spot")
		expect(spot:GetPivot().LookVector:Dot(r.spot.LookVector) > 0.99, id .. " spot faces out")
		expect((r.sill - r.spot.Position).Magnitude < 5, id .. " sill near the window")
	end
	local win = town.ClockTower.PipWindow
	expect((win.Position - Layout.Recipients.GrannyPip.spot.Position).Magnitude < 5, "Pip's window behind her spot")
end)

test("Layout data is complete", function()
	expect(#Layout.TownOrder == 5, "5 towns")
	local n = 0
	for _, _r in Layout.Recipients do
		n += 1
	end
	expect(n == 12, "12 recipients, got " .. n)
	for _, id in { "GrannyPip", "BakerCrumble", "PostmasterGus", "Barnaby", "FarmerOats", "BakerDough", "CaptainFlounder", "KeeperWick", "Bess", "MadameBrew", "MayorBrie", "ShepherdFennel" } do
		expect(Layout.Recipients[id] ~= nil, "recipient " .. id)
	end
	expect(#Layout.Roost.plots == 12, "12 plots")
	expect(#Layout.Intro.rings == 3, "3 intro rings")
	for _, a in Layout.TownOrder do
		for _, b in Layout.TownOrder do
			if a ~= b then
				expect(#Layout.Waypoints[a][b] >= 3, "waypoints " .. a .. "->" .. b)
			end
		end
	end
	for _, w in Layout.Washing do
		expect(math.abs(w.a.X) < Layout.Bounds and math.abs(w.a.Z) < Layout.Bounds, "washing inside bounds")
	end
	expect(#Layout.Pads == 17, "17 pads")
end)

test("waypoints keep clear of the Scarecrow, the Crag and Cheese Mountain", function()
	local rind = Layout.Towns.Rindleford.center
	for a, row in Layout.Waypoints do
		for b, pts in row do
			for _, p in pts do
				local flat = Vector3.new(p.X, 0, p.Z)
				expect(flat.Magnitude >= 100, a .. "->" .. b .. " near the Scarecrow")
				expect((flat - Vector3.new(Layout.Crag.base.X, 0, Layout.Crag.base.Z)).Magnitude >= 100, a .. "->" .. b .. " near the Crag")
				if a ~= "Rindleford" and b ~= "Rindleford" then
					expect((flat - Vector3.new(rind.X, 0, rind.Z)).Magnitude >= 320, a .. "->" .. b .. " through Cheese Mountain")
				end
				expect(p.Y >= Layout.groundY(p.X, p.Z) + 40, a .. "->" .. b .. " too low")
			end
		end
	end
end)

test("groundY matches the built terrain (raycast)", function()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { (world :: any).Solid }
	local pts = {
		Vector3.new(-300, 0, 400), -- open country
		Vector3.new(-100, 0, 1350), -- Windy Hill top
		Vector3.new(-100, 0, 1310), -- Windy Hill slope
		Vector3.new(320, 0, 1050), -- Roost terrace
		Vector3.new(-650, 0, -800) + Vector3.new(60, 0, -40), -- Rindleford plateau
		Vector3.new(-650, 0, -800) + Vector3.new(0, 0, 200), -- rock tier
		Vector3.new(-650, 0, -800) + Vector3.new(-260, 0, 0), -- foothill shelf
		Vector3.new(-1300, 0, 200), -- edge hill slope
		Vector3.new(1190, 0, 175), -- headland
		Vector3.new(-420, 0, 380), -- mound top
	}
	for _, p in pts do
		local hit = workspace:Raycast(Vector3.new(p.X, 900, p.Z), Vector3.new(0, -1200, 0), params)
		expect(hit ~= nil, "no ground at " .. tostring(p))
		if hit then
			local gy = Layout.groundY(p.X, p.Z)
			expect(math.abs(hit.Position.Y - gy) <= 2, string.format("groundY(%d, %d) = %.1f, built %.1f", p.X, p.Z, gy, hit.Position.Y))
		end
	end
end)

test("isSea agrees with the build", function()
	expect(Layout.isSea(Vector3.new(1300, Layout.SeaY, 600)), "open sea")
	expect(Layout.isSea(Vector3.new(1125, Layout.SeaY + 1, 340)), "the cove")
	expect(not Layout.isSea(Vector3.new(1262, Layout.SeaY, 175)), "the lighthouse cliff is land")
	expect(not Layout.isSea(Vector3.new(1000, 0, 250)), "Gullhaven is land")
	expect(not Layout.isSea(Vector3.new(1300, 40, 600)), "flying over the sea is not a splash")
	local water = (world :: any).Sea.Water
	expect(math.abs(topOf(water).Y - Layout.SeaY) < 0.05, "sea top at SeaY")
end)
