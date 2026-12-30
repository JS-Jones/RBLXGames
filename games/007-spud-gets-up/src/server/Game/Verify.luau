--!strict
--[[
	Game/Verify: the server's check on the client-run fork sim (design/advice.md 6-7). Owner: gameplay-engineer.
	The client simulates; every ~1 s it sends the input blocks it fed its sim plus its end checkpoint. The server
	replays the same blocks from its own last checkpoint (Fork/Sim is deterministic) and compares.
	- Match (every checkpoint field within MatchTolerance): the run stays verified; the server keeps ITS state.
	- Mismatch: the run is marked unverified (no boards for this climb), never punished. Plausibility checks decide
	  what happens: a plausible claim (height gain within what the speed cap allows, not inside terrain, untuned)
	  is adopted so the client and the server stay in step; an impossible one is refused and the client is sent the
	  server's state to snap back to.
	Only verified states count for the best height, the summit (fastest climb, in sim steps) and the saved pose.

	REMOTES (created by Verify.Start in ReplicatedStorage.Remotes)
	  ForkSegment  client -> server  (startBlock: number, xs: {number}, ys: {number}, hs: {number}, endCp: {number})
	      startBlock = the block index of xs[1] (blocks are InputEvery steps); 1..MaxBlocks entries, integer aims
	      within +-ReachMax*AimQuant, hs 0 or 1; endCp = Sim.checkpoint after the last block. At most 4 per second.
	  ForkState    server -> client  (verdict: { ok: boolean, verified: boolean, reason: string, block: number,
	                                             correction: { number }? })
	      correction = the checkpoint to Sim.restore when a claim was refused

	API (pure enough for headless tests: no Players needed)
	Verify.new(courseName: string, opts: { mode: string? }?): Run
	Verify.submit(run, startBlock, xs, ys, hs, endCp): Verdict    -- validates, replays, compares (also the remote)
	Verify.savePose(run): { number }?   -- the last verified resting checkpoint (advice 7): touching terrain, under
	                                       SaveSpeed for SaveRestSteps, not digging. Saved on leave in M1.
	Verify.Start()                      -- remotes + PlayerAdded / PlayerRemoving (one run per player, course "test")
	Verify.runs: { [Player]: Run }
	Run = { sim, verified, bestHeight, block, summitStep: number?, restCp, restSteps, mismatches, refusals }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
Verify.SummitY = nil :: number? -- M1: the summit height of the real course

export type Run = { [string]: any }
export type Verdict = { ok: boolean, verified: boolean, reason: string, block: number, correction: { number }? }

Verify.CourseName = "test" -- PREVIEW: Main.server sets "preview"
Verify.runs = {} :: { [Player]: Run }

function Verify.new(courseName: string, opts: { mode: string? }?): Run
	local course = Course.get(courseName)
	local sim = Sim.new(course, { mode = opts and opts.mode })
	return {
		sim = sim,
		course = course,
		verified = true,
		bestHeight = sim.cy,
		block = 0,
		summitStep = nil,
		restCp = nil,
		restSteps = 0,
		mismatches = 0,
		refusals = 0,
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

local function track(run: Run)
	local sim = run.sim
	if sim.cy > run.bestHeight then
		run.bestHeight = sim.cy
	end
	local sp = math.sqrt(sim.cvx * sim.cvx + sim.cvy * sim.cvy)
	if sim.chairTouch == 1 and sim.dug == 0 and sp < Verify.SaveSpeed then
		run.restSteps += 1
	else
		run.restSteps = 0
	end
	if run.restSteps >= Verify.SaveRestSteps and run.verified then
		run.restCp = Sim.checkpoint(sim)
	end
	local summit = Verify.SummitY
	if summit and run.verified and not run.summitStep and sim.cy >= summit then
		run.summitStep = sim.stepN
	end
end

function Verify.submit(run: Run, startBlock: any, xs: any, ys: any, hs: any, endCp: any): Verdict
	local sim = run.sim
	local q = Tuning.AimQuant * Tuning.ReachMax
	local function verdict(ok: boolean, reason: string, correction: { number }?): Verdict
		return { ok = ok, verified = run.verified, reason = reason, block = run.block, correction = correction }
	end
	if not isInt(startBlock, 0, 2 ^ 40) then
		return verdict(false, "bad start")
	end
	if type(xs) ~= "table" or #xs < 1 or #xs > Verify.MaxBlocks then
		return verdict(false, "bad length")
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
	local okCp = validArray(endCp, Sim.checkpointSize(sim), function(v)
		return type(v) == "number" and v == v and v > -1e12 and v < 1e12
	end)
	if not (okX and okY and okH and okCp) then
		return verdict(false, "bad arguments")
	end
	if startBlock ~= run.block then
		-- a gap or an overlap: the client must resync from the server's state
		run.verified = false
		run.refusals += 1
		return verdict(false, "out of order", Sim.checkpoint(sim))
	end
	if endCp[1] ~= Tuning.Id or endCp[2] ~= 0 then
		run.verified = false
	end
	local y0 = sim.cy
	for b = 1, n do
		sim.pAimX, sim.pAimY, sim.pHold = xs[b], ys[b], hs[b]
		for _ = 1, Tuning.InputEvery do
			Sim.step(sim)
			track(run)
		end
	end
	run.block = startBlock + n
	local mine = Sim.checkpoint(sim)
	local worst = 0
	for i = 1, #mine do
		local d = math.abs(mine[i] - endCp[i])
		if d > worst then
			worst = d
		end
	end
	if worst <= Verify.MatchTolerance then
		return verdict(true, "match")
	end
	-- mismatch: never a punishment, but no boards for this climb
	run.verified = false
	run.mismatches += 1
	local stepN = endCp[5] -- after the 4 header fields: stepN, pinned, cx, cy (Sim.checkpoint)
	local claimY = endCp[8]
	local dt = n * Tuning.InputEvery * Tuning.Step
	local maxGain = Tuning.ChairSpeedCap * dt + 1
	local plausible = stepN == mine[5] and claimY - y0 <= maxGain
	if plausible then
		local probe = Sim.new(run.course)
		local okRestore = pcall(Sim.restore, probe, endCp)
		if not okRestore then
			plausible = false
		else
			for _, ci in probe.t.ChairCircles do
				local x = probe.cx + ci.x * probe.cc - ci.y * probe.cs
				local y = probe.cy + ci.x * probe.cs + ci.y * probe.cc
				if Collide.inside(probe.world, x, y, 0.1) then
					plausible = false
				end
			end
		end
	end
	if plausible then
		Sim.restore(sim, endCp)
		return verdict(true, string.format("mismatch %.4f (adopted)", worst))
	end
	run.refusals += 1
	return verdict(false, string.format("refused (mismatch %.4f)", worst), mine)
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
			Verify.runs[player] = Verify.new(Verify.CourseName)
		end
	end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do
		add(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- M1: save Verify.savePose(run) through the kit's session-locked store here
		Verify.runs[player] = nil
		RateLimit.clear(player.UserId)
	end)
	segment.OnServerEvent:Connect(function(player, startBlock, xs, ys, hs, endCp)
		local run = Verify.runs[player]
		if not run then
			return
		end
		if not RateLimit.allow(player.UserId, "ForkSegment", Verify.SegmentsPerSecond, 6) then
			return
		end
		local ok, v = pcall(Verify.submit, run, startBlock, xs, ys, hs, endCp)
		if ok then
			state:FireClient(player, v)
		end
	end)
end

return Verify
