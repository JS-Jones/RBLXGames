--!strict
-- 012 the Dive (decision 38): hold DASH past the dash = tuck and dive, release = swoop. Fast descents from the ribbon
-- height, the automatic pull-out over the ground and perch pads, a fuller tower drops faster and turns wider, no
-- stamina, works on dash cooldown, the swoop keeps the speed about a second, attr Diving via the remote, the Guard never
-- flags an honest dive (Wings I-V, empty and full, ribbons) and still catches a speed cheat, and a DASH press during a
-- hawk telegraph always dashes (even on cooldown). PRINTS the feel numbers.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Sky = require(RS.Shared.Sky) :: any
local Flight = require(RS.Shared.Flight) :: any
local T = Game.Test

local DV = Config.Dive
local FWD = Vector3.new(0, 0, -1)
local OPEN = Vector3.new(-300, 0, 420)

local function ground(p: Vector3): number
	return Sky.groundY(p.X, p.Z) + Config.Flight.RootSize / 2
end

local function fresh(name: string, opts: any?): any
	local h = T.add(name, opts)
	return h
end

-- dives from `from` until near the floor (or maxS); returns seconds, min clearance, peak sink, peak speed, final body
local function diveDown(h: any, from: Vector3, maxS: number, move: Vector3?): (number, number, number, number, any)
	T.place(h, from, FWD * 55, FWD)
	local t, minClr, peakSink, peakH = 0, math.huge, 0, 0
	local b = T.body(h)
	while t < maxS do
		b = T.fly(h, { move = move or FWD, flap = false, flapPressed = false, dive = true }, 0.1, { dt = 1 / 30 })
		t += 0.1
		local clr = b.pos.Y - ground(b.pos)
		minClr = math.min(minClr, clr)
		peakSink = math.max(peakSink, -b.vel.Y)
		peakH = math.max(peakH, Vector3.new(b.vel.X, 0, b.vel.Z).Magnitude)
		if clr < DV.PullFloor + 2 and math.abs(b.vel.Y) < 3 then
			break
		end
	end
	return t, minClr, peakSink, peakH, b
end

