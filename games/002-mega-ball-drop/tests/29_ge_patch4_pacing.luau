--!strict
-- 29_ge_patch4_pacing (gameplay-engineer): owner 2026-12-13, "the first Supersize within the first 5-10 minutes" for a
-- new player who follows the guide chain (drop 1, train Strength to 5 at a Lift, drop 2, open UPGRADES, Supersize when
-- affordable). Pacing bot (Game/Session, o.guide = true), 15 simulated minutes, walking, slide ridden.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function fmt(v: number?): string
	return if v then ("%.1f"):format(v) else "never"
end

for _, seed in { 21, 9 } do
	test(("guided first run (seed %d): first Supersize in 2.5-10 min (owner: 1M cost, faster Strength 4-5)"):format(seed), function()
		local r = T.session({ minutes = 14, seed = seed, walk = "anchors", guide = true, wallMax = 120 })
		local g = r.guideAt
		print(("patch4 pacing seed %d (Base %g): %.1f sim min in %.1f s wall%s | F2 %s F3 %s F4 %s F5 %s | train %s min (%d s) pile2 %s upgrades %s supersize %s | 1st Supersize %s min | %d upgrade levels, max gap %.0f s")
			:format(seed, Config.Supersize.Base, r.minutes, r.wall, if r.truncated then " TRUNCATED" else "",
				fmt(r.unlockAt[2]), fmt(r.unlockAt[3]), fmt(r.unlockAt[4]), fmt(r.unlockAt[5]),
				fmt(g.train), r.trainSec, fmt(g.pile2), fmt(g.upgrades), fmt(g.supersize), fmt(r.supersizeAt), #r.upgradeAt, r.newEvery))
		expect(not r.truncated, "bot truncated")
		expect(r.supersizeAt ~= nil and r.supersizeAt >= 2.5 and r.supersizeAt <= 10, "first Supersize " .. fmt(r.supersizeAt))
		noErrors()
	end)
end
