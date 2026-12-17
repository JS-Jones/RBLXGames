--!strict
-- 32_owner_taste (Producer): owner 2026-12-17. After Strength 5 the tutorial gives ONE free carpet ride to the top
-- floor for one drop ("taste of the top"): guide step "taste", the TasteTop remote (Tools.taste), the deck entry for
-- an unowned floor, no jackpot roll, no first-visit bonus, payout capped at Tutorial.TasteCap, then on to UPGRADES.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

test("taste of the top: train -> taste -> one free top-floor drop (capped, no first visit) -> upgrades", function()
	T.start()
	local h = T.addFake("Taster", -3201)
	expect(T.runTrip(h, 1).error == nil, "drop 1")
	expect(T.guide(h) == "train", "train after drop 1: " .. T.guide(h))
	expect(T.taste(h, "pile").ok == false, "no taste before Strength 5")
	T.setLevel(h, "strength", Config.Tutorial.GuideStrength)
	expect(T.guide(h) == "taste", "Strength 5 -> taste: " .. T.guide(h))
	local before = Kit.Currency.balance(h)
	local r = T.taste(h, "pile")
	expect(r.ok, "taste ride: " .. tostring(r.reason))
	expect(T.P(h).carry > 0, "the ride picked the stack up")
	T.run(Config.Tools.CarpetTime + 0.6)
	local top = Config.Tutorial.TasteFloor
	expect(T.P(h).deck == top, "landed on the top deck: " .. tostring(T.P(h).deck))
	expect(T.Ctx.sys.Floors.owned(h) < top, "the top floor is still not owned")
	Kit.Test.clearOutbox(h)
	Kit.Test.remote(h, "Pour", true)
	local slam = nil
	for _ = 1, 600 do
		T.step(0.1)
		local s = T.outbox(h, "Slam")
		if #s > 0 then
			slam = s[#s]
			break
		end
	end
	expect(slam ~= nil, "the taste drop slammed")
	local gain = Kit.Currency.balance(h) - before
	expect(gain <= Config.Tutorial.TasteCap, ("capped: +%d"):format(gain))
	expect(not (slam and slam.jackpot), "no jackpot on the taste drop")
	local d = T.data(h)
	expect(d.topTaste == true and d.guidePile == true, "taste saved, post-training drop done")
	expect(not bit32.btest(d.visited, bit32.lshift(1, top - 1)), "no first visit recorded for the top floor")
	expect(T.guide(h) == "upgrades", "then upgrades: " .. T.guide(h))
	expect(T.taste(h, "pile").ok == false, "only once")
	noErrors()
end)
