--!strict
-- 10_sim_checks: the M1 table checks (contract 12.1), except the tunnel sweeps (11_sim_tunnel).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Checks = require(RS.Shared.Sim.Checks)

local function run(name: string, fn: () -> any): any
	local t0 = os.clock()
	local r = fn()
	print(string.format("[sim] %s (%.2fs): %s", name, os.clock() - t0, tostring(r.detail)))
	return r
end

test("layout: GDD 4.3 clearances", function()
	local r = run("layout", Checks.layout)
	expect(#r.problems == 0, "problems: " .. table.concat(r.problems, " | "))
	expect(r.ok, r.detail)
end)

test("fallTime 300 -> 40 in 2.4-2.9 s", function()
	local r = run("fallTime", Checks.fallTime)
	expect(r.seconds >= 2.4 and r.seconds <= 2.9, r.detail)
end)

test("relaunch: plunger <= 1.0 s, launchable <= 1.1 s", function()
	local r = run("relaunch", Checks.relaunch)
	expect(r.toPlunger <= 1.0 + 1e-6 and r.toLaunchable <= 1.1 + 1e-6, r.detail)
end)

test("camera framing at 4:3, 16:9, 19.5:9", function()
	local r = run("camera", Checks.camera)
	expect(#r.cases == 3, "expected 3 aspect cases")
	for _, c in r.cases do
		expect(c.minMargin >= Config.Camera.FramingMargin, string.format("aspect %.2f margin %.3f < %.3f", c.aspect, c.minMargin, Config.Camera.FramingMargin))
	end
end)

for _, side in { "L", "R" } do
	test("reach " .. side .. ": tip >= 280, pivot >= 120", function()
		local r = run("reach" .. side, function()
			return Checks.reach({ side = side :: any })
		end)
		expect(r.tipBestY >= 280, string.format("tip best y %.1f", r.tipBestY))
		expect(r.pivotBestY >= 120, string.format("pivot best y %.1f", r.pivotBestY))
	end)
	test("cradle " .. side .. ": stops within 1.5 s", function()
		local r = run("cradle" .. side, function()
			return Checks.cradle({ side = side :: any })
		end)
		expect(r.ok, r.detail)
		expect(type(r.stopTime) == "number" and r.stopTime <= 1.5, "stopTime " .. tostring(r.stopTime))
	end)
end

test("skill shot: every Plunger.SkillLanes lane rolls over at the window centre", function()
	expect(#Config.Plunger.SkillLanes > 0, "no skill lanes")
	local bad = {}
	for _, lane in Config.Plunger.SkillLanes do
		local r = run("skillShot" .. lane, function()
			return Checks.skillShot(lane)
		end)
		if not r.ok then
			table.insert(bad, r.detail)
		end
	end
	expect(#bad == 0, table.concat(bad, " | "))
end)

test("skill calibration matches Config (SkillSpeed inside the calibrated run, lanes reachable)", function()
	local cal = run("calibrateSkill", function()
		local c = Checks.calibrateSkill({ yield = true })
		c.detail = c.detail or "calibrated"
		return c
	end)
	local bad = {}
	for _, lane in Config.Plunger.SkillLanes do
		local c = cal[lane]
		local sp = Config.Plunger.SkillSpeed[lane]
		print(string.format("[sim]   lane %d: cal speed %s lo %s hi %s reachable %s; Config %s", lane, tostring(c and c.speed),
			tostring(c and c.lo), tostring(c and c.hi), tostring(c and c.reachable), tostring(sp)))
		if not (c and c.reachable) then
			table.insert(bad, "lane " .. lane .. " unreachable")
		elseif not (sp >= c.lo and sp <= c.hi) then
			table.insert(bad, string.format("lane %d Config speed %.2f outside [%.2f, %.2f]", lane, sp, c.lo, c.hi))
		end
	end
	expect(#bad == 0, table.concat(bad, " | "))
end)

test("stuck: 1000 drops, 0 stuck balls", function()
	local r = run("stuck", function()
		return Checks.stuck({ drops = 1000, seed = 2, yield = true })
	end)
	print("[sim]   longestSlow " .. tostring(r.longestSlow))
	expect(r.stuckBalls == 0, r.detail)
end)

test("perf: msPerFrameAt60 <= 0.5", function()
	local r = run("perf", function()
		return Checks.perf({ seconds = 60, yield = true })
	end)
	expect(r.msPerFrameAt60 <= 0.5, r.detail)
end)

test("rampWindow: L >= 6 steps (R recorded only)", function()
	for _, side in { "L", "R" } do
		local r = run("rampWindow" .. side, function()
			return Checks.rampWindow({ side = side :: any, yield = true })
		end)
		print(string.format("[sim]   rampWindow %s: steps %s ms %s hits %s runs %s", side, tostring(r.steps), tostring(r.ms), tostring(r.hits), tostring(r.runs)))
		if side == "L" then
			expect(r.steps >= 6, "rampWindow L " .. tostring(r.steps) .. " steps (< 6)")
		end
	end
end)

test("rivalBump: two-ball pushes (equal, GIANT, Iron Shell, min separation, no pass-through, no-rival baseline)", function()
	local r = run("rivalBump", Checks.rivalBump)
	for _, c in r.cases or {} do
		print(string.format("[sim]   rivalBump %s: %s %s", tostring(c.name), if c.ok then "ok" else "FAIL", tostring(c.detail)))
	end
	expect(#(r.cases or {}) > 0, "no cases")
	expect(r.ok, r.detail)
end)
