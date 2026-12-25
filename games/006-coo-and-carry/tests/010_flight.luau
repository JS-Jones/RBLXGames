--!strict
-- 010 flight numbers (contract §11; gdd §4, §3): cruise, fill slow, wings, glide sink, climb, stamina (a full Wings I
-- bird reaches the ribbon floor y 200 on one bar), PUFFED, ribbons x2.0, dash and its cooldown, ceiling and bounds,
-- zones, sea, cargo encoding. Headless: fake birds on virtual Flight bodies stepped exactly like the Pilot.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Sky = require(RS.Shared.Sky) :: any
local Cargo = require(RS.Shared.Cargo) :: any
local Flight = require(RS.Shared.Flight) :: any
local T = Game.Test

local FWD = Vector3.new(0, 0, -1)
local OPEN = Vector3.new(-300, 0, 400) -- open country: no Safe Roof, no ribbon, inside the bounds

local function near(a: number, b: number, tol: number, what: string)
	expect(math.abs(a - b) <= tol, string.format("%s: got %.2f, want %.2f +- %.2f", what, a, b, tol))
end

local function hspeed(b: any): number
	return Vector3.new(b.vel.X, 0, b.vel.Z).Magnitude
end

local function input(move: Vector3?, flap: boolean?): any
	return { move = move or Vector3.zero, flap = flap == true, flapPressed = flap == true }
end

local function fresh(name: string, opts: any?): any
	T.boot(11)
	local h = T.add(name, opts)
	return h
end

test("cruise: an empty Wings I bird flies at MaxH 55", function()
	local h = fresh("Cruise")
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	local b = T.fly(h, input(FWD), 4)
	near(hspeed(b), Config.Flight.MaxH, 0.6, "speed")
end)

test("fill slow: a full satchel flies at 55 x 0.65, a half one at 55 x 0.825", function()
	local h = fresh("Full", { cargo = { { g = "Crusts", n = 6 } } })
	expect(h.attrs.Fill == 1, "fill 1, got " .. tostring(h.attrs.Fill))
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	near(hspeed(T.fly(h, input(FWD), 4)), 55 * (1 - Config.Flight.FillSlow), 0.6, "full speed")
	T.seedCargo(h, { { g = "Crusts", n = 3 } })
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	near(hspeed(T.fly(h, input(FWD), 4)), 55 * (1 - Config.Flight.FillSlow * 0.5), 0.6, "half speed")
end)

test("fill depends on fullness, not size: Satchel IV full flies like Satchel I full", function()
	local h = fresh("Big", { satchel = 4, cargo = { { g = "Fish", n = 22 } } })
	expect(h.attrs.Cap == 22 and h.attrs.Load == 22, "cap/load 22")
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	near(hspeed(T.fly(h, input(FWD), 4)), 55 * 0.65, 0.6, "full IV speed")
end)

test("wings: Wings V flies x1.32", function()
	local h = fresh("Wings", { wings = 5 })
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	near(hspeed(T.fly(h, input(FWD), 4)), 55 * 1.32, 0.8, "Wings V speed")
	near(h.attrs.StaminaMax, 200, 0, "Wings V stamina")
	near(h.attrs.DashCd, 1.8, 1e-6, "Wings V dash cooldown")
end)

test("glide: no flap sinks at 6 studs/s and drifts forward at 10", function()
	local h = fresh("Glide")
	T.place(h, OPEN + Vector3.new(0, 400, 0), nil, FWD)
	local b = T.fly(h, input(), 4)
	near(b.vel.Y, -Config.Flight.Sink, 0.1, "sink")
	near(hspeed(b), Config.Flight.Drift, 0.5, "drift")
	-- a glide carries: from y 400 at cruise the bird covers > 1,000 studs before landing
	local h2 = T.add("Glide2")
	T.place(h2, OPEN + Vector3.new(0, 200, 0), nil, FWD)
	local t = T.flyUntil(h2, input(FWD), function(x: any)
		return x.grounded
	end, 60, { tick = false })
	expect(t ~= nil and t >= 25, "a 200-stud glide lasts >= 25 s, got " .. tostring(t))
end)

