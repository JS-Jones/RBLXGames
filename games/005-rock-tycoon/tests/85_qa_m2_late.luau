--!strict
-- 85_qa_m2_late (qa-playtester, round 3, M2): the late-game systems on the real world and one fake (part 2 of 84).
-- Gold Portal / Vortex / cup pay in a real server drop (sum of reps = credit); the event schedule + FEVER on its own;
-- Goals / Daily claims and the global boards; the safety net is still the last resort in the late game.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local Wire = require(RS.Shared.Wire) :: any
local World = require(SSS.Server.World) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

local W = World.Build()
T.start()

local function resetVeins()
	for area, list in Anchors.Veins do
		for i, e in list do
			local spec = Config.Areas[area].veins[i]
			World.setVein(e.id, spec and spec.rocks or 0)
		end
	end
end

local function fresh(): any
	World.resetPads()
	resetVeins()
	T.reset()
	local h = T.addFake("Qa4", -621)
	T.data(h).stats.drops = 1
	return h
end

local function find(path: string): Instance?
	local cur: Instance? = W
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

local function padsTo(last: string): { string }
	local out = {}
	for _, p in Config.Pads do
		table.insert(out, p.id)
		if p.id == last then
			break
		end
	end
	return out
end

local function allPads(): { string }
	local out = {}
	for _, p in Config.Pads do
		table.insert(out, p.id)
	end
	return out
end

