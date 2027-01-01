--!strict
-- 05_grab: what the hand touches is the grab candidate; small things weld, the fork pivots and is steered along the
-- arm, the rug and trolley drag on a pivot; release clears every joint; a moving release throws; the spear sticks
-- only on a fast poke and the hand pulls the cake off the fork.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Props = require(RS.Shared.Sim.Props)
local Session = require(RS.Shared.Sim.Session)

local function handAt(s: any, p: Vector3)
	s.rig.hand.CFrame = CFrame.new(p)
end

local function count(inst: Instance, class: string): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA(class) then
			n += 1
		end
	end
	return n
end

test("candidate, rigid grab, release and throw", function()
	local s = Session.new(workspace, Config)
	handAt(s, Vector3.new(0, 9, 0))
	local m0 = s.rig:Candidate()
	expect(m0 == nil, "nothing to grab in mid-air")
	expect(not s.rig:Grab(), "grabbed air")
	local book = (s:Find("Book") or Props.Build("Book", CFrame.new(-2, 0.25, Config.PlaneZ), s.folder)) :: Model
	handAt(s, (book.PrimaryPart :: BasePart).Position + Vector3.new(0, 0.5, 0))
	local m = s.rig:Candidate()
	expect(m ~= nil and m:GetAttribute("Kind") == "Book", "the book is the candidate")
	expect(s.rig:Grab() and s.rig:Held() ~= nil, "grabbed")
	expect(count(s.rig.hand, "WeldConstraint") == 1, "welded")
	s.rig.hand.AssemblyLinearVelocity = Vector3.new(-20, 10, 0)
	local held = s.rig:Held() :: Model
	s.rig:Release()
	expect(s.rig:Held() == nil and count(s.rig.hand, "WeldConstraint") == 0 and count(s.rig.hand, "NoCollisionConstraint") > 0, "released")
	local v = (held.PrimaryPart :: BasePart).AssemblyLinearVelocity
	print("throw velocity " .. tostring(v))
	expect((v - Vector3.new(-20, 10, 0) * Config.ThrowBoost).Magnitude < 0.5, "thrown at the hand's speed")
	s:Destroy()
end)

test("a flick throws by its fastest moment; a gentle let-go just drops", function()
	local s = Session.new(workspace, Config)
	local cup = s:Find("Teacup") :: Model
	local root = cup.PrimaryPart :: BasePart
	handAt(s, root.Position + Vector3.new(0, 0.4, 0))
	expect(s.rig:Grab() and s.rig:Held() == cup, "took the cup")
	table.insert(s.rig.trail, { t = os.clock(), v = Vector3.new(-25, 12, 0) }) -- the flick
	s.rig.hand.AssemblyLinearVelocity = Vector3.new(-4, 0, 0) -- the hand has slowed by the time the button lifts
	s.rig:Release()
	local v = root.AssemblyLinearVelocity
	expect(v.Magnitude > 40 and v.Magnitude <= Config.ThrowMax + 0.1 and v.X < 0 and v.Y > 0, "thrown hard: " .. tostring(v))
	s:Reset()
	cup = s:Find("Teacup") :: Model
	root = cup.PrimaryPart :: BasePart
	handAt(s, root.Position + Vector3.new(0, 0.4, 0))
	expect(s.rig:Grab(), "again")
	s.rig.hand.AssemblyLinearVelocity = Vector3.new(-3, 0, 0)
	s.rig:Release()
	expect(root.AssemblyLinearVelocity.Magnitude < 4, "put down gently")
	s:Destroy()
end)

