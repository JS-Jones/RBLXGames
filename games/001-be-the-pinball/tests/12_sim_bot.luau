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

test("bot None: meanLife <= 13, no stuck, no rescues", function()
	local r = play("None", { balls = 200, seed = 1, policy = "None", yield = true })
	expect(r.balls == 200, "balls " .. r.balls)
	expect(r.meanLife <= 13, string.format("None meanLife %.2f > 13", r.meanLife))
	expect(r.stuckKicks / r.balls < 0.05, "stuckKicks/balls " .. r.stuckKicks / r.balls)
	expect(r.rescues == 0, "rescues " .. r.rescues)
end)

test("bot Competent: meanLife 38-52, perfectRate 0.25-0.35, reachTop >= 0.5, stuck < 5%, 0 rescues", function()
	local r = play("Competent", { balls = 200, seed = 1, policy = "Competent", yield = true })
	local misses = {}
	if r.meanLife < 38 or r.meanLife > 52 then
		table.insert(misses, string.format("meanLife %.1f outside 38-52", r.meanLife))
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

test("ramp: Competent balls that make the ramp, 3 seeds, 8-25% (outlane share recorded)", function()
	local rb, n, o, c, ramps = 0, 0, 0, 0, 0
	for _, seed in { 11, 12, 13 } do
		local r = Bot.play({ balls = 60, seed = seed, policy = "Competent", yield = true })
		rb += r.rampBalls
		n += r.balls
		ramps += r.ramps
		o += r.drainsOutlane
		c += r.drainsCenter
		print(string.format("[bot] seed %d: rampBalls %d/%d ramps %d meanLife %.1f", seed, r.rampBalls, r.balls, r.ramps, r.meanLife))
	end
	local pct = rb / math.max(1, n)
	print(string.format("[bot] ramp balls %.3f (%d of %d, %d ramps); outlane share %.3f (%d of %d, recorded)", pct, rb, n, ramps,
		o / math.max(1, o + c), o, o + c))
	expect(pct >= 0.08 and pct <= 0.25, string.format("ramp balls %.3f outside 0.08-0.25", pct))
end)
