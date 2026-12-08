--!strict
-- 12_sim_bot: the bot-play harness vs the contract 12.2 targets.
local RS = game:GetService("ReplicatedStorage")
local Bot = require(RS.Shared.Sim.Bot)

local function show(name: string, r: any, secs: number)
	print(string.format(
		"[bot] %s (%.1fs): balls %d meanLife %.1f median %.1f min %.1f max %.1f reachTop %.2f meanMaxY %.0f flips %d hits %d perfects %d perfectRate %.3f bumpers %d slings %d lanes %d ramps %d stuckKicks %d rescues %d drainsC %d drainsO %d skill %d cpuMs/simS %.2f",
		name, secs, r.balls, r.meanLife, r.medianLife, r.minLife, r.maxLife, r.reachTopRate, r.meanMaxY, r.flips, r.flipHits,
		r.perfects, r.perfectRate, r.bumpers, r.slings, r.lanes, r.ramps, r.stuckKicks, r.rescues, r.drainsCenter,
		r.drainsOutlane, r.skillShots, r.cpuMsPerSimSecond))
end

local function play(name: string, opts: any): any
	local t0 = os.clock()
	local r = Bot.play(opts)
	show(name, r, os.clock() - t0)
	return r
end

test("bot None: meanLife <= 12.5, no stuck, no rescues", function()
	local r = play("None", { balls = 200, seed = 1, policy = "None", yield = true })
	expect(r.balls == 200, "balls " .. r.balls)
	expect(r.meanLife <= 12.5, string.format("None meanLife %.2f > 12.5", r.meanLife))
	expect(r.stuckKicks / r.balls < 0.05, "stuckKicks/balls " .. r.stuckKicks / r.balls)
	expect(r.rescues == 0, "rescues " .. r.rescues)
end)

test("bot Competent: meanLife 40-120, ramps/ball 8-25%, perfectRate 0.25-0.35, reachTop >= 0.5, stuck < 5%, 0 rescues", function()
	local r = play("Competent", { balls = 200, seed = 1, policy = "Competent", yield = true })
	local misses = {}
	if r.meanLife < 40 or r.meanLife > 120 then
		table.insert(misses, string.format("meanLife %.1f outside 40-120", r.meanLife))
	end
	if r.perfectRate < 0.25 or r.perfectRate > 0.35 then
		table.insert(misses, string.format("perfectRate %.3f outside 0.25-0.35", r.perfectRate))
	end
	if r.reachTopRate < 0.5 then
		table.insert(misses, string.format("reachTopRate %.2f < 0.5", r.reachTopRate))
	end
	if r.stuckKicks / r.balls >= 0.05 then
		table.insert(misses, string.format("stuckKicks/balls %.3f", r.stuckKicks / r.balls))
	end
	if r.rescues ~= 0 then
		table.insert(misses, "rescues " .. r.rescues)
	end
	local rampRate = r.ramps / r.balls
	local outShare = r.drainsOutlane / math.max(1, r.drainsOutlane + r.drainsCenter)
	print(string.format("[bot]   Competent ramps/ball %.3f (target 0.08-0.25), outlane share %.3f (recorded; baseline ~0.64)", rampRate, outShare))
	if rampRate < 0.08 or rampRate > 0.25 then
		table.insert(misses, string.format("ramps per ball %.3f outside 0.08-0.25", rampRate))
	end
	expect(#misses == 0, table.concat(misses, "; "))
end)

test("bot Competent with Skill launch: skill shots happen, no rescues", function()
	local r = play("CompetentSkill", { balls = 20, seed = 7, policy = "Competent", launch = "Skill", yield = true })
	expect(r.skillShots > 0, "no skill shots in 20 skill launches")
	expect(r.rescues == 0, "rescues " .. r.rescues)
end)

test("bot Random: runs clean (sanity)", function()
	local r = play("Random", { balls = 50, seed = 3, policy = "Random", yield = true })
	expect(r.balls == 50, "balls " .. r.balls)
	expect(r.rescues == 0, "rescues " .. r.rescues)
	expect(r.stuckKicks / r.balls < 0.05, "stuckKicks/balls " .. r.stuckKicks / r.balls)
end)

test("info: Competent perfectRate sensitivity to press jitter (always passes)", function()
	for _, j in { 0.05, 0.07 } do
		play("Competent jitter " .. j, { balls = 80, seed = 5, policy = "Competent", jitter = j, yield = true })
	end
end)

test("info: outlane share over 3 Competent seeds (recorded, not a gate)", function()
	local o, c = 0, 0
	for _, seed in { 11, 12, 13 } do
		local r = Bot.play({ balls = 40, seed = seed, policy = "Competent", yield = true })
		o += r.drainsOutlane
		c += r.drainsCenter
	end
	print(string.format("[bot] outlane share 3 seeds x 40 balls: %.3f (%d of %d)", o / math.max(1, o + c), o, o + c))
end)