test("climb: ground to +40 studs in under 2 s", function()
	local h = fresh("Climb")
	local g = Sky.groundY(OPEN.X, OPEN.Z) + Config.Flight.RootSize / 2
	T.place(h, Vector3.new(OPEN.X, g, OPEN.Z), nil, FWD)
	local t = T.flyUntil(h, input(nil, true), function(b: any)
		return b.pos.Y >= g + 40
	end, 5)
	expect(t ~= nil and t < 2, "climb time " .. tostring(t))
end)

test("stamina: a FULL Wings I bird climbs from the ground to y 200 on one bar", function()
	local h = fresh("Stamina", { cargo = { { g = "Crusts", n = 6 } } })
	near(h.attrs.StaminaMax, 120, 0, "Wings I stamina")
	local g = Sky.groundY(OPEN.X, OPEN.Z) + Config.Flight.RootSize / 2
	T.place(h, Vector3.new(OPEN.X, g, OPEN.Z), nil, FWD)
	local puffedOnTheWay = false
	local t, b = T.flyUntil(h, input(FWD, true), function(x: any)
		if T.stamina(h).puffed then
			puffedOnTheWay = true
		end
		return x.pos.Y >= Config.Sky.RibbonY[1]
	end, 20)
	expect(t ~= nil, "never reached y 200 (y " .. string.format("%.1f", b.pos.Y) .. ")")
	expect(not puffedOnTheWay, "puffed before y 200")
	local left = T.stamina(h).value
	print(string.format("full Wings I: y 200 in %.2f s, stamina left %.1f of 120", t, left))
	expect(left > 0 and left < 40, "it should be close (the GDD says 99 of 120): left " .. left)
end)

test("PUFFED: at 0 no climbing until the bar is back to 30", function()
	local h = fresh("Puff", { cargo = { { g = "Crusts", n = 6 } } })
	T.place(h, OPEN + Vector3.new(0, 60, 0), nil, FWD)
	local t, b0 = T.flyUntil(h, input(FWD, true), function()
		return T.stamina(h).puffed
	end, 20)
	expect(t ~= nil, "never puffed")
	near(t :: number, 120 / 15, 0.6, "a full bird drains 15/s")
	local vy0 = b0.vel.Y
	local b = T.fly(h, input(FWD, true), 0.6)
	expect(b.vel.Y < vy0 - 10, string.format("puffed: flap does nothing, vy %.1f -> %.1f", vy0, b.vel.Y))
	expect(T.stamina(h).puffed, "still puffed at 0.6 s")
	-- regen 20/s: back to 30 after 1.5 s, then climbing works again
	T.fly(h, input(FWD, true), 1.0)
	expect(not T.stamina(h).puffed, "puffed cleared at 30")
	b = T.fly(h, input(FWD, true), 0.6)
	expect(b.vel.Y > 10, "climbs again: vy " .. b.vel.Y)
end)

local function midLane(): (any, Vector3)
	local lane = Sky.ribbons()[1]
	local mid = lane.a + lane.dir * (lane.len / 2)
	return lane, Vector3.new(mid.X, (Config.Sky.RibbonY[1] + Config.Sky.RibbonY[2]) / 2, mid.Z)
end