test("qa3 gold portals / vortex / cup in a real server drop: every rep paid, sum of reps = slam = credit", function()
	local h = fresh()
	-- every pad but the elemental producers (their balls would join the pours)
	local ids = {}
	for _, p in Config.Pads do
		if p.chain ~= "Elemental" then
			table.insert(ids, p.id)
		end
	end
	T.setPads(h, ids)
	local g = T.data(h)
	local flags = { portal = 0, vortex = 0, jackpot = 0, comet = 0, child = 0 }
	local reps, bad = 0, {}
	for i, x in { 0, -20, 12 } do
		T.setPlatform(h, { { k = "diamond", v = 1000, n = 32 } })
		Kit.Test.clearOutbox(h)
		local b0 = Kit.Currency.balance(h)
		local s = T.drop(h, x)
		local credited = Kit.Currency.balance(h) - b0
		local paid = 0
		for _, buf in T.outbox(h, "Balls") do
			for _, m in Wire.decode(buf[1]) do
				reps += 1
				paid += m.pay
				for k in flags do
					if m[k] then
						flags[k] += 1
					end
				end
			end
		end
		if not s or math.abs(paid - s.total) > 1 + 1e-9 * paid or math.abs(credited - s.total) > 1 + 1e-9 * paid then
			table.insert(bad, ("drop %d x %d: reps %.0f slam %s credit %.0f"):format(i, x, paid, tostring(s and s.total), credited))
		end
	end
	print(("qa3 late drops: %d reps, portal %d, vortex %d, cup %d, comet %d, split children %d"):format(reps, flags.portal, flags.vortex, flags.jackpot, flags.comet, flags.child))
	expect(#bad == 0, "pay mismatch: " .. table.concat(bad, "; "))
	expect(flags.vortex > 0 and flags.jackpot + flags.portal > 0, "vortex and portal / cup seen in 3 full-board pours")
	expect(T.liveBalls() == 0 and g.stats.drops >= 4, "no live sims left")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("qa3 events run on their own: 5 min gap, 2 min each, in order; FEVER ends; auto pours add no hype", function()
	local h = fresh()
	T.setPads(h, padsTo("autobelt"))
	T.moveTo(h, "spawn")
	local seen = {}
	local last = nil
	for _ = 1, 3 * (Config.Events.gap + Config.Events.length) + 10, 5 do
		T.run(5, 1)
		local k = workspace:GetAttribute("KitEventActive") == true and workspace:GetAttribute("KitEventKind") or nil
		if k and k ~= last then
			table.insert(seen, k)
		end
		last = k
	end
	print("qa3 events seen: " .. table.concat(seen, ","))
	-- the schedule's phase depends on when the kit started, so check the cycle, not the first kind
	local order = Config.Events.order
	local idx = {}
	for i, k in order do
		idx[k] = i
	end
	expect(#seen >= 3, "3 events in 3 cycles: " .. table.concat(seen, ","))
	for i = 2, #seen do
		expect(idx[seen[i]] == (idx[seen[i - 1]] % #order) + 1, "cyclic order: " .. table.concat(seen, ","))
	end
	-- FEVER from hype, then it ends
	T.forceEvent(nil)
	Kit.Events.addHype(Config.Events.hype.perPlayer)
	T.step(0.1)
	expect(Kit.boost(h) >= 2, "FEVER x2")
	T.run(Config.Events.hype.fever + 1, 0.5)
	expect(Kit.boost(h) == 1, "FEVER over: " .. Kit.boost(h))
	-- the Cliff Belt's pours never add hype
	T.setAuto(h, true)
	T.run(0.5)
	local hype0 = workspace:GetAttribute("KitHype") or 0
	T.setPlatform(h, { { k = "iron", v = 50, n = 20 } })
	T.run(30, 0.25)
	expect(T.sys.Balls.lastAuto ~= nil, "an auto pour ran")
	expect((workspace:GetAttribute("KitHype") or 0) == hype0, "auto pour hype " .. tostring(workspace:GetAttribute("KitHype")) .. " vs " .. hype0)
end)

test("qa3 goals + daily: every track claims once at its step, info row refuses, daily once per day, boards update", function()
	local h = fresh()
	local g = T.data(h)
	g.last10 = { 1000 }
	local rows0 = Kit.Milestones.rows(h)
	expect(#rows0 == 7, "7 tracks")
	Kit.count(h, "pads", 5)
	Kit.count(h, "rocks", 25)
	Kit.count(h, "drops", 10)
	Kit.count(h, "jackpots", 1)
	g.pads.area1 = true
	local store = Kit.Store.get(h)
	store.best = 150
	local got = {}
	for _, id in { "pads", "rocks", "drops", "areas", "bestdrop", "jackpots" } do
		local b0 = Kit.Currency.balance(h)
		local r = Kit.Test.action(h, "ClaimMilestone", id)
		got[id] = Kit.Currency.balance(h) - b0
		expect(r.ok, id .. " claim: " .. tostring(r.reason))
		local again = Kit.Test.action(h, "ClaimMilestone", id)
		expect(not again.ok, id .. " second claim refused")
		T.run(0.5)
	end
	-- rev 3.3: reward = max($10, min(k x avg, CapFrac x the cheapest visible pad)); a fresh player (pick1 $5) gets $10
	local avg = T.sys.Stats.avg(h)
	local cheapest = math.huge
	for _, id in T.sys.Pads.visible(T.P(h)) do
		cheapest = math.min(cheapest, Config.PadById[id].price)
	end
	local function want(k: number): number
		return math.floor(math.max(Config.Goals.Min, math.min(k * avg, Config.Goals.CapFrac * cheapest)))
	end
	expect(got.pads == want(0.5), ("pads reward %s (avg %s, cheapest %s)"):format(tostring(got.pads), tostring(avg), tostring(cheapest)))
	expect(got.areas == want(2.5), "areas reward " .. tostring(got.areas))
	expect(got.pads == 10 and got.bestdrop == 10, "a fresh player gets the $10 floor: " .. tostring(got.pads) .. "/" .. tostring(got.bestdrop))
	-- and late in the game the cap is 2% of the cheapest pad, never k x a huge average
	T.data(h).last10 = { 1e12 }
	T.setPads(h, { "area2" })
	local capH = math.huge
	for _, id in T.sys.Pads.visible(T.P(h)) do
		capH = math.min(capH, Config.PadById[id].price)
	end
	Kit.count(h, "rocks", 100)
	local b1 = Kit.Currency.balance(h)
	expect(Kit.Test.action(h, "ClaimMilestone", "rocks").ok, "rocks step 2")
	local paid = Kit.Currency.balance(h) - b1
	expect(paid == math.floor(math.max(10, Config.Goals.CapFrac * capH)), ("capped at 2%% of $%s: paid %s"):format(tostring(capH), tostring(paid)))
	expect(not Kit.Test.action(h, "ClaimMilestone", "rebirths").ok, "rebirths is an info row")
	-- daily streak
	local b0 = Kit.Currency.balance(h)
	T.run(1.1)
	local d1 = Kit.Test.action(h, "ClaimDaily")
	expect(d1.ok and Kit.Currency.balance(h) > b0, "daily claim: " .. tostring(d1.reason))
	expect(not Kit.Test.action(h, "ClaimDaily").ok, "daily twice refused")
	-- a daily quest pays exactly once when it completes
	local v = Kit.Daily.view(h)
	local q = v.challenges[1]
	local stat = q.stat
	local ch0 = #T.outbox(h, "Challenge")
	Kit.count(h, stat, q.target + 5)
	Kit.count(h, stat, q.target + 5)
	expect(#T.outbox(h, "Challenge") - ch0 == 1, "quest " .. q.id .. " paid once")
	-- boards
	g.total = 5e9
	local ok, err = pcall(Kit.Boards.update, h, true)
	expect(ok, "Boards.update: " .. tostring(err))
	expect(type(Kit.Boards.top("Total")) == "table" and type(Kit.Boards.top("Rebirths")) == "table", "Total + Rebirths boards")
end)

test("qa3 safety net stays the last resort in the late game", function()
	local h = fresh()
	local P = T.P(h)
	-- stage 5, every vein empty, no Cash, nothing on the belt: the water producer alone keeps it off
	T.setPads(h, padsTo("water"))
	local empty = {}
	for _, list in Anchors.Veins do
		for _, e in list do
			empty[e.id] = 0
		end
	end
	T.setVeins(h, empty)
	T.setPlatform(h, {})
	T.moveTo(h, "spawn")
	expect(not T.safetyNet(h), "producer owned: no net")
	-- the same dead end without a producer: rocks in the pack keep it off; then it fires once, then cools down
	T.reset()
	h = T.addFake("Qa4b", -622)
	P = T.P(h)
	T.data(h).stats.drops = 1
	T.setPads(h, padsTo("area4"))
	T.setVeins(h, empty)
	T.setPlatform(h, {})
	T.setPack(h, { "diamond" })
	T.moveTo(h, "spawn")
	T.run(6, 0.5)
	expect(T.data(h).stats.nets == 0, "a rock in the pack: no net")
	T.setPack(h, {})
	T.run(6, 0.5)
	expect(T.data(h).stats.nets == 1 and Formula.runsCount(T.data(h).platform) == 3, "the true dead end fires once: " .. T.data(h).stats.nets)
	T.setPlatform(h, {})
	T.run(30, 0.5)
	expect(T.data(h).stats.nets == 1, "cooldown holds")
	expect(P ~= nil, "owner")
end)

test("qa3 content: every Content.X.Y the M2 source uses and every server toast key exists", function()
	local Content = require(RS.Shared.Content) :: any
	local missing = {}
	local function has(path: string)
		local cur: any = Content
		for part in string.gmatch(path, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		if cur == nil then
			table.insert(missing, path)
		end
	end
	-- grep -rhoE "Content\.[A-Z][A-Za-z0-9]*(\.[A-Za-z0-9_]+)+" src (v46), plus the server toast keys
	for _, p in { "Areas.Locked", "Areas.NewArea", "Areas.Owned", "Areas.edge.Name", "AutoDrop.Off", "AutoDrop.On", "AutoDrop.Tip", "Buttons.Ability", "Buttons.AutoOff", "Buttons.AutoOn", "Buttons.Cancel", "Buttons.Confirm", "Buttons.Drop", "Buttons.Goals", "Buttons.Mine", "Buttons.Shop", "Buttons.SkipCam", "Buttons.Store", "DailyStrip.Title", "Events.Fever.End", "Events.Fever.Name", "Events.Fever.Start", "Events.Fever.Tip", "Events.Left", "Events.Next", "Events.Soon", "Fall.Bin", "Fall.Comet", "Fall.FirstDrop", "Fall.Jackpot", "Fall.JackpotPay", "Fall.MegaDrop", "Fall.NewBest", "Fall.Peg", "Fall.Slam", "Fall.Split", "Fall.Starter", "Fall.Vortex", "Fall.Warp", "Goals.Tracks", "Guide.AimTip", "Guide.Drop", "Guide.Progress", "Hud.AbilityCooldown", "Hud.AreaRocks", "Hud.AutoDrop", "Hud.Backpack", "Hud.BackpackFull", "Hud.BallWorth", "Hud.Carry", "Hud.Combo", "Hud.Money", "Hud.RebirthBadge", "Hud.RebirthBar", "Hud.RebirthReady", "Hud.Tally", "Input.Mine.Touch", "Intro.Lines", "Intro.Skip", "Intro.Title", "Intro.WelcomeBack", "Kit.Currency", "Kit.Reasons.locked", "Mining.AreaEmpty", "Mining.GatePass", "Mining.Grabbed", "Mining.MinedOut", "Mining.RockPop", "Mining.Smelted", "Mining.TankFull", "Mining.TankLoaded", "Mining.TooFar", "Pads.Bought", "Pads.Locked", "Pads.NotEnough", "Pads.Price", "ProgressMap.Top", "Prompts.Goals", "Rebirth.Done", "Rebirth.Keeps", "Rebirth.Locked", "Rebirth.Multiplier", "Rebirth.Need", "Rebirth.Ready", "Rebirth.Refills", "Rebirth.Resets", "Rebirth.Title", "Robux.Boost.Hud", "Robux.Boost.Tip", "Robux.Passes", "Robux.Products", "Robux.Starter.Line2", "SafetyNet.Toast", "Signs.BestLane", "Signs.Bin", "Signs.BoardBest", "Signs.BoardRebirths", "Signs.BoardRichest", "Signs.BoardWall", "Signs.Gate", "Signs.GoalsBoard", "Signs.Jackpot", "Signs.Ledge", "Signs.Pebble", "Signs.Platform", "Signs.RebirthAltar", "Signs.RebirthCount", "Signs.RowTag", "Signs.Spawn", "Signs.Stump", "Signs.Tank", "Signs.TankCount", "Signs.ToolRack", "Signs.Vein", "Solo.Taken", "Tooltip.Backpack", "Tooltip.Info", "Tooltip.Platform", "Tooltip.Price", "Tooltip.Tank", "Tooltip.Veins", 
		"AbilityUsed.ability_magnet", "AbilityUsed.ability_sprint", "Mining.NoTank", "Mining.PlatformFull",
		"Mining.NeedPickaxe", "Mining.PackFull", "Mining.NoPickaxe" } do
		has(p)
	end
	for _, item in Config.Shop.items do
		local e = Content.ShopItems and Content.ShopItems[item.id]
		if e == nil then
			table.insert(missing, "ShopItems." .. item.id)
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
end)

test("qa4 regressions: the Cliff Belt is bought OFF, AUTO is the player's choice; Rebirth is the next goal once affordable", function()
	local h = fresh()
	local P = T.P(h)
	local before = {}
	for _, p in Config.Pads do
		if p.id == "autobelt" then
			break
		end
		table.insert(before, p.id)
	end
	T.setPads(h, before)
	T.grant(h, 1e9)
	T.run(1.1)
	local ok, why = T.buy(h, "autobelt")
	expect(ok, "autobelt bought: " .. tostring(why))
	T.run(0.2)
	expect(T.data(h).autoDrop ~= true and workspace:GetAttribute("AutoDrop") ~= true and workspace:GetAttribute("AutoBelt") == true, "bought OFF (QA m-4)")
	T.setPlatform(h, { { k = "iron", v = 50, n = 10 } })
	T.moveTo(h, "spawn")
	T.run(10, 0.25)
	expect(Formula.runsCount(T.data(h).platform) == 10 and T.sys.Balls.lastAuto == nil, "AUTO off: the platform is not drained")
	T.setAuto(h, true)
	T.run(10, 0.25)
	expect(Formula.runsCount(T.data(h).platform) == 0, "AUTO on drains it")
	-- next goal: with pads left and Cash >= the rebirth cost after the altar, the goal is REBIRTH (QA m-2)
	local ids = {}
	for _, p in Config.Pads do
		if p.id ~= "gate8" and p.id ~= "vortex" then
			table.insert(ids, p.id)
		end
	end
	T.setPads(h, ids)
	local need = Kit.Prestige.cost(0) - Kit.Currency.balance(h)
	local g0 = T.sys.Goals.next(P)
	expect(g0.kind ~= "rebirth" or need <= 0, "not yet: " .. tostring(g0.kind))
	T.grant(h, math.max(0, need) + 1)
	local g1 = T.sys.Goals.next(P)
	expect(g1.kind == "rebirth" and g1.target == Kit.Prestige.cost(0), "rebirth is the goal with pads left: " .. tostring(g1.kind) .. " " .. tostring(g1.id))
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)
