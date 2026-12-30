--!strict
--[[
	Game/Duel: one table's controller (gameplay-engineer). Seats, bots, the Sim, rematches and results.
	Game/init.luau owns the remotes and the loop; this module is driven by ctl:update(dt) and never yields.

	Duel.new(model, id, hooks) -> Ctl       hooks = { send(ctl, kind, payload), ownerOf(humanoid) -> occupant?,
	                                          record(occupant, won, vsBot), skillOf(occupant) -> number,
	                                          now() -> number }
	ctl:sit(side, occupant) -> boolean       a person takes a side (the Seat path and tests); false if refused
	ctl:stand(side, reason)                  "leave" | "gone" | "died" | "afk": frees the side; mid-match = forfeit
	ctl:fillBot(side)                        a bot sits in that side
	ctl:input(occupant, seq, x, z, hold)     validated already by Game; applies to the occupant's side
	ctl:action(occupant, "rematch" | "leave")
	ctl:sideOf(occupant) -> number           0 if not at this table
	ctl:update(dt)                           bot fill timer, rematch window, sim steps at a fixed 1/60
	ctl.sim, ctl.sides[1|2] = { kind = "player" | "bot", who (player or stand-in), name, bot?, body?, seq,
	                            rematch, tokens }

	Rules: two sides filled + phase waiting/over = a new match starts (countdown). One person alone for
	BotFillDelay = a bot sits opposite (skill = that person's saved botSkill). Match over: RematchWindow for both
	to press Rematch (a bot presses after BotRematchDelay); window out = people who didn't press stand up. A side
	that leaves mid-match forfeits (the other side wins, saved). No person left = the bot leaves too.
	Server events (DuelEvent, besides the Sim's): { type = "Seat", side, name, bot } | { type = "Empty", side }
	| { type = "Rematch", side } | { type = "Result", winner, names = { s1, s2 }, wins = { n?, n? }, bot }.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sim = require(ReplicatedStorage.Shared.Duel.Sim)
local Bot = require(ReplicatedStorage.Shared.Duel.Bot)
local BotBody = require(script.Parent.BotBody)

local Duel = {}
Duel.__index = Duel

export type Side = {
	kind: string,
	who: Instance?,
	name: string,
	bot: any?,
	body: Model?,
	skill: number,
	seq: number,
	rematch: boolean,
	tokens: number,
}

local botSeed = 0

function Duel.new(model: Model, id: number, hooks: any): any
	local self = setmetatable({}, Duel) :: any
	self.model = model
	self.id = id
	self.hooks = hooks
	self.sim = Sim.new(nil, id * 7919 + math.floor(os.clock() * 1000) % 100000)
	self.sides = {} :: { [number]: Side? }
	self.acc = 0
	self.alone = 0
	self.overT = 0
	self.botRematchT = 0
	self.lastWinner = 0
	model:SetAttribute("TableId", id)
	self:_attrs()
	return self
end

function Duel:_attrs()
	local m = self.model
	m:SetAttribute("Phase", self.sim.phase)
	m:SetAttribute("Score1", self.sim.score[1])
	m:SetAttribute("Score2", self.sim.score[2])
	for side = 1, 2 do
		local s = self.sides[side]
		m:SetAttribute("Name" .. side, if s then s.name else "")
		m:SetAttribute("Bot" .. side, s ~= nil and s.kind == "bot")
		m:SetAttribute("Rematch" .. side, s ~= nil and s.rematch)
	end
	m:SetAttribute("RematchLeft", if self.sim.phase == "over" then math.max(0, math.ceil(self.overT)) else 0)
end

function Duel:_event(e: any)
	self.hooks.send(self, "event", e)
end

function Duel:sideOf(who: Instance): number
	for side = 1, 2 do
		local s = self.sides[side]
		if s and s.who == who then
			return side
		end
	end
	return 0
end

function Duel:people(): number
	local n = 0
	for side = 1, 2 do
		local s = self.sides[side]
		if s and s.kind == "player" then
			n += 1
		end
	end
	return n
end

function Duel:active(): boolean
	local p = self.sim.phase
	return p == "countdown" or p == "play" or p == "point"
end

function Duel:_maybeStart()
	if self.sides[1] and self.sides[2] and not self:active() then
		for side = 1, 2 do
			local s = self.sides[side] :: Side
			s.rematch = false
			if s.bot then
				-- every match vs a bot uses the person's current skill (it moved after the last result)
				local o = self.sides[3 - side]
				if o and o.who then
					s.skill = self.hooks.skillOf(o.who)
					s.bot.p = Bot.params(s.skill)
				end
				Bot.reset(s.bot)
			end
		end
		Sim.start(self.sim)
		self:_flush()
	end
	self:_attrs()
end

function Duel:sit(side: number, who: Instance): boolean
	if side ~= 1 and side ~= 2 then
		return false
	end
	local cur = self.sides[side]
	if cur and cur.kind == "player" then
		return cur.who == who
	end
	if self:sideOf(who) ~= 0 then
		return false
	end
	if cur and cur.kind == "bot" then
		-- taking over from a bot: only between matches
		if self:active() then
			return false
		end
		self:_removeBot(side)
	end
	self.sides[side] = {
		kind = "player",
		who = who,
		name = if who:IsA("Player") then who.DisplayName else who.Name,
		skill = 0,
		seq = 0,
		rematch = false,
		tokens = Config.Net.InputBurst,
	}
	who:SetAttribute("DuelTable", self.id)
	who:SetAttribute("DuelSide", side)
	self.alone = 0
	self:_event({ type = "Seat", side = side, name = (self.sides[side] :: any).name, bot = false })
	self:_maybeStart()
	return true
end

function Duel:_removeBot(side: number)
	local s = self.sides[side]
	if s and s.kind == "bot" then
		if s.body then
			s.body:Destroy()
		end
		-- the seat keeps its SeatWeld (and a stale Occupant) when the body goes: clear it so people can sit
		local seat = self.model:FindFirstChild("Seat" .. side)
		local weld = seat and seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		self.sides[side] = nil
		self:_event({ type = "Empty", side = side })
	end
end

function Duel:fillBot(side: number)
	if self.sides[side] then
		return
	end
	local other = self.sides[3 - side]
	local skill = Config.Bot.StartSkill
	if other and other.who then
		skill = self.hooks.skillOf(other.who)
	end
	botSeed += 1
	local names = Config.Bot.Names
	local name = names[(botSeed + self.id) % #names + 1] .. Config.Bot.NameSuffix
	local s: Side = {
		kind = "bot",
		who = nil,
		name = name,
		bot = Bot.new(Bot.params(skill), botSeed * 31 + self.id),
		body = nil,
		skill = skill,
		seq = 0,
		rematch = false,
		tokens = 0,
	}
	self.sides[side] = s
	local seat = self.model:FindFirstChild("Seat" .. side)
	if seat and seat:IsA("Seat") then
		local ok, body = pcall(BotBody.spawn, seat, name, botSeed)
		if ok then
			s.body = body
		end
	end
	self:_event({ type = "Seat", side = side, name = name, bot = true })
	self:_maybeStart()
end

function Duel:_results(winner: number)
	local names = { "", "" }
	local wins: { any } = { false, false }
	local vsBot = false
	for side = 1, 2 do
		local s = self.sides[side]
		names[side] = if s then s.name else ""
		if s and s.kind == "bot" then
			vsBot = true
		end
	end
	for side = 1, 2 do
		local s = self.sides[side]
		if s and s.kind == "player" and s.who then
			local o = self.sides[3 - side]
			local opponentBot = o ~= nil and o.kind == "bot"
			self.hooks.record(s.who, winner == side, opponentBot)
			wins[side] = s.who:GetAttribute("Wins") or 0
		end
	end
	self.lastWinner = winner
	self.overT = Config.Match.RematchWindow
	self.botRematchT = Config.Match.BotRematchDelay
	self:_event({ type = "Result", winner = winner, names = names, wins = wins, bot = vsBot })
end

function Duel:stand(side: number, reason: string)
	local s = self.sides[side]
	if not s then
		return
	end
	if s.kind == "bot" then
		if self:active() then
			Sim.forfeit(self.sim, side)
			self:_flush()
		end
		self:_removeBot(side)
		self:_attrs()
		return
	end
	if self:active() then
		Sim.forfeit(self.sim, side)
		self:_flush() -- MatchOver -> results while the leaver is still listed (their loss is saved)
	end
	self.sides[side] = nil
	if s.who then
		s.who:SetAttribute("DuelTable", 0)
		s.who:SetAttribute("DuelSide", 0)
		self.hooks.unseat(self, side, s.who, reason)
	end
	self:_event({ type = "Empty", side = side, reason = reason })
	-- nobody real left: the bot goes too, the table is free
	local other = self.sides[3 - side]
	if other and other.kind == "bot" then
		self:_removeBot(3 - side)
	end
	if not self.sides[1] and not self.sides[2] then
		Sim.stop(self.sim)
	end
	self.alone = 0
	self:_attrs()
end

function Duel:input(who: Instance, seq: number, x: number, z: number, hold: boolean)
	local side = self:sideOf(who)
	local s = self.sides[side]
	if not s then
		return
	end
	if seq > s.seq then
		s.seq = seq
	end
	Sim.setInput(self.sim, side, x, z, hold)
end

function Duel:action(who: Instance, action: string)
	local side = self:sideOf(who)
	local s = self.sides[side]
	if not s then
		return
	end
	if action == "leave" then
		self:stand(side, "leave")
	elseif action == "rematch" and self.sim.phase == "over" and not s.rematch then
		s.rematch = true
		self:_event({ type = "Rematch", side = side })
		self:_checkRematch()
	end
	self:_attrs()
end

function Duel:_checkRematch()
	local a, b = self.sides[1], self.sides[2]
	if a and b and a.rematch and b.rematch then
		self:_maybeStart()
	end
end

-- drain the Sim's events: send them, and handle the match ending
function Duel:_flush()
	local evs = Sim.takeEvents(self.sim)
	for _, e in evs do
		self:_event(e)
		if e.type == "MatchOver" then
			self:_results(e.side)
		end
	end
	if #evs > 0 then
		self:_attrs()
	end
end

function Duel:update(dt: number)
	local sim = self.sim
	local step = sim.cfg.Duel.Step
	-- one person alone: a bot fills in
	local a, b = self.sides[1], self.sides[2]
	if (a == nil) ~= (b == nil) and self:people() == 1 then
		self.alone += dt
		if self.alone >= Config.Match.BotFillDelay then
			self.alone = 0
			self:fillBot(if a then 2 else 1)
		end
	else
		self.alone = 0
	end
	-- match over: rematch window
	if sim.phase == "over" then
		local before = math.ceil(self.overT)
		self.overT -= dt
		for side = 1, 2 do
			local s = self.sides[side]
			if s and s.kind == "bot" and not s.rematch then
				self.botRematchT -= dt
				if self.botRematchT <= 0 then
					s.rematch = true
					self:_event({ type = "Rematch", side = side })
					self:_checkRematch()
				end
			end
		end
		if sim.phase == "over" and self.overT <= 0 then
			for side = 1, 2 do
				local s = self.sides[side]
				if s and s.kind == "player" and not s.rematch then
					self:stand(side, "afk")
				end
			end
			-- whoever pressed stays; a lone person gets a bot after BotFillDelay
			self.overT = Config.Match.RematchWindow
			for side = 1, 2 do
				local s = self.sides[side]
				if s then
					s.rematch = false
				end
			end
			if sim.phase == "over" then
				Sim.stop(sim)
			end
			self:_attrs()
		elseif math.ceil(self.overT) ~= before then
			self:_attrs()
		end
	end
	-- the sim, at a fixed step (bots think every step, like a player's input stream)
	self.acc = math.min(self.acc + dt, step * 10)
	while self.acc >= step do
		self.acc -= step
		for side = 1, 2 do
			local s = self.sides[side]
			if s and s.kind == "bot" and s.bot then
				local x, z, hold = Bot.think(s.bot, sim, side)
				Sim.setInput(sim, side, x, z, hold)
			end
		end
		local phase = sim.phase
		Sim.step(sim)
		if #sim.events > 0 or sim.phase ~= phase then
			self:_flush()
			self:_attrs()
		end
	end
end

function Duel:snapshot(): any
	return Sim.snapshot(self.sim)
end

return Duel