test("ribbons: 20 lanes, 30 apart, covering the middle 75 %", function()
	local lanes = Sky.ribbons()
	expect(#lanes == 20, "20 lanes, got " .. #lanes)
	local l1, l2 = lanes[1], lanes[2]
	expect(l1.from == l2.to and l1.to == l2.from, "lanes 1/2 are one pair, each way")
	local ca, cb = Sky.center(l1.from), Sky.center(l1.to)
	local full = (Vector3.new(cb.X, 0, cb.Z) - Vector3.new(ca.X, 0, ca.Z)).Magnitude
	near(l1.len / full, Config.Sky.RibbonCover, 0.01, "cover")
	local mid1 = l1.a + l1.dir * (l1.len / 2)
	local mid2 = l2.a + l2.dir * (l2.len / 2)
	near((mid1 - mid2).Magnitude, Config.Sky.RibbonGap, 0.5, "gap")
end)

test("ribbons: riding a lane = x2.0 speed and no sink; against it = normal", function()
	local h = fresh("Ribbon")
	local lane, p = midLane()
	T.place(h, p - lane.dir * 300, nil, lane.dir)
	local b = T.fly(h, input(lane.dir), 3)
	near(hspeed(b), 55 * Config.Sky.RibbonMult, 1.5, "ribbon speed")
	near(b.pos.Y, p.Y, 1.5, "no sink in a lane")
	expect(h.attrs.Zone == "high", "zone high in a lane, got " .. tostring(h.attrs.Zone))
	local h2 = T.add("Against")
	T.place(h2, p, nil, -lane.dir)
	near(hspeed(T.fly(h2, input(-lane.dir), 3)), 55, 1, "against the lane")
	-- Wings V in a ribbon: about 145
	local h3 = T.add("FastRibbon", { wings = 5 })
	T.place(h3, p - lane.dir * 400, nil, lane.dir)
	local s3 = hspeed(T.fly(h3, input(lane.dir), 3))
	print(string.format("Wings V ribbon speed %.1f", s3))
	near(s3, 55 * 1.32 * 2, 2, "Wings V ribbon speed")
end)

test("ribbon exit glides down to cruise (no brake wall)", function()
	local h = fresh("Exit")
	local lane, p = midLane()
	T.place(h, p - lane.dir * 250 + Vector3.new(0, 30, 0), nil, lane.dir)
	local b = T.fly(h, input(lane.dir), 2)
	near(hspeed(b), 110, 2, "riding")
	b = T.fly(h, input(lane.dir, true), 1.0) -- climb out of the band (y > 280)
	expect(b.pos.Y > Config.Sky.RibbonY[2], "out of the band: y " .. b.pos.Y)
	local s0 = hspeed(b)
	b = T.fly(h, input(lane.dir), 0.5)
	local s1 = hspeed(b)
	expect(s1 < s0 and s1 >= s0 - Config.Flight.OverDecel * 0.5 - 1 and s1 > 55, string.format("eases: %.1f -> %.1f", s0, s1))
end)

test("dash: x2.5 for 0.3 s, Wings cooldown, refused while dizzy", function()
	local h = fresh("Dash")
	T.place(h, OPEN + Vector3.new(0, 120, 0), nil, FWD)
	T.fly(h, input(FWD), 2)
	local ok, res = T.dash(h, FWD)
	expect(ok and res == "ok", "first dash ok: " .. tostring(res))
	local b = T.fly(h, input(FWD), 0.1)
	near(hspeed(b), 55 * Config.Dash.Mult, 1, "dash speed")
	T.run(1.0)
	local ok2, res2 = T.dash(h, FWD)
	expect(ok2 and res2 == "cooldown", "second dash refused: " .. tostring(res2))
	T.run(2.0)
	local ok3, res3 = T.dash(h, FWD)
	expect(ok3 and res3 == "ok", "dash back after 3.0 s: " .. tostring(res3))
	h.attrs.DizzyUntil = T.now() + 2
	T.run(3.1)
	h.attrs.DizzyUntil = T.now() + 2
	local _, res4 = T.dash(h, FWD)
	expect(res4 == "dizzy", "dizzy refuses the dash: " .. tostring(res4))
	local m = T.mods(h)
	near(m.maxH, 55 * Config.Snatch.DizzySpeed, 0.1, "dizzy speed")
	expect(m.noFlap, "dizzy: no flap")
end)

test("ceiling y 600 and the soft edge wall at 1,450", function()
	local h = fresh("Edge")
	T.place(h, Vector3.new(0, 590, 400), nil, FWD)
	local b = T.fly(h, input(nil, true), 3, { tick = false })
	expect(b.pos.Y <= Config.Flight.Ceiling + 3, "ceiling: y " .. b.pos.Y)
	T.place(h, Vector3.new(1440, 300, -200), nil, Vector3.new(1, 0, 0))
	local maxX = 0
	T.flyUntil(h, input(Vector3.new(1, 0, 0)), function(x: any)
		maxX = math.max(maxX, x.pos.X)
		return false
	end, 4, { tick = false })
	expect(maxX < Config.Flight.Bounds + 15, "pushed back at the edge: max x " .. maxX)
end)

test("zones: safe inside a Safe Roof at any height, high above y 180, low below", function()
	local h = fresh("Zones")
	local c = Sky.center("Crumbsby")
	T.place(h, Vector3.new(c.X, 400, c.Z), nil, FWD)
	T.run(0.2)
	expect(h.attrs.Zone == "safe", "safe: " .. tostring(h.attrs.Zone))
	T.place(h, OPEN + Vector3.new(0, 250, 0), nil, FWD)
	T.run(0.2)
	expect(h.attrs.Zone == "high", "high: " .. tostring(h.attrs.Zone))
	T.place(h, OPEN + Vector3.new(0, 100, 0), nil, FWD)
	T.run(0.2)
	expect(h.attrs.Zone == "low", "low: " .. tostring(h.attrs.Zone))
end)

test("sea: SPLOOSH sinks the top crate and bounces the bird up", function()
	local h = fresh("Sea", { satchel = 2, cargo = { { g = "Crusts", n = 3 }, { g = "Fish", n = 3 } } })
	expect(h.attrs.Tower == "CF", "tower CF, got " .. tostring(h.attrs.Tower))
	T.clear(h)
	T.place(h, Vector3.new(1320, Config.World.SeaLevel + 0.5, -400), nil, FWD)
	T.run(0.2)
	expect(#T.events(h, "sploosh") == 1, "one sploosh event")
	expect(h.attrs.Tower == "C", "the top crate (Fish) sank, tower " .. tostring(h.attrs.Tower))
	T.run(0.5)
	expect(#T.events(h, "sploosh") == 1, "no repeat inside the cooldown")
end)

test("cargo: merge, crates per stack, pop sizes, compressed tower string", function()
	local c = Cargo.add({}, "Crusts", 4)
	c = Cargo.add(c, "Crusts", 2)
	expect(#c == 1 and c[1].n == 6, "same good merges")
	c = Cargo.add(c, "Crusts", 3, true)
	expect(#c == 2, "an NPC tag doesn't merge")
	c = Cargo.add(c, "Cheese", 3)
	expect(Cargo.weight(c) == 15, "weight 15")
	expect(Cargo.encode(c) == "CCcHH", "encode CCcHH, got " .. Cargo.encode(c))
	local c2, g, n = Cargo.popCrate(c)
	expect(g == "Cheese" and n == 1, "cheese pops 1 unit (weight 2)")
	local _, g2, n2 = Cargo.popCrate(Cargo.add({}, "Fish", 5))
	expect(g2 == "Fish" and n2 == 3, "fish pops 3 units")
	expect(Cargo.weight(c2) == 13, "weight after pop")
	local big = Cargo.add({}, "Seeds", 45)
	local enc = Cargo.encode(big)
	expect(#enc == Config.Tower.MaxCrates, "compressed to MaxCrates, got " .. #enc)
	local clamped = Cargo.clamp({ { g = "Seeds", n = 9 }, { g = "Gold", n = 5 }, { g = "Fish", n = -2 }, "x" }, 6)
	expect(#clamped == 1 and clamped[1].n == 6, "clamp drops unknowns, trims to cap")
	local taken
	c, taken = Cargo.take(Cargo.add(Cargo.add({}, "Fish", 2, true), "Fish", 3), "Fish", 4, true)
	expect(taken == 4 and Cargo.units(c, "Fish") == 1 and c[1].npc == true, "take: non-NPC first")
end)

test("cargo persists across a rejoin and leaving drops nothing", function()
	local h = fresh("Saver", { satchel = 3, cargo = { { g = "Teacups", n = 7 } } })
	local id = h.id
	T.remove(h)
	local h2 = T.rejoin(id, "Saver")
	expect(h2.attrs.Tower == "TTT", "tower back after rejoin: " .. tostring(h2.attrs.Tower))
	expect(T.state(h2).load == 7, "load 7")
end)

test("perch: slow inside a pad radius = PerchAt (when Layout has pads)", function()
	local pads = Sky.pads()
	local id, p = next(pads)
	if not id then
		print("no Layout pads yet: perch test skipped")
		return
	end
	local h = fresh("Perch")
	T.place(h, p + Vector3.new(0, 2, 0), Vector3.zero, FWD)
	T.run(0.2)
	expect(h.attrs.PerchAt == id, "perched at " .. tostring(id) .. ", got " .. tostring(h.attrs.PerchAt))
	T.place(h, p + Vector3.new(0, 2, 0), Vector3.new(30, 0, 0), FWD)
	T.run(0.1)
	expect(h.attrs.PerchAt == "", "too fast = not perched")
end)

test("climb out of every town: a full Wings I bird reaches the ribbon floor from every pad on one bar", function()
	local pads = Sky.pads()
	local world = T.world()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	local list = {}
	for _, n in { "Solid", "Towns", "Roost" } do
		local f = world and world:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	rp.FilterDescendantsInstances = list
	local n, worst, worstId, blocked = 0, math.huge, "", {}
	for id, p in pads do
		n += 1
		local h = fresh("Out" .. n, { cargo = { { g = "Crusts", n = 6 } } })
		local start = p + Vector3.new(0, Config.Flight.RootSize / 2 + 0.5, 0)
		T.place(h, start, nil, FWD)
		local top = math.max(Config.Sky.RibbonY[1], start.Y + 20)
		local t = T.flyUntil(h, input(nil, true), function(b: any)
			return b.pos.Y >= top
		end, 30, { tick = false })
		local left = T.stamina(h).value
		expect(t ~= nil and not T.stamina(h).puffed, id .. ": puffed before y " .. top)
		if left < worst then
			worst, worstId = left, id
		end
		-- straight up from the pad: anything solid in the first 40 studs would cap the climb
		local hit = workspace:Raycast(start, Vector3.new(0, 40, 0), rp)
		if hit then
			table.insert(blocked, id .. " (" .. hit.Instance:GetFullName() .. ")")
		end
	end
	print(string.format("climb-out: %d pads, worst stamina left %.1f at %s; blocked straight up: %s", n, worst, worstId, if #blocked > 0 then table.concat(blocked, ", ") else "none"))
	expect(n >= 12, "pads found: " .. n)
	expect(#blocked == 0, "a pad has a roof over it: " .. table.concat(blocked, ", "))
end)

test("flight mods are pure and the Guard cap includes the ribbon", function()
	local m = Flight.mods({ speedMult = 1.32, fill = 0 })
	near(Flight.guardSpeed(m), math.sqrt((55 * 1.32 * 2) ^ 2 + 30 ^ 2), 0.01, "guard speed")
end)

-- decision 47: thermals (sunflower patches) lift at ThermalLift to ThermalTop, no stamina
test("thermals: a column lifts a gliding bird at ~25 studs/s for free, up to its top", function()
	T.boot(1050)
	local th = Sky.thermals()
	expect(#th == 8, "8 thermals: " .. #th)
	local base = th[1]
	local h = T.add("Rider", { satchel = 1 })
	T.place(h, base + Vector3.new(0, 40, 0), Vector3.zero, FWD)
	local s0 = T.stamina(h).value
	local y0 = T.pos(h).Y
	-- circle in the column: the glide drifts forward, so hold the bird over the patch every 0.1 s
	local function ride(input: any, secs: number)
		for _ = 1, math.floor(secs * 10 + 0.5) do
			T.fly(h, input, 0.1)
			local p = T.pos(h)
			local vy = (require(SSS.Server.Game.Actors) :: any).vel(h).Y
			T.move(h, Vector3.new(base.X, p.Y, base.Z), Vector3.new(0, vy, 0))
		end
	end
	ride({ move = Vector3.zero, flap = false, flapPressed = false }, 3)
	local rise = T.pos(h).Y - y0
	expect(rise > 55 and rise < 80, "rose about 25/s for 3 s: " .. rise)
	expect(T.stamina(h).value >= s0, "no stamina used")
	-- flapping inside one costs nothing either
	ride({ move = Vector3.zero, flap = true, flapPressed = true }, 1)
	expect(T.stamina(h).value >= s0, "flapping in a thermal is free")
	expect(Sky.thermalAt(Vector3.new(base.X, Config.Sky.ThermalTop + 1, base.Z)) == 0, "no lift above its top")
	expect(Sky.thermalAt(base + Vector3.new(Config.Sky.ThermalRadius + 2, 50, 0)) == 0, "no lift outside it")
end)
