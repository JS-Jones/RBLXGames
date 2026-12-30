--!strict
-- 30_world: the contract's world anchors (design/contract.md "World"), table frame numbers, budget.
local RS = game:GetService("ReplicatedStorage")
local World = require(game.ServerScriptService.Server.World)
local Models = require(RS.Shared.Models)

local T = { HalfWidth = 5, HalfLength = 10, SeatZ = 12, PlateZ = 7.5, PivotZ = 11, PivotY = 2 }

test("World.Build makes workspace.World once (idempotent) with 6 tables and a spawn", function()
	local w = World.Build()
	expect(w.Parent == workspace and w.Name == "World", "workspace.World")
	expect(World.Build() == w, "second Build returns the same World")
	local tables = w:FindFirstChild("Tables")
	expect(tables ~= nil, "Tables")
	for i = 1, 6 do
		expect((tables :: any):FindFirstChild("Table" .. i) ~= nil, "Table" .. i)
	end
	local sp = w:FindFirstChildWhichIsA("SpawnLocation", true)
	expect(sp ~= nil, "SpawnLocation")
	expect(typeof(w:GetAttribute("HeroCamera")) == "CFrame", "HeroCamera attribute")
end)

test("each table: Origin at the top centre, seats at z = -+SeatZ facing the middle, plates in the scoring bands", function()
	for i, t in World.Tables() do
		expect(t:GetAttribute("TableId") == i, "TableId " .. i)
		local o = t.PrimaryPart :: BasePart
		expect(o and o.Name == "Origin" and o.Anchored, "Origin primary part")
		local top = t:FindFirstChild("Top") :: BasePart
		local topY = top.Position.Y + top.Size.Y / 2
		expect(math.abs(topY - o.Position.Y) < 0.01, "Origin at the top surface")
		expect(math.abs(top.Size.X - T.HalfWidth * 2) < 0.01 and math.abs(top.Size.Z - T.HalfLength * 2) < 0.01, "top = play area")
		for side = 1, 2 do
			local s = if side == 1 then -1 else 1
			local seat = t:FindFirstChild("Seat" .. side)
			expect(seat and seat:IsA("Seat") and seat.Anchored, "Seat" .. side)
			local lp = o.CFrame:PointToObjectSpace((seat :: Seat).Position)
			expect(math.abs(lp.X) < 0.01 and math.abs(lp.Z - s * T.SeatZ) < 0.01, "seat position " .. side)
			local look = o.CFrame:VectorToObjectSpace((seat :: Seat).CFrame.LookVector)
			expect(look.Z * s < -0.99, "seat faces the middle " .. side)
			expect(lp.Y < 0 and lp.Y > -2, "seat below the table top")
			local plate = t:FindFirstChild("Plate" .. side) :: BasePart
			expect(plate ~= nil, "Plate" .. side)
			local pp = o.CFrame:PointToObjectSpace(plate.Position)
			expect(pp.Z * s >= T.PlateZ and pp.Z * s <= T.HalfLength, "plate in its band " .. side)
			-- the fork pivot is above the table, between the seat and the table end
			local pivot = o.CFrame * Vector3.new(0, T.PivotY, s * T.PivotZ)
			expect(pivot.Y > o.Position.Y, "pivot above the top")
		end
	end
end)

test("everything static is anchored; the world stays inside the 6,000-part budget", function()
	local w = World.Build()
	local n = 0
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			expect(d.Anchored, "unanchored: " .. d:GetFullName())
		end
	end
	expect(n <= 6000, "parts " .. n)
	print("world parts", n)
end)

test("Fork.build/pose: anchored, the tip lands on the target, reach clamps to 3..16", function()
	for side = 1, 2 do
		local f = Models.Fork.build(side)
		f.Parent = workspace
		expect(f.PrimaryPart ~= nil and (f.PrimaryPart :: BasePart).Anchored, "anchored root")
		local pivot = CFrame.new(10, 5, 0)
		for _, L in { 3, 8, 16 } do
			for _, d in { 0, 1 } do
				local tip = Vector3.new(10, 3, -L * 0.98)
				local want = (tip - pivot.Position).Magnitude
				Models.Fork.pose(f, pivot, tip, d)
				local got = f:GetAttribute("Length") :: number
				expect(math.abs(got - math.clamp(want, 3, 16)) < 0.01, "length " .. L)
				-- the head node's tip (its rest origin) sits on the target
				for _, p in f:GetDescendants() do
					if p:IsA("BasePart") and p:GetAttribute("Node") == "Head" then
						local rest = p:GetAttribute("Rest") :: CFrame
						local headOrigin = p.CFrame * rest:Inverse()
						local tipPos = (headOrigin * CFrame.new(0, -Models.Fork.Spec.TipDrop, 0)).Position
						expect((tipPos - tip).Magnitude < 0.05, "tip on target")
						break
					end
				end
			end
		end
		Models.Fork.pose(f, pivot, pivot.Position + Vector3.new(0, 0, -40), 0)
		expect(f:GetAttribute("Length") == 16, "clamped to 16")
		Models.Fork.pose(f, pivot, pivot.Position + Vector3.new(0, 0, -1), 0)
		expect(f:GetAttribute("Length") == 3, "clamped to 3")
		f:Destroy()
	end
end)

test("Cake.build: whole and splat, base at the pivot", function()
	for _, k in { "Strawberry", "Choc", "Lemon", "Splat", "nonsense" } do
		local c = Models.Cake.build(k)
		c:PivotTo(CFrame.new(0, 50, 0))
		local cf, size = c:GetBoundingBox()
		local bottom = cf.Position.Y - size.Y / 2
		expect(math.abs(bottom - 50) < 0.15, "base at pivot " .. k .. " " .. bottom)
		expect(c.PrimaryPart ~= nil, "primary " .. k)
		c:Destroy()
	end
end)
