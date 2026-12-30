--!strict
-- 02_plant: HOLD and the planted grip (advisor step 2 + the addendum): plant, slip, release, force, catch jerk, rot.
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)

local function box(id: string, class: string, surface: string, x0: number, y0: number, x1: number, y1: number)
	return { id = id, class = class, surface = surface, points = { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } } }
end

local floorC = Course.load({ name = "floor", chair = { 0, 2.9 }, aim = { 5, -2.6 }, polys = {
	box("woodA", "grip", "wood", -30, -2, 10, 0),
	box("glass", "slip", "glass", 10, -2, 14, 0),
	box("woodB", "grip", "wood", 14, -2, 60, 0),
	box("rot", "rot", "rot", 60, -2, 70, 0),
	box("woodC", "grip", "wood", 70, -2, 100, 0),
} })
local wallC = Course.load({ name = "wall", chair = { 0, 0 }, aim = { 2.65, 0 }, polys = {
	box("wall", "grip", "wood", 3, -200, 6, 100),
	box("pit", "grip", "wood", -40, -204, 40, -200),
} })
local ceilC = Course.load({ name = "ceil", chair = { 0, 14 }, aim = { 0, 5.7 }, polys = {
	box("ceiling", "grip", "wood", -20, 20, 20, 23),
} })

