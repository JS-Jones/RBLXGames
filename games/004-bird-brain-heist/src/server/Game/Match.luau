--!strict
--[[
	Game/Match: the phase machine inside the kit's Playing phase (contract §3). 1 kit round = 1 match of up to
	10 x [Draft 10 -> Reveal 3 -> Countdown 3 -> Crossing <= 30 -> Recap 4]. Every deadline is a Clock time checked
	in Match.step; nothing yields. workspace: MatchPhase, MatchRound, PhaseEndsAt, CrossEndsAt, SweepAt, GateOpen,
	NestSafeUntil, FlockStart, FlockAlive, FlockCrossed.

	Match.begin(handles)       kit onStart: < 2 present -> finish("short"); Seat pick; pigeons to the nest; Draft 1
	Match.join(h, late)        kit onEnter: late joiners fly from the next Draft while that round <= 4, else spectate
	Match.leave(h)             turret left -> turretLeft; last pigeon left -> flockLeft
	Match.step(now)            phase deadlines, early ends, Sweep, turret AFK, kit safety cap
	Match.finish(reason)       Scoring.endLines + Rounds.endNow(reason); idempotent
	Match.clear()              kit onRoundEnd: the ONLY place match state resets (everyone back to free in the lobby)
	Match.skip(): string       tests: jump to the next phase      Match.info(): { phase, round, endsAt, alive, crossed, ended }
	Match.onPoof(h, cause) / Match.onCrossed(h)   called by Pigeons
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)

local Ctx = require(script.Parent.Ctx)
local Seat = require(script.Parent.Seat)
local Draft = require(script.Parent.Draft)
local Scoring = require(script.Parent.Scoring)

local Match = {}

local MC = Config.Match
local M = Ctx.M

local pigeons: { any } = {} -- every handle that played a pigeon this match
local pending: { any } = {} -- late joiners waiting for the next Draft
local endsAt = 0
local crossEndsAt = 0
local sweepWarned = false
local firstAcross = false
local crossedThisRound: { any } = {}
local poofedThisRound = 0
local afkTurret = false

local function P(): any
	return Ctx.S.Pigeons
end

local function T(): any
	return Ctx.S.Turret
end

local function counts(): (number, number)
	local alive, crossed = 0, 0
	for _, h in pigeons do
		if h.present and P().alive(h) then
			alive += 1
			if P().state(h) == "crossed" then
				crossed += 1
			end
		end
	end
	return alive, crossed
end

local function publishCounts()
	local alive, crossed = counts()
	Ctx.wattr("FlockAlive", alive)
	Ctx.wattr("FlockCrossed", crossed)
end

local function enter(phase: string, len: number)
	local now = Ctx.now()
	M.phase = phase
	endsAt = now + len
	Ctx.wattr("MatchPhase", phase)
	Ctx.wattr("MatchRound", M.round)
	Ctx.wattr("PhaseEndsAt", endsAt)
	Ctx.emitAll("phase", { name = phase, round = M.round, endsAt = endsAt })
end

local function nestAll(list: { any })
	local k = 0
	for _, h in list do
		k += 1
		P().toNest(h, k)
	end
end

local function startDraft()
	-- late joiners take their seat in the nest now
	for _, h in pending do
		if h.present and not table.find(pigeons, h) then
			table.insert(pigeons, h)
			P().beginMatch(h)
			Draft.join(h)
			P().toNest(h, #pigeons)
		end
	end
	table.clear(pending)
	enter("Draft", MC.Draft)
	if M.round == MC.Rounds then
		Ctx.emitAll("finalRound")
	end
	Draft.open(M.round, endsAt)
end

function Match.info(): { [string]: any }
	local alive, crossed = counts()
	return { phase = M.phase, round = M.round, endsAt = endsAt, alive = alive, crossed = crossed, ended = M.ended }
end

function Match.pigeons(): { any }
	return pigeons
end

function Match.begin(list: { any })
	Match.clear()
	local present = {}
	for _, h in list do
		if h.present then
			table.insert(present, h)
		end
	end
	M.active = true
	M.ended = nil
	M.round = 1
	if #present < 2 then
		Match.finish("short")
		return
	end
	local turret = Seat.pick(present)
	if not turret then
		Match.finish("short")
		return
	end
	Seat.commit(turret)
	M.turret = turret
	T().reset()
	T().seat(turret)
	Ctx.emit(turret, "youTurret")
	for _, h in present do
		if h ~= turret then
			table.insert(pigeons, h)
		end
	end
	M.flock = #pigeons
	Ctx.wattr("FlockStart", M.flock)
	Draft.begin(M.flock)
	Draft.join(turret)
	for _, h in pigeons do
		P().beginMatch(h)
		Draft.join(h)
	end
	nestAll(pigeons)
	publishCounts()
	startDraft()
end

function Match.join(h: any, late: boolean)
	if not M.active or M.ended or h == M.turret or table.find(pigeons, h) then
		return
	end
	if not late then
		return
	end
	-- QA-09: a join during a Draft with time left flies this round (offer now)
	local now = Ctx.now()
	if M.phase == "Draft" and endsAt - now >= MC.JoinDraftMin and M.round <= MC.LateJoinMaxRound then
		table.insert(pigeons, h)
		P().beginMatch(h)
		Draft.join(h)
		P().toNest(h, #pigeons)
		Draft.openFor(h, M.round, endsAt)
		publishCounts()
		return
	end
	-- flies from the next Draft while that round is <= LateJoinMaxRound; watches until then (or for good)
	if M.round + 1 <= MC.LateJoinMaxRound and not table.find(pending, h) then
		table.insert(pending, h)
	end
	P().toSpectate(h, "spectate")
end

-- is h part of the running match (pigeon, turret or waiting to fly)
function Match.has(h: any): boolean
	return M.active and not M.ended and (h == M.turret or table.find(pigeons, h) ~= nil or table.find(pending, h) ~= nil)
end

function Match.onPoof(_h: any, _cause: string)
	poofedThisRound += 1
	publishCounts()
end

function Match.onCrossed(h: any)
	local r = P().rec(h)
	r.crossedRound = M.round
	r.crossings += 1
	h.attrs.CrossedRound = M.round
	Ctx.attr(h, "CrossedRound", M.round)
	table.insert(crossedThisRound, h)
	Scoring.award(h, "cross", Config.Points.crossPerRound * M.round)
	Scoring.stat(h, "crossings")
	local first = not firstAcross
	if first then
		firstAcross = true
		Scoring.award(h, "first")
		P().firstAcross(h)
	end
	Ctx.emitAll("crossed", { id = h.id, first = first })
	publishCounts()
end

function Match.finish(reason: string)
	if M.ended or not M.active then
		return
	end
	M.ended = reason
	local turret = M.turret
	Scoring.endLines(reason, { turret = turret, pigeons = pigeons, afkTurret = afkTurret })
	if afkTurret and turret then
		Seat.flagAfk(turret)
	end
	local res = Scoring.result() or {}
	local tstats = T().stats()
	Ctx.emitAll("matchEnd", {
		reason = reason,
		side = res.side,
		turret = if turret then { id = turret.id, name = turret.name, poofs = tstats.poofs, pops = tstats.pops } else nil,
	})
	Ctx.S.Shells.clear()
	M.phase = "Done"
	Ctx.wattr("MatchPhase", "")
	Ctx.wattr("GateOpen", false)
	Kit.Rounds.endNow(reason)
end

function Match.leave(h: any)
	if not M.active or M.ended then
		return
	end
	local i = table.find(pending, h)
	if i then
		table.remove(pending, i)
	end
	Draft.drop(h)
	if h == M.turret then
		Match.finish("turretLeft")
		return
	end
	local anyLeft = false
	for _, x in pigeons do
		if x ~= h and x.present then
			anyLeft = true
		end
	end
	if not anyLeft then
		Match.finish("flockLeft")
	else
		publishCounts()
	end
end

local function toRecap()
	Ctx.wattr("GateOpen", false)
	Ctx.S.Shells.clear()
	local crossed = {}
	for _, h in crossedThisRound do
		table.insert(crossed, h.id)
	end
	enter("Recap", MC.Recap)
	Ctx.emitAll("recap", { round = M.round, crossed = #crossed, ids = crossed, poofed = poofedThisRound })
end

local function sweep()
	for _, h in pigeons do
		if h.present and P().state(h) == "fly" then
			P().poof(h, "sweep")
		end
	end
end

local function leavePhase(now: number)
	local phase = M.phase
	if phase == "Draft" then
		Draft.close()
		local rv = Draft.reveal()
		enter("Reveal", MC.Reveal)
		Ctx.emitAll("reveal", rv)
	elseif phase == "Reveal" then
		for _, h in pigeons do
			if h.present and P().alive(h) then
				P().refill(h)
			end
		end
		T().refill()
		-- Bounty: the pigeon with the most crossings (ties: the earliest joiner) wears the gold star
		local bountyId = 0
		if (T().derived().bounty or 0) > 0 then
			local best = 0
			for _, h in pigeons do
				local c = P().rec(h).crossings
				if h.present and P().alive(h) and c > best then
					best, bountyId = c, h.id
				end
			end
		end
		Ctx.wattr("BountyId", bountyId)
		enter("Countdown", MC.Countdown)
	elseif phase == "Countdown" then
		crossEndsAt = now + MC.Crossing
		M.safeUntil = now + MC.NestSafeAfterGate
		sweepWarned = false
		firstAcross = false
		table.clear(crossedThisRound)
		poofedThisRound = 0
		Ctx.wattr("CrossEndsAt", crossEndsAt)
		Ctx.wattr("SweepAt", crossEndsAt - MC.SweepWarn)
		Ctx.wattr("NestSafeUntil", M.safeUntil)
		Ctx.wattr("GateOpen", true)
		Ctx.wattr("GateAt", now)
		T().onGate(now)
		for _, h in pigeons do
			if h.present and P().state(h) == "nest" then
				P().setState(h, "fly")
			end
		end
		T().touch(now)
		enter("Crossing", MC.Crossing)
	elseif phase == "Crossing" then
		sweep()
		toRecap()
	elseif phase == "Recap" then
		local _, crossed = counts()
		if crossed == 0 then
			Match.finish("wipe")
		elseif M.round >= MC.Rounds then
			Match.finish("survived")
		else
			M.round += 1
			local list = {}
			for _, h in pigeons do
				if h.present and P().state(h) == "crossed" then
					table.insert(list, h)
				end
			end
			nestAll(list)
			publishCounts()
			startDraft()
		end
	end
end

function Match.step(now: number)
	if not M.active or M.ended then
		return
	end
	local phase = M.phase
	if phase == "Draft" and Draft.allPicked() and endsAt > now + MC.DraftAllPickedGrace then
		endsAt = now + MC.DraftAllPickedGrace
		Ctx.wattr("PhaseEndsAt", endsAt)
	end
	if phase == "Crossing" then
		local fly = 0
		for _, h in pigeons do
			if h.present and P().state(h) == "fly" then
				fly += 1
			end
		end
		if not sweepWarned and now >= crossEndsAt - MC.SweepWarn then
			sweepWarned = true
			Ctx.emitAll("sweep")
		end
		-- turret AFK: no aim value change for 15 s while a pigeon is out of the nest
		if fly > 0 and T().idleFor(now) >= MC.TurretAfk then
			afkTurret = true
			Match.finish("turretLeft")
			return
		end
		if fly == 0 then
			toRecap()
			return
		end
	end
	if Kit.Rounds.timeLeft() <= 1 then
		local alive = counts()
		Match.finish(if alive > 0 then "survived" else "wipe")
		return
	end
	if now >= endsAt then
		leavePhase(now)
	end
end

function Match.skip(): string
	if M.active and not M.ended then
		leavePhase(Ctx.now())
	end
	return M.phase
end

function Match.clear()
	local turret = M.turret
	M.active = false
	M.phase = ""
	M.round = 0
	M.turret = nil
	M.safeUntil = 0
	M.ended = nil
	afkTurret = false
	table.clear(pending)
	if turret then
		T().unseat()
	end
	local everyone = {}
	for _, h in pigeons do
		table.insert(everyone, h)
	end
	if turret then
		table.insert(everyone, turret)
	end
	table.clear(pigeons)
	table.clear(crossedThisRound)
	Draft.reset()
	for _, h in Ctx.handles() do
		local s = P().state(h)
		if s ~= "free" or table.find(everyone, h) then
			P().setup(h)
			P().release(h, Ctx.anchors.lobbySpawn)
		end
	end
	for _, k in { "MatchPhase", "GateOpen" } do
		Ctx.wattr(k, if k == "MatchPhase" then "" else false)
	end
	Ctx.wattr("MatchRound", 0)
	Ctx.wattr("FlockAlive", 0)
	Ctx.wattr("FlockCrossed", 0)
	Ctx.wattr("NestSafeUntil", 0)
	Ctx.wattr("BountyId", 0)
	for _, k in { "WobbleUntil", "DiscoUntil", "LockdownUntil", "JammerRadius" } do
		Ctx.wattr(k, 0)
	end
	local L = Ctx.S.Lobby
	if L then
		L.matchEnded()
	end
end

return Match
