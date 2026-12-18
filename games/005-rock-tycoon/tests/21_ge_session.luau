--!strict
-- 21_ge_session (gameplay-engineer, 4A step 2): the pacing bot through the M1 stages (to the Cave Door, pad 28) on the
-- real sim and the fake Clock. MEASURES against GDD §2: $1K at 4-6 min, >= 12 pads by minute 5, median pad gap
-- <= 100 s, longest <= 6 min, 0 safety-net refills for the model, the careless AND the worst-order bot (M1 gate #1). Prints "SESSION {json}".
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Game = require(SSS.Server.Game) :: any
local T = Game.Test
local W = SSS.Server:FindFirstChild("World")
if W then
	pcall(function()
		(require(W) :: any).Build()
	end)
end
T.start()

local function report(name: string, r: any)
	local pads = 0
	for _ in r.padAt do
		pads += 1
	end
	local five = 0
	for _, m in r.padAt do
		if m <= 5 then
			five += 1
		end
	end
	print("SESSION " .. HttpService:JSONEncode({ bot = name, minutes = r.minutes, wall = r.wall, truncated = r.truncated,
		lifetime = r.lifetime, k1 = r.lifetimeAt[1e3], m1 = r.lifetimeAt[1e6], pads = pads, padsBy5 = five,
		quarry = r.areaAt.quarry, cave = r.areaAt.cave, gapMedian = r.gaps.median, gapLongest = r.gaps.longest,
		nets = r.nets, drops = r.drops, edge = r.rocks.edge, quarryRocks = r.rocks.quarry }))
	return five
end

test("model bot: the opening and stages 1-2 to the Cave Door", function()
	local r = T.session({ minutes = 45, seed = 1, policy = "model", stopAt = "area2", wallMax = 240 })
	local five = report("model", r)
	expect(r.nets == 0, "safety net fired " .. r.nets)
	expect(r.areaAt.quarry ~= nil, "reached the Quarry")
	expect(r.lifetimeAt[1e3] ~= nil and r.lifetimeAt[1e3] <= 6, "$1K by 6 min: " .. tostring(r.lifetimeAt[1e3]))
	expect(five >= 12, "pads by minute 5: " .. five)
	expect(r.gaps.longest <= 360, "longest gap " .. r.gaps.longest)
end)

test("careless bot: random affordable pads, never aims, still no safety net", function()
	local r = T.session({ minutes = 45, seed = 2, policy = "careless", stopAt = "area2", wallMax = 240 })
	report("careless", r)
	expect(r.nets == 0, "safety net fired " .. r.nets)
	expect(r.areaAt.quarry ~= nil, "reached the Quarry")
end)

test("worst-order bot: every Gear/Factory pad before any income pad, never aims, still no safety net", function()
	local r = T.session({ minutes = 60, seed = 3, policy = "worst", stopAt = "area2", wallMax = 240 })
	report("worst", r)
	expect(r.nets == 0, "safety net fired " .. r.nets)
	expect(r.areaAt.cave ~= nil, "reached the Cave Door on stage rocks alone")
	local q = r.rocks.quarry
	print(("WORST quarry rocks used %d/%d"):format(q.mined, q.total))
end)
