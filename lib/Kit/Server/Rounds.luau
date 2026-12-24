--!strict
--[[
	Kit.Server.Rounds: Lobby -> Countdown -> Playing -> Results -> Lobby, on Lib.Rounds (whose "Intermission" is the
	kit's Lobby + Countdown). Never yields; an error in a round ends it with reason "error" and returns to the lobby.

	Rounds.Start(settings, callbacks)
		settings = { lobby = 20 (s, includes the countdown), countdown = 5, roundTime = 300, results = 10,
		             minPlayers = 1, entry = "auto" | "queue", earlyEnd = "allOut" | "lastStanding" | "none",
		             lateJoin = true, lateJoinUntil = roundTime / 2 (s into the round) }
		callbacks = { onStart(handles), onEnter(h, late), onEnd(reason, handles), isOut(h) -> boolean }
		  entry "auto": every loaded player is queued by default (the Enter/SitOut actions toggle it);
		  entry "queue": players must Enter (action, EntryPad prompt) to be in the next round.
		  End reasons: "timeout" | "allOut" | "lastStanding" | "empty" | "forced" | "error".
	Rounds.Step(dt)                     one step (Kit.Server steps it on Heartbeat, or Kit.Server.Test.step)
	Rounds.phase(): Phase  Rounds.timeLeft(): number  Rounds.number(): number  Rounds.elapsed(): number
	Rounds.isPlaying(): boolean         Rounds.inRound(h): boolean (entered this round, still present, Playing)
	Rounds.wasEntered(h): boolean       entered this round (by UserId, survives leave + rejoin)
	Rounds.entered(): { Handle }        present handles entered this round
	Rounds.enter(h): (boolean, string?) queue for the next round, or (late) join / resume the running one
	Rounds.setQueued(h, on)             Rounds.checkEarlyEnd()   Rounds.endNow(reason?)   Rounds.reset()
	Rounds.shorten(seconds): boolean    (K4) cut the running Lobby to `seconds` left (e.g. the countdown when every
	                                    queued player is ready); never lengthens it; false outside the Lobby
	Rounds.finished(): number           rounds completed so far
	Replicates workspace attributes KitPhase, KitTimeLeft (whole seconds), KitPhaseEndsAt (server time),
	KitRound, KitWaiting (not enough players); player attributes KitInRound, KitQueued.
]]
local LibRounds = require(script.Parent.Parent.Parent.Rounds)
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Clock = require(script.Parent.Clock)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Rounds = {}

export type Settings = {
	lobby: number?,
	countdown: number?,
	roundTime: number?,
	results: number?,
	minPlayers: number?,
	entry: string?,
	earlyEnd: string?,
	lateJoin: boolean?,
	lateJoinUntil: number?,
}
export type Callbacks = {
	onStart: ({ Handle }) -> (),
	onEnter: (Handle, boolean) -> (),
	onEnd: (string, { Handle }) -> (),
	isOut: (Handle) -> boolean,
}

local A = Protocol.Attr
local S: Settings = {}
local cb: Callbacks? = nil
local machine: LibRounds.Rounds? = nil
local phase: string = ""
local timeLeft = 0
local roundNo = 0
local entered: { [number]: boolean } = {}
local startCount = 0
local pendingEnd: string? = nil
local endReason: string? = nil

local function setWorld(key: string, value: any)
	if workspace:GetAttribute(key) ~= value then
		workspace:SetAttribute(key, value)
	end
end

local function queued(h: Handle): boolean
	local q = h.attrs[A.Queued]
	if q == nil then
		return S.entry ~= "queue"
	end
	return q == true
end

local function candidates(): { Handle }
	local list = {}
	for _, h in Handles.all() do
		if Store.isLoaded(h) and queued(h) then
			table.insert(list, h)
		end
	end
	return list
end

function Rounds.entered(): { Handle }
	local list = {}
	for id in entered do
		local h = Handles.get(id)
		if h and h.present then
			table.insert(list, h)
		end
	end
	table.sort(list, function(a, b)
		return a.joinOrder < b.joinOrder
	end)
	return list
end

local function earlyEndReason(): string?
	local c = cb
	if not c then
		return nil
	end
	local present = Rounds.entered()
	if #present == 0 then
		return "empty"
	end
	local rule = S.earlyEnd or "allOut"
	if rule == "none" then
		return nil
	end
	local alive = 0
	for _, h in present do
		if not c.isOut(h) then
			alive += 1
		end
	end
	if alive == 0 then
		return "allOut"
	end
	if rule == "lastStanding" and startCount >= 2 and alive <= 1 then
		return "lastStanding"
	end
	return nil
end

local function markIn(h: Handle, on: boolean)
	Handles.setAttr(h, A.InRound, on)
end

local function setPhase(p: string, left: number)
	timeLeft = left
	local old = phase
	if p ~= old then
		phase = p
		setWorld(A.Phase, p)
		setWorld(A.PhaseEndsAt, Clock.now() + left)
		Hooks.fire("Phase", p, old)
	else
		local ends = workspace:GetAttribute(A.PhaseEndsAt)
		local want = Clock.now() + left
		if type(ends) ~= "number" or math.abs(ends - want) > 0.5 then
			setWorld(A.PhaseEndsAt, want)
		end
	end
	setWorld(A.TimeLeft, math.max(0, math.ceil(left - 1e-6)))
end

local function build()
	local lobby = S.lobby or 20
	machine = LibRounds.new({
		intermission = lobby,
		roundTime = S.roundTime or 300,
		resultsTime = S.results or 10,
		minPlayers = S.minPlayers or 1,
		getCandidates = candidates,
		onStart = function(list: { any })
			roundNo += 1
			table.clear(entered)
			pendingEnd = nil
			endReason = nil
			startCount = #list
			setWorld(A.Round, roundNo)
			for _, h in list do
				entered[h.id] = true
				markIn(h, true)
			end
			local c = cb
			if c then
				c.onStart(list)
			end
			Hooks.fire("RoundStart", list)
		end,
		onTick = function(dt: number, elapsed: number): { any }?
			Hooks.fire("RoundTick", dt, elapsed)
			local why = pendingEnd or earlyEndReason()
			if why then
				endReason = why
				return {}
			end
			return nil
		end,
		onTimeout = function(): { any }
			endReason = "timeout"
			return {}
		end,
		onEnd = function(_winners: { any }, reason: string)
			local why = if reason == "error" then "error" else (endReason or reason)
			pendingEnd = nil
			local list = Rounds.entered()
			local c = cb
			if c then
				local ok, err = pcall(c.onEnd, why, list)
				if not ok then
					warn("[Kit.Rounds] onEnd error: " .. tostring(err))
				end
			end
			for _, h in Handles.all() do
				markIn(h, false)
			end
		end,
		onStatus = function(state: string, left: number)
			if state == "Playing" then
				setPhase("Playing", left)
				setWorld(A.Waiting, false)
			elseif state == "Results" then
				setPhase("Results", left)
				setWorld(A.Waiting, false)
			else
				local enough = #candidates() >= (S.minPlayers or 1)
				setWorld(A.Waiting, not enough)
				if enough and left <= (S.countdown or 5) then
					setPhase("Countdown", left)
				else
					setPhase("Lobby", if enough then left else 0)
				end
			end
		end,
	})
end

local roundsStarted = false

function Rounds.Start(settings: Settings, callbacks: Callbacks)
	roundsStarted = true
	S = settings
	cb = callbacks
	build()
	Hooks.on("Out", function()
		Rounds.checkEarlyEnd()
	end)
	setPhase("Lobby", S.lobby or 20)
	setWorld(A.Round, roundNo)
end

function Rounds.Step(dt: number)
	local m = machine
	if m then
		m:Step(dt)
	end
end

function Rounds.phase(): string
	return phase
end

function Rounds.timeLeft(): number
	return timeLeft
end

function Rounds.number(): number
	return roundNo
end

function Rounds.elapsed(): number
	local m = machine
	return if m and m.state == "Playing" then m.elapsed else 0
end

function Rounds.finished(): number
	local m = machine
	return if m then m.roundsFinished else 0
end

function Rounds.isPlaying(): boolean
	local m = machine
	return m ~= nil and m.state == "Playing"
end

function Rounds.wasEntered(h: Handle): boolean
	return entered[h.id] == true
end

function Rounds.inRound(h: Handle): boolean
	return Rounds.isPlaying() and entered[h.id] == true and h.present
end

function Rounds.setQueued(h: Handle, on: boolean)
	Handles.setAttr(h, A.Queued, on)
end

function Rounds.enter(h: Handle): (boolean, string?)
	if not h.present then
		return false, "bad"
	end
	Rounds.setQueued(h, true)
	if not Rounds.isPlaying() then
		return true, nil
	end
	if entered[h.id] then
		markIn(h, true)
		local c = cb
		if c then
			c.onEnter(h, true)
		end
		Hooks.fire("Enter", h, true)
		return true, nil
	end
	local until_ = S.lateJoinUntil or ((S.roundTime or 300) / 2)
	if S.lateJoin == false or Rounds.elapsed() > until_ then
		return true, "next"
	end
	entered[h.id] = true
	markIn(h, true)
	local c = cb
	if c then
		c.onEnter(h, true)
	end
	Hooks.fire("Enter", h, true)
	return true, nil
end

function Rounds.checkEarlyEnd()
	if Rounds.isPlaying() and not pendingEnd then
		pendingEnd = earlyEndReason()
	end
end

function Rounds.endNow(reason: string?)
	if Rounds.isPlaying() then
		pendingEnd = reason or "forced"
	end
end

function Rounds.shorten(seconds: number): boolean
	local m = machine
	if not m or m.state ~= "Intermission" or type(seconds) ~= "number" or seconds ~= seconds then
		return false
	end
	local s = math.max(0, seconds)
	if m.timer <= s then
		return false
	end
	m.timer = s
	return true
end

function Rounds.reset()
	if not roundsStarted then
		return -- K7: rounds = false never started the loop
	end
	table.clear(entered)
	pendingEnd = nil
	endReason = nil
	startCount = 0
	build()
	phase = ""
	setPhase("Lobby", S.lobby or 20)
end

return Rounds
