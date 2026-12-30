--!strict
--[[
	Game/Verify: the server's own fork simulation is the authority (design/contract.md 5, decisions 7-10). Owner:
	gameplay-engineer. The client simulates for feel and sends its input blocks plus its end checkpoint; the server
	replays the same input on ITS sim and compares.
	- Match: an ack. Mismatch: a CORRECTION (the server's checkpoint at its block, epoch + 1). The client's state is
	  never adopted, so the run stays verified: every board number is the server's own simulation.
	- Epochs: segments simulated before the client applied the newest correction are dropped as "stale", no penalty.
	  Duplicates are dropped, overlaps trimmed, early segments held (up to HeldMax for HeldWait s); a hole that never
	  fills is a RESYNC (a correction with no penalty). Stale verdicts carry the last correction again, so a lost
	  correction is repaired by the next segment.
	- Casual (decision 8): after a wrong loading fixture digest, or CasualMismatches mismatch corrections within
	  CasualWindow blocks, the server stops correcting the physics: each claim is adopted if it is plausible against
	  the last adopted state, otherwise it gets one correction back to that state. A casual run is never verified.
	- Input rate by elapsed time: at most 60 blocks per second since the run began, plus BudgetBurst blocks.

	REMOTES (M0 bootstrap: Verify.Start; S2's Game owns them later with the same rules)
	  ForkSegment  client -> server  (startBlock: int, xs: {int}, ys: {int}, hs: {0|1}, claim: {number})
	      claim = Sim.checkpoint after the last block, followed by the client's epoch (length checkpointSize + 1)
	  ForkState    server -> client  Verdict

	API (pure: no Players needed; `now` is seconds, os.clock() by default)
	Verify.new(course: string | Course.Data, opts?): Run
	    opts { mode, place = { x, y, c, s }?, eaten, turnSeen, rules, summit, shaft = { x0, x1, y }?, now, epoch
	           (a rebuilt run continues the old run's epoch + 1),
	           onBlock: ((run) -> ())? }
	Verify.submit(run, startBlock, xs, ys, hs, claim, now?): Verdict
	Verify.tick(run, now?): Verdict?        -- a resync when held segments expired (send it to the client)
	Verify.fixture(run, digest): boolean    -- the loading fixture (Sim.fixtureDigest); wrong or missing = casual
	Verify.fixtureDigest(): number          -- the server's own digest (computed once)
	Verify.place(run, x, y, c, s): Verdict  -- a Restart: Sim.place on the server sim, epoch + 1, the correction to send
	Verify.landing(run, maxSteps?): { x, y, c, s, rested: boolean, steps: number }
	    -- leaving mid-fall (decision 10): from the server's newest state, HOLD up, the aim held, up to 30 s
	Verify.lag(run, now?): number           -- seconds since the last segment arrived (LeaveLagMax: withheld input)
	Verify.savePose(run): { number }?       -- the last resting checkpoint (touching, still for 0.5 s, not dug)
	Verify.Start()                          -- the M0 bootstrap: remotes, one run per player on course "test"
	Run = { sim, course, epoch, block, verified, casual, bestHeight, verifiedBest, restCp, mismatches, resyncs,
	        corrections, stale, duplicates, held, blocksIn, lastArrival, lastCorrection }
	Verdict = { ok, reason, block, epoch, verified, casual, correction: { number }? }
	    reason: match | mismatch | resync | stale | duplicate | held | adopted | implausible | budget | bad | restart
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local Fork = Shared:WaitForChild("Fork")
local Sim = require(Fork:WaitForChild("Sim"))
local Course = require(Fork:WaitForChild("Course"))
local Tuning = require(Fork:WaitForChild("Tuning"))
local Collide = require(Fork:WaitForChild("Collide"))
local RateLimit = require(Lib:WaitForChild("Kit"):WaitForChild("Server"):WaitForChild("RateLimit"))

local Verify = {}

Verify.MaxBlocks = 120 -- 2 s of input per segment
Verify.MatchTolerance = 1e-3
Verify.SaveSpeed = 0.5
Verify.SaveRestSteps = 120 -- 0.5 s
Verify.SegmentsPerSecond = 4
Verify.HeldMax = 4 -- early segments kept while a hole fills
Verify.HeldWait = 0.5 -- s before an unfilled hole becomes a resync
Verify.BlocksPerSecond = 60
Verify.BudgetBurst = 300 -- blocks: a 4 s resend after a correction fits
Verify.CasualMismatches = 3
Verify.CasualWindow = 1200 -- blocks (20 s of sim)
Verify.LandingSteps = 7200 -- 30 s
Verify.LeaveLagMax = 2.5 -- s: a leave this long after the last segment counts the unseen time as a fall
Verify.FixtureBlocks = 600

export type Run = { [string]: any }
export type Verdict = {
	ok: boolean,
	reason: string,
	block: number,
	epoch: number,
	verified: boolean,
	casual: boolean,
	correction: { number }?,
}

Verify.runs = {} :: { [Player]: Run }

local IX = Sim.index

local function clock(now: number?): number
	return now or os.clock()
end

function Verify.new(course: any, opts: { [string]: any }?): Run
	local o = opts or {}
	local data = if type(course) == "string" then Course.get(course) else course
	local sim = Sim.new(data, { mode = o.mode, eaten = o.eaten, turnSeen = o.turnSeen, rules = o.rules, summit = o.summit })
	if o.place then
		Sim.place(sim, o.place.x, o.place.y, o.place.c or 1, o.place.s or 0)
	end
	local now = clock(o.now)
	return {
		sim = sim,
		course = data,
		shaft = o.shaft,
		onBlock = o.onBlock,
		epoch = o.epoch or 1,
		block = sim.stepN // Tuning.InputEvery,
		verified = true,
		casual = false,
		casualWhy = nil :: string?,
		bestHeight = sim.cy,
		verifiedBest = sim.cy,
		summitStep = nil :: number?,
		restCp = nil :: { number }?,
		restSteps = 0,
		mismatches = 0,
		mismatchBlocks = {} :: { number },
		corrections = 0,
		resyncs = 0,
		stale = 0,
		duplicates = 0,
		implausible = 0,
		throttled = 0,
		held = {} :: { any },
		heldSince = 0,
		t0 = now,
		blocksIn = 0,
		lastArrival = now,
		lastCorrection = nil :: { number }?,
	}
end

local function isInt(v: any, lo: number, hi: number): boolean
	return type(v) == "number" and v == v and v % 1 == 0 and v >= lo and v <= hi
end

local function validArray(a: any, n: number?, check: (any) -> boolean): boolean
	if type(a) ~= "table" then
		return false
	end
	local len = #a
	if n and len ~= n then
		return false
	end
	for i = 1, len do
		if not check(a[i]) then
			return false
		end
	end
	return true
end

local function verdict(run: Run, ok: boolean, reason: string, correction: { number }?): Verdict
	return {
		ok = ok,
		reason = reason,
		block = run.block,
		epoch = run.epoch,
		verified = run.verified,
		casual = run.casual,
		correction = correction,
	}
end

local function track(run: Run)
	local sim = run.sim
	if sim.cy > run.bestHeight then
		run.bestHeight = sim.cy
	end
	if run.verified and sim.cy > run.verifiedBest then
		run.verifiedBest = sim.cy
	end
	local sp = math.sqrt(sim.cvx * sim.cvx + sim.cvy * sim.cvy)
	if sim.chairTouch == 1 and sim.dug == 0 and sp < Verify.SaveSpeed then
		run.restSteps += 1
	else
		run.restSteps = 0
	end
	if run.restSteps >= Verify.SaveRestSteps then
		run.restCp = Sim.checkpoint(sim)
	end
end

-- a correction: the server's state at its block, in a new epoch (anything the client sent before is now stale)
local function correct(run: Run, reason: string): Verdict
	run.epoch += 1
	run.corrections += 1
	table.clear(run.held)
	local cp = Sim.checkpoint(run.sim)
	run.lastCorrection = cp
	return verdict(run, false, reason, cp)
end

local function goCasual(run: Run, why: string)
	if not run.casual then
		run.casual = true
		run.casualWhy = why
		run.verified = false
	end
end

-- casual: is this claim a state the player could have reached from the last adopted one?
local function plausible(run: Run, cp: { number }, n: number): boolean
	local sim = run.sim
	local t = sim.t
	if cp[1] ~= Tuning.Id or cp[2] ~= 0 or cp[3] ~= sim.nCakes or cp[4] ~= #sim.dyn then
		return false
	end
	if cp[IX.stepN] ~= sim.stepN + n * Tuning.InputEvery then
		return false
	end
	local x, y = cp[IX.cx], cp[IX.cy]
	local dt = n * Tuning.InputEvery * Tuning.Step
	local dx, dy = x - sim.cx, y - sim.cy
	if dx * dx + dy * dy > (Tuning.ChairSpeedCap * dt + 1) ^ 2 then
		return false
	end
	if cp[IX.pinned] > sim.pinned or (sim.pinned == 1 and cp[IX.pinned] == 1 and (dx ~= 0 or dy ~= 0)) then
		return false
	end
	local shaft = run.shaft
	if shaft and y > shaft.y and (x < shaft.x0 or x > shaft.x1) then
		return false
	end
	local probe = Sim.new(run.course)
	if not pcall(Sim.restore, probe, cp) then
		return false
	end
	for _, ci in t.ChairCircles do
		local px = probe.cx + ci.x * probe.cc - ci.y * probe.cs
		local py = probe.cy + ci.x * probe.cs + ci.y * probe.cc
		if Collide.inside(probe.world, px, py, 0.1) then
			return false
		end
	end
	local mx = probe.cx + t.MouthX * probe.cc - t.MouthY * probe.cs
	local my = probe.cy + t.MouthX * probe.cs + t.MouthY * probe.cc
	for i = 1, sim.nCakes do
		local b = (i - 1) * 8
		if sim.cakes[b + 5] ~= 1 and probe.cakes[b + 5] == 1 then
			local ex, ey = sim.cakes[b + 1] - mx, sim.cakes[b + 2] - my
			if ex * ex + ey * ey > (t.MouthRadius + 2 + Tuning.ChairSpeedCap * dt) ^ 2 then
				return false
			end
		end
	end
	return true
end

-- one in-line segment (startBlock == run.block, current epoch)
local function process(run: Run, xs: { number }, ys: { number }, hs: { number }, cp: { number }): Verdict
	local sim = run.sim
	local n = #xs
	run.blocksIn += n
	if run.casual then
		if plausible(run, cp, n) then
			Sim.restore(sim, cp)
			sim.pAimX, sim.pAimY, sim.pHold = xs[n], ys[n], hs[n]
			run.block += n
			track(run)
			if run.onBlock then
				run.onBlock(run)
			end
			return verdict(run, true, "adopted")
		end
		run.implausible += 1
		return correct(run, "implausible")
	end
	for b = 1, n do
		sim.pAimX, sim.pAimY, sim.pHold = xs[b], ys[b], hs[b]
		for _ = 1, Tuning.InputEvery do
			Sim.step(sim)
			track(run)
		end
		run.block += 1
		if run.onBlock then
			run.onBlock(run)
		end
	end
	local mine = Sim.checkpoint(sim)
	local worst = 0
	for i = 1, #mine do
		local d = math.abs(mine[i] - cp[i])
		if not (d <= worst) then
			worst = d
		end
	end
	if worst <= Verify.MatchTolerance then
		return verdict(run, true, "match")
	end
	run.mismatches += 1
	table.insert(run.mismatchBlocks, run.block)
	local recent = 0
	for _, b in run.mismatchBlocks do
		if run.block - b <= Verify.CasualWindow then
			recent += 1
		end
	end
	if recent >= Verify.CasualMismatches then
		goCasual(run, "mismatches")
	end
	return correct(run, "mismatch")
end

local function expired(run: Run, now: number): boolean
	return #run.held > 0 and now - run.heldSince > Verify.HeldWait
end

-- run held segments that the last one made in-line; returns the last verdict that wasn't a plain match
local function drainHeld(run: Run, last: Verdict, now: number): Verdict
	local before = #run.held
	local progressed = true
	while progressed and #run.held > 0 and last.correction == nil do
		progressed = false
		for i, seg in run.held do
			local s, xs = seg[1], seg[2]
			if s + #xs <= run.block then
				table.remove(run.held, i)
				run.duplicates += 1
				progressed = true
				break
			elseif s <= run.block then
				table.remove(run.held, i)
				local k = run.block - s
				local v = process(run, { table.unpack(xs, k + 1) }, { table.unpack(seg[3], k + 1) }, { table.unpack(seg[4], k + 1) }, seg[5])
				if v.correction or v.reason ~= "match" then
					last = v
				end
				progressed = true
				break
			end
		end
	end
	if #run.held > 0 and #run.held < before then
		run.heldSince = now -- the old hole filled; what is left waits for a new one
	end
	return last
end

function Verify.submit(run: Run, startBlock: any, xs: any, ys: any, hs: any, claim: any, now: number?): Verdict
	local t = clock(now)
	local sim = run.sim
	local q = Tuning.AimQuant * Tuning.ReachMax
	if not isInt(startBlock, 0, 2 ^ 40) then
		return verdict(run, false, "bad")
	end
	if type(xs) ~= "table" or #xs < 1 or #xs > Verify.MaxBlocks then
		return verdict(run, false, "bad")
	end
	local n = #xs
	local okX = validArray(xs, n, function(v)
		return isInt(v, -q, q)
	end)
	local okY = validArray(ys, n, function(v)
		return isInt(v, -q, q)
	end)
	local okH = validArray(hs, n, function(v)
		return v == 0 or v == 1
	end)
	local size = Sim.checkpointSize(sim)
	local okC = validArray(claim, size + 1, function(v)
		return type(v) == "number" and v == v and v > -1e12 and v < 1e12
	end)
	if not (okX and okY and okH and okC) then
		return verdict(run, false, "bad")
	end
	local epoch = claim[size + 1]
	if not isInt(epoch, 1, run.epoch) then
		return verdict(run, false, "bad")
	end
	run.lastArrival = t
	if epoch < run.epoch then
		-- simulated before our last correction reached the client: drop, no penalty; repeat the correction
		run.stale += 1
		return verdict(run, false, "stale", run.lastCorrection)
	end
	if expired(run, t) then
		run.resyncs += 1
		return correct(run, "resync")
	end
	local cp = table.move(claim, 1, size, 1, table.create(size))
	if startBlock + n <= run.block then
		run.duplicates += 1
		return verdict(run, false, "duplicate")
	end
	if startBlock > run.block then
		if #run.held >= Verify.HeldMax then
			run.resyncs += 1
			return correct(run, "resync")
		end
		if #run.held == 0 then
			run.heldSince = t
		end
		table.insert(run.held, { startBlock, xs, ys, hs, cp })
		return verdict(run, false, "held")
	end
	-- the elapsed-time budget (only for blocks the server will actually simulate)
	local k = run.block - startBlock
	local fresh = n - k
	if run.blocksIn + fresh > (t - run.t0) * Verify.BlocksPerSecond + Verify.BudgetBurst then
		run.throttled += 1
		return verdict(run, false, "budget")
	end
	if k > 0 then
		xs, ys, hs = { table.unpack(xs, k + 1) }, { table.unpack(ys, k + 1) }, { table.unpack(hs, k + 1) }
	end
	local v = process(run, xs, ys, hs, cp)
	return drainHeld(run, v, t)
end

function Verify.tick(run: Run, now: number?): Verdict?
	if expired(run, clock(now)) then
		run.resyncs += 1
		return correct(run, "resync")
	end
	return nil
end

local fixtureCache: number? = nil
function Verify.fixtureDigest(): number
	if fixtureCache == nil then
		fixtureCache = Sim.fixtureDigest(Course.get("test"), Verify.FixtureBlocks)
	end
	return fixtureCache :: number
end

function Verify.fixture(run: Run, digest: any): boolean
	local ok = type(digest) == "number" and digest == Verify.fixtureDigest()
	if not ok then
		goCasual(run, "fixture")
	end
	return ok
end

function Verify.place(run: Run, x: number, y: number, c: number, s: number): Verdict
	Sim.place(run.sim, x, y, c, s)
	run.restSteps = 0
	local v = correct(run, "restart")
	run.corrections -= 1
	return v
end

function Verify.landing(run: Run, maxSteps: number?): { [string]: any }
	local probe = Sim.new(run.course)
	Sim.restore(probe, Sim.checkpoint(run.sim))
	probe.frozen, probe.rules = 0, 0
	local q = Tuning.AimQuant
	local ax, ay = probe.aimX / q, probe.aimY / q
	local still, steps = 0, 0
	local limit = maxSteps or Verify.LandingSteps
	while steps < limit do
		if probe.stepN % Tuning.InputEvery == 0 then
			Sim.setInput(probe, ax, ay, false)
		end
		Sim.step(probe)
		steps += 1
		local sp = math.sqrt(probe.cvx * probe.cvx + probe.cvy * probe.cvy)
		if probe.chairTouch == 1 and probe.dug == 0 and sp < Verify.SaveSpeed then
			still += 1
			if still >= Verify.SaveRestSteps then
				break
			end
		else
			still = 0
		end
	end
	return { x = probe.cx, y = probe.cy, c = probe.cc, s = probe.cs, rested = still >= Verify.SaveRestSteps, steps = steps }
end

function Verify.lag(run: Run, now: number?): number
	return clock(now) - run.lastArrival
end

function Verify.savePose(run: Run): { number }?
	return run.restCp
end

function Verify.Start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local function remote(name: string): RemoteEvent
		local r = (remotes :: Instance):FindFirstChild(name)
		if not r then
			r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = remotes
		end
		return r :: RemoteEvent
	end
	local segment = remote("ForkSegment")
	local state = remote("ForkState")
	local function add(player: Player)
		if not Verify.runs[player] then
			Verify.runs[player] = Verify.new("test")
		end
	end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do
		add(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		Verify.runs[player] = nil
		RateLimit.clear(player.UserId)
	end)
	segment.OnServerEvent:Connect(function(player, startBlock, xs, ys, hs, claim)
		local run = Verify.runs[player]
		if not run then
			return
		end
		if not RateLimit.allow(player.UserId, "ForkSegment", Verify.SegmentsPerSecond, 6) then
			return
		end
		local ok, v = pcall(Verify.submit, run, startBlock, xs, ys, hs, claim)
		if ok then
			state:FireClient(player, v)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, run in Verify.runs do
			local v = Verify.tick(run, now)
			if v then
				state:FireClient(player, v)
			end
		end
	end)
end

return Verify
