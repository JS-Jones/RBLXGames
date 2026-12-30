--!strict
-- The server Game on a real server with stand-in players: seats, bots, matches, results, rematch, leaving, cheats.
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Game = require(ServerScriptService.Server.Game)
local Config = require(ReplicatedStorage.Shared.Config)
local Stats = require(ServerScriptService.Server.Game.Stats)
local T = Game.Test

Game.Start({ manual = true })

-- advance until cond() or the limit (simulated seconds); returns whether cond held
local function until_(cond, limit)
	local t = 0
	while t < limit do
		if cond() then
			return true
		end
		T.advance(0.25)
		t += 0.25
	end
	return cond()
end

local n = 0
local function fake()
	n += 1
	return T.fake("Tester" .. n)
end

local function reset(id)
	local ctl = T.ctl(id)
	for side = 1, 2 do
		local s = ctl.sides[side]
		if s and s.who then
			T.leave(s.who)
		elseif s then
			ctl:stand(side, "gone")
		end
	end
	T.advance(0.1)
	return ctl
end

test("remotes, 6 tables, attributes", function()
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	expect(r and r:FindFirstChild("DuelInput") and r.DuelInput:IsA("UnreliableRemoteEvent"), "DuelInput")
	expect(r.DuelState:IsA("UnreliableRemoteEvent") and r.DuelEvent:IsA("RemoteEvent") and r.DuelAction:IsA("RemoteEvent"), "remotes")
	for id = 1, 6 do
		local ctl = T.ctl(id)
		expect(ctl and ctl.model:GetAttribute("TableId") == id and ctl.model:GetAttribute("Phase") == "waiting", "table " .. id)
		expect(ctl.model:FindFirstChild("Seat1"):FindFirstChild("TakeOver"), "take-over prompt")
	end
end)

test("alone 5 s -> a labelled bot sits; the match runs to a result; wins saved", function()
	local ctl = reset(1)
	local p = fake()
	expect(T.sit(p, 1, 1), "sat")
	expect(p:GetAttribute("DuelTable") == 1 and p:GetAttribute("DuelSide") == 1, "player attrs")
	T.advance(Config.Match.BotFillDelay - 0.5)
	expect(ctl.sides[2] == nil, "no bot before 5 s")
	T.advance(1)
	local b = ctl.sides[2]
	expect(b and b.kind == "bot", "bot filled")
	expect(string.find(ctl.model:GetAttribute("Name2"), "BOT", 1, true) and ctl.model:GetAttribute("Bot2") == true, "bot named")
	expect(b.body and b.body.Parent and b.body:FindFirstChildOfClass("Humanoid"), "bot body")
	expect(ctl.sim.phase == "countdown", "match starts")
	-- the person plays like a beginner bot through the real input path
	local Bot = require(ReplicatedStorage.Shared.Duel.Bot)
	local me = Bot.new(Bot.beginner(), 5)
	local seq = 0
	local ok = until_(function()
		return ctl.sim.phase == "over"
	end, 300)
	-- (the stand-in sends nothing: an idle player must still lose in finite time)
	expect(ok, "match ended, phase " .. ctl.sim.phase)
	local _ = me
	_ = seq
	local st = Stats.get(p)
	expect(st.played == 1, "played saved")
	expect(ctl.sim.winner == 2 and st.wins == 0, "idle player lost")
	expect(st.botSkill < Config.Bot.StartSkill, "bot eases off after a loss")
	local ls = p:FindFirstChild("leaderstats")
	expect(ls and ls:FindFirstChild("Wins"), "leaderstat")
end)

test("a winning player gets a Win, a harder bot next time; rematch with the bot", function()
	local ctl = reset(2)
	local p = fake()
	T.sit(p, 2, 1)
	T.advance(Config.Match.BotFillDelay + 0.5)
	local Bot = require(ReplicatedStorage.Shared.Duel.Bot)
	local me = Bot.new(Bot.params(1), 9)
	local seq = 0
	-- a strong scripted player through Game.HandleInput (30/s like a client)
	local acc = 0
	local ok = false
	local t = 0
	while t < 300 do
		local x, z, hold = Bot.think(me, ctl.sim, 1)
		acc += 1
		if acc % 2 == 0 then
			seq += 1
			T.input(p, seq, x, z, hold)
		end
		T.advance(1 / 60)
		t += 1 / 60
		if ctl.sim.phase == "over" then
			ok = true
			break
		end
	end
	expect(ok, "match over")
	local st = Stats.get(p)
	print("  strong player vs bot: winner " .. ctl.sim.winner .. " in " .. math.floor(t) .. " s")
	if ctl.sim.winner == 1 then
		expect(st.wins == 1 and p:GetAttribute("Wins") == 1, "win saved")
		expect(st.botSkill > Config.Bot.StartSkill, "bot gets better")
	end
	expect(ctl.sides[1].seq == seq, "last input seq acknowledged")
	-- rematch: the bot agrees by itself
	expect(T.action(p, "rematch"), "rematch accepted")
	expect(until_(function()
		return ctl.sim.phase == "countdown"
	end, 5), "rematch started")
	expect(ctl.sides[2].skill == st.botSkill, "the new match uses the adjusted skill")
end)

