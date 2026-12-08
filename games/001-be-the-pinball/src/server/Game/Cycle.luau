--!strict
-- Cycle: the round (rev 4, gdd 26.1; design/contract.md 16.1), built on lib/Rounds:
-- Intermission 20 s (lobby) -> Playing 300 s (Calm, Surge, Rising, Rampage on ROUND time) -> Results 12 s.
-- Stepped from Game.Step (never Rounds:Run). The round ends early when no present, non-AFK entered player still has a
-- ball. An error ends the round with reason "error" (results, then a fresh intermission), so it can't freeze.
-- Entry is keyed by UserId (round.entered) so OUT -> LOBBY -> PLAY or a rejoin never gives fresh balls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rounds = require(ReplicatedStorage.Lib.Rounds)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Cycle = {}

local CC = Config.Cycle
local RD = Config.Round
export type Phase = "Intermission" | "Calm" | "Surge" | "Rising" | "Rampage" | "Results"

local rounds: Rounds.Rounds? = nil
local currentPhase: Phase = "Intermission"
local lastState = ""
local warned = false
local roundStart = 0
local roundNumber = 0
local entered: { [number]: boolean } = {}
local cycleBest = 0
local cycleBestName = ""
local baseDensity: number? = nil
local onPhaseChange: ((Phase, number) -> ())? = nil -- tests: records the phase log
local lastPodium: { number } = {}

local function phaseAt(t: number): (Phase, number)
	if t < CC.SurgeStart then
		return "Calm", CC.SurgeStart
	elseif t < CC.SurgeEnd then
		return "Surge", CC.SurgeEnd
	elseif t < CC.RampageStart then
		return "Rising", CC.RampageStart
	end
	return "Rampage", CC.RoundLength
end

-- Round time r (0..300) while Playing; 300 + results time in Results; 0 in Intermission.
function Cycle.time(): number
	local r = rounds
	if not r then
		return 0
	end
	if r.state == "Playing" then
		return r.elapsed
	elseif r.state == "Results" then
		return CC.RoundLength + math.max(0, CC.ResultsTime - r.timer)
	end
	return 0
end

function Cycle.state(): string
	local r = rounds
	return if r then r.state else "Intermission"
end

function Cycle.phase(): Phase
	return currentPhase
end

function Cycle.roundNumber(): number
	return roundNumber
end

-- Server time the round ends (start + 300) while Playing; math.huge otherwise (no late-claim cut).
function Cycle.roundEndsAt(): number
	local r = rounds
	if r and r.state == "Playing" then
		return roundStart + CC.RoundLength
	end
	return math.huge
end

function Cycle.pointsMult(): number
	return if currentPhase == "Surge" then CC.SurgePointsMult else 1
end

function Cycle.rumbleRange(): number
	if currentPhase == "Rising" or currentPhase == "Rampage" then
		return Config.Rex.RumbleRising
	end
	return Config.Rex.RumbleCalm
end

local function gsSet(name: string, value: any)
	local gs = Sys.gameState
	if gs then
		gs:SetAttribute(name, value)
	end
end

local function fog(on: boolean)
	local atmo = Lighting:FindFirstChild("Atmosphere")
	if not (atmo and atmo:IsA("Atmosphere")) then
		return
	end
	if baseDensity == nil then
		baseDensity = atmo.Density
	end
	local goal = if on then math.min(1, (baseDensity :: number) * CC.SurgeFogMult) else baseDensity :: number
	if Clock.isFake() then
		atmo.Density = goal
	else
		TweenService:Create(atmo, TweenInfo.new(1.5), { Density = goal }):Play()
	end
end

-- Medals for this round's points (paid at once; gdd 12.2).
function Cycle.onPoints(ps: PState, newTotal: number)
	for i, m in CC.Medals do
		if ps.medal < i and newTotal >= m.points then
			ps.medal = i
			Registry.setAttr(ps, "Medal", i)
			Sys.Economy.credit(ps, m.fossils, "Medals")
			ps.data.stats.medals[i] = (ps.data.stats.medals[i] or 0) + 1
			Net.send(ps, "MedalEarned", { tier = i, fossils = m.fossils })
			if i == 2 and Sys.Daily then
				Sys.Daily.count(ps, "MEDAL_SILVER", 1)
			end
		end
	end
end

-- Every round point (and crown steal) goes here. Only a running round counts.
function Cycle.addPoints(ps: PState, delta: number)
	local r = rounds
	if not (r and r.state == "Playing") then
		return
	end
	ps.cyclePoints = math.max(0, ps.cyclePoints + delta)
	Registry.setAttr(ps, "CyclePoints", ps.cyclePoints)
	Registry.setStat(ps, "Points", ps.cyclePoints)
	if delta > 0 then
		Cycle.onPoints(ps, ps.cyclePoints)
	end
	if ps.cyclePoints > cycleBest then
		cycleBest = ps.cyclePoints
		cycleBestName = ps.name
	end