test("things on a pulled table come along; a yank leaves them", function()
	local s = Session.new(workspace, Config)
	local tbl = (s:Find("Table") :: Model).PrimaryPart :: BasePart
	local cake = s:Cake() :: BasePart
	local cup = (s:Find("Teacup") :: Model).PrimaryPart :: BasePart
	tbl.AssemblyLinearVelocity = Vector3.new(2, 0, 0)
	cake.AssemblyLinearVelocity = Vector3.zero
	cup.AssemblyLinearVelocity = Vector3.zero
	for _ = 1, 20 do
		tbl.AssemblyLinearVelocity = Vector3.new(2, 0, 0)
		s:StepCarry(1 / 60)
	end
	expect(cake.AssemblyLinearVelocity.X > 1.8 and cup.AssemblyLinearVelocity.X > 1.8, "cake and cup ride along: " .. cake.AssemblyLinearVelocity.X)
	cake.AssemblyLinearVelocity = Vector3.zero
	tbl.AssemblyLinearVelocity = Vector3.new(Config.PullFlingSpeed + 2, 0, 0)
	s:StepCarry(1 / 60)
	expect(cake.AssemblyLinearVelocity.X == 0, "a yank leaves it behind")
	-- the rug under a pulled table doesn't hold the cake back
	tbl.AssemblyLinearVelocity = Vector3.new(2, 0, 0);
	((s:Find("Rug") :: Model).PrimaryPart :: BasePart).AssemblyLinearVelocity = Vector3.new(0.5, 0, 0)
	for _ = 1, 10 do
		tbl.AssemblyLinearVelocity = Vector3.new(2, 0, 0)
		s:StepCarry(1 / 60)
	end
	expect(cake.AssemblyLinearVelocity.X > 1.8, "rides the table, not the rug under it")
	-- hauling: the fork and hand pass what stands on the table, then touch it again
	local PS = game:GetService("PhysicsService")
	local grip = (s:Find("Fork") :: Model):FindFirstChild("Grip") :: BasePart
	expect(PS:CollisionGroupsAreCollidable(grip.CollisionGroup, cake.CollisionGroup), "the fork touches the cake")
	s.ghostAt = s.now
	s:StepGhost()
	expect(not PS:CollisionGroupsAreCollidable(grip.CollisionGroup, cake.CollisionGroup), "hauling: the fork passes the cake")
	expect(PS:CollisionGroupsAreCollidable(grip.CollisionGroup, tbl.CollisionGroup), "but not the table")
	s.now += 1
	s:StepGhost()
	expect(PS:CollisionGroupsAreCollidable(grip.CollisionGroup, cake.CollisionGroup), "and touches it again after")
	s:Destroy()
end)

test("the fork is held where grabbed, on a pivot, pointing along the arm", function()
	local s = Session.new(workspace, Config)
	local fork = s:Find("Fork") :: Model
	local grip = fork:FindFirstChild("Grip") :: BasePart
	local at = grip.CFrame:PointToWorldSpace(Vector3.new(0.4, 0, 0))
	handAt(s, at + Vector3.new(0.4, 0, 0))
	local cm = s.rig:Candidate()
	print("fork candidate " .. tostring(cm and cm:GetFullName()))
	expect(s.rig:Grab(), "grabbed the fork")
	expect(s.rig:Held() == fork, "holding the fork")
	expect(count(s.rig.hand, "BallSocketConstraint") == 1, "pivot joint")
	expect(count(fork, "AlignOrientation") == 2, "steered (plus the plane's turn lock)")
	expect(s.rig.longSign == 1, "tines point away from the body")
	s.rig:Step(0)
	local al: AlignOrientation = nil :: any
	for _, d in fork:GetDescendants() do
		if d:IsA("AlignOrientation") and d.Name ~= "InPlane" then
			al = d
		end
	end
	local dir = al.CFrame.XVector
	print("fork steer dir " .. tostring(dir) .. " arm " .. tostring(s.rig:ArmDir()))
	expect(dir:Dot(s.rig:ArmDir()) > 0.99, "steered along the arm")
	s.rig:Release()
	expect(count(fork, "AlignOrientation") == 1 and count(fork, "Attachment") == 1, "joints cleared (the plane lock stays)")
	s:Destroy()
end)

test("the fork is easy to take from its stand in every level, and stays in it till then", function()
	-- test servers don't step physics, so the hand is put exactly where the reach limits let the mouse send it
	local s = Session.new(workspace, Config)
	for n = 1, require(RS.Shared.Sim.Levels).Count do
		s:LoadLevel(n)
		if not s:Find("Fork") then
			continue -- the throwing and catching scenes are for the bare hand
		end
		local fork = s:Find("Fork") :: Model
		local root = fork.PrimaryPart :: BasePart
		local stand = (s:Find("ForkStand") :: Model).PrimaryPart :: BasePart
		expect(stand:FindFirstChild("Holster") ~= nil and not root.CanCollide, "held in its stand, in nobody's way")
		local hits = 0
		for i = 0, 30 do
			local y = 2.5 + i * 5 / 30
			s.rig:SetTarget(Vector3.new(Config.ForkStandX, y, Config.PlaneZ))
			local t = s.rig:Target()
			handAt(s, t)
			if s.rig:Candidate() == fork and (t - Vector3.new(Config.ForkStandX, y, Config.PlaneZ)).Magnitude < 0.3 then
				hits += 1
			end
		end
		expect(hits >= 25, "level " .. n .. " only " .. hits .. " of 31 spots take the fork")
		if n == 1 then
			handAt(s, Vector3.new(Config.ForkStandX, 3, Config.PlaneZ)) -- low on the shaft: still tines first
			expect(s.rig:Grab() and s.rig:Held() == fork, "taken")
			expect(s.rig.longSign == 1, "the tines point away from him wherever he takes it")
			expect(stand:FindFirstChild("Holster") == nil and root.Anchored == false and root.CanCollide, "free of the stand, solid again")
		end
	end
	s:Destroy()
end)