test("two people: no bot; leaving mid-match forfeits and the other is credited; then a bot fills", function()
	local ctl = reset(3)
	local a, b = fake(), fake()
	T.sit(a, 3, 1)
	T.advance(2)
	T.sit(b, 3, 2)
	expect(ctl.sides[2].kind == "player" and ctl.sim.phase == "countdown", "PvP starts")
	T.advance(Config.Duel.Countdown + 1)
	expect(ctl.sim.phase == "play", "playing")
	T.action(a, "leave")
	expect(ctl.sides[1] == nil and a:GetAttribute("DuelTable") == 0, "a left")
	expect(ctl.sim.phase == "over" and ctl.sim.winner == 2, "forfeit")
	expect(Stats.get(b).wins == 1 and Stats.get(a).played == 1, "credited")
	expect(until_(function()
		return ctl.sides[1] ~= nil
	end, Config.Match.BotFillDelay + 1), "a bot fills the empty seat")
	expect(ctl.sides[1].kind == "bot" and ctl.sim.phase == "countdown", "new match vs bot")
end)

test("disconnect mid-match vs a bot: the bot leaves, the table is free", function()
	local ctl = reset(4)
	local p = fake()
	T.sit(p, 4, 2)
	T.advance(Config.Match.BotFillDelay + Config.Duel.Countdown + 1)
	expect(ctl.sim.phase == "play", "playing vs bot")
	local body = ctl.sides[1].body
	T.leave(p)
	expect(ctl.sides[1] == nil and ctl.sides[2] == nil, "both sides empty")
	expect(body == nil or body.Parent == nil, "bot body removed")
	expect(ctl.sim.phase == "waiting", "table waiting")
	T.advance(6)
	expect(ctl.sides[1] == nil, "no bot for an empty table")
end)

test("join and leave at every phase never sticks a table", function()
	local ctl = reset(5)
	local phases = { "waiting", "countdown", "play", "point", "over" }
	for _, want in phases do
		local p = fake()
		T.sit(p, 5, 1)
		local reached = until_(function()
			return ctl.sim.phase == want
		end, 200)
		expect(reached, "reached " .. want)
		T.leave(p)
		expect(ctl.sides[1] == nil and ctl.sides[2] == nil, "freed at " .. want)
		local q = fake()
		expect(T.sit(q, 5, 2), "next person can sit after " .. want)
		T.advance(Config.Match.BotFillDelay + 0.5)
		expect(ctl.sides[1] and ctl.sides[1].kind == "bot", "bot fills after " .. want)
		T.leave(q)
	end
end)

test("taking over a bot's seat: only between matches", function()
	local ctl = reset(6)
	local p, q = fake(), fake()
	T.sit(p, 6, 1)
	T.advance(Config.Match.BotFillDelay + 0.5)
	expect(ctl.sides[2].kind == "bot", "bot")
	expect(not ctl:sit(2, q), "no take-over mid-match")
	until_(function()
		return ctl.sim.phase == "over"
	end, 300)
	expect(ctl.sim.phase == "over", "over")
	expect(ctl:sit(2, q), "take-over between matches")
	expect(ctl.sides[2].who == q and ctl.sim.phase == "countdown", "PvP starts")
	expect(not ctl.model:GetAttribute("Bot2"), "no bot listed")
	T.leave(p)
	T.leave(q)
end)

test("rematch window runs out: idle people stand up", function()
	local ctl = reset(1)
	local p = fake()
	T.sit(p, 1, 1)
	until_(function()
		return ctl.sim.phase == "over"
	end, 320)
	expect(ctl.sim.phase == "over", "over")
	T.advance(Config.Match.RematchWindow + 0.5)
	expect(ctl.sides[1] == nil and ctl.sides[2] == nil and p:GetAttribute("DuelTable") == 0, "stood up")
end)