end

local function setPhase(p: Phase, endsAt: number)
	local prev = currentPhase
	if p == prev then
		return
	end
	currentPhase = p
	gsSet("CyclePhase", p)
	gsSet("PhaseEndsAt", endsAt)
	gsSet("RumbleRange", Cycle.rumbleRange())
	Net.broadcast("CyclePhase", { phase = p, endsAt = endsAt })
	if onPhaseChange then
		onPhaseChange(p, Cycle.time())
	end
	if p == "Surge" then
		Net.broadcast("SurgeStart", {})
		fog(true)
		Sys.Ghosts.surge(true)
	elseif prev == "Surge" then
		Net.broadcast("SurgeEnd", {})
		fog(false)
		Sys.Ghosts.surge(false)
	end
	if p == "Rampage" then
		Net.broadcast("RampageStart", {})
		Sys.Rex.setRampage(true)
		Sys.Potions.setRampageFlasks(true)
	elseif prev == "Rampage" then
		Net.broadcast("RampageEnd", {})
		Sys.Rex.setRampage(false)
		Sys.Potions.setRampageFlasks(false)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Entry
---------------------------------------------------------------------------------------------------------------------
local function loadedEnough(ps: PState): boolean
	return ps.loaded or Clock.now() - ps.joinedAt >= Config.Data.LoadTimeout
end

local function nextRoundAt(): number
	local r = rounds
	local now = Clock.now()
	if not r then
		return now
	end
	if r.state == "Intermission" then
		return now + math.max(0, r.timer)
	elseif r.state == "Results" then
		return now + math.max(0, r.timer) + CC.Intermission
	end
	return roundStart + CC.RoundLength + CC.ResultsTime + CC.Intermission
end

-- Can ps enter the running round now? (late = a mid-round entry: needs LateJoinMinRemaining left)
function Cycle.canEnter(ps: PState, late: boolean): (boolean, string?)
	local r = rounds
	if ps.run then
		return false, "InGame"
	end
	if not (r and r.state == "Playing") then
		return false, "Wait"
	end
	if entered[ps.id] then
		return false, "Entered"
	end
	if late and CC.RoundLength - r.elapsed < RD.LateJoinMinRemaining then
		return false, "Wait"
	end
	return true, nil
end

-- Puts ps into the running round with fresh balls (contract 16.1). Returns (ok, reason, nextAt?).
function Cycle.enter(ps: PState, late: boolean): (boolean, string?)
	local ok, why = Cycle.canEnter(ps, late)
	if not ok then
		return false, why
	end
	entered[ps.id] = true
	ps.inLobby = false
	Registry.setAttr(ps, "InRound", true)
	Registry.setAttr(ps, "Out", false)
	Registry.setAttr(ps, "InLobby", false)
	local started, reason = Sys.TableRules.startGame(ps)
	if not started then
		entered[ps.id] = nil
		Registry.setAttr(ps, "InRound", false)
		return false, reason
	end
	Registry.placeAvatar(ps)
	return true, nil
end

-- Hub "Play": a late entry, or the wait time.
function Cycle.requestEntry(ps: PState): (boolean, string?, number?)
	local ok, why = Cycle.enter(ps, true)
	if ok then
		return true, nil, nil
	end
	return false, why, if why == "Wait" then nextRoundAt() else nil
end

function Cycle.hasEntered(ps: PState): boolean
	return entered[ps.id] == true
end

function Cycle.enteredIds(): { number }
	local out = {}
	for id in entered do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

local function candidates(): { any }
	local now = Clock.now()
	local out = {}
	for _, ps in Registry.all() do
		if
			not ps.removed
			and not ps.run
			and loadedEnough(ps)
			and now - ps.lastInputAt <= RD.IdleStayInLobby
		then
			table.insert(out, ps)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Ranking and results
---------------------------------------------------------------------------------------------------------------------
-- Entered players still on the server, best first (Out players included).
local function ranked(): { PState }
	local out = {}
	for id in entered do
		local ps = Registry.byId(id)
		if ps and not ps.removed then
			table.insert(out, ps)
		end
	end
	table.sort(out, function(a, b)
		if a.cyclePoints ~= b.cyclePoints then
			return a.cyclePoints > b.cyclePoints
		end
		return a.id < b.id
	end)
	return out
end

local function placeOf(ps: PState, list: { PState }): number
	return table.find(list, ps) or #list + 1
