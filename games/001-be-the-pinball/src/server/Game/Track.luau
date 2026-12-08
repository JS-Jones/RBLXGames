--!strict
-- Track: validates ball reports and keeps a short history per player (GDD 19, design/contract.md 5.3).
--   Track.accept(ps, sample) -> boolean          GDD 19 report rules; violations are strikes; 3 in 10 s -> BallReset
--   Track.consistent(ps, t, x, y) -> boolean     a claim position vs the recent samples (any may match):
--                                                 |dp| <= MaxSpeed * |dt| * MoveTolerance + MoveSlack
--   Track.latest(ps) -> Sample?   Track.fresh(ps, maxAge?) -> Sample?   Track.allowJump(ps, seconds)
--   Track.strike(ps, why)
-- State codes and flags mirror Wire (contract 3.7).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Geo = require(script.Parent.Geo)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState
type Sample = Registry.Sample

local Track = {}

Track.State = { Off = 0, Plunger = 1, Play = 2, Ramp = 3, Tunnel = 4, Nest = 5, Held = 6, Draining = 7 }
Track.StateName = {
	[0] = "Off",
	[1] = "Plunger",
	[2] = "Play",
	[3] = "Ramp",
	[4] = "Tunnel",
	[5] = "Nest",
	[6] = "Held",
	[7] = "Draining",
} :: { [number]: string }
Track.ReportFlag = { FlipHeld = 1, Nudging = 2, TouchFlipper = 4, Charging = 8 }
Track.OrbFlag = { FlashBumperL = 1, FlashBumperR = 2, FlashNest = 4, FlashSlingL = 8, FlashSlingR = 16, FlipHit = 32, FlipHeld = 64, FlashBumperC = 128 }

local V = Config.Validation
local MAX_SPEED = Config.Physics.MaxSpeed
local S = Track.State

-- How old a sample may be and still count as "the ball is here" for server-side checks (reveals, gulps, assists).
Track.FreshAge = 1.0

function Track.allowJump(ps: PState, seconds: number)
	ps.jumpUntil = math.max(ps.jumpUntil, Clock.now() + seconds)
end

function Track.latest(ps: PState): Sample?
	return ps.track[#ps.track]
end

function Track.fresh(ps: PState, maxAge: number?): Sample?
	local s = ps.track[#ps.track]
	if s and Clock.now() - s.recvAt <= (maxAge or Track.FreshAge) then
		return s
	end
	return nil
end

-- The ball is on the table in Play (reveals, gulps, assists, shoves, catches by others).
function Track.inPlay(ps: PState): Sample?
	local run = ps.run
	if not run or run.state ~= "Play" then
		return nil
	end
	local s = Track.fresh(ps)
	if s and s.state == S.Play then
		return s
	end
	return nil
end

local function resetBall(ps: PState)
	table.clear(ps.strikes)
	table.clear(ps.track)
	Track.allowJump(ps, 2)
	local run = ps.run
	if run then
		-- Discard the points scored in the strike window.
		if Sys.Score then
			Sys.Score.rollback(ps, Clock.now() - V.StrikeWindow)
		end
		run.state = "Plunger"
		run.relaunchNoSkill = true
	end
	Sys.Net.send(ps, "BallReset", { reason = "Strikes" })
end

function Track.strike(ps: PState, _why: string)
	local now = Clock.now()
	local list = ps.strikes
	table.insert(list, now)
	while #list > 0 and now - list[1] > V.StrikeWindow do
		table.remove(list, 1)
	end
	if #list >= V.StrikesToReset then
		resetBall(ps)
	end
end

function Track.accept(ps: PState, sample: Sample): boolean
	local seq = (sample :: any).seq
	if type(seq) == "number" then
		if seq <= ps.lastSeq and ps.lastSeq - seq < 100000 then
			return false -- out of order (unreliable channel)
		end
		ps.lastSeq = seq
	end
	local now = Clock.now()
	local ok = true
	local speed = math.sqrt(sample.vx * sample.vx + sample.vy * sample.vy)
	if speed > MAX_SPEED * V.SpeedTolerance then
		ok = false
	end
	-- Play/Plunger (and any other state) must sit on the playfield; ride states may follow the Spine Ramp
	-- outside it (QA-01), so they're checked against the ramp-widened box.
	local ride = sample.state == S.Ramp or sample.state == S.Tunnel or sample.state == S.Nest or sample.state == S.Held
	if not (if ride then Geo.inRideBounds(sample.x, sample.y, 4) else Geo.inBounds(sample.x, sample.y, 4)) then
		ok = false
	end
	local prev = ps.track[#ps.track]
	if ok and prev and now > ps.jumpUntil then
		-- Movement only matters between two Play samples (every other state change is an allowed jump:
		-- plunger reset, ball save, ramp exit, Nest exit, gulp spit).
		if prev.state == S.Play and sample.state == S.Play then
			local dt = math.max(0, sample.t - prev.t, now - prev.recvAt)
			local limit = MAX_SPEED * dt * V.MoveTolerance + V.MoveSlack
			local dx, dy = sample.x - prev.x, sample.y - prev.y
			if dx * dx + dy * dy > limit * limit then
				ok = false
			end
		end
	end
	-- Server state consistency: a held (gulped) ball can't report Play.
	if ok and sample.state == S.Play and now < ps.heldUntil and now > ps.heldAt + V.HeldGrace then
		ok = false
	end
	if not ok then
		Track.strike(ps, "Report")
		return false
	end
	-- Activity (AFK): a nudge in a report counts as input.
	if bit32.band(sample.flags, Track.ReportFlag.Nudging) ~= 0 and Sys.TableRules then
		Sys.TableRules.markInput(ps)
	end
	if bit32.band(sample.flags, Track.ReportFlag.FlipHeld) ~= 0 then
		ps.orbFlags = bit32.bor(ps.orbFlags, Track.OrbFlag.FlipHeld)
	end
	table.insert(ps.track, sample)
	while #ps.track > 1 and now - ps.track[1].recvAt > V.TrackWindow do
		table.remove(ps.track, 1)
	end
	return true
end

function Track.consistent(ps: PState, t: number, x: number, y: number): boolean
	-- Consistent if any recent sample could have reached (x, y) by time t.
	for i = #ps.track, 1, -1 do
		local s = ps.track[i]
		local limit = MAX_SPEED * math.abs(s.t - t) * V.MoveTolerance + V.MoveSlack
		local dx, dy = s.x - x, s.y - y
		if dx * dx + dy * dy <= limit * limit then
			return true
		end
	end
	return false
end

function Track.radius(ps: PState): number
	return if Sys.Potions then Sys.Potions.radiusOf(ps) else Config.Ball.Radius
end

-- The radius to use for validation: the server size, or the previous size during a change (the client tweens).
function Track.claimRadius(ps: PState): number
	local r = Track.radius(ps)
	if Clock.now() - ps.sizeChangedAt < 1.0 then
		r = math.max(r, ps.prevRadius)
	end
	return r
end

return Track
