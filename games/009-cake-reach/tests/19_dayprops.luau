--!strict
-- 19_dayprops: the props of the lazy day (design/acts.md "Props"): every kind and variant builds, visual only
-- (anchored, no collisions, no queries, no touches), pivot and size as the contract says (within 15%), the named parts
-- are there, parts stay in budget, PivotTo keeps a prop rigid, and PoseCat never errors and keeps the cat in one piece.
local RS = game:GetService("ReplicatedStorage")
local DayProps = require(RS.Shared.Models.DayProps)

-- the contract's sizes, measured along the axes named ("x", "y", "z", or "max" for the biggest extent)
local SIZE: { [string]: { [string]: number } } = {
	Rod = { x = 3.4 }, Hook = { max = 0.5 }, PullRing = { x = 1.1 }, Drape = { x = 3.0, y = 4.1 },
	LinenBasket = { x = 2.8, y = 1.9 }, Sock = { x = 1.2, y = 0.9 }, TinySock = { x = 0.6, y = 0.5 },
	LaserPen = { x = 0.9 }, LaserDot = { max = 0.35 }, Biscuit = { x = 2.0, y = 1.5 }, ToyBox = { x = 3.0, y = 2.0 },
	Toy = { max = 1.0 }, Photo = { x = 0.8, y = 0.9 }, Castors = { x = 4.6, y = 0.5 }, Blower = { x = 2.2 },
	Chalk = { x = 4.0, z = 4.0 }, Scuttle = { x = 1.5, y = 1.5 }, Loop = { max = 0.7 }, Nail = { max = 0.3 },
	Flag = { x = 0.8, y = 0.9 }, Hamper = { x = 1.9, y = 1.4 }, Tray = { x = 4.6, y = 0.3 }, Cup = { x = 0.7, y = 0.65 },
	Engine = { x = 3.0, y = 1.6 }, Beanbag = { x = 3.6, y = 2.6 }, Mat = { x = 4.0, z = 4.0 }, Gift = { x = 2.0, y = 2.2 },
	Candlestick = { x = 0.8, y = 3.6 }, Sofa = { x = 7.0, y = 3.4 }, Crown = { x = 1.0, y = 0.6 },
	Pouffe = { x = 1.7, y = 1.1 }, Bottle = { x = 1.0 }, Cork = { max = 0.35 }, Domino = { x = 0.4, y = 1.9, z = 1.2 },
	Switch = { x = 0.9, y = 1.2 }, PartyCake = { x = 2.2, y = 2.0 }, Calendar = { x = 1.1, y = 1.5 },
	Feather = { max = 0.7 }, Logbook = { x = 1.0, y = 0.3 }, Lighthouse = { x = 1.1, y = 2.6 },
	FogBank = { x = 7.0, y = 4.6 }, Boat = { x = 0.7, y = 0.7 }, Marigold = { x = 1.6, y = 2.0 },
	Door = { z = 3.4, y = 7.0 },
}
-- "about 1.0" and the tiny ones get a little more room
local LOOSE: { [string]: number } = { Toy = 0.3 }

-- where the pivot must sit inside the box (min / max per axis; nil = not checked)
local PIVOT: { [string]: { [string]: string } } = {
	-- base centre: nothing below the pivot
	Sock = { y = "min" }, TinySock = { y = "min" }, LinenBasket = { y = "min" }, ToyBox = { y = "min" },
	Toy = { y = "min" }, Photo = { y = "min" }, Castors = { y = "min" }, Scuttle = { y = "min" }, Cup = { y = "min" },
	Engine = { y = "min" }, Beanbag = { y = "min" }, Candlestick = { y = "min" }, Sofa = { y = "min" },
	Crown = { y = "min" }, Pouffe = { y = "min" }, PartyCake = { y = "min" }, Logbook = { y = "min" },
	Lighthouse = { y = "min" }, Boat = { y = "min" }, Marigold = { y = "min" }, Biscuit = { y = "min" },
	Mat = { y = "min" }, Chalk = { y = "min" },
	-- top centre: nothing above
	Drape = { y = "max" }, Flag = { y = "max" },
	-- hinge and corners
	Door = { y = "min", z = "min", x = "max" }, Domino = { y = "min", x = "max" },
	-- on a wall: nothing behind
	Nail = { z = "min" }, Switch = { z = "min" }, Calendar = { z = "min" },
}

local NAMED: { [string]: { string } } = {
	Rod = { "Tip" }, Blower = { "Nozzle" }, Bottle = { "Neck" }, Switch = { "Lever" }, Beanbag = { "Belly" },
	Candlestick = { "Flame" }, PartyCake = { "Flame1", "Flame2", "Flame3", "Flame4", "Flame5" }, Lighthouse = { "Lamp" },
	Boat = { "Lamp" }, Flag = { "Label" }, Calendar = { "Header", "Page" }, LaserDot = { "Dot" },
}

