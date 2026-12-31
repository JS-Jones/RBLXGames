--!strict
-- 07_input_camera: input mapping and camera framing as pure functions.
local RS = game:GetService("ReplicatedStorage")
local InputMap = require(RS.Shared.InputMap)
local CamMath = require(RS.Shared.CamMath)
local TunePanel = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TunePanel)
local Config = require(RS.Shared.Config)

test("touch: relative drag, no jump on touch-down, second finger ignored", function()
	local vp = Vector2.new(1000, 500)
	local t = InputMap.newTouch()
	expect(not t:began("button", true), "a finger on a button is not tracked")
	expect(t:began("a", false), "first finger tracked")
	expect(not t:began("b", false), "second finger not tracked")
	local c = Vector2.new(500, 250)
	c = InputMap.touchMove(c, t:moved("b", Vector2.new(300, 0)), 1.35, vp)
	expect(c == Vector2.new(500, 250), "second finger moved the cursor")
	c = InputMap.touchMove(c, t:moved("a", Vector2.new(10, -10)), 1.35, vp)
	expect((c - Vector2.new(513.5, 236.5)).Magnitude < 1e-3, "relative drag")
	c = InputMap.touchMove(c, t:moved("a", Vector2.new(5000, 5000)), 1.35, vp)
	expect(c == vp, "clamped to the screen")
	t:ended("a")
	expect(t:began("b", false), "the next finger is tracked after the first lifts")
end)

test("gamepad: dead zone, speed, clamp", function()
	local vp = Vector2.new(1000, 500)
	local c = Vector2.new(500, 250)
	expect(InputMap.padMove(c, Vector2.new(0.1, 0.05), 1 / 60, 0.9, vp) == c, "dead zone")
	local m = InputMap.padMove(c, Vector2.new(1, 0), 1, 0.9, vp)
	expect(math.abs(m.X - (500 + 450)) < 1, "full stick = speed screen heights per second: " .. tostring(m))
	local up = InputMap.padMove(c, Vector2.new(0, 1), 0.1, 0.9, vp)
	expect(up.Y < c.Y, "stick up moves the cursor up")
end)

test("ray-plane and depth easing", function()
	local p = InputMap.rayPlaneZ(Vector3.new(0, 5, 30), Vector3.new(0, 0, -1), 0.4) :: Vector3
	expect((p - Vector3.new(0, 5, 0.4)).Magnitude < 1e-4, "hit")
	expect(InputMap.rayPlaneZ(Vector3.new(0, 5, 30), Vector3.new(1, 0, 0), 0) == nil, "parallel ray")
	local d = 0
	for _ = 1, 120 do
		d = InputMap.depthStep(d, -3, 6, 1 / 60)
	end
	expect(math.abs(d + 3) < 0.01, "depth settles: " .. d)
	expect(math.abs(InputMap.depthStep(0, -3, 6, 1 / 60)) < 0.4, "depth eases, never jumps")
end)

test("camera frames the whole set on wide screens and phones in landscape", function()
	local b = CamMath.Box
	local corners = {}
	for _, x in { b.min.X, b.max.X } do
		for _, y in { b.min.Y, b.max.Y } do
			for _, z in { b.min.Z, b.max.Z } do
				table.insert(corners, Vector3.new(x, y, z))
			end
		end
	end
	for _, aspect in { 16 / 9, 2.16, 19.5 / 9, 4 / 3, 21 / 9 } do
		local cf, fov = CamMath.frame(aspect, Config.CamFov)
		for _, c in corners do
			expect(CamMath.fits(cf, fov, aspect, c), string.format("aspect %.2f misses %s", aspect, tostring(c)))
		end
		expect(cf.LookVector.Z < -0.9, "side-on: looks into the room")
	end
	local cf = CamMath.frame(16 / 9, Config.CamFov)
	expect(CamMath.pushIn(cf, Vector3.new(7, 6, 0), 0) == cf, "no push at 0")
	local pushed = CamMath.pushIn(cf, Vector3.new(7, 6, 0), 0.2)
	expect((pushed.Position - Vector3.new(7, 6, 0)).Magnitude < (cf.Position - Vector3.new(7, 6, 0)).Magnitude, "push moves in")
end)

test("tune panel lists every number and copies out changes", function()
	local es = TunePanel.entries(Config)
	local n = 0
	for _, v in Config do
		if type(v) == "number" then
			n += 1
		end
	end
	expect(#es == n, "every number has a slider")
	for _, e in es do
		expect(e.group ~= "Other", "ungrouped key " .. e.key)
	end
	local changed = table.clone(Config)
	changed.HandForce = 1234
	local d = TunePanel.diff(Config, changed)
	expect(string.find(d, "HandForce = 1234", 1, true) ~= nil, "diff: " .. d)
end)
