--!strict
--[[
	Body: applies the server's ragdoll / knock / shove / pull to the OWN character (adv. 1; contract §3.3, §5). The
	server never takes network ownership: it sets attributes and keeps the authoritative timers; this client moves.
	- Ragdoll (until, server time) + Knock (Vector3 velocity): Humanoid -> Physics, every assembly gets the knock
	  velocity once per hit, kept in Physics until the time is up, then GettingUp. (The server swaps Motor6Ds for the
	  pre-built BallSockets.)
	- Shove (Vector3 velocity) until ShoveEnds; Pull (Vector3 target) at PullSpeed until PullEnds: a planar
	  LinearVelocity on the root = your own walking + the shove + the pull, so you can still run (Normal pull 10 < 16).
	Body.Start()   Body.active(): boolean (ragdolled, pulled or shoved right now)
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local Body = {}

local player = Ctx.player

local lv: LinearVelocity? = nil
local ragdollUntil = 0
local knockApplied: any = nil
local activeNow = false
local wasPulled = false

function Body.active(): boolean
	return activeNow
end

local function setup(ch: Model)
	ragdollUntil = 0
	knockApplied = nil
	local hrp = ch:WaitForChild("HumanoidRootPart", 10)
	if not (hrp and hrp:IsA("BasePart")) then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "VCBodyAtt"
	att.Parent = hrp
	local v = Instance.new("LinearVelocity")
	v.Name = "VCBodyVel"
	v.Attachment0 = att
	v.RelativeTo = Enum.ActuatorRelativeTo.World
	v.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	v.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	v.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	v.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	v.MaxForce = 60000
	v.Enabled = false
	v.Parent = hrp
	lv = v
end

local function applyKnock(ch: Model)
	local knock = player:GetAttribute("Knock")
	if typeof(knock) ~= "Vector3" or knock == knockApplied then
		return
	end
	knockApplied = knock
	for _, d in ch:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored and d.AssemblyRootPart == d then
			d.AssemblyLinearVelocity = knock
		end
	end
end

local function onRagdoll()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (ch and hum) then
		return
	end
	local untilT = tonumber(player:GetAttribute("Ragdoll")) or 0
	if untilT > Ctx.now() then
		ragdollUntil = untilT
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		applyKnock(ch)
		Ctx.emit("Bonked")
	end
end

local function step()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not (ch and hum and hrp and hrp:IsA("BasePart")) or hum.Health <= 0 then
		activeNow = false
		return
	end
	local now = Ctx.now()
	local ragdolled = ragdollUntil > now
	if ragdolled then
		if hum:GetState() ~= Enum.HumanoidStateType.Physics and not hrp.Anchored then
			hum:ChangeState(Enum.HumanoidStateType.Physics)
		end
	elseif ragdollUntil > 0 then
		ragdollUntil = 0
		knockApplied = nil
		if hum:GetState() == Enum.HumanoidStateType.Physics then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	local add = Vector3.zero
	local shoveEnds = tonumber(player:GetAttribute("ShoveEnds")) or 0
	local shove = player:GetAttribute("Shove")
	if shoveEnds > now and typeof(shove) == "Vector3" then
		add += Vector3.new(shove.X, 0, shove.Z)
	end
	local pullEnds = tonumber(player:GetAttribute("PullEnds")) or 0
	local pull = player:GetAttribute("Pull")
	local pulled = false
	if pullEnds > now and typeof(pull) == "Vector3" and not Ctx.binned() then
		local d = Vector3.new(pull.X - hrp.Position.X, 0, pull.Z - hrp.Position.Z)
		if d.Magnitude > 0.5 then
			pulled = true
			add += d.Unit * (tonumber(player:GetAttribute("PullSpeed")) or 10)
		end
	end
	local v = lv
	activeNow = ragdolled or add.Magnitude > 0.01
	if not v or v.Parent == nil then
		return
	end
	if add.Magnitude > 0.01 and not hrp.Anchored then
		local walk = if ragdolled then Vector3.zero else hum.MoveDirection * hum.WalkSpeed
		local total = walk + add
		v.PlaneVelocity = Vector2.new(total.X, total.Z)
		v.Enabled = true
	else
		v.Enabled = false
	end
	if pulled and not wasPulled then
		Ctx.emit("Pulled")
	end
	wasPulled = pulled
end

function Body.Start()
	player.CharacterAdded:Connect(function(ch: Model)
		task.spawn(setup, ch)
	end)
	if player.Character then
		task.spawn(setup, player.Character)
	end
	player:GetAttributeChangedSignal("Ragdoll"):Connect(function()
		local ok, err = pcall(onRagdoll)
		if not ok then
			Ctx.warnOnce("Body.ragdoll", err)
		end
	end)
	player:GetAttributeChangedSignal("Knock"):Connect(function()
		local ch = player.Character
		if ch and ragdollUntil > Ctx.now() then
			pcall(applyKnock, ch)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			Ctx.warnOnce("Body.step", err)
		end
	end)
end

return Body