-- kinds there are several of at once
local MANY: { [string]: boolean } = {
	Hook = true, Sock = true, TinySock = true, Toy = true, Loop = true, Nail = true, Flag = true, Cup = true,
	Cork = true, Domino = true, Switch = true, LaserDot = true, Feather = true,
}

local function parts(m: Model): { BasePart }
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- the extent of a part along the pivot's axes: balls and sphere meshes as ellipsoids, cylinders as cylinders
local function extent(p: BasePart, pv: CFrame): (Vector3, Vector3)
	local cf = pv:ToObjectSpace(p.CFrame)
	local h = p.Size / 2
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	local rows = { { r00, r01, r02 }, { r10, r11, r12 }, { r20, r21, r22 } }
	local sm = p:FindFirstChildOfClass("SpecialMesh")
	local round = (p:IsA("Part") and p.Shape == Enum.PartType.Ball) or (sm ~= nil and sm.MeshType == Enum.MeshType.Sphere)
	local cyl = p:IsA("Part") and p.Shape == Enum.PartType.Cylinder
	local e = {}
	for i, r in rows do
		if round then
			e[i] = math.sqrt((r[1] * h.X) ^ 2 + (r[2] * h.Y) ^ 2 + (r[3] * h.Z) ^ 2)
		elseif cyl then
			e[i] = math.abs(r[1]) * h.X + h.Y * math.sqrt(math.max(0, 1 - r[1] * r[1]))
		else
			e[i] = math.abs(r[1]) * h.X + math.abs(r[2]) * h.Y + math.abs(r[3]) * h.Z
		end
	end
	local ev = Vector3.new(e[1], e[2], e[3])
	return cf.Position - ev, cf.Position + ev
end

local function box(m: Model): (Vector3, Vector3)
	local pv = m:GetPivot()
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts(m) do
		if p.Transparency < 0.99 then
			local a, b = extent(p, pv)
			lo, hi = lo:Min(a), hi:Max(b)
		end
	end
	return lo, hi
end

local function each(fn: (kind: string, v: number, m: Model) -> ())
	for _, kind in DayProps.Kinds do
		for v = 1, DayProps.Variants[kind] or 1 do
			local m = DayProps.Build(kind, v)
			fn(kind, v, m)
			m:Destroy()
		end
	end
end

