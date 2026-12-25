--!strict
-- 134 QA Q6: a returning player whose character spawned before the data loaded (spawnCF falls back to the intro basket)
-- is moved to their roost perch when the data arrives (Game onJoin -> settleLoaded); a new player stays for the intro.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Home = require(SSS.Server.Game.Home) :: any
local Intro = require(SSS.Server.Game.Intro) :: any
local Config = require(RS.Shared.Config) :: any
local Sky = require(RS.Shared.Sky) :: any
local T = Game.Test

test("returning player: spawned at the basket before the load, snapped to the roost perch on load", function()
	T.boot(1341)
	local h = T.add("Back")
	expect(not Intro.pending(h), "a returning player has finished the intro")
	local basket = Sky.spawn().Position + Vector3.new(0, Config.Birds.SpawnUp, 0)
	T.place(h, basket)
	T.clear(h)
	T.settleLoaded(h)
	local want = Home.spawnCF(h).Position + Vector3.new(0, Config.Birds.SpawnUp, 0)
	local pos = T.pos(h) :: Vector3
	expect((pos - want).Magnitude < 1, "at the roost perch: " .. tostring(pos) .. " want " .. tostring(want))
	expect((pos - basket).Magnitude > 50, "no longer in the intro basket")
	expect(#T.events(h, "snap") == 1, "one snap sent to the client")
	T.run(1, 0.1)
	expect((T.stats().errors or 0) == 0, "no game errors after the move")
end)

test("new player: stays at the basket and the intro starts", function()
	T.boot(1342)
	local n = T.add("New", { introDone = false })
	local basket = Sky.spawn().Position + Vector3.new(0, Config.Birds.SpawnUp, 0)
	T.place(n, basket)
	T.clear(n)
	T.settleLoaded(n)
	expect(((T.pos(n) :: Vector3) - basket).Magnitude < 1, "still at the basket")
	expect(#T.events(n, "snap") == 0, "no snap")
	expect(Intro.running(n), "the intro runs")
end)
