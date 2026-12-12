--!strict
-- QA: every kit + demo module requires headlessly; the demo starts in manual (test) mode; Content covers Protocol.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local startOk, startErr = pcall(function()
	require(SSS.Server.Demo).Start({ manual = true })
end)

test("demo starts headless in manual mode", function()
	expect(startOk, "Demo.Start failed: " .. tostring(startErr))
	local Kit = require(RS.Lib.Kit.Server)
	expect(Kit.started(), "kit not started")
	expect(Kit.Clock.isFake(), "Test.start should use the fake clock")
end)

test("every module in Lib.Kit (Server, Shared, World) requires", function()
	local n = 0
	for _, folderName in { "Server", "Shared", "World" } do
		local f = RS.Lib.Kit:FindFirstChild(folderName)
		expect(f ~= nil, "Lib.Kit." .. folderName .. " missing")
		local list = { f }
		for _, d in (f :: Instance):GetDescendants() do
			table.insert(list, d)
		end
		for _, m in list do
			if m:IsA("ModuleScript") then
				local ok, err = pcall(require, m)
				expect(ok, "require " .. m:GetFullName() .. ": " .. tostring(err))
				n += 1
			end
		end
	end
	expect(n >= 31, "only " .. n .. " kit modules found")
end)

test("demo modules require (Config, Demo, Demo.World)", function()
	for _, m in { RS.Shared.Config, SSS.Server.Demo, SSS.Server.Demo.World } do
		local ok, err = pcall(require, m)
		expect(ok, "require " .. m:GetFullName() .. ": " .. tostring(err))
	end
	local Demo = require(SSS.Server.Demo) :: any
	for _, k in { "hit", "expire", "spawn", "targets", "clear" } do
		expect(type(Demo.Test[k]) == "function", "Demo.Test." .. k .. " missing")
	end
end)

test("Kit exposes every module and the Test API from the Protocol header", function()
	local Kit = require(RS.Lib.Kit.Server) :: any
	for _, k in { "Clock", "Hooks", "Handles", "Store", "Net", "RateLimit", "Rounds", "Lives", "Score", "Currency", "Shop", "Collection", "Rarity", "Podium", "Daily", "Social", "NextGoal", "Protocol", "Robux", "Offers", "Milestones", "Prestige", "Stations", "Events", "Invites", "Boards", "Announce" } do
		expect(Kit[k] ~= nil, "Kit." .. k .. " missing")
	end
	for _, k in { "start", "reset", "addFake", "removeFake", "step", "run", "toPhase", "simulateRound", "endRound", "action", "remote", "outbox", "clearOutbox", "results", "lastReason", "flush", "state" } do
		expect(type(Kit.Test[k]) == "function", "Kit.Test." .. k .. " missing")
	end
end)

test("Content has words for every Protocol phase, reason, end reason, coin line and goal kind", function()
	local Protocol = require(RS.Lib.Kit.Shared.Protocol)
	local Content = require(RS.Lib.Kit.Shared.Content) :: any
	for _, p in Protocol.Phases do
		expect(type(Content.Phases[p]) == "string", "Content.Phases." .. p)
	end
	for _, r in Protocol.Reasons do
		expect(type(Content.Reasons[r]) == "string", "Content.Reasons." .. r)
	end
	for _, r in { "timeout", "allOut", "lastStanding", "empty", "forced", "error" } do
		expect(type(Content.EndReasons[r]) == "string", "Content.EndReasons." .. r)
	end
	for _, k in { "Score", "Minimum", "Winner", "Friends" } do
		expect(type(Content.CoinLines[k]) == "string", "Content.CoinLines." .. k)
	end
	for _, k in { "BuyNow", "Challenge", "Save", "Collect", "Best", "Play" } do
		expect(type(Content.NextGoal[k]) == "string", "Content.NextGoal." .. k)
	end
	for _, k in { "skin", "trail", "ability" } do
		expect(type(Content.Kinds[k]) == "string", "Content.Kinds." .. k)
	end
	expect(type(Content.Waiting) == "string" and type(Content.Currency) == "string", "Waiting / Currency")
	expect(Content.format("{a} of {b}", { a = 3, b = 7 }) == "3 of 7", "Content.format")
end)

test("remotes and shared state exist after Start", function()
	local r = RS:FindFirstChild("Remotes")
	expect(r ~= nil, "no Remotes")
	expect(r:FindFirstChild("KitAction") and r.KitAction:IsA("RemoteFunction"), "KitAction RemoteFunction")
	expect(r:FindFirstChild("KitEvent") and r.KitEvent:IsA("RemoteEvent"), "KitEvent RemoteEvent")
	for _, n in { "Click", "TargetHit", "TargetMiss" } do
		expect(r:FindFirstChild(n) and r[n]:IsA("RemoteEvent"), "remote " .. n)
	end
	local st = RS:FindFirstChild("KitState")
	expect(st and st:FindFirstChild("Board") and st:FindFirstChild("Top"), "KitState Board/Top")
	for _, a in { "KitPhase", "KitTimeLeft", "KitRound" } do
		expect(workspace:GetAttribute(a) ~= nil, "workspace attribute " .. a)
	end
end)
