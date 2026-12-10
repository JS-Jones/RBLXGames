--!strict
-- 25_ge_solid (gameplay-engineer): owner bug "some balls phase through some pegs". (1) Every peg / element / kicker part
-- the world builds (within the ball's depth band) is covered by a sim collider at the same spot, at least as big as the
-- art (spinning parts measured over a full turn). (2) No tunnelling and no visible overlap: fast top-floor balls,
-- replayed exactly as clients see them (Wire round trip + Motion.sample at 240 Hz), never sink into a collider.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Motion = require(RS.Shared.Motion)
local Wire = require(RS.Shared.Wire)
local Sim = require(RS.Shared.Sim)
local Collide = require(RS.Shared.Sim.Collide)

local R = Config.Ball.Radius
local TOL = 0.3 -- square block corners of the art may poke this far past a round collider (imperceptible)

local function recsById(): { [number]: any }
	local out = {}
	for _, r in Sim.compiled(Layout, Config).recs do
		out[r.id] = r
	end
	return out
end

-- how far the art reaches past the collider (studs; <= 0 = fully covered)
local function excess(part: BasePart, rec: any, spins: boolean): number
	local cf, s = part.CFrame, part.Size
	local function at(x: number, y: number, rad: number): number
		if spins then
			-- the art turns about the slot centre: any point at distance d sweeps the whole circle of radius d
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

test("world vs sim: every peg / element / kicker part has a collider at its spot, >= the art", function()
	local World = require(SSS.Server.World)
	local w = World.Build()
	local machine = w:FindFirstChild("Machine") :: Instance
	local recs = recsById()
	local checked, bad, worst, worstName = 0, {}, -math.huge, ""
	for _, folder in { "Pegs", "Kickers" } do
		local f = machine:FindFirstChild(folder)
		expect(f ~= nil, "Machine." .. folder)
		for _, body in (f :: Instance):GetChildren() do
			if not body:IsA("BasePart") then
				continue
			end
			local el = body:GetAttribute("Element")
			if el == "Portal" or el == "Vortex" or string.match(body.Name, "^PortalExit") then
				continue -- triggers by design: the ball goes INTO them (teleport / hold)
			end
			local id = body:GetAttribute("PegId")
			local rec = if type(id) == "number" then recs[id] else nil
			if not rec then
				table.insert(bad, body.Name .. " has no sim collider")
				continue
			end
			if rec.trig then
				table.insert(bad, body.Name .. " is a trigger in the sim")
				continue
			end
			local spins = body:GetAttribute("Spin") ~= nil
			local parts = { body :: BasePart }
			for _, d in body:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d)
				end
			end
			for _, part in parts do
				if part.Transparency >= 1 or math.abs(part.Position.Z - Layout.Board.Z) > R then
					continue -- outside the ball's depth band (backing rings, front caps)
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
	print(("solid: %d art parts checked, worst overhang %.2f (%s), %d problems"):format(checked, worst, worstName, #bad))
	expect(checked > 300, "parts checked " .. checked)
	expect(#bad == 0, table.concat(bad, "; ", 1, math.min(#bad, 12)))
end)

test("no tunnelling / visible overlap: fast balls on floors 6-10, replayed like a client at 240 Hz", function()
	local bp = Sim.compiled(Layout, Config)
	local K = Sim.Kinds
	local t0 = 1.8e9
	local worst, deep, samples, balls = 0, 0, 0, 0
	local worstAt = ""
	for f = 6, 10 do
		for i = 1, 24 do
			if i % 6 == 0 then
				task.wait()
			end
			local path = Sim.drop(Layout, Config, { floor = f, x = -48 + 4 * i, t0 = t0, seed = f * 1000 + i, machine = { MachineT0 = 0 } })
			local msg = { t0 = t0, ballId = i, owner = 1, dropId = 1, floor = f, gold = path.gold, jackpot = false,
				nearMiss = false, split = false, bin = path.bin, landT = path.landT, pay = 1, pegPts = 1,
				rings = path.rings, ringMask = path.ringMask, weight = 1, events = path.events }
			local back = Wire.decode(Wire.encode({ msg }))[1]
			balls += 1
			-- skip teleports / holds: from a Portal / VortexIn event until the next state event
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
				for _, h in holds do
					if rel >= h[1] and rel <= h[2] then
						skip = true
					end
				end
				if not skip then
					local x, y = Motion.sample(back, t0 + rel)
					samples += 1
					for _, rec in Collide.candidates(bp, x, y) do
						if not rec.trig then
							local pen = R - (Collide.recDistance(rec, x, y))
							if pen > worst then
								worst = pen
								worstAt = ("F%d ball %d t %.2f rec %d"):format(f, i, rel, rec.id)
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
	print(("replay overlap: %d balls, %d samples, worst %.3f studs (%s), %d samples > 0.5"):format(balls, samples, worst, worstAt, deep))
	expect(deep == 0, ("%d replay samples sink > 0.5 studs into a collider (worst %.2f at %s)"):format(deep, worst, worstAt))
end)