local function run(s: any, ax: number, ay: number, hold: boolean, blocks: number, evs: { any }?)
	for _ = 1, blocks do
		Sim.setInput(s, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(s)
		end
		for _, e in Sim.takeEvents(s) do
			if evs then
				table.insert(evs, e)
			end
		end
	end
end

local function count(evs: { any }, kind: string, reason: string?): number
	local n = 0
	for _, e in evs do
		if e.kind == kind and (reason == nil or e.reason == reason) then
			n += 1
		end
	end
	return n
end

local function startAt(c: any, x: number, y: number, ax: number, ay: number): any
	local d = table.clone(c)
	d.chair, d.aim = { x = x, y = y }, { x = ax, y = ay }
	return Sim.new(d)
end

test("plant on wood: the tip is a fixed anchor and the drive moves the chair (a vault)", function()
	local s = Sim.new(floorC)
	local evs = {}
	run(s, 5, -2.6, false, 30, evs)
	expect(count(evs, "Plant") == 0, "planted without HOLD")
	run(s, 5, -2.6, true, 10, evs)
	expect(s.dug == 1 and count(evs, "Plant") == 1, "no plant on wood")
	local ax, ay, cy0 = s.tx, s.ty, s.cy
	for i = 1, 40 do
		run(s, 5, -2.6 - i * 0.1, true, 1, evs)
		expect(s.dug == 1 and s.tx == ax and s.ty == ay, "the anchor moved or let go")
	end
	print(string.format("[plant] anchor (%.2f, %.2f); the vault lifted the chair %.2f studs", ax, ay, s.cy - cy0))
	expect(s.cy - cy0 > 2, "the drive didn't move the chair")
end)

test("floor haul: dig ahead and pull holds at slow, normal and fast cursor speeds (DigDriveCap)", function()
	local rows = {}
	local function haul(cap: number, v: number): (string, number)
		local s = Sim.new(floorC, { tuning = { DigDriveCap = cap } })
		run(s, 5, -2.6, true, 10)
		local ax, rip, x0 = 5, nil, s.cx
		local evs = {}
		while ax > 2.6 do
			ax -= v / 60
			run(s, ax, -2.6, true, 1, evs)
		end
		run(s, ax, -2.6, true, 30, evs)
		for _, e in evs do
			if e.kind == "Unplant" then
				rip = rip or e.reason
			end
		end
		table.insert(rows, string.format("cap %.2f, cursor %g studs/s: moved %.2f, %s", cap, v, s.cx - x0, rip or "held"))
		return rip or "held", s.cx - x0
	end
	local ok = true
	for _, v in { 2, 6, 12 } do
		local r, moved = haul(Tuning.DigDriveCap, v)
		if r ~= "held" or moved < 1.5 then
			ok = false
		end
	end
	local adv = haul(0, 2) -- the advisor's rule without the cap, for the record
	print("[haul] " .. table.concat(rows, "\n  "))
	expect(ok, "a plain haul ripped or didn't move the chair")
	expect(adv == "force", "without the cap a floor haul should rip (the reason the cap exists)")
end)

test("glass never digs: HOLD on a slip surface sends Slip and skids", function()
	local s = startAt(floorC, 7, 2.9, 5, -2.6)
	local evs = {}
	run(s, 5, -2.6, true, 60, evs)
	print(string.format("[plant] on glass: dug %d, Slip events %d, Plant events %d", s.dug, count(evs, "Slip"), count(evs, "Plant")))
	expect(s.dug == 0 and count(evs, "Plant") == 0, "dug into glass")
	expect(count(evs, "Slip") >= 1, "no Slip cue")
end)

test("release: unplant with no bonus impulse, the chair keeps its momentum (fling)", function()
	local s = Sim.new(floorC)
	local evs = {}
	run(s, 5, -2.6, true, 10, evs)
	expect(s.dug == 1, "no dig")
	-- vault: push the fork down and back so the chair is thrown up and forward
	for i = 1, 6 do
		run(s, 5 - i * 0.25, -2.6 - i * 0.3, true, 1, evs)
	end
	expect(s.dug == 1, "the vault let go early")
	-- the release step itself: it may only change the chair's velocity by what gravity and the drive do in one step
	local vx0, vy0 = s.cvx, s.cvy
	Sim.setInput(s, 1.5, -6.8, false)
	local maxDv = (Tuning.SliderForce + Tuning.HingeTorque * Tuning.ReachMax / Tuning.ReachMin + 1) * Tuning.Gravity * Tuning.Step
	local dv = 0
	for _ = 1, Tuning.InputEvery do
		local ax, ay = s.cvx, s.cvy
		Sim.step(s)
		dv = math.max(dv, math.sqrt((s.cvx - ax) ^ 2 + (s.cvy - ay) ^ 2))
	end
	for _, e in Sim.takeEvents(s) do
		table.insert(evs, e)
	end
	local sp0 = math.sqrt(vx0 * vx0 + vy0 * vy0)
	print(string.format("[plant] fling: %.2f studs/s at release; largest one-step change %.3f (drive + gravity bound %.3f)", sp0, dv, maxDv))
	expect(count(evs, "Unplant", "release") == 1, "no release event")
	expect(sp0 > 5, "the vault wasn't fast")
	expect(dv <= maxDv, "release added an impulse")
end)

test("rot: lets go after RotGrip, Crumble at RotCrumble, recovers after RotReset off", function()
	local s = startAt(floorC, 60, 2.9, 5, -2.6)
	local evs = {}
	run(s, 5, -2.6, true, 5, evs)
	expect(s.dug == 1, "no dig on rot")
	local plantStep = evs[#evs].step
	local guard = 0
	while count(evs, "Unplant") == 0 and guard < 200 do
		run(s, 5, -2.6, true, 1, evs)
		guard += 1
	end
	local crumble, rip
	for _, e in evs do
		if e.kind == "Crumble" then
			crumble = e.step
		elseif e.kind == "Unplant" and e.reason == "rot" then
			rip = e.step
		end
	end
	expect(crumble and rip, "no Crumble or rot release")
	local held = ((rip :: number) - plantStep) * Tuning.Step
	local cr = ((crumble :: number) - plantStep) * Tuning.Step
	print(string.format("[plant] rot: Crumble after %.3f s, let go after %.3f s", cr, held))
	expect(math.abs(held - Tuning.RotGrip) < 0.02 and math.abs(cr - Tuning.RotCrumble) < 0.02, "rot timing off")
	-- the same patch won't take a dig again until it rests RotReset
	run(s, 5, -2.6, false, 6, evs)
	run(s, 5, -2.6, true, 6, evs)
	expect(s.dug == 0, "re-dug a spent rot patch at once")
	run(s, 5, -2.6, false, math.ceil(Tuning.RotReset * 60) + 4, evs)
	run(s, 5, -2.6, true, 4, evs)
	expect(s.dug == 1, "rot patch didn't recover")
end)

-- swing hard under a ceiling dig: x sweeps between -amp and +amp with the given period
local function swing(s: any, amp: number, period: number, blocks: number, evs: { any })
	local t = 0
	for _ = 1, blocks do
		t += 1 / 60
		local ph = (t % period) / period
		local x = if ph < 0.5 then -amp + 4 * amp * ph else 3 * amp - 4 * amp * ph
		run(s, x, 5.7, true, 1, evs)
		if count(evs, "Unplant") > 0 then
			return
		end
	end
end

test("a rip needs a re-press: HOLD kept down doesn't re-dig", function()
	local s = Sim.new(ceilC)
	local evs = {}
	run(s, 0, 5.7, true, 60, evs)
	expect(s.dug == 1, "no ceiling dig")
	swing(s, 7, 1, 360, evs)
	expect(count(evs, "Unplant") == 1, "the hard swing didn't rip")
	expect(count(evs, "Creak") >= 1, "no Creak before the rip")
	local plants = count(evs, "Plant")
	run(s, 0, 9, true, 30, evs)
	expect(count(evs, "Plant") == plants, "re-dug without a re-press")
end)

test("ceiling: hanging is quiet, a pull-up holds at any speed (the cap), a hard swing rips", function()
	local rows = {}
	local allHeld = true
	local hangCreak = false
	for _, speed in { 1, 2, 4, 8 } do
		for _, ease in { 0, 0.5 } do
			local s = Sim.new(ceilC)
			local evs = {}
			run(s, 0, 5.7, true, 120, evs)
			local hang = s.loadFrac
			hangCreak = hangCreak or count(evs, "Creak") > 0
			local len, v, maxLoad = 5.7, 0, 0
			while len > 3 do
				v = if ease > 0 then math.min(speed, v + speed / ease / 60) else speed
				len -= v / 60
				run(s, 0, len, true, 1, evs)
				maxLoad = math.max(maxLoad, s.loadFrac)
			end
			run(s, 0, len, true, 60, evs)
			local rip = count(evs, "Unplant") > 0
			allHeld = allHeld and not rip
			table.insert(rows, string.format("%g/s ease %.1fs: hang %.2f max %.2f %s", speed, ease, hang, maxLoad, if rip then "RIP" else "held"))
		end
	end
	local swings = {}
	for _, c in { { 3, 2 }, { 5, 1 }, { 7, 1 }, { 9, 0.6 } } do
		local s = Sim.new(ceilC)
		local evs = {}
		run(s, 0, 5.7, true, 60, evs)
		swing(s, c[1], c[2], 360, evs)
		local why = "held"
		for _, e in evs do
			if e.kind == "Unplant" then
				why = e.reason
			end
		end
		swings[#swings + 1] = { c[1], c[2], why }
		table.insert(rows, string.format("swing +-%g studs every %g s: %s", c[1], c[2], why))
	end
	print("[ceiling] pull-up from 5.7 to 3 studs, then swings:\n  " .. table.concat(rows, "\n  "))
	expect(not hangCreak, "Creak while just hanging")
	expect(allHeld, "a pull-up ripped")
	expect(swings[1][3] == "held", "a gentle swing ripped")
	expect(swings[3][3] ~= "held" and swings[4][3] ~= "held", "a hard swing held")
end)

-- The catch: the chair falls beside a grip wall with the tine brushing it, then HOLD.
local function catch(fall: number, ax: number, ay: number): (boolean, string)
	local s = startAt(wallC, 0, 0, ax, ay)
	local evs = {}
	-- fall freely (HOLD up) until the chair has dropped `fall` studs
	local guard = 0
	while s.cy > -fall and guard < 2000 do
		run(s, ax, ay, false, 1, evs)
		guard += 1
	end
	local v = -s.cvy
	run(s, ax, ay, true, 90, evs)
	local what = if s.dug == 1 then "held" elseif count(evs, "Unplant", "jerk") > 0 then "jerk" elseif count(evs, "Unplant", "force") > 0 then "force" elseif count(evs, "Slip") > 0 then "skid" else "none"
	return s.dug == 1, string.format("%.1f studs (%.1f studs/s): %s", fall, v, what)
end

test("catch jerk: a small slip can be caught, a long fall can't", function()
	local rows = {}
	local smallSide, smallUp = catch(1.5, 2.65, 0), catch(1.5, 2.65, 4)
	for _, f in { 0.5, 1, 1.5, 2, 3, 4, 5, 6, 8, 10, 15, 25 } do
		local _, side = catch(f, 2.65, 0)
		local _, up = catch(f, 2.65, 4)
		table.insert(rows, "side " .. side .. " | up-right " .. up)
	end
	print("[catch] fall then HOLD beside a wood wall (fork sideways | fork 56 deg up):\n  " .. table.concat(rows, "\n  "))
	expect(smallSide and smallUp, "a 1.5-stud slip wasn't caught")
	for _, f in { 10, 15, 25 } do
		expect(not catch(f, 2.65, 0) and not catch(f, 2.65, 4), "a " .. f .. "-stud fall was caught")
	end
end)
