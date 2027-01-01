--!strict
-- 09_room: the cottage scenery builds once (idempotent), stays within its budgets, keeps the play plane clear, and
-- swaps its meshes in when they load.
local RS = game:GetService("ReplicatedStorage")
local World = require(game.ServerScriptService.Server.World)
local Room = require(RS.Shared.Models.Room)
local RoomIds = require(RS.Shared.Models.RoomIds)
local RoomNodes = require(RS.Shared.Models.RoomNodes)
local Config = require(RS.Shared.Config)

test("room builds once", function()
	local w = World.Build()
	expect(World.Build() == w, "World.Build is idempotent")
	local s = w:FindFirstChild("Scenery") :: Model
	expect(s ~= nil, "scenery built")
	expect(Room.Build(w) == s, "Room.Build is idempotent")
	for _, f in { "Shell", "Fallback", "Life" } do
		expect(s:FindFirstChild(f) ~= nil, f .. " folder")
	end
end)

test("budgets: parts and triangles", function()
	expect(RoomNodes.Tris <= 46000, "room tris " .. RoomNodes.Tris)
	local s = World.Build():FindFirstChild("Scenery") :: Model
	local st = Room.Stats(s)
	print(("ROOM parts=%d meshTris=%d nodeTris=%d"):format(st.parts, st.tris, RoomNodes.Tris))
	expect(st.parts < 200, "parts " .. st.parts)
	for _, d in s:GetDescendants() do
		if d:IsA("BasePart") then
			expect(d.Anchored, d:GetFullName() .. " anchored")
			expect(not d.CanCollide, d:GetFullName() .. " never collides with play")
		end
	end
end)

test("the play plane stays clear", function()
	-- nothing visible stands in the band the action uses (between the chair and the table, near z = 0.2)
	local s = World.Build():FindFirstChild("Scenery") :: Model
	local band = { min = Vector3.new(-7.6, 0.3, -2.6), max = Vector3.new(13.1, 9.5, 3.0) }
	for _, d in s:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Floor" then
			local p, h = d.Position, d.Size / 2
			local inside = p.X + h.X > band.min.X and p.X - h.X < band.max.X and p.Y + h.Y > band.min.Y
				and p.Y - h.Y < band.max.Y and p.Z + h.Z > band.min.Z and p.Z - h.Z < band.max.Z
			local ok = d.Name == "DustShaft" or d.Name == "Floor" or string.find(d.Name, "Beam") ~= nil
				or string.find(d:GetFullName(), "Shell") ~= nil or d.Name == "Ceiling" or d.Name == "Under"
				or RoomNodes.Nodes[d.Name] ~= nil and (d.Name == "Floor" or d.Name == "FloorGaps" or d.Name == "Trim"
					or d.Name == "Ceiling" or d.Name == "WainLeft" or d.Name == "WallLeft" or d.Name == "WainRight"
					or d.Name == "WallRight")
			expect(not inside or ok, d:GetFullName() .. " intrudes on the play plane")
		end
	end
end)

test("meshes load and swap in", function()
	if RoomIds.Room <= 0 then
		print("ROOM meshes: no asset id yet (fallback only)")
		return
	end
	expect(Room.LoadMeshes(), "LoadAsset of the room")
	local s = World.Build():FindFirstChild("Scenery") :: Model
	local t0 = os.clock()
	while not s:GetAttribute("Meshes") and os.clock() - t0 < 20 do
		task.wait(0.2)
	end
	expect(s:GetAttribute("Meshes") == true, "meshes swapped in")
	local meshes = s:FindFirstChild("Meshes") :: Folder
	local n, worst = 0, 0
	for _, p in meshes:GetChildren() do
		if p:IsA("MeshPart") then
			n += 1
			local info = RoomNodes.Nodes[p.Name]
			local e = (p.Size - info.s).Magnitude
			worst = math.max(worst, e)
		end
	end
	print(("ROOM meshes=%d worstSizeErr=%.3f"):format(n, worst))
	expect(n >= 15, "mesh nodes " .. n)
	expect(worst < 0.2, "imported sizes match the art (" .. worst .. ")")
	expect(Room.Skin("Rug", CFrame.new(-1.9, 0.02, 0.2)) == nil, "no rug any more (owner): no rug skin")
	expect(Room.Skin("CakeSlice", CFrame.new(0, 3, 0)) ~= nil, "the cake slice skin")
	expect(RoomNodes.Nodes.WallPhone ~= nil, "the wall telephone node")
end)