end

local podiumPaid: { [number]: number } = {} -- QA-20: this round's top-3 Fossils by player id

local function sendResults(ps: PState, list: { PState })
	Net.send(ps, "RoundResults", {
		round = roundNumber,
		points = ps.cyclePoints,
		place = placeOf(ps, list),
		of = #list,
		medal = ps.medal,
		best = ps.data.bestScore or 0,
		isNewBest = ps.roundNewBest == true,
		out = ps.attrs.Out == true,
		podiumFossils = podiumPaid[ps.id] or 0,
	})
end

-- LOBBY while Out: the personal results card (and again at round end).
function Cycle.sendPersonalResults(ps: PState)
	if entered[ps.id] then
		sendResults(ps, ranked())
	end
end

local function snapshot(reason: string)
	local list = ranked()
	local solo = #list < CC.PodiumMinPlayers
	local top = {}
	if not solo then
		for i = 1, math.min(3, #list) do
			if list[i].cyclePoints >= CC.PodiumMinPoints then
				table.insert(top, list[i])
			end
		end
	end
	local payload = {}
	lastPodium = {}
	table.clear(podiumPaid)
	for i, ps in top do
		local f = CC.PodiumFossils[i]
		Sys.Economy.credit(ps, f, "Podium")
		podiumPaid[ps.id] = f
		ps.data.stats.podiums[i] = (ps.data.stats.podiums[i] or 0) + 1
		table.insert(payload, { userId = ps.id, name = ps.name, points = ps.cyclePoints, fossils = f })
		table.insert(lastPodium, ps.id)
	end
	local w = list[1]
	Net.broadcast("RoundEnd", {
		round = roundNumber,
		reason = if reason == "timeout" then "Time" elseif reason == "finished" then "AllOut" else "Error",
		winner = if w and not solo then { userId = w.id, name = w.name, points = w.cyclePoints } else nil,
		solo = solo,
	})
	for _, ps in list do
		sendResults(ps, list)
		if Sys.Hub then
			Sys.Hub.sendProfile(ps)
		end
	end
	if #top > 0 then
		Net.broadcast("Podium", { top3 = payload })
		if Sys.Podium then
			Sys.Podium.show(top)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The Rounds callbacks
---------------------------------------------------------------------------------------------------------------------
local function onStart(cands: { any })
	roundNumber += 1
	roundStart = Clock.now()
	warned = false
	cycleBest = 0
	cycleBestName = ""
	table.clear(entered)
	table.clear(podiumPaid)
	if Sys.Podium then
		Sys.Podium.clear()
	end
	for _, ps in Registry.all() do
		ps.cyclePoints = 0
		ps.medal = 0
		ps.cycleCarry = 0
		ps.roundNewBest = false
		Registry.setAttr(ps, "Medal", 0)
		Registry.setAttr(ps, "CyclePoints", 0)
		Registry.setStat(ps, "Points", 0)
		Registry.setAttr(ps, "Out", false)
	end
	gsSet("RoundState", "Playing")
	gsSet("RoundNumber", roundNumber)
	gsSet("RoundStartedAt", roundStart)
	gsSet("CycleStart", roundStart)
	gsSet("RoundEndsAt", roundStart + CC.RoundLength)
	gsSet("CycleBest", 0)
	gsSet("CycleBestName", "")
	lastState = "Playing"
	Net.broadcast("RoundStart", { round = roundNumber, startedAt = roundStart, endsAt = roundStart + CC.RoundLength })
	currentPhase = "Intermission"
	setPhase("Calm", roundStart + CC.SurgeStart)
	for _, ps in cands do
		local ok, err = pcall(Cycle.enter, ps :: PState, false)
		if not ok then
			warn("[Cycle] entry failed:", err)
		end
	end
end

-- Is anyone still playing? (present, non-AFK, entered, with a run)
local function anyAlive(): boolean
	for id in entered do
		local ps = Registry.byId(id)
		if ps and not ps.removed and ps.run and not ps.afk then
			return true
		end
	end
	return false
end

local function tick(_dt: number, elapsed: number): { any }?
	local p, endsT = phaseAt(elapsed)
	setPhase(p, roundStart + endsT)
	if not warned and elapsed >= CC.RampageWarning then
		warned = true
		Net.broadcast("RampageWarning", {})
	end
	if not anyAlive() then
		return {}
	end
	return nil
end

local function onEnd(_winners: { any }, reason: string)
	if currentPhase == "Rampage" or currentPhase == "Surge" then
		-- leave the special phases cleanly
		setPhase("Rising", roundStart + CC.RampageStart)
	end
	-- 1. every live run ends (GameOver "RoundEnd", Fossils paid)
	for _, ps in table.clone(Registry.all()) do
		if ps.run and Sys.TableRules then
			local ok, err = pcall(Sys.TableRules.endGame, ps, "RoundEnd")
			if not ok then
				warn("[Cycle] endGame failed:", err)
			end
		end
	end
	local now = Clock.now()
	gsSet("RoundState", "Results")
	gsSet("RoundEndsAt", now + CC.ResultsTime)
	lastState = "Results"
	setPhase("Results", now + CC.ResultsTime)
	-- 2. snapshot, ranking, top 3, RoundEnd, RoundResults
	local ok, err = pcall(snapshot, reason)
	if not ok then
		warn("[Cycle] snapshot failed:", err)
	end
	-- 3. everyone back to the lobby state
	for _, ps in Registry.all() do
		ps.inLobby = true
		Registry.setAttr(ps, "InRound", false)
		Registry.setAttr(ps, "Out", false)
		Registry.setAttr(ps, "InLobby", true)
		Registry.placeAvatar(ps)
	end
end

local function onStatus(state: string, timeLeft: number)
	local now = Clock.now()
	if state ~= lastState then
		lastState = state
		gsSet("RoundState", state)
		if state == "Intermission" then
			setPhase("Intermission", now + timeLeft)
		end
	end
	if state == "Intermission" then
		local endsAt = now + timeLeft
		local gs = Sys.gameState
		local cur = gs and gs:GetAttribute("RoundEndsAt")
		if type(cur) ~= "number" or math.abs(cur - endsAt) > 0.5 then
			gsSet("RoundEndsAt", endsAt)
			gsSet("PhaseEndsAt", endsAt)
		end
	end
end

function Cycle.build()
	rounds = Rounds.new({
		intermission = CC.Intermission,
		roundTime = CC.RoundLength,
		resultsTime = CC.ResultsTime,
		minPlayers = 1,
		getCandidates = candidates,
		onStart = onStart,
		onTick = tick,
		onTimeout = function()
			return {}
		end,
		onEnd = onEnd,
		onStatus = onStatus,
	})
	currentPhase = "Intermission"
	lastState = ""
	roundStart = 0
	table.clear(entered)
	gsSet("RoundState", "Intermission")
	gsSet("CyclePhase", "Intermission")
	gsSet("RoundEndsAt", Clock.now() + CC.Intermission)
	gsSet("PhaseEndsAt", Clock.now() + CC.Intermission)
	gsSet("RoundStartedAt", 0)
	gsSet("RoundNumber", roundNumber)
end

function Cycle.step(dt: number)
	local r = rounds
	if r then
		r:Step(dt)
		if cycleBest ~= (Sys.gameState and Sys.gameState:GetAttribute("CycleBest")) then
			gsSet("CycleBest", cycleBest)
			gsSet("CycleBestName", cycleBestName)
		end
	end
end

-- Tests: start a round now (from Intermission or Results); every eligible lobby player enters.
function Cycle.forceStart()
	local r = rounds
	if not r or r.state == "Playing" then
		return
	end
	r.participants = {}
	r.elapsed = 0
	r.state = "Playing"
	local ok, err = pcall(onStart, candidates())
	if not ok then
		warn("[Cycle] forceStart failed:", err)
	end
end

-- Tests: end the running round now (reason "timeout" = Time).
function Cycle.forceEnd()
	local r = rounds
	if not r or r.state ~= "Playing" then
		return
	end
	r.elapsed = CC.RoundLength
	r:Step(0)
end

-- Tests: jump to ROUND time t (0..300; starts a round if none is running). Phase events fire on the next step.
function Cycle.setTime(t: number)
	local r = rounds
	if not r then
		return
	end
	if r.state ~= "Playing" then
		Cycle.forceStart()
	end
	if t < CC.RoundLength then
		r.elapsed = t
		roundStart = Clock.now() - t
		gsSet("RoundStartedAt", roundStart)
		gsSet("CycleStart", roundStart)
		gsSet("RoundEndsAt", roundStart + CC.RoundLength)
		if t < CC.RampageWarning then
			warned = false
		end
	else
		Cycle.forceEnd()
	end
end

function Cycle.cycleLeft(): number
	local r = rounds
	if r and r.state == "Playing" then
		return math.max(0, CC.RoundLength - r.elapsed)
	end
	return 0
end

function Cycle.lastPodium(): { number }
	return lastPodium
end

function Cycle.setPhaseListener(fn: ((Phase, number) -> ())?)
	onPhaseChange = fn
end

function Cycle.onLeave(_ps: PState) end

function Cycle.best(): (number, string)
	return cycleBest, cycleBestName
end

return Cycle
