--!strict
-- 18_shimmy: waddling the chair to the telephone: a good rhythm gets there, holding on tips it over, leaning back saves
-- it, things on the floor need a higher tip; the whole scene plays through, facing right at the end, never stretching.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Shimmy = require(RS.Shared.Sim.Shimmy)
local Session = require(RS.Shared.Sim.Session)
local Levels = require(RS.Shared.Sim.Levels)
local IK = require(RS.Shared.Sim.IK)
local CamMath = require(RS.Shared.CamMath)

local function blocks(): { Shimmy.Block }
	local out = {}
	for _, b in Levels.Blocks do
		table.insert(out, { x = b.x, need = math.rad(b.need) })
	end
	return out
end

-- a player who holds until the chair is tipped `release` of the way, then lets go until it lands
local function play(release: number, limit: number): (any, number, { [string]: number })
	local s = Shimmy.new(Config, Config.HipX, Config.HipX, Config.ChairStop, blocks())
	local t, hold, seen = 0, true, {}
	local more = 0 -- after a bonk he tips a little higher
	while t < limit and not s.arrived do
		if hold and math.abs(s.angle) > (release + more) * math.rad(Config.ShimmyTip) then
			hold = false
		end
		for _, e in Shimmy.step(s, if hold then 1 else 0, 1 / 60) do
			seen[e] = (seen[e] or 0) + 1
			if e == "land" or e == "bonk" or e == "up" then
				hold = true
			end
			if e == "bonk" and release > 0.3 then
				more = 0.15
			elseif e == "land" then
				more = 0
			end
		end
		t += 1 / 60
	end
	return s, t, seen
end

test("a good rhythm, tipping higher when something is in the way, gets there; greed falls over; timid steps get stuck at the cat", function()
	local s, t, seen = play(0.45, 120)
	print(string.format("rhythm: %.0f s, %d steps, %d falls", t, s.steps, s.falls))
	expect(s.arrived and s.falls == 0 and t > 12 and t < 70, "a good rhythm arrives in " .. t)
	local g = play(5, 20)
	expect(g.falls >= 3 and not g.arrived, "holding on tips him over: " .. g.falls)
	local w, _, sw = play(0.2, 60)
	expect(not w.arrived and (sw.bonk or 0) > 0 and w.x < Levels.Blocks[1].x, "tiny steps stop at the book")
	expect((seen.lift or 0) >= s.steps, "every step starts with a lift")
end)

test("leaning the other way saves a tip; a fall costs a little ground", function()
	local s = Shimmy.new(Config, 10, Config.HipX, Config.ChairStop)
	local tip = math.rad(Config.ShimmyTip)
	while s.angle < tip * 0.9 do
		Shimmy.step(s, 1, 1 / 60)
	end
	local saved = false
	for _ = 1, 180 do
		for _, e in Shimmy.step(s, -1, 1 / 60) do
			saved = saved or e == "save"
		end
		if saved then
			break
		end
	end
	expect(saved and s.falls == 0, "saved")
	local x = s.goalX
	for _ = 1, 600 do
		Shimmy.step(s, if s.falls == 0 then 1 else 0, 1 / 60)
	end
	expect(s.falls == 1 and s.mode == "sit" and s.goalX < x and s.angle == 0, "fell once, upright again a little further back")
end)

test("facing right is the mirror of facing left, one arm length", function()
	local l, r = IK.rig(Config, 10, -1), IK.rig(Config, 10, 1)
	for _, o in { Vector3.new(-5, 2, 0), Vector3.new(-3, 6, 0), Vector3.new(-1, 9, 0), Vector3.new(-9, 1, 0) } do
		local tl = IK.clampTarget(l, Vector3.new(10 + o.X, o.Y, Config.PlaneZ))
		local tr = IK.clampTarget(r, Vector3.new(10 - o.X, o.Y, Config.PlaneZ))
		expect(math.abs((tl.X - 10) + (tr.X - 10)) < 1e-3 and math.abs(tl.Y - tr.Y) < 1e-3, "the reach mirrors")
		local p = IK.solve(r, tr, Vector3.new(30, 5, 0))
		local len = (p.elbow - p.shoulder).Magnitude + (p.hand - p.elbow).Magnitude
		expect(math.abs(len - Config.UpperArm - Config.ForeArm) < 0.06, "never stretched: " .. len)
		expect(p.face == 1 and p.headLook.X > 0, "looks right")
	end
end)