test("from the ribbon height: the dive takes seconds, the glide takes half a minute; pull-out above the ground", function()
	T.boot(1201)
	local h = fresh("Diver")
	local from = OPEN + Vector3.new(0, 240, 0)
	local secs, minClr, sink, speed, b = diveDown(h, from, 20)
	local drop = from.Y - b.pos.Y
	print(string.format("[012] empty Wings I dive: %.0f studs down in %.1f s, peak sink %.0f, peak forward %.0f, lowest %.1f studs up, %.0f studs forward",
		drop, secs, sink, speed, minClr, (Vector3.new(b.pos.X, 0, b.pos.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude))
	expect(secs < 7, "down in under 7 s: " .. secs)
	expect(sink > DV.Sink * 0.9, "reaches the tuck sink")
	expect(speed > 55 * DV.Speed * 0.9, "gains forward speed")
	expect(minClr >= DV.PullFloor - 2 and not b.grounded, "pulls out above the ground: " .. minClr)
	T.place(h, from, FWD * 55, FWD)
	local t = 0
	while t < 60 do
		local gb = T.fly(h, { move = FWD, flap = false, flapPressed = false }, 0.5, { dt = 1 / 15 })
		t += 0.5
		if gb.pos.Y - ground(gb.pos) < 10 then
			break
		end
	end
	print(string.format("[012] the same height as a plain glide: %.1f s", t))
	expect(t > secs * 3, "the dive is much faster than the glide")
end)

test("a fuller tower drops faster and turns wider; no stamina; works on dash cooldown", function()
	T.boot(1202)
	local e = fresh("Empty", { satchel = 4 })
	local f = fresh("Full", { satchel = 4, cargo = { { g = "Crusts", n = 22 } } })
	local _, _, sinkE = diveDown(e, OPEN + Vector3.new(0, 240, 0), 3)
	local _, _, sinkF = diveDown(f, OPEN + Vector3.new(60, 240, 0), 3)
	print(string.format("[012] peak sink empty %.0f, full %.0f", sinkE, sinkF))
	expect(sinkF > sinkE * 1.2, "full drops faster")
	local function turnRate(h: any): number
		T.place(h, OPEN + Vector3.new(0, 300, 0), FWD * 50, FWD)
		T.fly(h, { move = FWD, flap = false, flapPressed = false, dive = true }, 0.3, { dt = 1 / 30 })
		local h0 = T.body(h).heading
		T.fly(h, { move = Vector3.new(1, 0, 0), flap = false, flapPressed = false, dive = true }, 0.2, { dt = 1 / 30 })
		local h1 = T.body(h).heading
		return math.deg(math.acos(math.clamp(h0:Dot(h1), -1, 1))) / 0.2
	end
	local te, tf = turnRate(e), turnRate(f)
	print(string.format("[012] dive turn rate empty %.0f deg/s, full %.0f deg/s (glide %d)", te, tf, Config.Flight.TurnRate))
	expect(tf < te * 0.8 and te < Config.Flight.TurnRate, "full turns wider; the tuck turns slower than a glide")
	local s0 = T.stamina(e).value
	T.place(e, OPEN + Vector3.new(0, 240, 0), FWD * 50, FWD)
	T.fly(e, { move = FWD, flap = true, flapPressed = true, dive = true }, 2, { dt = 1 / 30 })
	expect(T.stamina(e).value >= s0 - 1e-6, "no stamina spent while diving (even with FLAP held)")
	T.place(e, OPEN + Vector3.new(0, 240, 0), FWD * 50, FWD)
	local ok = T.dash(e)
	local ok2, r2 = T.dash(e)
	expect(ok and r2 == "cooldown", "dash on cooldown")
	T.fly(e, { move = FWD, flap = false, flapPressed = false }, 0.35, { dt = 1 / 30 })
	local b = T.fly(e, { move = FWD, flap = false, flapPressed = false, dive = true }, 1, { dt = 1 / 30 })
	expect(b.vel.Y < -DV.Sink * 0.5, "dives during the cooldown: vy " .. b.vel.Y)
	expect(ok2 ~= nil, "ran")
end)

test("the pull-out holds over perch pads; the swoop keeps the speed about a second", function()
	T.boot(1203)
	local h = fresh("Lander")
	local pad = Sky.pads()["Crumbsby.Stall"]
	T.place(h, pad + Vector3.new(0, 150, 0), Vector3.zero, FWD)
	local low = math.huge
	for _ = 1, 60 do
		local b = T.fly(h, { move = Vector3.zero, flap = false, flapPressed = false, dive = true }, 0.1, { dt = 1 / 30 })
		low = math.min(low, b.pos.Y - pad.Y)
	end
	print(string.format("[012] over a stall pad: lowest %.1f studs above it", low))
	expect(low >= DV.PullFloor - 2, "never slams into the pad: " .. low)
	T.place(h, OPEN + Vector3.new(0, 260, 0), FWD * 55, FWD)
	local b = T.fly(h, { move = FWD, flap = false, flapPressed = false, dive = true }, 2.5, { dt = 1 / 30 })
	local speed0 = Vector3.new(b.vel.X, 0, b.vel.Z).Magnitude
	local b1 = T.fly(h, { move = FWD, flap = false, flapPressed = false }, 0.8, { dt = 1 / 30 })
	local speed1 = Vector3.new(b1.vel.X, 0, b1.vel.Z).Magnitude
	local b2 = T.fly(h, { move = FWD, flap = false, flapPressed = false }, 2.5, { dt = 1 / 30 })
	local speed2 = Vector3.new(b2.vel.X, 0, b2.vel.Z).Magnitude
	print(string.format("[012] swoop: %.0f at release, %.0f after 0.8 s (vy %.0f), %.0f after 3.3 s", speed0, speed1, b1.vel.Y, speed2))
	expect(speed1 > speed0 * 0.95 and speed1 > 55 * 1.2, "the swoop keeps the dive speed")
	expect(b1.vel.Y > -10, "pulled out of the drop within 0.8 s")
	expect(speed2 < speed1, "then eases back to cruise")
end)

test("the Dive remote sets attr Diving; bad args are refused", function()
	T.boot(1204)
	local h = fresh("Remote")
	local ok, r = T.dive(h, true)
	expect(ok and r == "ok" and h.attrs.Diving == true, "Diving on: " .. tostring(r))
	T.dive(h, false)
	expect(h.attrs.Diving == false, "Diving off")
	local okB = T.dive(h, "yes" :: any)
	expect(h.attrs.Diving == false, "a string is refused: " .. tostring(okB))
end)

test("Guard: an honest dive never flags (Wings I-V, empty and full, through a ribbon); a speed cheat still does", function()
	local flags = 0
	for wings = 1, 5 do
		for _, load in { 0, 22 } do
			T.boot(1210 + wings)
			local h = fresh("W" .. wings, { satchel = 4, wings = wings, cargo = if load > 0 then { { g = "Crusts", n = load } } else nil })
			local g0 = T.stats().guard
			local lane = Sky.ribbons()[1]
			local y = (lane.y0 + lane.y1) / 2
			T.place(h, Vector3.new(lane.a.X, y, lane.a.Z), lane.dir * 100, lane.dir)
			local last = T.pos(h)
			local function leg(input: any, secs: number)
				local t = 0
				while t < secs do
					T.fly(h, input, 0.1, { dt = 1 / 30 })
					t += 0.1
					local p = T.pos(h)
					T.guard(h, (p - last).Magnitude, 0.1)
					last = p
				end
			end
			leg({ move = lane.dir, flap = false, flapPressed = false }, 3) -- ride the ribbon
			T.dash(h)
			leg({ move = lane.dir, flap = false, flapPressed = false, dive = true }, 4) -- dash, then dive out of it
			leg({ move = lane.dir, flap = false, flapPressed = false }, 1.5) -- swoop
			leg({ move = lane.dir, flap = true, flapPressed = true }, 3)
			leg({ move = lane.dir, flap = false, flapPressed = false, dive = true }, 3)
			if T.stats().guard > g0 then
				print("[012] flagged: wings " .. wings .. " load " .. load)
			end
			flags += T.stats().guard - g0
		end
	end
	expect(flags == 0, "honest dives flagged " .. flags .. " times")
	T.boot(1220)
	local c = fresh("Cheat")
	T.dive(c, true)
	local m = T.mods(c)
	local cap = Flight.guardSpeed(m, true)
	local g0 = T.stats().guard
	for _ = 1, 150 do
		T.guard(c, cap * 1.8 * 0.1, 0.1)
	end
	print(string.format("[012] guard cap diving %.0f studs/s (not diving %.0f)", cap, Flight.guardSpeed(m, false)))
	expect(T.stats().guard > g0, "a 1.8x mover is flagged even while Diving")
end)

test("a DASH press during a hawk telegraph always dashes (even on cooldown) and counts in the window", function()
	T.boot(1230)
	T.enable("hawks")
	local h = fresh("Prey", { satchel = 3, fledged = true, cargo = { { g = "Fish", n = 9 } } })
	T.place(h, OPEN + Vector3.new(0, 240, 0), FWD * 50, FWD)
	T.dash(h)
	local impactAt = T.forceDive(T.key(h))
	expect(impactAt ~= nil, "a dive on the bird")
	local _, r = T.dash(h)
	expect(r == "ok", "a press during the telegraph dashes on cooldown: " .. tostring(r))
	while T.now() < impactAt - 0.3 do
		T.run(0.05, 0.05)
	end
	local _, r2 = T.dash(h)
	expect(r2 == "ok", "again inside the window: " .. tostring(r2))
	T.run(1.5, 0.05)
	local res = nil
	for _, d in T.diveLog() do
		if d.target == T.key(h) then
			res = d.result
		end
	end
	expect(res == "dodge", "dodged: " .. tostring(res))
end)

-- core gate must-fix 1: the client's flight probes and the camera ray ignore other birds (CollisionGroup "Birds")
test("Pilot's ground probe and the camera ignore another bird 3 studs below / in the way; the camera eases out", function()
	T.boot(1201)
	local SP = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Pilot = require(SP.Control.Pilot) :: any
	local Cam = require(SP.Control.Cam) :: any
	local pos = Vector3.new(-300, 250, 400)
	local bird = Instance.new("Part")
	bird.Anchored = true
	bird.Size = Vector3.new(2, 2, 2)
	bird.CollisionGroup = "Birds"
	bird.CFrame = CFrame.new(pos - Vector3.new(0, 3, 0))
	bird.Parent = workspace
	expect(Pilot.rayParams.CollisionGroup == "Birds", "probe group")
	local grounded = Pilot.ground(pos)
	expect(not grounded, "another bird under you is not ground")
	local roof = Instance.new("Part")
	roof.Anchored = true
	roof.Size = Vector3.new(8, 1, 8)
	roof.CFrame = CFrame.new(pos - Vector3.new(0, 2.5, 0))
	roof.Parent = workspace
	expect(Pilot.ground(pos) == true, "a roof is ground")
	roof:Destroy()
	-- the camera: a bird between the target and the camera doesn't pull it in
	Cam.reset()
	local desired = pos + Vector3.new(0, 5, 15)
	bird.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 7.5))
	expect((Cam.solve(pos, desired, 1 / 60) - desired).Magnitude < 0.01, "camera free past a bird")
	-- a wall snaps it in at once, then it eases back out over about 0.3 s
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(10, 10, 1)
	wall.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 7.5))
	wall.Parent = workspace
	local inPos = Cam.solve(pos, desired, 1 / 60)
	expect((inPos - pos).Magnitude < 9, "snapped in front of the wall: " .. (inPos - pos).Magnitude)
	wall:Destroy()
	local p1 = Cam.solve(pos, desired, 1 / 60)
	expect((p1 - desired).Magnitude > 2, "not straight back out")
	local p = p1
	for _ = 1, 40 do
		p = Cam.solve(pos, desired, 1 / 60)
	end
	expect((p - desired).Magnitude < 0.5, "back out after about 0.6 s: " .. (p - desired).Magnitude)
	bird:Destroy()
end)