test("dayprops: every kind in the contract is there and builds, visual only", function()
	local seen: { [string]: boolean } = {}
	for _, k in DayProps.Kinds do
		seen[k] = true
	end
	for k in SIZE do
		expect(seen[k], "missing kind " .. k)
	end
	expect(#DayProps.Kinds == 44, "44 kinds, got " .. #DayProps.Kinds)
	each(function(kind, v, m)
		expect(m:IsA("Model") and m.PrimaryPart ~= nil, kind .. ": a model with a PrimaryPart")
		local pv = m:GetPivot()
		expect(pv.Position.Magnitude < 1e-4, kind .. ": built at the origin")
		expect(pv.XVector:FuzzyEq(Vector3.xAxis, 1e-4) and pv.YVector:FuzzyEq(Vector3.yAxis, 1e-4), kind .. ": identity rotation")
		for _, p in parts(m) do
			local where = ("%s %d %s"):format(kind, v, p.Name)
			expect(p.Anchored, where .. " anchored")
			expect(not p.CanCollide and not p.CanQuery and not p.CanTouch, where .. " collides, queries or touches")
			expect(p.Massless, where .. " massless")
		end
	end)
	local ok = pcall(DayProps.Build, "NoSuchThing")
	expect(not ok, "an unknown kind errors")
	local m = DayProps.Build("Flag", 17)
	expect(m:GetAttribute("Variant") == 2, "variants wrap")
end)

test("dayprops: sizes within 15% of the contract, pivots where it says", function()
	local bad = {}
	local function check(ok: boolean, msg: string)
		if not ok then
			table.insert(bad, msg)
		end
	end
	each(function(kind, v, m)
		local lo, hi = box(m)
		local d = hi - lo
		for axis, want in SIZE[kind] do
			local got = if axis == "x" then d.X elseif axis == "y" then d.Y elseif axis == "z" then d.Z else math.max(d.X, d.Y, d.Z)
			local tol = LOOSE[kind] or 0.15
			check(math.abs(got - want) <= want * tol, ("%s %d: %s %.2f, want %.2f"):format(kind, v, axis, got, want))
		end
		for axis, side in PIVOT[kind] or {} do
			local a = if axis == "x" then Vector3.xAxis elseif axis == "y" then Vector3.yAxis else Vector3.zAxis
			local edge = if side == "min" then lo:Dot(a) else hi:Dot(a)
			local size = math.max(d:Dot(a), 0.3)
			check(math.abs(edge) <= size * 0.06 + 0.02, ("%s %d: pivot not at the %s %s (%.2f)"):format(kind, v, side, axis, edge))
		end
	end)
	expect(#bad == 0, table.concat(bad, "; "))
end)

test("dayprops: named parts and part budgets", function()
	each(function(kind, v, m)
		for _, name in NAMED[kind] or {} do
			local p = m:FindFirstChild(name)
			expect(p ~= nil and p:IsA("BasePart"), ("%s: a part named %s"):format(kind, name))
		end
		local n = #parts(m)
		local limit = if MANY[kind] then 12 else 40
		expect(n <= limit, ("%s %d: %d parts, limit %d"):format(kind, v, n, limit))
	end)
end)

test("dayprops: PivotTo keeps every prop rigid", function()
	local to = CFrame.new(12, 3, -2) * CFrame.Angles(0.3, 1.1, -0.4)
	each(function(kind, _v, m)
		local pv = m:GetPivot()
		local rel = {}
		for _, p in parts(m) do
			rel[p] = pv:ToObjectSpace(p.CFrame)
		end
		m:PivotTo(to)
		expect(m:GetPivot():FuzzyEq(to, 1e-3), kind .. ": pivot moved")
		for p, r in rel do
			expect((to * r):FuzzyEq(p.CFrame, 1e-3), kind .. ": " .. p.Name .. " moved out of place")
		end
	end)
end)

test("dayprops: PoseCat in every state, either way, never errors and keeps the cat together", function()
	local m = DayProps.Build("Biscuit")
	local at = CFrame.new(5, 0, 1.6)
	m:PivotTo(at)
	for _, state in { "sit", "run", "leap", "nap", "stare", "bogus", "" } do
		for _, dir in { -1, 1 } do
			for i = 0, 40 do
				local t = i * 0.037
				DayProps.PoseCat(m, state, t, dir)
				expect(m:GetPivot():FuzzyEq(at, 1e-4), "PoseCat moved the pivot")
				local lo, hi = box(m)
				local d = hi - lo
				expect(d.X < 2.9 and d.Y < 2.0 and d.Z < 1.4, ("%s %d: the cat flew apart (%.2f x %.2f x %.2f)"):format(state, dir, d.X, d.Y, d.Z))
				if state ~= "leap" then
					expect(lo.Y > -0.08 and lo.Y < 0.2, ("%s: paws on the floor (%.2f)"):format(state, lo.Y))
				end
			end
		end
	end
	-- facing: the head leads the way it runs
	DayProps.PoseCat(m, "run", 0.2, -1)
	local head = m:FindFirstChild("Head") :: BasePart
	local tail = m:FindFirstChild("Tail5") :: BasePart
	expect(at:PointToObjectSpace(head.Position).X < at:PointToObjectSpace(tail.Position).X, "facing left, the head is left")
	DayProps.PoseCat(m, "run", 0.2, 1)
	expect(at:PointToObjectSpace(head.Position).X > at:PointToObjectSpace(tail.Position).X, "facing right, the head is right")
	-- a nap shuts the eyes
	DayProps.PoseCat(m, "nap", 1, -1)
	local eye = m:FindFirstChild("Eye1") :: BasePart
	expect(eye.Size.Y < 0.08, "eyes shut in a nap")
	DayProps.PoseCat(m, "stare", 1, -1)
	expect(eye.Size.Y > 0.1, "eyes open when staring")
	-- stare holds the tail still
	local a = (m:FindFirstChild("Tail5") :: BasePart).Position
	DayProps.PoseCat(m, "stare", 2.7, -1)
	expect(((m:FindFirstChild("Tail5") :: BasePart).Position - a).Magnitude < 1e-4, "the tail is still when he stares")
	-- moving the pivot carries the pose along
	m:PivotTo(at + Vector3.new(3, 0, 0))
	DayProps.PoseCat(m, "sit", 0, -1)
	expect(((m:FindFirstChild("Tail5") :: BasePart).Position - a - Vector3.new(3, 0, 0)).Magnitude < 0.5, "the pose follows the pivot")
end)

test("dayprops: Letter and Calendar put text on", function()
	local f = DayProps.Build("Flag", 1)
	DayProps.Letter(f, "H")
	DayProps.Letter(f, "A")
	local found = 0
	for _, d in f:GetDescendants() do
		if d:IsA("TextLabel") then
			found += 1
			expect(d.Text == "A", "the letter changes")
		end
	end
	expect(found == 1, "one letter on a flag")
	local c = DayProps.Build("Calendar")
	DayProps.Calendar(c, "TUESDAY", "14")
	local texts: { [string]: boolean } = {}
	for _, d in c:GetDescendants() do
		if d:IsA("TextLabel") then
			texts[d.Text] = true
		end
	end
	expect(texts.TUESDAY and texts["14"], "the calendar shows the day and the date")
end)