test("the scene: the look, the turn, the way, the telephone at his ear", function()
	local s = Session.new(workspace, Config, "Mortimer")
	s:LoadLevel(Levels.Find("Ring Ring Ring"))
	local seen: { [string]: number } = {}
	local more = 0
	s.onEvent = function(k: string, d: any)
		if k == "shimmy" and (d == "bonk" or d == "land") then
			more = if d == "bonk" then 0.15 else 0
		end
		local key = if k == "shimmy" then tostring(d) else k
		seen[key] = (seen[key] or 0) + 1
	end
	expect(s:Travelling() and s.going == "look", "first the look along the wall")
	local chair = s:Find("Chair") :: Model
	local x0 = chair:GetPivot().Position.X
	local hold, most = true, 0
	for _ = 1, 60 * 90 do
		local sh = s.shimmy
		if s.going == "go" then
			if hold and sh.angle > (0.45 + more) * math.rad(Config.ShimmyTip) then
				hold = false
			elseif not hold and sh.angle == 0 then
				hold = true
			end
		end
		s.leanInput = if hold then 1 else 0
		s.now += 1 / 60
		s:StepShimmy(1 / 60)
		s:PoseBody()
		most = math.max(most, if sh then math.abs(sh.angle) else 0)
		if s.going == "there" then
			break
		end
	end
	expect(seen.turn == 1 and seen.go == 1 and seen.arrived == 1, "turned, went, arrived")
	expect(s.going == "there" and not s:Travelling(), "there: " .. s.going)
	local moved = chair:GetPivot().Position.X - x0
	expect(math.abs(moved - (Config.ChairStop - Config.HipX)) < 0.1, "the chair stands by the telephone: moved " .. moved)
	local hs = (s:Find("Handset") :: Model).PrimaryPart :: BasePart
	local want = Vector3.new(hs.Position.X, hs.Position.Y, Config.PlaneZ)
	local short = (IK.clampTarget(s.rig.ik, want) - want).Magnitude
	expect(short < 0.9, string.format("the receiver is within reach (short by %.2f)", short))
	s.rig.hand.CFrame = CFrame.new(IK.clampTarget(s.rig.ik, want))
	expect(s.rig:Grab() and s.rig:Held() == s:Find("Handset"), "takes it")
	expect(((s:Find("PhoneHook") :: Model).PrimaryPart :: BasePart):FindFirstChild("Holster") == nil, "off the hook")
	s:PoseBody()
	expect(s:GoalSpot().X < s:PlaneMouth().X, "his ear is behind his mouth, facing right")
	s:Destroy()
end)

test("the camera glides from the left to the far right wall and back", function()
	local far = CamMath.farShift()
	expect(CamMath.look(0, far) < 0.01 and CamMath.look(3.4, far) > far * 0.97 and CamMath.look(Config.ShimmyIntro, far) < far * 0.02, "there and back")
	local last = 0
	for t = 0, 3.3, 0.1 do
		local v = CamMath.look(t, far)
		expect(v >= last - 1e-6, "only to the right on the way out")
		last = v
	end
	for _, aspect in { 1.33, 1.78, 2.16 } do
		local cf = CamMath.frame(aspect, Config.CamFov)
		expect(CamMath.fits(cf + Vector3.new(far, 0, 0), Config.CamFov, aspect, Vector3.new(Config.PhoneX, Config.PhoneY, Config.PlaneZ)), "the telephone is in shot")
		for _, x in { Config.HipX, 17, Config.ChairStop } do
			expect(CamMath.fits(cf + Vector3.new(CamMath.roomShift(x, Config.HipX), 0, 0), Config.CamFov, aspect, Vector3.new(x, 5, 0)), "he's always in shot")
		end
	end
end)
