--!strict
-- QA: kit fix K7 for game 006 (rounds = false: no round loop). It needs a server where the kit has NOT started yet,
-- so run the kitdemo suite with --per-file (each file is its own server task); in a one-script run it fails loudly.
local RS = game:GetService("ReplicatedStorage")

local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test

local freshServer = not Kit.started()

test("K7 rounds = false: 900 s with no KitPhase, no round, no podium, also after Test.reset", function()
	expect(freshServer, "the kit had already started on this server: run 160 with --per-file")
	T.start({
		storeName = "Kit160_v1",
		rounds = false,
		currency = { name = "Coins", perPoint = 0, minimum = 0 },
		score = { leaderstats = { "Coins" }, top = false },
		podium = false,
	})
	local h = T.addFake("World")
	T.run(900, 1)
	expect(workspace:GetAttribute("KitPhase") == nil, "KitPhase set: " .. tostring(workspace:GetAttribute("KitPhase")))
	expect(workspace:GetAttribute("KitRound") == nil, "KitRound set")
	expect(workspace:FindFirstChild("KitPodium") == nil, "a podium was built")
	expect(Kit.Rounds.finished() == 0 and not Kit.Rounds.isPlaying(), "a round ran")
	expect(Kit.state(h).inRound == false, "inRound")
	T.reset()
	T.addFake("Again")
	T.run(60, 1)
	expect(workspace:GetAttribute("KitPhase") == nil, "KitPhase after reset")
	local c = Kit.catalog()
	expect(c.roundTime ~= nil, "catalog still answers")
end)

