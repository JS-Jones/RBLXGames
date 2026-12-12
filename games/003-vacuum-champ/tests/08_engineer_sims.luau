--!strict
-- Gameplay-engineer sims (contract v2 §10, advisor #2 items 5-6): fairness bots, kiter, one-shot spacing.
-- The KO-rate bands are a regression alarm (printed), not the truth.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

local function escapes(policy: string, seeds: { number }): (number, number)
	local seen, esc = 0, 0
	for _, s in seeds do
		local r = T.simulateFight({ "B" }, s, { policy = policy })
		local p = r.players.B
		if p then
			seen += p.oneShotsSeen
			esc += p.oneShotsEscaped
		end
	end
	return seen, esc
end

test("fair bot escapes >= 95 % of one-shots", function()
	local seen, esc = escapes("fair", { 1, 2 })
	print(("fair: %d / %d"):format(esc, seen))
	expect(seen >= 8, "too few one-shots " .. seen)
	expect(esc / seen >= 0.95, ("fair escaped %d / %d"):format(esc, seen))
end)

test("fair bot with 0.1 s view delay + 0.1 s lag escapes >= 90 %", function()
	local seen, esc = escapes("fairLag", { 3, 4 })
	print(("fairLag: %d / %d"):format(esc, seen))
	expect(seen >= 8, "too few one-shots " .. seen)
	expect(esc / seen >= 0.90, ("fairLag escaped %d / %d"):format(esc, seen))
end)

test("a standing-still player is hit by every one-shot aimed at it", function()
	T.boot(5)
	local h = T.add("Still", { policy = "still" })
	T.toFight()
	T.place(h, Vector3.new(0, 0, 0))
	local a = T.actor(h)
	for _ = 1, 160 do
		Kit.Test.step(0.25)
		if a.koUntil == 0 and not a.bagged and require(SSS.Server.Game.Ctx).inCorner(T.pos(h)) > 0 then
			T.place(h, Vector3.new(0, 0, 0)) -- back into the ring after each respawn
		end
	end
	expect(a.oneShotsSeen >= 1, "never attacked")
	expect(a.oneShotsEscaped == 0, "escaped " .. a.oneShotsEscaped)
end)

test("kiter (45-60 studs, no jumps) is ragdolled >= 2 per fight", function()
	local r = T.simulateFight({ "K" }, 6, { policy = "kiter" })
	local p = r.players.K
	print(("kiter: ragdolls %d, KO'd %d, reason %s"):format(p.ragdolls, p.kod, r.reason))
	expect(p.ragdolls + p.kod >= 2, "kiting is free: ragdolls " .. p.ragdolls)
end)

test("one killer at a time: one-shot impacts >= 2.0 s apart (4 shooters)", function()
	T.boot(7)
	for i = 1, 4 do
		T.add("S" .. i, { policy = "shooter" })
	end
	T.toFight()
	local root = workspace.World.Den.BossRoot
	local impacts = {}
	local seen = {}
	local t = 0
	while t < 240 and workspace:GetAttribute("KitPhase") == "Playing" do
		Kit.Test.step(0.25)
		t += 0.25
		local atk = root:GetAttribute("Attack")
		local at = root:GetAttribute("ImpactAt")
		if (atk == "Haymaker" or atk == "Slam") and type(at) == "number" and not seen[at] then
			seen[at] = true
			table.insert(impacts, at)
		end
	end
	table.sort(impacts)
	for i = 2, #impacts do
		expect(impacts[i] - impacts[i - 1] >= 2.0 - 1e-6, ("gap %.2f"):format(impacts[i] - impacts[i - 1]))
	end
	print(("4 shooters: %d one-shots, reason %s, %.0f s"):format(#impacts, tostring(Kit.Test.lastReason()), t))
	expect(#impacts >= 5, "too few one-shots")
end)

test("KO-rate smoke (printed): solo and 4 shooters with Pop Pistols", function()
	local solo, four = 0, 0
	for s = 11, 12 do
		local r = T.simulateFight({ "A" }, s, { policy = "shooter" })
		print(("solo seed %d: %s in %.0f s, maxHP %d"):format(s, r.reason, r.seconds, r.maxHP))
		if r.reason == "ko" then
			solo += 1
		end
		local r4 = T.simulateFight({ "A", "B", "C", "D" }, s, { policy = "shooter" })
		print(("4p seed %d: %s in %.0f s, maxHP %d"):format(s, r4.reason, r4.seconds, r4.maxHP))
		if r4.reason == "ko" then
			four += 1
		end
	end
	expect(true, "")
end)
