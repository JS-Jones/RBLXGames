--!strict
-- 21_chain: one unbroken day. Each scene is set up in view by the end of the one before: when the next one begins, every
-- prop it shows was already there, in its place, and nothing that was in sight disappears.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)
local Levels = require(RS.Shared.Sim.Levels)
local Stage = require(RS.Shared.Sim.Stage)
local Kit = require(RS.Shared.Sim.Acts.Kit)
local CamMath = require(RS.Shared.CamMath)

-- made by code as the scene runs, or in his hand, or too small to matter
local SKIP: { [string]: boolean } = { Room = true, Chair = true, PhoneHook = true, LeftHatch = true, Cork = true, Hook = true, RidingCup = true, LaserDot = true, StandIn = true, Body = true }

type Seen = { kind: string, p: Vector3 }

local function look(s: any, shift: number): { Seen }
	local cf, fov = CamMath.frame(16 / 9, Config.CamFov)
	cf += Vector3.new(shift, 0, 0)
	local hand = s.rig.hand.Position
	local out = {}
	for _, m in s.folder:GetChildren() do
		if not m:IsA("Model") or SKIP[m.Name] then
			continue
		end
		local p = m:GetPivot().Position
		local clear = false
		for _, d in m:GetDescendants() do
			clear = clear or d:IsA("BasePart") and d.Transparency < 0.95
		end
		local held = (p - hand).Magnitude < 1.6
		-- behind him in his chair nothing can be seen
		local seat = if s.seat then s.seat.x elseif s.act and s.act.seat then s.act.seat.x else Config.HipX
		local hidden = math.abs(p.X - seat) < 2.4 and p.Z < -1.5 and p.Y > 0.5 and p.Y < 7
		if clear and p.Y < 11.7 and not hidden and not held and CamMath.fits(cf, fov, 16 / 9, p) then
			table.insert(out, { kind = (string.gsub(m.Name, "^Left", "")), p = p })
		end
	end
	return out
end

local function nearest(a: Seen, list: { Seen }): number
	local best = math.huge
	for _, b in list do
		if b.kind == a.kind then
			best = math.min(best, (b.p - a.p).Magnitude)
		end
	end
	return best
end

test("nothing pops in or out between scenes", function()
	local s: any = Session.new(workspace, Config, "StandIn")
	local bad = {}
	for n = 2, Levels.Count - 2 do -- (into the last scene it's pitch dark)
		s:LoadLevel(n)
		if s.shimmy then
			s.going = "there"
			s.shimmy.x, s.shimmy.goalX = Config.ChairStop, Config.ChairStop
			s.rig:Place(Config.ChairStop, 1)
			s:PoseBody()
		end
		-- as it stands at the end of each scene
		local a = s.act
		if n == Levels.Find("Full Blast") then
			a.castor.x = Config.HipX
			a.n = 2
		elseif n == Levels.Find("Laundry Basketball") then
			for _, c in s:FindAll("Sock") do
				c:PivotTo(CFrame.new(Config.TubX, 0.4, Config.PlaneZ))
				s:StepToss()
			end
		elseif n == Levels.Find("Special Delivery") then
			s.parcel = s:ThrowParcel()
		elseif a and a.toys then
			for i, t in a.toys do
				if i ~= a.o.tempt then
					t.x = a.o.goalX + 0.5
				end
			end
		elseif n == Levels.Find("The Washing Line") or n == Levels.Find("Let the Light In") then
			a.mode, a.n = "over", 2
			for _, d in a.drapes do
				d.open = 1
			end
		elseif n == Levels.Find("Up the Bunting") then
			for i = 1, 3 do
				a.hung = i
				a.loops[i]:PivotTo(CFrame.new(a:Nail(i) - Vector3.new(0, 0.25, 0)))
				if i > 1 then
					a:String(i - 1)
				end
			end
		elseif n == Levels.Find("Yuzu's Nap") then
			a.x = a.o.mat
		elseif n == Levels.Find("Tea Train") then
			for i = 1, 5 do
				table.insert(a.cups, { off = -1.9 + i * 0.75, v = 0, model = Kit.Prop(s, "Cup", 1, CFrame.new(0, 4, 0)) })
			end
		elseif a and a.len then
			a.len, a.a = a.o.down, 0
		end
		for _ = 1, 90 do
			s.now += 1 / 60
			if a then
				s:SetInput(Vector3.new(0, 4, 0), false)
				s:StepAct(1 / 60)
			end
		end
		s.state, s.goalDone = "won", true
		expect(s:StartBridge(), "scene " .. n .. " has a bridge")
		local last = nil
		s.onEvent = function(k: string)
			last = if k == "bridged" then k else last
		end
		for _ = 1, 60 * 9 do
			s.now += 1 / 60
			s:StepBridge(1 / 60)
			s:PoseBody()
			if last then
				break
			end
		end
		expect(last == "bridged", "scene " .. n .. " gets there")
		local shift = if n <= 2 then CamMath.roomShift(Config.ChairStop, Config.HipX) elseif n == 3 then CamMath.farShift() else 0
		local before = look(s, shift)
		local hand = s.rig.hand.Position
		s:LoadLevel(n + 1, true)
		for _ = 1, 2 do
			s:StepAct(1 / 60)
		end
		local after = look(s, shift)
		expect((s.rig.hand.Position - hand).Magnitude < 2.5, string.format("into scene %d his hand stays (%.1f)", n + 1, (s.rig.hand.Position - hand).Magnitude))
		for _, x in after do
			local d = nearest(x, before)
			if d > 0.5 then
				table.insert(bad, string.format("%d>%d %s pops in at %.1f %.1f %.1f (%.1f)", n, n + 1, x.kind, x.p.X, x.p.Y, x.p.Z, d))
			end
		end
		for _, x in before do
			local d = nearest(x, after)
			if d > 0.5 then
				table.insert(bad, string.format("%d>%d %s vanishes from %.1f %.1f %.1f (%.1f)", n, n + 1, x.kind, x.p.X, x.p.Y, x.p.Z, d))
			end
		end
	end
	for _, b in bad do
		print("PLAY  POP " .. b)
	end
	s:Destroy()
	expect(#bad == 0, #bad .. " things pop")
end)

test("what lies about is out of the way and only scenery", function()
	local s: any = Session.new(workspace, Config, "StandIn")
	for n = 1, Levels.Count do
		s:LoadLevel(n)
		for _, l in s.left do
			for _, d in l.model:GetDescendants() do
				if d:IsA("BasePart") then
					expect(not d.CanCollide and not d.CanQuery, l.kind .. " is only scenery")
				end
			end
		end
	end
	expect(#Stage.LeftAt(1) < #Stage.LeftAt(13), "the mess grows all day")
	s:Destroy()
end)
