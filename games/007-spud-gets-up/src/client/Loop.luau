--!strict
--[[
	Loop: runs the client's fork simulation and keeps the server's Verify in step (ui-engineer). No services: the
	caller passes the send function, so tests/13_client_smoke.luau runs it headless with recorded input.

	Rules followed from Fork/Sim's header and Game/Verify's:
	- Fixed step (sim.h) with an accumulator: Sim.snapshotPrev + Sim.step per step, at most MaxStepsPerFrame steps a
	  frame, and time beyond that is dropped (sim.acc = 0), exactly like Sim.advance. This loop exists only so a
	  segment can be cut at a BLOCK boundary (stepN % InputEvery == 0) inside a frame; Sim.render then interpolates.
	- The aim is handed to Sim.setInput before the frame's steps; the sim latches it at the next block boundary.
	- Every SegmentBlocks blocks: Sim.takeInputLog + Sim.checkpoint go to the outbox as one ForkSegment
	  (startBlock, xs, ys, hs, endCp). The caller drains it with Loop.drain at most SendRate a second (the server
	  allows 4 a second), so nothing is dropped by the rate limit, and segments wait while the remote isn't there yet.
	- A verdict with a correction restores the server's state, but only while the run is untouched ("canVerify"):
	  after live tuning or an obstacle jump the run is local only. It shows "unverified", nothing more is sent and no
	  correction ever moves the chair.

	Loop.new(course, opts?): Loop       opts { mode: string?, tuning: {}?, segmentBlocks: number? (60 = 1 s) }
	Loop.setInput(L, ax, ay, hold)
	Loop.advance(L, dt): number         steps taken this frame
	Loop.drain(L, now, send): number    sends due segments through send(startBlock, xs, ys, hs, cp); returns count
	Loop.verdict(L, v): boolean         a ForkState verdict; true when it restored the sim
	Loop.tune(L, patch)                 live tuning (Sim.setTuning; a Materials change recompiles the course)
	Loop.restart(L, course, opts?)      a fresh sim (the TunePanel's obstacle jumps); the run becomes local
	Loop.status(L): "verified" | "unverified"
	Fields: sim, blocks (blocks latched since the start, for the input press latch), canVerify, serverVerified,
	        sent, outbox, restores
]]

local Sim = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fork"):WaitForChild("Sim"))

local Loop = {}

Loop.SendRate = 3 -- segments per second at most (Verify allows 4, burst 6)
Loop.MaxOutbox = 40 -- segments kept while the remote is missing; past this the run goes local

export type Loop = { [string]: any }

function Loop.new(course: any, opts: { mode: string?, tuning: { [string]: any }?, segmentBlocks: number? }?): Loop
	local o = opts or {}
	local sim = Sim.new(course, { mode = o.mode, tuning = o.tuning })
	return {
		sim = sim,
		course = course,
		segmentBlocks = o.segmentBlocks or 60,
		canVerify = o.tuning == nil and o.mode == nil,
		serverVerified = true,
		outbox = {},
		sent = 0,
		lastSend = -math.huge,
		ignoreUpTo = 0,
		verdicts = 0,
		restores = 0,
		blocks = 0,
		patch = o.tuning,
	}
end

function Loop.setInput(L: Loop, ax: number, ay: number, hold: boolean)
	if ax ~= ax or ay ~= ay then
		ax, ay = 0, 0
	end
	Sim.setInput(L.sim, ax, ay, hold)
end

local function cut(L: Loop)
	local sim = L.sim
	local log = Sim.takeInputLog(sim)
	if #log.x == 0 or not L.canVerify then
		return
	end
	-- the server's replay ends with the pending input equal to the last block's latched input; ours may already hold
	-- the next frame's aim (not latched yet, so it changed nothing). Checkpoint what the server will have.
	local px, py, ph = sim.pAimX, sim.pAimY, sim.pHold
	sim.pAimX, sim.pAimY, sim.pHold = sim.aimX, sim.aimY, sim.hold
	local cp = Sim.checkpoint(sim)
	sim.pAimX, sim.pAimY, sim.pHold = px, py, ph
	table.insert(L.outbox, { log.start, log.x, log.y, log.h, cp })
	if #L.outbox > Loop.MaxOutbox then
		-- the server never answered: stop trying for this session
		L.canVerify = false
		table.clear(L.outbox)
	end
end

function Loop.advance(L: Loop, dt: number): number
	local sim = L.sim
	local t = sim.t
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	sim.acc += dt
	local n = 0
	local every = t.InputEvery
	while sim.acc >= sim.h do
		if n >= t.MaxStepsPerFrame then
			sim.acc = 0
			break
		end
		if sim.stepN % every == 0 then
			L.blocks += 1
		end
		Sim.snapshotPrev(sim)
		Sim.step(sim)
		sim.acc -= sim.h
		n += 1
		if sim.stepN % every == 0 and #sim.log.x >= L.segmentBlocks then
			cut(L)
		end
	end
	return n
end

function Loop.drain(L: Loop, now: number, send: (number, { number }, { number }, { number }, { number }) -> ()): number
	if not L.canVerify then
		table.clear(L.outbox)
		return 0
	end
	local n = 0
	while #L.outbox > 0 and now - L.lastSend >= 1 / Loop.SendRate do
		local seg = table.remove(L.outbox, 1) :: any
		L.lastSend = now
		L.sent += 1
		n += 1
		send(seg[1], seg[2], seg[3], seg[4], seg[5])
	end
	return n
end

function Loop.verdict(L: Loop, v: any): boolean
	if type(v) ~= "table" then
		return false
	end
	L.verdicts += 1
	if v.verified == false then
		L.serverVerified = false
	end
	local corr = v.correction
	if not L.canVerify or type(corr) ~= "table" then
		return false
	end
	if L.verdicts <= L.ignoreUpTo then
		return false -- answers to segments sent before our last restore are stale
	end
	local sim = L.sim
	if #corr ~= Sim.checkpointSize(sim) then
		return false
	end
	local ok = pcall(Sim.restore, sim, corr)
	if not ok then
		return false
	end
	table.clear(L.outbox)
	L.ignoreUpTo = L.sent
	L.restores += 1
	return true
end

function Loop.tune(L: Loop, patch: { [string]: any })
	L.canVerify = false
	table.clear(L.outbox)
	local merged = table.clone(L.patch or {})
	for k, v in patch do
		merged[k] = v
	end
	L.patch = merged
	if patch.Materials ~= nil then
		-- material frictions are compiled into the course's world: rebuild the sim and carry the state over
		local cp = Sim.checkpoint(L.sim)
		L.course.world = nil
		local sim = Sim.new(L.course, { mode = if L.sim.pinned == 1 then "pinned" else nil, tuning = merged })
		pcall(Sim.restore, sim, cp)
		L.sim = sim
	else
		Sim.setTuning(L.sim, patch)
	end
end

function Loop.restart(L: Loop, course: any, opts: { mode: string? }?)
	L.canVerify = false
	table.clear(L.outbox)
	if L.patch and L.patch.Materials ~= nil then
		course.world = nil
	end
	L.course = course
	L.sim = Sim.new(course, { mode = opts and opts.mode, tuning = L.patch })
end

function Loop.status(L: Loop): string
	if L.canVerify and L.serverVerified then
		return "verified"
	end
	return "unverified"
end

return Loop