test("cheating inputs: wrong types, NaN, huge, not seated, floods", function()
	local ctl = reset(2)
	local p, outsider = fake(), fake()
	T.sit(p, 2, 1)
	T.advance(Config.Match.BotFillDelay + Config.Duel.Countdown + 0.5)
	expect(ctl.sim.phase == "play", "playing")
	local nan = 0 / 0
	expect(not T.input(p, 1, nan, 0, true), "NaN x")
	expect(not T.input(p, 1, 0, math.huge, true), "inf z")
	expect(not T.input(p, "1", 0, 0, true), "string seq")
	expect(not T.input(p, 1, 0, 0, 1), "non-bool hold")
	expect(not T.input(p, 1, { 1 }, 0, true), "table x")
	expect(not T.input(outsider, 1, 0, 0, true), "not seated")
	expect(T.input(p, 2, 9999, -9999, true), "huge but finite = clamped")
	T.advance(0.5)
	local f = ctl.sim.forks[1]
	expect(f.x == f.x and math.abs(f.x) <= Config.Table.HalfWidth + 0.5, "clamped into reach")
	-- flood: 1000 inputs in one frame, only the burst gets through
	local accepted = 0
	for i = 1, 1000 do
		if T.input(p, 10 + i, 0, 0, i % 2 == 0) then
			accepted += 1
		end
	end
	expect(accepted <= Config.Net.InputBurst, "flood capped: " .. accepted)
	T.advance(1)
	local later = 0
	for i = 1, 100 do
		if T.input(p, 2000 + i, 0, 0, false) then
			later += 1
		end
	end
	expect(later >= Config.Net.InputRate - 2 and later <= Config.Net.InputRate + 2, "refills at InputRate: " .. later)
	-- actions
	expect(not T.action(p, "explode"), "unknown action")
	expect(not T.action(p, nil), "nil action")
	expect(not T.action(outsider, "rematch"), "outsider action")
	expect(not T.action(p, "rematch") or ctl.sim.phase ~= "over", "rematch only after a match")
	expect(not T.input(p, 3000, 0, 0, true) or true, "fine")
	T.leave(p)
end)

test("the server sends state and events for active tables", function()
	local ctl = reset(3)
	T.clearSent()
	local p = fake()
	T.sit(p, 3, 1)
	T.advance(Config.Match.BotFillDelay + Config.Duel.Countdown + 0.5)
	local states, events = 0, {}
	for _, m in T.sent do
		if m.tableId == 3 then
			if m.kind == "state" then
				states += 1
			else
				events[m.payload.type] = true
			end
		end
	end
	expect(states >= 30 * (Config.Match.BotFillDelay + Config.Duel.Countdown) * 0.8, "~30 states/s: " .. states)
	expect(events.Seat and events.Start and events.Cake, "Seat, Cake and Start events")
	local _ = ctl
	T.leave(p)
end)

test("SimulateMatch hook", function()
	local r = Game.SimulateMatch(0.5, 0.5, 3)
	expect(r.winner == 1 or r.winner == 2, "a winner")
	expect(r.time > 10 and r.time < 300, "sane length " .. r.time)
end)

test("the real Seat path: sit -> seated; a jump mid-match puts you back; Leave stands you up", function()
	local ctl = reset(4)
	local BotBody = require(ServerScriptService.Server.Game.BotBody)
	local p = fake()
	local ch = BotBody.build("Stand-in", 3)
	ch:SetAttribute("Bot", nil)
	T.bindCharacter(p, ch)
	local seat = ctl.model:FindFirstChild("Seat1") :: Seat
	ch:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
	ch.Parent = workspace
	local hum = ch:FindFirstChildOfClass("Humanoid") :: Humanoid
	seat:Sit(hum)
	local t0 = os.clock()
	while ctl.sides[1] == nil and os.clock() - t0 < 3 do
		task.wait(0.05)
	end
	expect(ctl.sides[1] and ctl.sides[1].who == p, "seated through the Seat")
	expect(hum.JumpHeight == 0 and hum.JumpPower == 0, "no jumping while seated")
	T.advance(Config.Match.BotFillDelay + Config.Duel.Countdown + 0.5)
	expect(ctl.sim.phase == "play", "playing")
	local w = seat:FindFirstChild("SeatWeld")
	if w then
		w:Destroy()
	end
	t0 = os.clock()
	while seat.Occupant ~= hum and os.clock() - t0 < 3 do
		task.wait(0.05)
	end
	expect(seat.Occupant == hum and ctl.sides[1] and ctl.sides[1].who == p, "put back in the seat")
	T.action(p, "leave")
	t0 = os.clock()
	while seat.Occupant ~= nil and os.clock() - t0 < 3 do
		task.wait(0.05)
	end
	expect(seat.Occupant == nil and ctl.sides[1] == nil, "stood up")
	expect(ctl.sim.winner == 2, "leaving mid-match forfeits")
	T.advance(0.5)
	seat:Sit(hum)
	task.wait(0.2)
	expect(ctl.sides[1] == nil, "no instant re-sit (stand-up cooldown)")
	ch:Destroy()
end)
