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
	expect(RoomNodes.Tris <= 40000, "room tris " .. RoomNodes.Tris)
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
	local skin = Room.Skin("Rug", CFrame.new(-1.9, 0.02, 0.2))
	local sp = skin and skin.PrimaryPart
	expect(sp ~= nil and math.abs(sp.Size.X - Config.RugLen) < 0.2, "rug skin matches Config.RugLen")
end)
