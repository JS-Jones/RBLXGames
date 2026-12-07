--!strict
-- Proves the test runner works on a real Roblox server: lib loads, the world builds, Rounds simulates.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

test("lib modules load", function()
	for _, name in { "Build", "Data", "Rounds", "HudKit", "Sfx" } do
		local ok, err = pcall(require, RS.Lib:FindFirstChild(name))
		expect(ok, name .. " failed to load: " .. tostring(err))
	end
end)

test("World.Build is idempotent and anchored", function()
	local World = require(SSS.Server.World)
	local a = World.Build()
	local b = World.Build()
	expect(a == b, "Build() made a second world")
	local Build = require(RS.Lib.Build)
	local n = Build.countParts(a)
	expect(n > 10 and n < 6000, "unexpected part count " .. n)
	for _, d in a:GetDescendants() do
		if d:IsA("BasePart") then
			expect(d.Anchored, "unanchored part " .. d:GetFullName())
		end
	end
	print("world parts:", n)
end)

test("Rounds simulates a round to a winner", function()
	local Rounds = require(RS.Lib.Rounds)
	local alive = {}
	local r = Rounds.new({
		intermission = 2, roundTime = 30, resultsTime = 1, minPlayers = 1,
		getCandidates = function() return { "A", "B", "C" } end,
		onStart = function(p) alive = table.clone(p) end,
		onTick = function(_dt, elapsed)
			if elapsed > 5 and #alive > 1 then table.remove(alive) end
			if #alive == 1 then return alive end
			return nil
		end,
		onEnd = function() end,
	})
	local winners, reason = r:Simulate(120, 0.5)
	expect(reason == "finished", "reason was " .. tostring(reason))
	expect(winners ~= nil and #winners == 1 and winners[1] == "A", "wrong winners")
end)

test("Rounds survives an erroring callback", function()
	local Rounds = require(RS.Lib.Rounds)
	local r = Rounds.new({
		intermission = 1, resultsTime = 1,
		getCandidates = function() return { "A" } end,
		onStart = function() end,
		onTick = function() error("boom") end,
		onEnd = function() end,
	})
	local _, reason = r:Simulate(30, 0.5)
	expect(reason == "error", "expected error, got " .. tostring(reason))
	expect(r.state == "Results", "should be in Results")
end)
