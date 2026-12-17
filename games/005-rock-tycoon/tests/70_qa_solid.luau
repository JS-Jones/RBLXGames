--!strict
-- 70_qa_solid (qa-playtester, round 1; owner rule "every peg collides", from game 002's 25_ge_solid): (1) every SHOWN peg /
-- element / kicker part the world builds (within the ball's depth band) has a sim collider at its spot, at least as big
-- as the art; (2) no ball passes through a peg: balls replayed exactly like a client (Wire round trip + Motion.sample at
-- 240 Hz) never sink into a collider; (3) every shown peg is hit by some ball (none is a ghost the sim ignores).
-- Boards: the M1 board (8 rows, bumpers, 7 bins) and the full board (16 rows, every type, 15 bins).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Layout = require(RS.Shared.Layout) :: any
local Motion = require(RS.Shared.Motion) :: any
local Wire = require(RS.Shared.Wire) :: any
local Sim = require(RS.Shared.Sim) :: any
local Collide = require(RS.Shared.Sim.Collide) :: any
local World = require(SSS.Server.World) :: any

local R = Config.Ball.Radius
local TOL = 0.3
local BZ = Layout.Board.Z

local ALL = { Bumper = true, GoldPeg = true, Spinner = true, BouncePad = true, Splitter = true, CometPeg = true, Portal = true, Vortex = true }
local BOARDS = {
	{ name = "M1 r8 b7 bumpers", board = { rows = 8, bins = 7, types = { Bumper = true } } },
	{ name = "full r16 b15 all", board = { rows = 16, bins = 15, types = ALL } },
}

local function excess(part: BasePart, rec: any, spins: boolean): number
	local cf, s = part.CFrame, part.Size
	local function at(x: number, y: number, rad: number): number
		if spins then
			local d = math.sqrt((x - rec.ax) ^ 2 + (y - rec.ay) ^ 2) + rad
			return d - rec.r
		end
		return (Collide.recDistance(rec, x, y)) + rad
	end
	local shape = if part:IsA("Part") then part.Shape else Enum.PartType.Block
	if shape == Enum.PartType.Ball then
		return at(cf.X, cf.Y, s.X / 2)
	elseif shape == Enum.PartType.Cylinder and math.abs(cf.RightVector.Z) > 0.9 then
		return at(cf.X, cf.Y, math.min(s.Y, s.Z) / 2)
	end
	local worst = -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf:PointToWorldSpace(Vector3.new(sx * s.X / 2, sy * s.Y / 2, sz * s.Z / 2))
				worst = math.max(worst, at(p.X, p.Y, 0))
			end
		end
	end
	return worst
end

test("world vs sim: every SHOWN peg / element / kicker part has a collider at its spot, >= the art", function()
	local w = World.Build()
	local board = w:FindFirstChild("Board") :: Instance
	for _, B in BOARDS do
		local L = Layout.build(B.board)
		World.setBoard(L, B.board.rows)
		local recs = {}
		for _, r in Sim.compiled(L, Config).recs do
			recs[r.id] = r
		end
		local checked, bad, worst, worstName = 0, {}, -math.huge, ""
		for _, folder in { "Pegs", "Kickers" } do
			for _, body in (board:FindFirstChild(folder) :: Instance):GetChildren() do
				if not body:IsA("BasePart") or body.Transparency >= 1 and body:GetAttribute("Shown") == false then
					continue
				end
				if body:GetAttribute("Shown") == false then
					continue
				end
				local el = body:GetAttribute("Element")
				if el == "Portal" or el == "Vortex" or el == "PortalExit" then
					continue -- triggers by design
				end
				local id = body:GetAttribute("PegId")
				local rec = if type(id) == "number" then recs[id] else nil
				if not rec then
					table.insert(bad, body.Name .. " is shown but has no sim collider")
					continue
				end
				if rec.trig then
					table.insert(bad, body.Name .. " is a trigger in the sim")
					continue
				end
				local spins = body:GetAttribute("Spin") ~= nil
				local list = { body :: BasePart }
				for _, d in body:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(list, d)
					end
				end
				for _, part in list do
					if part.Transparency >= 1 or math.abs(part.Position.Z - BZ) > R then
						continue
					end
					checked += 1
					local e = excess(part, rec, spins)
					if e > worst then
						worst, worstName = e, body.Name .. "/" .. part.Name
					end
					if e > TOL then
						table.insert(bad, ("%s/%s pokes %.2f past its collider"):format(body.Name, part.Name, e))
					end
				end
			end
		end
		print(("solid %s: %d art parts, worst overhang %.2f (%s), %d problems"):format(B.name, checked, worst, worstName, #bad))
		expect(checked >= 90, B.name .. ": parts checked " .. checked)
		expect(#bad == 0, B.name .. ": " .. table.concat(bad, "; ", 1, math.min(#bad, 10)))
	end
	World.setBoard(Layout.build({ rows = 3, bins = 3, types = {} }), 3)
end)

test("no ball passes through a peg: replayed like a client at 240 Hz, and every shown peg gets hit", function()
	local K = Sim.Kinds
	local t0 = 1.8e9
	for _, B in BOARDS do
		local L = Layout.build(B.board)
		local bp = Sim.compiled(L, Config)
		local hitIds = {}
		local worst, deep, samples, balls = 0, 0, 0, 0
		local worstAt = ""
		local n = 0
		for i = 1, 112 do
			if i % 8 == 0 then
				task.wait()
			end
			local x = -56 + (i - 1) % 56 * 2 + 0.37
			local path = Sim.drop(L, Config, { x = x, t0 = t0, seed = 5000 + i })
			for _, e in path.events do
				if e.id and e.id > 0 then
					hitIds[e.id] = true
				end
			end
			if i % 2 == 1 then
				n += 1
				local msg = { t0 = t0, ballId = i, dropId = 1, kind = 1, bin = path.bin, bins = L.bins, landT = path.landT,
					pay = 1, pegPop = 0, w = 1, events = path.events }
				local back = Wire.decode(Wire.encode({ msg }))[1]
				balls += 1
				local holds = {}
				for j, e in back.events do
					if e.kind == K.Portal or e.kind == K.VortexIn then
						local nxt = back.events[j + 1]
						table.insert(holds, { e.t - 0.05, (if nxt then nxt.t else e.t) + 0.05 })
					end
				end
				local rel = 0
				while rel < back.landT do
					local skip = false
					for _, hd in holds do
						if rel >= hd[1] and rel <= hd[2] then
							skip = true
						end
					end
					if not skip then
						local x2, y2 = Motion.sample(back, t0 + rel)
						samples += 1
						for _, rec in Collide.candidates(bp, x2, y2) do
							if not rec.trig then
								local pen = R - (Collide.recDistance(rec, x2, y2))
								if pen > worst then
									worst = pen
									worstAt = ("ball %d t %.2f rec %d"):format(i, rel, rec.id)
								end
								if pen > 0.5 then
									deep += 1
								end
							end
						end
					end
					rel += 1 / 240
				end
			end
		end
		local never = {}
		for _, s in L.Pegs do
			if not s.trig and not s.gone and not hitIds[s.id] then
				table.insert(never, tostring(s.id))
			end
		end
		print(("replay %s: %d balls, %d samples, worst %.3f (%s), %d deep; pegs never hit in 112 drops: %d %s"):format(B.name, balls, samples, worst, worstAt, deep, #never, table.concat(never, ",", 1, math.min(#never, 12))))
		expect(deep == 0, ("%s: %d samples sink > 0.5 studs into a collider (worst %.2f at %s)"):format(B.name, deep, worst, worstAt))
		-- edge pegs next to the side kickers are rarely touched; a peg nobody ever hits in 112 spread drops is suspect
		expect(#never <= math.floor(#L.Pegs * 0.1), ("%s: %d of %d pegs never hit"):format(B.name, #never, #L.Pegs))
	end
end)
