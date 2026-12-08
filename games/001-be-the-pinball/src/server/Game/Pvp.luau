--!strict
-- Pvp (rev 4, gdd 26.5; contract 16.4-16.5): rival bumps, KNOCKOUT and the live round board.
--   tryBump(ps, otherSlot, x, y, t, vt)  a client saw its ball touch a rival orb. Net already checked (x, y) against
--       the reporter's track at t. Here: both balls in Play, vt (the rival's view time) in [t - ViewTimeMaxLag, t],
--       the rival's tracked position near vt within rA + rB + PosSlack, at most BumpMaxPerSecPair per pair.
--       Either side may report; the contact is recorded on both runs.
--   onLoss(victim, run, lossT)  from TableRules.loseBall on a real (unsaved) loss: a validated bump inside
--       KnockoutWindow, more than KnockoutLaunchGrace after the victim's launch, credits the bumper +5,000 round
--       points (not multiplied, not doubled) once per lost ball. Event Knockout {bumper, victim, points} to both.
--   step(dt)  RoundBoard {top = {{userId, name, points, balls, out}}} to everyone at Pvp.BoardHz while Playing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState
type GameRun = Registry.GameRun

local Pvp = {}

local PV = Config.Pvp
local V = Config.Validation
local SAMPLE_SLACK = 0.12 -- a tracked sample must lie this close (s) to vt (reports are 15 Hz)

local pairHits: { [string]: { number } } = {}
local boardAcc = 0

local function pairKey(a: PState, b: PState): string
	return if a.id < b.id then a.id .. ":" .. b.id else b.id .. ":" .. a.id
end

-- The rival's tracked sample nearest to time vt (within SAMPLE_SLACK), or nil.
local function sampleNear(ps: PState, vt: number): Registry.Sample?
	local best, bestD = nil, math.huge
	for _, s in ps.track do
		local d = math.abs(s.t - vt)
		if d <= bestD then -- ties: the newest sample wins
			best, bestD = s, d
		end
	end
	if best and bestD <= SAMPLE_SLACK then
		return best
	end
	return nil
end

function Pvp.tryBump(ps: PState, otherSlot: number, x: number, y: number, t: number, vt: number): (boolean, string?)
	local run = ps.run
	local other = Registry.bySlot(otherSlot)
	if not run or run.state ~= "Play" or not other or other == ps or other.removed then
		return false, "State"
	end
	local orun = other.run
	if not orun or orun.state ~= "Play" then
		return false, "State"
	end
	if type(vt) ~= "number" or vt ~= vt or vt > t + 1e-6 or vt < t - PV.ViewTimeMaxLag then
		return false, "BadTime"
	end
	local own = Track.latest(ps)
	local s = sampleNear(other, vt)
	if not s or not own or own.state ~= Track.State.Play or s.state ~= Track.State.Play then
		return false, "State"
	end
	local d = math.sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2)
	if d > Track.radius(ps) + Track.radius(other) + V.PosSlack then
		return false, "Far"
	end
	-- at most BumpMaxPerSecPair per pair (both reporters share the window)
	local now = Clock.now()
	local key = pairKey(ps, other)
	local list = pairHits[key] or {}
	pairHits[key] = list
	while #list > 0 and now - list[1] > 1 do
		table.remove(list, 1)
	end
	if #list >= PV.BumpMaxPerSecPair then
		return false, "Rate"
	end
	table.insert(list, now)
	run.lastBumpBy, run.lastBumpAt = other.id, t
	orun.lastBumpBy, orun.lastBumpAt = ps.id, t
	Track.allowJump(ps, 0.5)
	Track.allowJump(other, 0.5)
	return true, nil
end

-- A real loss (not saved). Pays the KNOCKOUT if the rules hold.
function Pvp.onLoss(victim: PState, run: GameRun, lossT: number)
	local byId = run.lastBumpBy
	local at = run.lastBumpAt
	run.lastBumpBy = 0
	if not byId or byId == 0 or type(at) ~= "number" then
		return
	end
	if lossT - at > PV.KnockoutWindow or at - run.launchAt < PV.KnockoutLaunchGrace then
		return
	end
	local bumper = Registry.byId(byId)
	if not bumper or bumper.removed or bumper == victim then
		return
	end
	local pts = PV.KnockoutPoints
	if bumper.run then
		pts = Score.add(bumper, pts, "Knockout", { noMult = true, noSurge = true })
	elseif Sys.Cycle then
		Sys.Cycle.addPoints(bumper, pts)
	end
	local payload = { bumper = bumper.id, victim = victim.id, points = pts, bumperName = bumper.name, victimName = victim.name }
	Net.send(bumper, "Knockout", payload)
	Net.send(victim, "Knockout", payload)
end

-- The live round board (2 Hz while a round is Playing): every entered player still here, best first.
local function board()
	if not (Sys.Cycle and Sys.Cycle.state() == "Playing") then
		return
	end
	local list = {}
	for _, id in Sys.Cycle.enteredIds() do
		local ps = Registry.byId(id)
		if ps and not ps.removed then
			table.insert(list, ps)
		end
	end
	table.sort(list, function(a, b)
		if a.cyclePoints ~= b.cyclePoints then
			return a.cyclePoints > b.cyclePoints
		end
		return a.id < b.id
	end)
	local top = {}
	for i, ps in list do
		top[i] = {
			userId = ps.id,
			name = ps.name,
			points = ps.cyclePoints,
			balls = if ps.run then ps.run.ballsLeft else 0,
			out = ps.attrs.Out == true,
		}
	end
	Net.broadcast("RoundBoard", { top = top })
end

function Pvp.step(dt: number)
	boardAcc += dt
	if boardAcc >= 1 / PV.BoardHz then
		boardAcc = 0
		board()
	end
end

function Pvp.reset()
	table.clear(pairHits)
	boardAcc = 0
end

return Pvp
