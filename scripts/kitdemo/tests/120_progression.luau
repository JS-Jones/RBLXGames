--!strict
-- Kit v2: Milestones (quest board), Prestige (unlimited), Kit.count and Kit.boost.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
require(SSS.Server.Demo).Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test
local M = Kit.Milestones
local P = Kit.Prestige

local function row(h: any, id: string): any
	for _, r in M.rows(h) do
		if r.id == id then
			return r
		end
	end
	return nil
end

test("milestones: count, claim one step at a time, idempotent, unlimited steps", function()
	T.reset()
	local a = T.addFake("Ann")
	expect(row(a, "rounds").target == 1 and not row(a, "rounds").claimable, "start")
	local r = T.action(a, "ClaimMilestone", "rounds")
	expect(not r.ok and r.reason == "notyet", "claim too early")
	Kit.count(a, "rounds", 1)
	expect(row(a, "rounds").claimable and a.attrs.KitMilestones == 1, "claimable + badge")
	local before = Kit.Currency.balance(a)
	r = T.action(a, "ClaimMilestone", "rounds")
	expect(r.ok and r.data.reward == 50 and Kit.Currency.balance(a) == before + 50, "claim pays")
	r = T.action(a, "ClaimMilestone", "rounds")
	expect(not r.ok and r.reason == "notyet", "double claim")
	expect(row(a, "rounds").target == 5, "next step")
	Kit.count(a, "hits", 25)
	expect(row(a, "hits").claimable and row(a, "hits").target == 10, "hits step 1")
	T.action(a, "ClaimMilestone", "hits")
	T.action(a, "ClaimMilestone", "hits")
	local h3 = row(a, "hits")
	expect(h3.target == 40 and h3.reward == 60 and not h3.claimable, "unlimited step 3: " .. h3.target)
	T.run(3, 1) -- the action's rate limit (3/s, burst 6)
	expect(T.action(a, "ClaimMilestone", "prestige").reason == "info", "info row")
	expect(T.action(a, "ClaimMilestone", "nope").reason == "bad", "unknown")
	expect(T.state(a).miles and #T.state(a).miles.rows == 3, "State.miles")
end)

test("milestones: the kit counts rounds at a round's end", function()
	T.reset()
	local a = T.addFake("Ann")
	T.simulateRound()
	expect(M.counter(a, "rounds") == 1, "rounds counter " .. M.counter(a, "rounds"))
end)

test("prestige: preview, funds, spend-all, reset hook, multiplier, attribute, boost", function()
	T.reset()
	local a = T.addFake("Ann")
	local v = P.preview(a)
	expect(v.level == 0 and v.cost == 1000 and not v.can, "preview")
	expect(T.action(a, "Prestige", true).reason == "funds", "funds")
	Kit.Currency.credit(a, 1500, "test")
	Kit.Store.update(a, function(d)
		d.game.hits = 99
	end)
	local r = T.action(a, "Prestige", false)
	expect(r.ok and P.level(a) == 0, "preview must not prestige")
	r = T.action(a, "Prestige", true)
	expect(r.ok and P.level(a) == 1, "prestige")
	expect(Kit.Currency.balance(a) == 0, "spend-all")
	expect(Kit.Store.get(a).game.hits == 0, "reset hook")
	expect(P.mult(a) == 1.5 and a.attrs.KitPrestige == 1, "mult / attribute")
	expect(P.preview(a).cost == 5000, "cost curve")
	expect(Kit.boost(a) == 1.5, "boost " .. Kit.boost(a))
	Kit.Robux.grantPass(a, "DoubleCoins")
	expect(Kit.boost(a) == 3, "boost with x2 " .. Kit.boost(a))
	expect(#T.outbox(a, "Prestige") == 1, "Prestige event")
	expect(P.cost(1e6) == nil, "past the cap is max")
end)
