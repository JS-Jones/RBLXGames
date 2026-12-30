--!strict
--[[
	Game/Observe: what the server's own sim did, block by block (contract 5). Owner: gameplay-engineer. Pure.
	Everything is read from the sim's STATE (cakes, pinned, frozen, height, rests), never from client messages and
	never from sim events (a casual run restores claims, which drops events), so verified and casual runs agree.

	Observe.block(S)               Verify's onBlock: cakes, roots out, the turn, the summit, height, the start line,
	                               zones, rests and trust, glitches (flagged; Flow acts after the segment), WIGGLE samples
	Observe.phaseOf(S): string     Observe.setPhase(S, phase)   (emits { kind = "Phase" } on a change)
	Observe.tick(S, now): boolean  true when the pose is due for the cache (every Config.SaveEvery s if the rest
	                               changed, at once for a zone entry, a cake or the turn)
	Session fields it uses: see Game/Profile.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fork = Shared:WaitForChild("Fork")
local Course = require(Fork:WaitForChild("Course")) :: any
local Collide = require(Fork:WaitForChild("Collide")) :: any
local Tuning = require(Fork:WaitForChild("Tuning")) :: any
local House = require(Fork:WaitForChild("House")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local Verify = require(script.Parent:WaitForChild("Verify")) :: any

local Observe = {}

function Observe.phaseOf(S: any): string
	if S.phase == "Planting" then
		return "Planting"
	end
	local sim = S.run.sim
	if sim.frozen == 1 then
		return "Turn"
	elseif sim.frozen == 2 or S.stay then
		return "Summit"
	elseif not S.g.turnDone then
		return "Prologue"
	end
	return "Climb"
end

function Observe.setPhase(S: any, phase: string)
	if S.phase ~= phase then
		S.phase = phase
		S.emit({ kind = "Phase", phase = phase })
	end
end

local function summit(S: any)
	local g, run = S.g, S.run
	local sim = run.sim
	g.summitThisGen = true
	S.summitTrusted = run.verified and S.trusted
	local counted = S.climb ~= nil and S.climb.clean and run.verified and S.trusted
	local steps = if S.climb then sim.worldN - S.climb.startN else nil
	if counted and steps then
		if g.bestSteps == 0 or steps < g.bestSteps then
			g.bestSteps = steps
		end
	end
	S.emit({ kind = "Summit", steps = if counted then steps else nil, counted = counted })
	S.climb = nil
	S.saveNow = true
end

function Observe.block(S: any)
	local run, g, prev = S.run, S.g, S.prev
	local sim = run.sim
	if run.casual and not S.casualSeen then
		S.casualSeen = true
		S.trusted = false
		if S.climb then
			S.climb.clean = false
		end
		S.emit({ kind = "Casual" })
	end
	-- cakes and roots out (rules inside the sim; we only read the result)
	for i = 1, sim.nCakes do
		local st = sim.cakes[(i - 1) * 8 + 5]
		if st == 1 and prev.cakes[i] ~= 1 and table.find(g.cakesEaten, i) == nil then
			table.insert(g.cakesEaten, i)
			S.emit({ kind = "Cake", n = #g.cakesEaten, of = sim.nCakes })
			S.saveDue = true
		end
		prev.cakes[i] = st
	end
	if prev.pinned == 1 and sim.pinned == 0 then
		g.free = true
		S.saveNow = true
	end
	prev.pinned = sim.pinned
	if sim.frozen ~= prev.frozen then
		local was = prev.frozen
		prev.frozen = sim.frozen
		if sim.frozen == 2 then
			summit(S)
		elseif was == 1 then
			g.turnSeen, g.turnDone = true, true
			S.saveDue = true
		elseif was == 2 then
			S.stay = true
		end
	end
	Observe.setPhase(S, Observe.phaseOf(S))
	if sim.frozen ~= 0 then
		return
	end
	-- height
	local base = sim.cy - Tuning.RestHeight
	if base > g.bestHeight then
		local m0 = math.floor(g.bestHeight)
		g.bestHeight = base
		if math.floor(base) > m0 and S.phase == "Climb" then
			S.emit({ kind = "NewBest", m = math.floor(base) })
		end
	end
	if run.verified and S.trusted and base > g.verifiedBest then
		g.verifiedBest = base
	end
	-- the start line (Fastest Climb: one session, decision 12)
	if S.climb and not run.verified then
		S.climb.clean = false
	end
	if S.phase == "Climb" then
		local sl = Course.house().startLine
		if S.climbAllowed and not S.climb and base > sl.y and sim.cx >= sl.x0 and sim.cx <= sl.x1 then
			S.climb = { startN = sim.worldN, clean = run.verified and S.trusted }
			S.climbAllowed = false
			S.emit({ kind = "StartLine" })
		end
		local z = Course.zoneAt(base)
		if z ~= S.zone then
			S.zone = z
			S.emit({ kind = "Zone", n = z, first = not S.zonesSeen[z] })
			S.zonesSeen[z] = true
			S.saveDue = true
		end
	end
	-- rests and trust
	local sp = math.sqrt(sim.cvx * sim.cvx + sim.cvy * sim.cvy)
	local resting = if run.casual
		then sim.chairTouch == 1 and sim.dug == 0 and sp < Verify.SaveSpeed
		else run.restSteps >= Verify.SaveRestSteps and run.restSteps < Verify.SaveRestSteps + Tuning.InputEvery
	if resting then
		local rest, dx = House.restOf(S.course, sim.cx, sim.cy)
		if rest then
			local old = S.lastRest
			if old.restId ~= rest.id or math.abs(old.dx - dx) > 0.5 then
				S.restDirty = true
			end
			S.lastRest = { restId = rest.id, dx = dx, x = sim.cx, y = sim.cy, c = sim.cc, s = sim.cs }
			if not S.trusted and run.verified and rest.y <= S.trustY + 1 then
				S.trusted = true -- back down where trust ended
			end
			if S.trusted then
				S.trustY = rest.y
			end
		end
	end
	-- glitches: inside terrain or out of the shaft (Flow moves the chair back after the segment)
	local shaft = House.shaft()
	if (base > shaft.y and (sim.cx < shaft.x0 - 2 or sim.cx > shaft.x1 + 2)) or Collide.inside(sim.world, sim.cx, sim.cy, 0.3) then
		S.pendingGlitch = true
	end
	-- WIGGLE samples: once a second of blocks, the chair position and how many blocks changed the input
	local w = S.wig
	if sim.aimX ~= w.ax or sim.aimY ~= w.ay or sim.hold ~= w.hold then
		w.ax, w.ay, w.hold = sim.aimX, sim.aimY, sim.hold
		w.changes = (w.changes or 0) + 1
	end
	if run.block % Config.Wiggle.SampleBlocks == 0 then
		table.insert(w.samples, { x = sim.cx, y = sim.cy, n = w.changes or 0 })
		w.changes = 0
		if #w.samples > Config.Wiggle.Window then
			table.remove(w.samples, 1)
		end
	end
end

function Observe.tick(S: any, now: number): boolean
	if S.saveDue or S.saveNow or (S.restDirty and now - S.lastSave >= Config.SaveEvery) then
		S.saveDue = false
		S.restDirty = false
		S.lastSave = now
		return true
	end
	return false
end

return Observe
