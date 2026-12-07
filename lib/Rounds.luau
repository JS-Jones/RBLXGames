--!strict
--[[
	Lib.Rounds: a round state machine (Intermission → Playing → Results → Intermission)
	that can be tested headlessly. It never touches Players directly: you supply the callbacks.

	local rounds = Rounds.new({
		intermission = 15,            -- seconds
		roundTime = 180,              -- optional hard limit; on timeout onTimeout() picks the winners
		resultsTime = 6,
		minPlayers = 1,
		getCandidates = function() return Players:GetPlayers() end,
		onStart = function(participants) ... end,
		onTick = function(dt, elapsed) ... return nil end,  -- return a winners list (possibly empty) to end the round
		onTimeout = function() return {} end,               -- optional
		onEnd = function(winners, reason) ... end,          -- reason: "finished" | "timeout" | "error"
		onStatus = function(state, timeLeft) ... end,       -- optional, called every step
	})
	rounds:Run()                       -- live: steps on RunService.Heartbeat (doesn't yield)
	rounds:Simulate(600, 0.1)          -- tests: steps until one round has finished; returns winners, reason

	Errors in callbacks are caught: the round ends with reason "error" and returns to intermission,
	so a bug can never freeze the game.
]]

local RunService = game:GetService("RunService")

local Rounds = {}
Rounds.__index = Rounds

export type State = "Intermission" | "Playing" | "Results"

export type Config = {
	intermission: number,
	roundTime: number?,
	resultsTime: number,
	minPlayers: number?,
	getCandidates: () -> { any },
	onStart: ({ any }) -> (),
	onTick: (number, number) -> { any }?,
	onTimeout: (() -> { any })?,
	onEnd: ({ any }, string) -> (),
	onStatus: ((State, number) -> ())?,
}

export type Rounds = typeof(setmetatable(
	{} :: {
		cfg: Config,
		state: State,
		timer: number,
		elapsed: number,
		participants: { any },
		lastWinners: { any }?,
		lastReason: string?,
		roundsFinished: number,
		connection: RBXScriptConnection?,
	},
	Rounds
))

function Rounds.new(cfg: Config): Rounds
	return setmetatable({
		cfg = cfg,
		state = "Intermission" :: State,
		timer = cfg.intermission,
		elapsed = 0,
		participants = {},
		lastWinners = nil,
		lastReason = nil,
		roundsFinished = 0,
		connection = nil,
	}, Rounds)
end

local function finish(self: Rounds, winners: { any }, reason: string)
	self.state = "Results"
	self.timer = self.cfg.resultsTime
	self.lastWinners = winners
	self.lastReason = reason
	self.roundsFinished += 1
	local ok, err = pcall(self.cfg.onEnd, winners, reason)
	if not ok then
		warn("[Rounds] onEnd error:", err)
	end
end

function Rounds.Step(self: Rounds, dt: number)
	local cfg = self.cfg
	if self.state == "Intermission" then
		self.timer -= dt
		if self.timer <= 0 then
			local ok, candidates = pcall(cfg.getCandidates)
			if ok and #candidates >= (cfg.minPlayers or 1) then
				self.participants = candidates
				self.elapsed = 0
				self.state = "Playing"
				local started, err = pcall(cfg.onStart, candidates)
				if not started then
					warn("[Rounds] onStart error:", err)
					finish(self, {}, "error")
				end
			else
				self.timer = 1 -- check again shortly
			end
		end
	elseif self.state == "Playing" then
		self.elapsed += dt
		local ok, result = pcall(cfg.onTick, dt, self.elapsed)
		if not ok then
			warn("[Rounds] onTick error:", result)
			finish(self, {}, "error")
		elseif result ~= nil then
			finish(self, result, "finished")
		elseif cfg.roundTime and self.elapsed >= cfg.roundTime then
			local winners = {}
			if cfg.onTimeout then
				local tok, w = pcall(cfg.onTimeout)
				winners = if tok and type(w) == "table" then w else {}
			end
			finish(self, winners, "timeout")
		end
	else -- Results
		self.timer -= dt
		if self.timer <= 0 then
			self.state = "Intermission"
			self.timer = cfg.intermission
		end
	end
	if cfg.onStatus then
		pcall(cfg.onStatus, self.state, math.max(0, if self.state == "Playing" and cfg.roundTime then cfg.roundTime - self.elapsed else self.timer))
	end
end

function Rounds.Run(self: Rounds)
	if self.connection then
		return
	end
	self.connection = RunService.Heartbeat:Connect(function(dt)
		self:Step(dt)
	end)
end

function Rounds.Stop(self: Rounds)
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

function Rounds.Simulate(self: Rounds, maxSeconds: number, dt: number?): ({ any }?, string?)
	local step = dt or 0.1
	local target = self.roundsFinished + 1
	local t = 0
	while t < maxSeconds and self.roundsFinished < target do
		self:Step(step)
		t += step
	end
	if self.roundsFinished < target then
		return nil, "simulation-timeout"
	end
	return self.lastWinners, self.lastReason
end

return Rounds
