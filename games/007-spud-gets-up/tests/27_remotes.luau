--!strict
-- 27_remotes (S2): every game remote through the kit's real inbound path (Kit fakes, memory store): types, ranges,
-- wrong phase, the fixture, the elapsed-time budget, PLANT ME only at the summit, leave and rejoin. No claims exist:
-- nothing a remote says can eat a cake, move the chair up or end the turn.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim) :: any
local Course = require(Fork.Course) :: any
local Tuning = require(Fork.Tuning) :: any
local Game = require(SSS.Server.Game) :: any
local Verify = require(SSS.Server.Game.Verify) :: any
local T = Game.Test

local function fresh(id: number?): any
	T.start()
	return T.join(id or -1000)
end

test("27 GameSync: the final shape; the right fixture stays verified, a wrong one is casual", function()
	local h = fresh()
	local d = Sim.fixtureDigest(Course.get("test"), Verify.FixtureBlocks)
	local s = T.sync(h, d)
	expect(type(s) == "table" and s.phase == "Prologue" and s.gen == 0 and s.casual == false, "sync: " .. tostring(s and s.phase))
	for _, k in { "cp", "block", "epoch", "cakesEaten", "turnSeen", "turnDone", "free", "bestHeight", "verifiedBest", "verifiedRebirths", "settings", "hintsSeen" } do
		expect(s[k] ~= nil, "sync lacks " .. k)
	end
	expect(#s.cp == Sim.checkpointSize(T.session(h).run.sim) and h.attrs.Phase == "Prologue", "cp / Phase attribute")
	local h2 = T.join(-1001)
	local s2 = T.sync(h2, d + 1)
	expect(s2.casual == true, "a wrong digest stayed verified")
end)

test("27 settings, hints and errors: types and ranges", function()
	local h = fresh()
	local g = T.blob(h)
	expect(T.remote(h, "SetSetting", "mouseSens", 1.53) and math.abs(g.settings.mouseSens - 1.5) < 1e-9, "a valid setting")
	local _, r1 = T.remote(h, "SetSetting", "mouseSens", 9)
	local _, r2 = T.remote(h, "SetSetting", "invertY", "yes")
	local ok3 = T.remote(h, "SetSetting", "speedHack", 1)
	expect(r1 == false and r2 == false and not ok3 and g.settings.mouseSens == 1.5, "bad settings accepted")
	local _, okHint = T.remote(h, "HintSeen", "Aim")
	local _, badHint = T.remote(h, "HintSeen", "NotAHint")
	expect(okHint == true and badHint == false and g.hintsSeen.Aim and not g.hintsSeen.NotAHint, "hints")
	expect(T.remote(h, "ClientError", "boom") and not T.remote(h, "ClientError", 5), "client error types")
end)

test("27 wrong phase: reset, wiggle and PLANT ME are refused in the prologue; segments in Planting are ignored", function()
	local h = fresh()
	local _, r = T.remote(h, "ResetClimb", "confirm")
	expect(r == false, "reset in the prologue")
	expect(not T.remote(h, "ResetClimb", "yes"), "a bad reset argument passed")
	local _, w = T.remote(h, "Wiggle")
	expect(w == false, "wiggle in the prologue")
	local a = T.action(h, "Prestige", true)
	expect(not a.ok and a.reason == "busy", "PLANT ME outside the summit: " .. tostring(a.reason))
	local S = T.session(h)
	S.phase = "Planting"
	expect(Game.segment(h, 0, { 0 }, { 0 }, { 0 }, {}) == nil, "a segment ran while planting")
end)

test("27 segments: an honest client stays verified; the elapsed-time budget caps a flood", function()
	local h = fresh()
	local S = T.session(h)
	local client = Sim.new(S.course, { mode = "pinned" })
	Sim.restore(client, Sim.checkpoint(S.run.sim))
	local reasons = {}
	for _ = 1, 8 do
		for _ = 1, 120 do
			Sim.setInput(client, 3, 1.5, false)
			for _ = 1, Tuning.InputEvery do
				Sim.step(client)
			end
		end
		local log = Sim.takeInputLog(client)
		local claim = Sim.checkpoint(client)
		table.insert(claim, S.run.epoch)
		local v = Game.segment(h, log.start, log.x, log.y, log.h, claim)
		table.insert(reasons, v and v.reason or "nil")
	end
	-- no time has passed on the kit Clock: 300 blocks of burst, so the third 120-block segment is over budget
	expect(reasons[1] == "match" and reasons[2] == "match" and reasons[3] == "budget", "reasons: " .. table.concat(reasons, ","))
	expect(S.run.verified and S.phase == "Prologue" and #T.blob(h).cakesEaten == 0, "a flood changed the game")
end)

test("27 leave and rejoin through the kit store: the blob and the session come back", function()
	local h = fresh(-1005)
	T.blob(h).free = true
	T.blob(h).cakesEaten = { 1 }
	local h2 = T.rejoin(h)
	local S = T.session(h2)
	expect(S and S.g.free and #S.g.cakesEaten == 1 and S.run.sim.pinned == 0 and S.phase == "Prologue", "rejoin lost the roots-out")
	expect(S.g.pose ~= nil, "the leave rule saved no pose")
end)