test("phones are locked to landscape", function()
	expect(game:GetService("StarterGui").ScreenOrientation == Enum.ScreenOrientation.LandscapeSensor, "landscape")
end)

test("nothing in the room stands between the camera and the play, on any screen", function()
	local CamMath = require(RS.Shared.CamMath)
	local Session = require(RS.Shared.Sim.Session)
	local scenery = World.Build():FindFirstChild("Scenery") :: Model
	local s = Session.new(workspace, Config, "StandIn")
	local cake = s:Cake() :: BasePart
	local tbl = (s:Find("Table") :: Model):GetPivot().Position + Vector3.new(0, 1.5, 0)
	local fork = ((s:Find("Fork") :: Model).PrimaryPart :: BasePart).Position
	local targets = { cake = cake.Position, table = tbl, head = s:Mouth() + Vector3.new(0, 0.8, 0), fork = fork }
	-- a grid over the cake and the table top, so a thin pole can't slip between the rays (landscape screens: phones are
	-- locked to landscape; in a narrow desktop window the near curtain may overlap the cake's far edge)
	local fine: { [string]: Vector3 } = {}
	for i = -4, 4 do
		fine["cake" .. i] = cake.Position + Vector3.new(i * 0.25, 0, 0)
		fine["cakeTop" .. i] = cake.Position + Vector3.new(i * 0.25, 1, 0)
		fine["table" .. i] = tbl + Vector3.new(i * 0.55, 0, 0)
	end
	-- scenery is CanQuery false in play; switch it on here so the rays can see it
	local saved = {}
	for _, d in scenery:GetDescendants() do
		if d:IsA("BasePart") then
			saved[d] = d.CanQuery
			d.CanQuery = true
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { scenery }
	local bad = {}
	for _, aspect in { 0.5, 0.75, 1.33, 1.6, 1.78, 2.16, 3 } do
		local cf = CamMath.frame(aspect, Config.CamFov)
		local all = table.clone(targets)
		if aspect >= 1.33 then
			for name, p in fine do
				all[name] = p
			end
		end
		for name, p in all do
			local dir = p - cf.Position
			local hit = workspace:Raycast(cf.Position, dir * 0.98, params)
			if hit and hit.Instance.Transparency < 1 then
				table.insert(bad, ("%.2f %s blocked by %s"):format(aspect, name, hit.Instance:GetFullName()))
			end
		end
	end
	for d, q in saved do
		d.CanQuery = q
	end
	s:Destroy()
	expect(#bad == 0, table.concat(bad, "; "))
end)

test("the sun comes in through the back window, never through the open front", function()
	local Lighting = game:GetService("Lighting")
	local d = Lighting:GetSunDirection()
	print(("SUN %.2f %.2f %.2f"):format(d.X, d.Y, d.Z))
	expect(d.Y > 0.3 and d.Y < 0.9, "an afternoon sun, well up")
	expect(d.Z < -0.3, "behind the house (the back window's side), away from the open front")
end)

test("the floor stays clear for the chair's travel", function()
	-- owner: he shimmies his chair from the table to the phone; nothing of the scenery may stand on the floor from
	-- x -9 to 32, z -4.6 to 4 (walls, floor, trim and the shell excepted)
	local s = World.Build():FindFirstChild("Scenery") :: Model
	local zone = { min = Vector3.new(-9, 0.05, -4.6), max = Vector3.new(32, 4, 4) }
	local skip = { Floor = true, FloorGaps = true, Trim = true, Ceiling = true, WallBack = true, WallLeft = true,
		WallRight = true, WainBack = true, WainLeft = true, WainRight = true, DustShaft = true }
	for _, d in s:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not skip[d.Name] and string.find(d:GetFullName(), "Shell") == nil
			and not d:GetAttribute("Fallback") then
			local p, h = d.Position, d.Size / 2
			local inside = p.X + h.X > zone.min.X and p.X - h.X < zone.max.X and p.Y + h.Y > zone.min.Y
				and p.Y - h.Y < zone.max.Y and p.Z + h.Z > zone.min.Z and p.Z - h.Z < zone.max.Z
			expect(not inside, d:GetFullName() .. " stands in the chair's path")
		end
	end
end)

