--!strict
--[[
	Loop: runs the client's fork simulation and keeps it in step with the server's (ui-engineer's file; the sync rules
	are the gameplay-engineer's, design/contract.md 5). No services: the caller passes the send function, so tests run
	it headless with recorded input.

	- Fixed step (sim.h) with an accumulator: Sim.snapshotPrev + Sim.step per step, at most MaxStepsPerFrame steps a
	  frame, time beyond that dropped (sim.acc = 0), exactly like Sim.advance. Segments are cut at block boundaries.
	- Every SegmentBlocks blocks: Sim.takeInputLog + Sim.checkpoint + the epoch go to the outbox as one ForkSegment
	  (startBlock, xs, ys, hs, claim = checkpoint .. { epoch }). Loop.drain sends at most SendRate a second.
	- The server's sim is the authority. Loop keeps HistBlocks (4 s) of its own input. A correction with a NEWER epoch:
	  restore the server's checkpoint at its block, replay our own input from there to now, and re-send it in the new
	  epoch. An honest client therefore moves by exactly the correction's difference at that block (0 for a resync).
	  A correction older than the buffer snaps to the server's state (sim time rewinds to that block). Verdicts of an
	  older or equal epoch never move anything.
	- After live tuning or an obstacle jump the run is local only ("canVerify" false): nothing is sent or corrected.

	Loop.new(course, opts?): Loop       opts { mode, tuning, segmentBlocks (60 = 1 s), eaten, turnSeen, rules, summit }
	Loop.setInput(L, ax, ay, hold)
	Loop.advance(L, dt): number         steps taken this frame
	Loop.drain(L, now, send): number    sends due segments through send(startBlock, xs, ys, hs, claim); returns count
	Loop.verdict(L, v): boolean         a ForkState verdict; true when it moved the sim (a correction applied)
	Loop.resync(L, cp, block, epoch, snap?): boolean   a correction; snap = true for a GameEvent Restart or a
	                                    GameSync answer (no replay: the server placed the chair or built a new sim)
	Loop.tune(L, patch)                 live tuning (Sim.setTuning; a Materials change recompiles the course)
	Loop.restart(L, course, opts?)      a fresh local sim (the TunePanel's obstacle jumps)
	Loop.status(L): "verified" | "unverified" | "casual"
	Fields: sim, blocks (blocks latched since the start, for the input press latch), epoch, canVerify, serverVerified,
	        casual, sent, outbox, restores, lastCorrection = { block, diff, moved, replayed, snapped }
]]

local Sim = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fork"):WaitForChild("Sim"))

local Loop = {}

Loop.SendRate = 3 -- segments per second at most (Verify allows 4, burst 6)
Loop.MaxOutbox = 40 -- segments kept while the remote is missing; past this the run goes local
Loop.HistBlocks = 240 -- 4 s of input kept for replay after a correction
Loop.MaxSegment = 120 -- blocks per segment at most (Verify.MaxBlocks)

export type Loop = { [string]: any }

function Loop.new(course: any, opts: { [string]: any }?): Loop
	local o = opts or {}
	local sim = Sim.new(course, { mode = o.mode, tuning = o.tuning, eaten = o.eaten, turnSeen = o.turnSeen, rules = o.rules, summit = o.summit })
	return {
		sim = sim,
		course = course,
		segmentBlocks = o.segmentBlocks or 60,
		canVerify = o.tuning == nil,
		serverVerified = true,
		casual = false,
		epoch = 1,
		outbox = {},
		sent = 0,
		lastSend = -math.huge,
		verdicts = 0,
		restores = 0,
		blocks = 0,
		patch = o.tuning,
		hist = {} :: { [number]: { number } }, -- block -> { x, y, h, chair x, chair y } at the block's start
		lastCorrection = nil :: any,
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
	local claim = Sim.checkpoint(sim)
	sim.pAimX, sim.pAimY, sim.pHold = px, py, ph
	table.insert(claim, L.epoch)
	table.insert(L.outbox, { log.start, log.x, log.y, log.h, claim })
	if #L.outbox > Loop.MaxOutbox then
		-- the server never answered: stop trying for this session
		L.canVerify = false
		table.clear(L.outbox)
	end
end

-- one step, keeping the input history at block starts
local function step(L: Loop)
	local sim = L.sim
	local every = sim.t.InputEvery
	if sim.stepN % every == 0 then
		local b = sim.stepN // every
		L.hist[b] = { sim.pAimX, sim.pAimY, sim.pHold, sim.cx, sim.cy }
		L.hist[b - Loop.HistBlocks] = nil
	end
	Sim.snapshotPrev(sim)
	Sim.step(sim)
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
		step(L)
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

function Loop.resync(L: Loop, corr: any, block: any, epoch: any, snap: boolean?): boolean
	if not L.canVerify or type(corr) ~= "table" or type(epoch) ~= "number" or epoch <= L.epoch then
		return false
	end
	local sim = L.sim
	local every = sim.t.InputEvery
	if #corr ~= Sim.checkpointSize(sim) or type(block) ~= "number" or corr[Sim.index.stepN] ~= block * every then
		return false
	end
	local now = sim.stepN
	local bx, by = sim.cx, sim.cy
	local px, py, ph, acc = sim.pAimX, sim.pAimY, sim.pHold, sim.acc
	-- can we replay from that block? (every block start from there to now is in the history)
	local canReplay = not snap and block * every <= now
	if canReplay then
		for b = block, (now - 1) // every do
			if L.hist[b] == nil then
				canReplay = false
				break
			end
		end
	end
	local own = L.hist[block] or (if block * every == now then { 0, 0, 0, bx, by } else nil)
	if not pcall(Sim.restore, sim, corr) then
		return false
	end
	L.epoch = epoch
	table.clear(L.outbox)
	local replayed = 0
	if canReplay then
		local saved = L.hist
		L.hist = {}
		for st = block * every, now - 1 do
			if st % every == 0 then
				local h = saved[st // every]
				sim.pAimX, sim.pAimY, sim.pHold = h[1], h[2], h[3]
				replayed += 1
			end
			step(L)
			if sim.stepN % every == 0 and #sim.log.x >= Loop.MaxSegment then
				cut(L)
			end
		end
		for b, h in saved do
			if b < block then
				L.hist[b] = h
			end
		end
		if sim.stepN % every == 0 then
			cut(L)
		end
		sim.pAimX, sim.pAimY, sim.pHold = px, py, ph
	else
		L.hist = {}
	end
	sim.acc = acc
	sim.events = {} -- the replay re-ran feedback that already played
	local diff = if own then math.sqrt((corr[Sim.index.cx] - own[4]) ^ 2 + (corr[Sim.index.cy] - own[5]) ^ 2) else math.huge
	L.lastCorrection = {
		block = block,
		diff = diff,
		moved = math.sqrt((sim.cx - bx) ^ 2 + (sim.cy - by) ^ 2),
		replayed = replayed,
		snapped = not canReplay,
	}
	L.restores += 1
	return true
end

-- the server's state as the new start, unconditionally (a GameSync answer at load, a new generation's Restart):
-- no replay, the history and the outbox are dropped
function Loop.adopt(L: Loop, cp: any, epoch: any): boolean
	local sim = L.sim
	if type(cp) ~= "table" or #cp ~= Sim.checkpointSize(sim) then
		return false
	end
	if not pcall(Sim.restore, sim, cp) then
		return false
	end
	if type(epoch) == "number" then
		L.epoch = epoch
	end
	L.hist = {}
	table.clear(L.outbox)
	return true
end

function Loop.verdict(L: Loop, v: any): boolean
	if type(v) ~= "table" then
		return false
	end
	L.verdicts += 1
	if type(v.epoch) == "number" and v.epoch >= L.epoch then
		L.serverVerified = v.verified ~= false
		L.casual = v.casual == true
	end
	if v.correction == nil then
		return false
	end
	return Loop.resync(L, v.correction, v.block, v.epoch)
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

function Loop.restart(L: Loop, course: any, opts: { [string]: any }?)
	L.canVerify = false
	table.clear(L.outbox)
	if L.patch and L.patch.Materials ~= nil then
		course.world = nil
	end
	L.course = course
	local o = if opts then table.clone(opts) else {}
	o.tuning = L.patch
	L.sim = Sim.new(course, o)
	L.hist = {}
end

function Loop.status(L: Loop): string
	if L.casual then
		return "casual"
	end
	if L.canVerify and L.serverVerified then
		return "verified"
	end
	return "unverified"
end

return Loop
