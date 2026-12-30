--!strict
-- 31_flow (ui-engineer): the client's flow rules, the zone streamer's choice and the HUD slots. Pure: runs offline
-- (tests/30_client_offline.py) and on a server (luau_test.py).
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local FlowMath = require(Client.FlowMath) :: any
local ZonesMath = require(Client.ZonesMath) :: any
local HudSlots = require(Client.HudSlots) :: any
local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
local house = require(RS.Shared.Course.house) :: any

test("31 phase: the sim's own flags win, server phases fill the rest", function()
	expect(FlowMath.phase("Prologue", 1, 0) == "Turn", "frozen 1 is the turn with no message")
	expect(FlowMath.phase("Climb", 2, 0) == "Summit", "frozen 2 is the summit with no message")
	expect(FlowMath.phase("Turn", 0, 0) == "Climb", "our sim thawed before the server said so")
	expect(FlowMath.phase("Summit", 0, 0) == "Summit", "STAY: the phase stays Summit while roaming")
	expect(FlowMath.phase("Planting", 0, 0) == "Planting", "Planting comes from the server")
	expect(FlowMath.phase("Loading", 0, 3) == "Loading", "Loading comes from the server")
	expect(FlowMath.phase(nil, 0, 5) == "Prologue" and FlowMath.phase(nil, 0, 0) == "Climb", "stub: cakes decide")
	expect(FlowMath.phase("Prologue", 0, 0) == "Climb", "a stale Prologue with no live cakes is the climb")
end)

test("31 height, intro card and time text", function()
	expect(FlowMath.height(2.9, 2.9) == 0 and FlowMath.height(1, 2.9) == 0, "the kitchen floor is 0 m, never negative")
	expect(FlowMath.height(214.4 + 2.9, 2.9) == 214, "whole metres")
	expect(FlowMath.height(0 / 0, 2.9) == 0, "NaN-safe")
	local lines = { "a", "b", "c" }
	expect(FlowMath.introLine(0, lines) == 1 and FlowMath.introLine(4.1, lines) == 2 and FlowMath.introLine(11.9, lines) == 3, "one line every 4 s")
	expect(FlowMath.introLine(12.1, lines) == nil, "the card ends at 12 s (under the 15 s cap)")
	expect(FlowMath.timeText(240 * 102.5, 240) == "1:42.50", "m:ss.ss")
	expect(FlowMath.timeText(240 * 3725.25, 240) == "1:02:05.25", "h:mm:ss.ss")
end)

test("31 prologue hints follow gdd 5 and are shown once", function()
	local s = { phase = "Prologue", eaten = 0, aimed = false, seen = {}, gen = 0, sinceEat = 0 }
	expect(FlowMath.hint(s) == "Aim", "cake 1: aim first")
	s.aimed = true
	expect(FlowMath.hint(s) == "Drag", "then drag the cake in")
	s.eaten = 1
	expect(FlowMath.hint(s) == "Hold", "cake 2: HOLD to dig")
	s.eaten = 2
	expect(FlowMath.hint(s) == "Hook", "cake 3: hook the lip")
	s.eaten, s.sinceEat = 3, 4
	expect(FlowMath.hint(s) == nil, "cake 4: no fling hint before 10 s")
	s.sinceEat = 10.5
	expect(FlowMath.hint(s) == "Fling", "cake 4: fling after 10 s on the stool")
	s.seen.Fling = true
	expect(FlowMath.hint(s) == nil, "a seen hint never comes back")
	s.eaten = 4
	expect(FlowMath.hint(s) == nil, "cake 5: none")
	expect(FlowMath.hint({ phase = "Climb", eaten = 0, seen = {} }) == nil, "no prologue hints in the climb")
end)

test("31 WIGGLE shows only after 90 s of trying without moving 1.5 studs", function()
	local st = FlowMath.stuckNew()
	for i = 0, 178 do
		FlowMath.stuckSample(st, i * 0.5, 10 + (i % 2) * 0.3, 50, true)
	end
	expect(not FlowMath.stuck(st), "not yet at 89.5 s of active time")
	FlowMath.stuckSample(st, 90, 10, 50, true)
	expect(FlowMath.stuck(st), "stuck after 90 s of active time within 1.5 studs")
	FlowMath.stuckSample(st, 90.5, 12, 50, true)
	expect(not FlowMath.stuck(st), "moving 2 studs clears it")
	local idle = FlowMath.stuckNew()
	for i = 0, 400 do
		FlowMath.stuckSample(idle, i * 0.5, 10, 50, false)
	end
	expect(not FlowMath.stuck(idle), "idle time (no input changes) never counts")
	FlowMath.stuckReset(st)
	expect(#st.samples == 0, "reset clears")
end)

test("31 zone streamer: camera zone with a 40-stud band, neighbours parented", function()
	local zones = house.zones
	expect(ZonesMath.zoneAt(zones, -5) == 0 and ZonesMath.zoneAt(zones, 10) == 1 and ZonesMath.zoneAt(zones, 200) == 2, "zone lookup")
	local z = ZonesMath.camZone(zones, 100, nil)
	expect(z == 1, "start in zone 1")
	z = ZonesMath.camZone(zones, zones[3].y0 + 10, z)
	expect(z == 1, "10 studs into zone 2: still zone 1 (band)")
	z = ZonesMath.camZone(zones, zones[2].y1 + 41, z)
	expect(z == 2, "41 past the line: zone 2")
	z = ZonesMath.camZone(zones, zones[3].y0 - 20, z)
	expect(z == 2, "back 20 below the line: still zone 2")
	z = ZonesMath.camZone(zones, zones[3].y0 - 41, z)
	expect(z == 1, "41 below: zone 1")
	local w = ZonesMath.want(zones, 2)
	expect(w[1] and w[2] and not w[0], "zone 2 parents 1 and 2 (and 3 when it exists), not the prologue")
	local w0 = ZonesMath.want(zones, 0)
	expect(w0[0] and w0[1] and not w0[2], "the prologue parents itself and zone 1")
end)

test("31 HUD slots never overlap on any kit device (every phase)", function()
	local problems = HudLayout.check(HudSlots, { exclusive = { { "prologue", "climb" } } })
	expect(#problems == 0, table.concat(problems, "; "))
	for _, s in HudSlots do
		if s.name == "Settings" or s.name == "Wiggle" or s.name == "Tune" then
			local w = (s.phone and s.phone.w) or s.w
			local h = (s.phone and s.phone.h) or s.h
			expect(math.min(w, h) >= 44, s.name .. " is under 44 px on phones")
		end
	end
end)
