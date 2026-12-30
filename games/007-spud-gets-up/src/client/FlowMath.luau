--!strict
--[[
	FlowMath: the client's game-flow rules as pure functions (ui-engineer). No services, no Roblox types: tests run it
	offline on the Luau CLI (tests/30_client_offline.py) and on a server (tests/13).

	FlowMath.phase(serverPhase?, frozen, liveCakes): string
	    The client phase. The sim's own flags win (decision 9: the turn and the summit are sim rules, no message):
	    frozen 1 = "Turn", frozen 2 = "Summit". "Loading" and "Planting" come from the server. A server still saying
	    "Turn" after our sim thawed = "Climb". With no server (stub), live cakes = "Prologue", else "Climb".
	FlowMath.height(chairY, restHeight): number     whole metres of the chair's base above the kitchen floor (>= 0)
	FlowMath.introLine(t, lines): number?           which intro line shows at t seconds (nil = the card is done)
	FlowMath.IntroLineTime                          seconds per line (3 lines = 12 s, under the 15 s cap)
	FlowMath.hint(s): string?                       the just-in-time hint key (Content.Hints) for the prologue
	    s = { phase, eaten (cakes eaten), sinceEat (s since the last cake), aimed (moved the aim yet), seen = set,
	          gen }  -- gdd 5 and 12: cake 1 aim then drag, cake 2 HOLD, cake 3 hook, cake 4 fling after 10 s
	FlowMath.stuckNew(): Stuck; FlowMath.stuckSample(st, t, x, y, active); FlowMath.stuck(st, minMove?, window?): boolean
	    WIGGLE's client check (the server keeps its own record): over the last `window` seconds of time with input
	    changes, the chair moved less than `minMove` studs from where that window began
	FlowMath.Wiggle = { Move = 1.5, Window = 90 }    defaults (Config.Wiggle wins when it exists)
	FlowMath.timeText(steps, stepRate): string      "m:ss.ss" or "h:mm:ss.ss"
]]

local FlowMath = {}

FlowMath.IntroLineTime = 4
FlowMath.Wiggle = { Move = 1.5, Window = 90 }
FlowMath.FlingAfter = 10

function FlowMath.phase(serverPhase: string?, frozen: number, liveCakes: number): string
	if frozen == 1 then
		return "Turn"
	elseif frozen == 2 then
		return "Summit"
	end
	if serverPhase == "Loading" or serverPhase == "Planting" then
		return serverPhase
	end
	if serverPhase == "Turn" then
		return "Climb"
	end
	if serverPhase == "Prologue" or serverPhase == "Climb" or serverPhase == "Summit" then
		if serverPhase == "Prologue" and liveCakes == 0 then
			return "Climb"
		end
		return serverPhase
	end
	return if liveCakes > 0 then "Prologue" else "Climb"
end

function FlowMath.height(chairY: number, restHeight: number): number
	local h = chairY - restHeight
	if h ~= h then
		return 0
	end
	return math.max(0, math.floor(h + 0.5))
end

function FlowMath.introLine(t: number, lines: { string }): number?
	if t < 0 then
		return 1
	end
	local i = math.floor(t / FlowMath.IntroLineTime) + 1
	if i > #lines then
		return nil
	end
	return i
end

function FlowMath.hint(s: { [string]: any }): string?
	if s.phase ~= "Prologue" then
		return nil
	end
	local seen = s.seen or {}
	local key: string? = nil
	local eaten = s.eaten or 0
	if (s.gen or 0) > 0 or eaten == 0 then
		key = if not s.aimed then "Aim" else "Drag"
	elseif eaten == 1 then
		key = "Hold"
	elseif eaten == 2 then
		key = "Hook"
	elseif eaten == 3 then
		key = if (s.sinceEat or 0) >= FlowMath.FlingAfter then "Fling" else nil
	end
	if key and seen[key] then
		return nil
	end
	return key
end

export type Stuck = { samples: { { number } }, lastT: number }

function FlowMath.stuckNew(): Stuck
	return { samples = {}, lastT = -math.huge }
end

-- one sample per half second of play with input changes (the "active" time)
function FlowMath.stuckSample(st: Stuck, t: number, x: number, y: number, active: boolean)
	if not active or t - st.lastT < 0.5 then
		return
	end
	st.lastT = t
	table.insert(st.samples, { t, x, y })
	if #st.samples > 400 then
		table.remove(st.samples, 1)
	end
end

function FlowMath.stuck(st: Stuck, minMove: number?, window: number?): boolean
	local move = minMove or FlowMath.Wiggle.Move
	local need = math.floor((window or FlowMath.Wiggle.Window) / 0.5)
	local n = #st.samples
	if n < need then
		return false
	end
	local first = st.samples[n - need + 1]
	for i = n - need + 1, n do
		local s = st.samples[i]
		if (s[2] - first[2]) ^ 2 + (s[3] - first[3]) ^ 2 >= move * move then
			return false
		end
	end
	return true
end

function FlowMath.stuckReset(st: Stuck)
	table.clear(st.samples)
	st.lastT = -math.huge
end

function FlowMath.timeText(steps: number, stepRate: number): string
	local s = math.max(0, steps) / stepRate
	local h = math.floor(s / 3600)
	local m = math.floor((s - h * 3600) / 60)
	local sec = s - h * 3600 - m * 60
	if h > 0 then
		return string.format("%d:%02d:%05.2f", h, m, sec)
	end
	return string.format("%d:%05.2f", m, sec)
end

return FlowMath