test("the fork always wins the grab over the rug or a cup under it", function()
	local s = Session.new(workspace, Config)
	local fork = s:Find("Fork") :: Model
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	-- the fork lying on the rug's near end, the hand touching both (the rug nearer)
	local top = rug.Position.Y + rug.Size.Y / 2
	fork:PivotTo(CFrame.new(rug.Position.X + rug.Size.X / 2 + 2, top + 0.02, Config.PlaneZ) * CFrame.Angles(0, math.pi, 0))
	local shaft = fork:FindFirstChild("Shaft") :: BasePart
	handAt(s, Vector3.new(shaft.Position.X, top + Config.HandRadius + 0.05, Config.PlaneZ + 0.25))
	local m = s.rig:Candidate()
	expect(m == fork, "the fork is the candidate, got " .. tostring(m and m.Name))
	s:Destroy()
end)

test("the rug and trolley drag on a pivot", function()
	local s = Session.new(workspace, Config)
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edge = rug.CFrame:PointToWorldSpace(Vector3.new(rug.Size.X / 2 - 0.3, 0.1, 0))
	handAt(s, edge + Vector3.new(0, 0.5, 0))
	local m = s.rig:Candidate()
	expect(m ~= nil and m:GetAttribute("Kind") == "Rug", "rug edge is the candidate, got " .. tostring(m and m.Name))
	expect(s.rig:Grab(), "grabbed")
	expect(count(s.rig.hand, "BallSocketConstraint") == 1 and count(s.rig.hand, "WeldConstraint") == 0, "pivot, no weld")
	s.rig:Release()
	s:Destroy()
end)

test("spear: fast poke sticks, slow doesn't, taking the cake unspears it", function()
	local s = Session.new(workspace, Config)
	local fork = s:Find("Fork") :: Model
	local tine = fork:FindFirstChild("Tines") :: BasePart
	local cake = s:Cake() :: BasePart
	fork.PrimaryPart.AssemblyLinearVelocity = tine.CFrame.XVector * (Config.SpearSpeed * 0.5)
	expect(not s:TrySpear(tine, cake), "slow poke stuck")
	fork.PrimaryPart.AssemblyLinearVelocity = tine.CFrame.YVector * (Config.SpearSpeed * 3)
	expect(not s:TrySpear(tine, cake), "sideways brush stuck")
	fork.PrimaryPart.AssemblyLinearVelocity = tine.CFrame.XVector * (Config.SpearSpeed * 1.5)
	expect(s:TrySpear(tine, cake), "fast poke didn't stick")
	expect(s.spearJoint ~= nil, "joint")
	-- a gentle move keeps it on, a hard jerk tears it off
	s:Step(1 / 60)
	tine.AssemblyLinearVelocity += Vector3.new(0, Config.SpearBreakAccel * 0.5 / 60, 0)
	s:Step(1 / 60)
	expect(s.spearJoint ~= nil, "a gentle move tore the cake off")
	tine.AssemblyLinearVelocity += Vector3.new(0, Config.SpearBreakAccel * 2 / 60, 0)
	s:Step(1 / 60)
	expect(s.spearJoint == nil, "a hard jerk didn't tear it off")
	cake.AssemblyLinearVelocity = Vector3.zero
	fork.PrimaryPart.AssemblyLinearVelocity = tine.CFrame.XVector * (Config.SpearSpeed * 1.5)
	local again = s:TrySpear(tine, cake)
	print("re-spear " .. tostring(again) .. " state " .. s.state)
	expect(again, "re-spear")
	handAt(s, cake.Position + Vector3.new(0, 0.9, 0))
	local ok = s.rig:Grab()
	print("cake grab " .. tostring(ok) .. " held " .. tostring(s.rig:Held() and (s.rig:Held() :: Model):GetFullName()) .. " cake " .. cake:GetFullName() .. " same " .. tostring(s.rig:Held() == cake.Parent))
	expect(ok and s.rig:Held() == cake.Parent, "took the cake")
	expect(s.spearJoint == nil, "still speared")
	s:Destroy()
end)
