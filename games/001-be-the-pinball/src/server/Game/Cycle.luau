--!strict
-- Cycle: the 308 s Haunt Cycle (GDD 12.1-12.3; design/contract.md 5.3), built on lib/Rounds:
-- roundTime 300 (Calm, Surge, Rising, Rampage), resultsTime 8 (Medals + Podium), intermission 0, minPlayers 0.
-- Stepped from Game.Step (never Rounds:Run). An error ends the cycle with reason "error"; a new Calm follows.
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
export type Phase = "Calm" | "Surge" | "Rising" | "Rampage" | "Podium"

local rounds: Rounds.Rounds? = nil
local currentPhase: Phase = "Calm"
local warned = false
local cycleStart = 0
local cycleBest = 0
local cycleBestName = ""
local baseDensity: number? = nil
local onPhaseChange: ((Phase, number) -> ())? = nil -- tests: records the phase log

local function phaseAt(t: number): (Phase, number)
	if t < CC.SurgeStart then
		return "Calm", CC.SurgeStart
	elseif t < CC.SurgeEnd then
		return "Surge", CC.SurgeEnd
	elseif t < CC.RampageStart then
		return "Rising", CC.RampageStart
	elseif t < CC.SnapshotAt then
		return "Rampage", CC.SnapshotAt
	end
	return "Podium", CC.PodiumEnd
end

function Cycle.time(): number
	local r = rounds
	if not r then
		return 0
	end
	if r.state == "Playing" then
		return r.elapsed
	elseif r.state == "Results" then
		return CC.SnapshotAt + (CC.PodiumEnd - CC.SnapshotAt) - math.max(0, r.timer)
	end
	return CC.PodiumEnd
end

function Cycle.phase(): Phase
	return currentPhase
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

-- Medals for the points this player has in the current cycle (paid at once; game-1 runs wait until game 2).
function Cycle.onPoints(ps: PState, newTotal: number)
	if ps.attrs.Game1 == true then
		return
	end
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

-- Every point (and crown steal) goes here. Points scored during the Podium count toward the next cycle.
function Cycle.addPoints(ps: PState, delta: number)
	if currentPhase == "Podium" then
		ps.cycleCarry = math.max(0, ps.cycleCarry + delta)
		return
	end
	ps.cyclePoints = math.max(0, ps.cyclePoints + delta)
	Registry.setAttr(ps, "CyclePoints", ps.cyclePoints)
	if delta > 0 then
		Cycle.onPoints(ps, ps.cyclePoints)
	end
	if ps.cyclePoints > cycleBest then
		cycleBest = ps.cyclePoints
		cycleBestName = ps.name
	end
end

local function setPhase(p: Phase, endsAtT: number)
	local prev = currentPhase
	if p == prev then
		return
	end
	currentPhase = p
	local endsAt = cycleStart + endsAtT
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
		Net.broadcastNotGame1("RampageStart", {})
		Sys.Rex.setRampage(true)
		Sys.Potions.setRampageFlasks(true)
	elseif prev == "Rampage" then
		Net.broadcastNotGame1("RampageEnd", {})
		Sys.Rex.setRampage(false)
		Sys.Potions.setRampageFlasks(false)
	end
end

local lastPodium: { number } = {}

-- t = 300: the snapshot, the cycle summary and the Podium (2+ non-AFK players).
local function snapshot()
	local all = Registry.all()
	local nonAfk = Registry.nonAfkCount()
	local solo = nonAfk < CC.PodiumMinPlayers
	local ranked = {}
	for _, ps in all do
		if not ps.afk and ps.attrs.Game1 ~= true and ps.cyclePoints >= CC.PodiumMinPoints then
			table.insert(ranked, ps)
		end
	end
	table.sort(ranked, function(a, b)
		return a.cyclePoints > b.cyclePoints
	end)
	local top = {}
	if not solo then
		for i = 1, math.min(3, #ranked) do
			top[i] = ranked[i]
		end
	end
	local payload = {}
	lastPodium = {}
	for i, ps in top do
		local f = CC.PodiumFossils[i]
		Sys.Economy.credit(ps, f, "Podium")
		ps.data.stats.podiums[i] = (ps.data.stats.podiums[i] or 0) + 1
		table.insert(payload, { userId = ps.id, name = ps.name, points = ps.cyclePoints, fossils = f })
		table.insert(lastPodium, ps.id)
	end
	for _, ps in all do
		Net.send(ps, "CycleEnd", {
			myPoints = ps.cyclePoints,
			myMedal = ps.medal,
			cycleBest = cycleBest,
			cycleBestName = cycleBestName,
			solo = solo,
		})
	end
	if #top > 0 then
		Net.broadcastNotGame1("Podium", { top3 = payload })
		if Sys.Podium then
			Sys.Podium.show(top)
		end
	end
end

local function startCycle()
	cycleStart = Clock.now()
	warned = false
	cycleBest = 0
	cycleBestName = ""
	for _, ps in Registry.all() do
		ps.cyclePoints = 0
		ps.medal = 0
		Registry.setAttr(ps, "Medal", 0)
		local carry = ps.cycleCarry
		ps.cycleCarry = 0
		Registry.setAttr(ps, "CyclePoints", 0)
		if carry > 0 then
			Cycle.addPoints(ps, carry)
		end
	end
	gsSet("CycleStart", cycleStart)
	gsSet("CycleBest", 0)
	gsSet("CycleBestName", "")
	currentPhase = "Podium" -- forces the Calm transition events
	setPhase("Calm", CC.SurgeStart)
end

local function tick(_dt: number, elapsed: number): { any }?
	local p, ends = phaseAt(elapsed)
	setPhase(p, ends)
	if not warned and elapsed >= CC.RampageWarning then
		warned = true
		Net.broadcastNotGame1("RampageWarning", {})
	end
	return nil
end

local function onEnd(_winners: { any }, reason: string)
	if currentPhase == "Rampage" or currentPhase == "Surge" then
		-- leave the special phases cleanly
		setPhase("Rising", CC.RampageStart)
	end
	setPhase("Podium", CC.PodiumEnd)
	if reason ~= "error" then
		snapshot()
	end
end

function Cycle.build()
	rounds = Rounds.new({
		intermission = 0,
		roundTime = CC.SnapshotAt,
		resultsTime = CC.PodiumEnd - CC.SnapshotAt,
		minPlayers = 0,
		getCandidates = function()
			return {}
		end,
		onStart = function()
			startCycle()
		end,
		onTick = tick,
		onTimeout = function()
			return {}
		end,
		onEnd = onEnd,
	})
	currentPhase = "Calm"
	-- Start the first cycle now (intermission 0), so points scored before the first tick count.
	local r = rounds :: Rounds.Rounds
	r:Step(0)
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

-- Tests: jump to cycle time t (0..308). Phase events fire on the next step.
function Cycle.setTime(t: number)
	local r = rounds
	if not r then
		return
	end
	if r.state == "Intermission" then
		r:Step(0.001)
	end
	if t < CC.SnapshotAt then
		r.state = "Playing"
		r.elapsed = t
		cycleStart = Clock.now() - t
		gsSet("CycleStart", cycleStart)
		if t < CC.RampageWarning then
			warned = false
		end
	else
		if r.state == "Playing" then
			r.elapsed = CC.SnapshotAt
			r:Step(0)
		end
		r.timer = CC.PodiumEnd - t
	end
end

function Cycle.cycleLeft(): number
	return math.max(0, CC.SnapshotAt - Cycle.time())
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
