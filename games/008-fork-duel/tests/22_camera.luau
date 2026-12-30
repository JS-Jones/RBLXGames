--!strict
-- 22_camera (ui-engineer): the duel camera on five screens (portrait and landscape phones, a small phone, a tablet,
-- a desktop) for BOTH seats: your hands, plate, the cake, the table edges and their face all on screen and clear of
-- the score bar; the same view from either side (mirror); the Cam module restores the player's camera; and the
-- HUD slots never overlap (the kit's 5 devices plus portrait phones).
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local DuelMath = require(Client.DuelMath) :: any
local Cam = require(Client.Cam) :: any
local HudSlots = require(Client.HudSlots) :: any
local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
local Config = require(RS.Shared.Config) :: any

local T = DuelMath.table(Config.Table)

local SCREENS = {
	{ name = "portrait phone", w = 390, h = 844 },
	{ name = "landscape phone", w = 844, h = 390 },
	{ name = "small phone", w = 667, h = 375 },
	{ name = "tablet", w = 1024, h = 768 },
	{ name = "desktop", w = 1920, h = 1080 },
}

local function mirror(p: Vector3): Vector3
	return Vector3.new(-p.X, p.Y, -p.Z)
end

for _, s in SCREENS do
	test("22 framing on a " .. s.name .. " (" .. s.w .. "x" .. s.h .. "), both seats", function()
		local frames = {}
		for side = 1, 2 do
			local eye, look, fov = DuelMath.frame(T, side, s.w, s.h)
			local cf = DuelMath.camCFrame(eye, look)
			frames[side] = { cf = cf, fov = fov }
			expect(fov >= DuelMath.FovMin and fov <= DuelMath.FovMax, "fov " .. fov)
			local sg = DuelMath.sgn(side)
			expect(sg * eye.Z > T.SeatZ and eye.Y > 4, "the camera is behind and above your own seat")
			for i, p in DuelMath.keyPoints(T, side) do
				local px, py, depth = DuelMath.project(cf, fov, s.w, s.h, p)
				local u, v = px / s.w, py / s.h
				local tag = string.format("%s side %d key point %d (%.1f, %.1f, %.1f): ", s.name, side, i, p.X, p.Y, p.Z)
				expect(depth > 0, tag .. "behind the camera")
				expect(u >= 0.03 and u <= 0.97, tag .. string.format("off the side (u %.2f)", u))
				expect(v >= DuelMath.bandTop(s.w, s.h) - 0.01 and v <= 0.985, tag .. string.format("outside the band below the score bar (v %.2f)", v))
			end
			-- the cake sits in the middle third, between your plate and their face
			local _, cy = DuelMath.project(cf, fov, s.w, s.h, Vector3.new(0, 1, 0))
			local _, fy = DuelMath.project(cf, fov, s.w, s.h, Vector3.new(0, 2.5, -sg * T.SeatZ))
			local _, ply = DuelMath.project(cf, fov, s.w, s.h, Vector3.new(0, 0, sg * T.PlateZ))
			expect(fy < cy and cy < ply, string.format("%s side %d: face %.0f above cake %.0f above your plate %.0f", s.name, side, fy, cy, ply))
			-- your own head is in view at the bottom but doesn't cover your plate
			local hx, hy, hd = DuelMath.project(cf, fov, s.w, s.h, Vector3.new(0, 2.2, sg * (T.SeatZ + 0.2)))
			local px, py = DuelMath.project(cf, fov, s.w, s.h, Vector3.new(0, 0.1, sg * 8.75))
			local headR = 0.75 / hd * (s.h / 2) / math.tan(math.rad(fov) / 2)
			expect(hy / s.h < 1.0 and hd > 0, string.format("%s side %d: your head is on screen (v %.2f)", s.name, side, hy / s.h))
			expect(math.sqrt((hx - px) ^ 2 + (hy - py) ^ 2) > headR + 4, string.format("%s side %d: your head covers your plate", s.name, side))
			expect(cy / s.h > 0.3 and cy / s.h < 0.7, string.format("%s side %d: cake at v %.2f", s.name, side, cy / s.h))
		end
		-- mirror: side 2 sees the mirrored table exactly as side 1 sees it
		for _, p in DuelMath.keyPoints(T, 1) do
			local x1, y1 = DuelMath.project(frames[1].cf, frames[1].fov, s.w, s.h, p)
			local x2, y2 = DuelMath.project(frames[2].cf, frames[2].fov, s.w, s.h, mirror(p))
			expect(math.abs(x1 - x2) < 0.5 and math.abs(y1 - y2) < 0.5, string.format("mirror mismatch at (%.1f, %.1f): %.1f,%.1f vs %.1f,%.1f", p.X, p.Z, x1, y1, x2, y2))
		end
	end)
end

test("22 rays and projection agree (the mouse lands where it points)", function()
	for side = 1, 2 do
		local eye, look, fov = DuelMath.frame(T, side, 1366, 768)
		local cf = DuelMath.camCFrame(eye, look)
		for _, p in { Vector3.new(0, 0.2, 0), Vector3.new(4, 0.2, 3), Vector3.new(-4, 0.2, -6) } do
			local px, py = DuelMath.project(cf, fov, 1366, 768, p)
			local o, d = DuelMath.ray(cf, fov, 1366, 768, px, py)
			local x, z = DuelMath.onTable(o, d, 0.2)
			expect(x and z and math.abs(x - p.X) < 1e-3 and math.abs(z - p.Z) < 1e-3, "round trip")
		end
	end
end)

test("22 Cam enters, steps, shakes and restores the player's camera", function()
	local c = Instance.new("Camera")
	c.CameraType = Enum.CameraType.Custom
	c.FieldOfView = 70
	local cam = Cam.new(c)
	local origin = CFrame.new(10, 3, -20) * CFrame.Angles(0, math.rad(30), 0)
	Cam.enter(cam, origin, T, 2)
	expect(c.CameraType == Enum.CameraType.Scriptable, "scriptable while seated")
	for _ = 1, 60 do
		Cam.step(cam, 1 / 60, 844, 390)
	end
	local want = Cam.target(cam, 844, 390)
	expect((c.CFrame.Position - want.Position).Magnitude < 1e-3, "eased onto the duel view in a second")
	Cam.shake(cam, 0.5, 0.3)
	Cam.step(cam, 1 / 60, 844, 390)
	expect((c.CFrame.Position - want.Position).Magnitude < 0.5 * math.sqrt(2) + 0.01, "a shake stays small") -- x and y each move up to the amplitude
	Cam.exit(cam)
	expect(c.CameraType == Enum.CameraType.Custom and c.FieldOfView == 70, "leaving restores the type and FOV")
	Cam.exit(cam)
	expect(c.CameraType == Enum.CameraType.Custom, "a second exit is harmless")
end)

test("22 HUD slots never overlap (kit devices + portrait phones)", function()
	local problems = HudLayout.check(HudSlots.slots, HudSlots.Opts)
	for _, d in { { 390, 844 - 58 }, { 375, 667 - 58 }, { 768, 1024 - 58 } } do
		local o = table.clone(HudSlots.Opts)
		o.touch = true
		local L = HudLayout.compute(HudSlots.slots, d[1], d[2], o)
		for _, p in HudLayout.overlaps(L, HudSlots.slots, o) do
			table.insert(problems, string.format("portrait %dx%d: %s", d[1], d[2], p))
		end
		for _, name in { "Objective", "Score", "Status", "Wins", "Leave", "Grip" } do
			expect(L.rects[name] ~= nil, "slot " .. name .. " placed")
		end
	end
	-- the camera's clear band starts below the score bar on every screen
	for _, s in SCREENS do
		local small = math.min(s.w, s.h) <= 500
		local o = table.clone(HudSlots.Opts)
		o.touch = small
		o.small = small
		local L = HudLayout.compute(HudSlots.slots, s.w, s.h - 58, o)
		local sc = L.rects.Score
		local bottom = (sc.y + sc.h + 58) / s.h
		expect(bottom <= DuelMath.bandTop(s.w, s.h) + 0.005, string.format("%s: score bar ends at %.2f, band starts at %.2f", s.name, bottom, DuelMath.bandTop(s.w, s.h)))
	end
	expect(#problems == 0, table.concat(problems, "; "))
	for _, s in HudSlots.slots do
		local h = if s.phone then s.phone.h else s.h
		if s.name == "Leave" then
			expect(h >= 44, "Leave is at least 44 px tall on phones")
		end
	end
end)
