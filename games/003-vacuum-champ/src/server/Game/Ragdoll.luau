--!strict
--[[
	Game/Ragdoll: bonks, knockback, shoves and pulls (contract 3.3, adv. 1). The server never takes network ownership:
	it flips pre-built BallSockets and sets attributes; the owning client applies the physics (ChangeState(Physics) +
	ApplyImpulse, per-frame pull/shove velocity, GettingUp at the end). Server timers are the rule.
	Fakes (no character) get the same motion on their virtual position (Shared/Motion), in Ragdoll.step.

	Ragdoll.prepare(char)                       one disabled BallSocket per Motor6D; RequiresNeck/BreakJointsOnDeath off
	Ragdoll.bonk(a, secs, knock: Vector3)       attrs Ragdoll (until) + Knock
	Ragdoll.shove(a, v: Vector3, secs)          attrs Shove + ShoveEnds
	Ragdoll.pull(a, toward, speed, secs)        attrs Pull / PullSpeed / PullEnds
	Ragdoll.cancelPull(a)   Ragdoll.isDown(a): boolean   Ragdoll.isPulled(a): boolean
	Ragdoll.step(dt)                            restores characters at the end (+1.0 s immunity); moves fakes
	Ragdoll.clear(a)                            stands a character back up now (respawn)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Motion = require(ReplicatedStorage.Shared.Motion)
local Ctx = require(script.Parent.Ctx)

local Ragdoll = {}

local down: { [Model]: boolean } = {}

function Ragdoll.prepare(char: Model)
	if char:GetAttribute("RagdollReady") then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
	end
	for _, m in char:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Name ~= "RootJoint" and m.Name ~= "Root" then
			local p0 = m.Part0 :: BasePart
			local p1 = m.Part1 :: BasePart
			local a0 = Instance.new("Attachment")
			a0.Name = "RagA_" .. m.Name
			a0.CFrame = m.C0
			a0.Parent = p0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagB_" .. m.Name
			a1.CFrame = m.C1
			a1.Parent = p1
			local s = Instance.new("BallSocketConstraint")
			s.Name = "RagSocket"
			s.Attachment0 = a0
			s.Attachment1 = a1
			s.LimitsEnabled = true
			s.UpperAngle = 60
			s.Enabled = false
			s:SetAttribute("Motor", m.Name)
			s.Parent = p1
		end
	end
	char:SetAttribute("RagdollReady", true)
end

local function setJoints(char: Model, ragdolled: boolean)
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") and d.Name ~= "RootJoint" and d.Name ~= "Root" then
			d.Enabled = not ragdolled
		elseif d:IsA("BallSocketConstraint") and d.Name == "RagSocket" then
			d.Enabled = ragdolled
		end
	end
	down[char] = if ragdolled then true else nil
end

function Ragdoll.isDown(a: any): boolean
	return a.ragdollUntil > Ctx.now()
end

function Ragdoll.isPulled(a: any): boolean
	return a.pullUntil > Ctx.now()
end

function Ragdoll.bonk(a: any, secs: number, knock: Vector3)
	local now = Ctx.now()
	a.ragdollUntil = math.max(a.ragdollUntil, now + secs)
	a.knockVel = knock
	Kit.Handles.setAttr(a.h, "Ragdoll", a.ragdollUntil)
	Kit.Handles.setAttr(a.h, "Knock", knock)
	local char = Kit.Handles.character(a.h)
	if char and not a.bagged then
		setJoints(char, true)
	end
end

function Ragdoll.shove(a: any, v: Vector3, secs: number)
	a.shoveUntil = Ctx.now() + secs
	a.shoveVel = v
	Kit.Handles.setAttr(a.h, "Shove", v)
	Kit.Handles.setAttr(a.h, "ShoveEnds", a.shoveUntil)
end

function Ragdoll.pull(a: any, toward: Vector3, speed: number, secs: number)
	local now = Ctx.now()
	a.pullTo = toward
	a.pullSpeed = speed
	a.pullUntil = math.max(a.pullUntil, now + secs)
	Kit.Handles.setAttr(a.h, "Pull", toward)
	Kit.Handles.setAttr(a.h, "PullSpeed", speed)
	Kit.Handles.setAttr(a.h, "PullEnds", a.pullUntil)
end

function Ragdoll.cancelPull(a: any)
	a.pullUntil = 0
	Kit.Handles.setAttr(a.h, "PullEnds", 0)
end

function Ragdoll.clear(a: any)
	a.ragdollUntil = 0
	a.pullUntil = 0
	a.shoveUntil = 0
	a.knockVel = Vector3.zero
	Kit.Handles.setAttr(a.h, "Ragdoll", 0)
	Kit.Handles.setAttr(a.h, "PullEnds", 0)
	Kit.Handles.setAttr(a.h, "ShoveEnds", 0)
	local char = Kit.Handles.character(a.h)
	if char and down[char] then
		setJoints(char, false)
	end
end

-- moves a fake's virtual position by its pull / shove / knock (real players do this on their own client)
local function moveVirtual(a: any, dt: number, now: number)
	local p = a.virtual
	if not p or a.bagged then
		return
	end
	local v = Vector3.zero
	if a.pullUntil > now then
		v += Motion.pullVelocity(p, a.pullTo, a.pullSpeed)
	end
	if a.shoveUntil > now then
		v += a.shoveVel
	end
	if a.knockVel.Magnitude > 0.5 then
		v += Vector3.new(a.knockVel.X, 0, a.knockVel.Z)
		a.knockVel = Motion.knockDecay(a.knockVel, dt)
	end
	if v.Magnitude > 0 and Ctx.S.Bots then
		Ctx.S.Bots.moveVirtual(a, v * dt)
	end
end

function Ragdoll.step(dt: number)
	local now = Ctx.now()
	for _, a in Ctx.S.Actors.all() do
		if a.ragdollUntil > 0 and a.ragdollUntil <= now then
			a.ragdollUntil = 0
			if a.koUntil == 0 then
				a.immuneUntil = now + Config.Fair.Immune -- no chains (fairness 3): blink after getting up
				Kit.Handles.setAttr(a.h, "ImmuneUntil", a.immuneUntil)
			end
			local char = Kit.Handles.character(a.h)
			if char and down[char] then
				setJoints(char, false)
			end
		end
		if a.h.fake then
			moveVirtual(a, dt, now)
		end
	end
	for char in down do
		if not char.Parent then
			down[char] = nil
		end
	end
end

function Ragdoll.reset()
	for char in down do
		if char.Parent then
			setJoints(char, false)
		end
	end
	table.clear(down)
end

return Ragdoll
