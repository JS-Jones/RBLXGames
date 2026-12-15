--!strict
--[[
	Control/Pilot: the client flight controller (contract §4.3, advice #1 fix 3). One controller everywhere (lobby,
	free-fly, match): PlatformStand + LinearVelocity + AlignOrientation, rebuilt on every CharacterAdded. Each frame it
	reads the root's real position/velocity (physics is the truth), runs Shared/Flight.velocity and feeds the result
	to the LinearVelocity. Any error = plain hover (velocity 0), never a frozen bird.

	Pilot.Start()
	Pilot.dashed: BindableEvent      (dir: Vector3) fires the instant a local DASH starts (View: streak, FOV kick)
	Pilot.heading(): Vector3         flat unit heading (Cam follows it)
	Pilot.dashing(): boolean         Pilot.root(): BasePart?
	Pilot.dashState(): { charges, max, cooldown, nextAt }   the locally predicted charges (Buttons draws them)
	Pilot.snap(pos?)                 reset the body after a server snap (GameEvent "snap")
	Pilot.knock(dir, dist?)          a shove (GameEvent "knock": shield pop 8, Boing! / Wind Cannon `dist` studs)
	Cards (B2): the mods come from Flight.live (HeadStart, FlockBoost, Jammer, SlowUntil, Sink, Hover, NetUntil);
	EmpUntil refuses the local Dash; LockdownUntil turns the Goal into a push-out dome for flying birds.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Input = require(script.Parent.Input)

local Pilot = {}

Pilot.dashed = Instance.new("BindableEvent")

local player = Players.LocalPlayer
local F = Config.Flight

local root: BasePart? = nil
local hum: Humanoid? = nil
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil
local heading = Vector3.new(0, 0, -1)
local dashT = 0
local dashDir = Vector3.new(0, 0, -1)
local bank = 0
local dash: Rules.DashState = { charges = 1, max = 1, cooldown = Config.Dash.Cooldown, nextAt = 0 }
local warned = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local FLY_STATES = { free = true, nest = true, fly = true, crossed = true }
local DASH_STATES = { free = true, fly = true, crossed = true }

function Pilot.heading(): Vector3
	return heading
end

function Pilot.dashing(): boolean
	return dashT > 0
end

function Pilot.root(): BasePart?
	return root
end

function Pilot.dashState(): Rules.DashState
	return dash
end

local function attrNum(key: string, default: number): number
	local v = player:GetAttribute(key)
	return if type(v) == "number" then v else default
end

local function syncDash()
	dash = {
		charges = attrNum("DashCharges", Config.Dash.Charges),
		max = attrNum("DashMax", Config.Dash.Charges),
		cooldown = attrNum("DashCooldown", Config.Dash.Cooldown),
		nextAt = attrNum("DashNextAt", 0),
	}
end

local function state(): string
	local s = player:GetAttribute("PigeonState")
	return if type(s) == "string" then s else "free"
end

local function nest(name: string): (Vector3?, number)
	local world = workspace:FindFirstChild("World")
	local nests = world and world:FindFirstChild("Nests")
	local p = nests and nests:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		return p.Position, p.Size.X / 2
	end
	return nil, Config.Field.NestRadius
end

local function zoneFor(s: string): Flight.Zone?
	if s == "nest" then
		local c, r = nest("Start")
		if not c then
			return nil
		end
		local safeUntil = workspace:GetAttribute("NestSafeUntil")
		local open = workspace:GetAttribute("GateOpen") == true
		if open and type(safeUntil) == "number" and workspace:GetServerTimeNow() >= safeUntil then
			return { kind = "pushOut", center = c, radius = r }
		end
		return { kind = "sealed", center = c, radius = r }
	elseif s == "fly" then
		-- after NestSafeUntil the open Start nest pushes stragglers out (30 studs/s)
		local c, r = nest("Start")
		local safeUntil = workspace:GetAttribute("NestSafeUntil")
		if
			c
			and root
			and workspace:GetAttribute("MatchPhase") == "Crossing"
			and type(safeUntil) == "number"
			and workspace:GetServerTimeNow() >= safeUntil
			and ((root :: BasePart).Position - c).Magnitude < r
		then
			return { kind = "pushOut", center = c, radius = r }
		end
		-- Lockdown: the Goal gate is shut, the dome pushes birds out
		local lock = workspace:GetAttribute("LockdownUntil")
		local g, gr = nest("Goal")
		if g and root and type(lock) == "number" and workspace:GetServerTimeNow() < lock and ((root :: BasePart).Position - g).Magnitude < gr + 2 then
			return { kind = "pushOut", center = g, radius = gr + 2 }
		end
		return nil
	elseif s == "crossed" then
		local c, r = nest("Goal")
		return if c then { kind = "goal", center = c, radius = r } else nil
	end
	return nil
end

local function boundsFor(s: string): Flight.Bounds
	if s == "free" then
		local mp = workspace:GetAttribute("MatchPhase")
		if type(mp) == "string" and mp ~= "" then
			return { min = Config.Field.LobbyMin, max = Config.Field.FreeMax } -- no free birds over a live match
		end
		return { min = Config.Field.FreeMin, max = Config.Field.FreeMax }
	end
	return { min = Config.Field.Min, max = Config.Field.Max }
end

local function unbind()
	root, hum, lv, ao = nil, nil, nil, nil
	dashT = 0
end

local function bind(char: Model)
	unbind()
	local r = char:WaitForChild("HumanoidRootPart", 10)
	local h = char:WaitForChild("Humanoid", 10)
	if not r or not r:IsA("BasePart") or not h or not h:IsA("Humanoid") then
		return
	end
	for _, st in
		{
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.GettingUp,
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Seated,
			Enum.HumanoidStateType.Jumping,
		}
	do
		pcall(h.SetStateEnabled, h, st, false)
	end
	h.PlatformStand = true
	h.AutoRotate = false
	local att = r:FindFirstChild("PilotAtt") or Instance.new("Attachment")
	att.Name = "PilotAtt"
	att.Parent = r
	local v = Instance.new("LinearVelocity")
	v.Name = "PilotVel"
	v.Attachment0 = att :: Attachment
	v.RelativeTo = Enum.ActuatorRelativeTo.World
	v.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	v.MaxForce = math.huge
	pcall(function()
		(v :: any).ForceLimitsEnabled = false
	end)
	v.VectorVelocity = Vector3.zero
	v.Parent = r
	local o = Instance.new("AlignOrientation")
	o.Name = "PilotAlign"
	o.Mode = Enum.OrientationAlignmentMode.OneAttachment
	o.Attachment0 = att :: Attachment
	o.MaxTorque = math.huge
	o.Responsiveness = 30
	o.RigidityEnabled = false
	o.CFrame = r.CFrame.Rotation
	o.Parent = r
	local look = Rules.flat(r.CFrame.LookVector)
	heading = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	root, hum, lv, ao = r, h, v, o
	rayParams.FilterDescendantsInstances = { char }
	syncDash()
end

function Pilot.snap(_pos: Vector3?)
	dashT = 0
	local l = lv
	if l then
		l.VectorVelocity = Vector3.zero
	end
	local r = root
	if r then
		r.AssemblyLinearVelocity = Vector3.zero
	end
end

function Pilot.knock(dir: Vector3, dist: number?)
	local r = root
	if r and typeof(dir) == "Vector3" and dir.Magnitude > 0 then
		dashT = 0
		local d = if type(dist) == "number" and dist == dist then math.clamp(dist, 0, 60) else Config.Hit.Knock
		r.AssemblyLinearVelocity += dir.Unit * math.min(d * 6, 260) -- ~d studs over the ease-back
	end
end

local function tryDash(input: Flight.Input, m: Flight.Mods, s: string)
	if not DASH_STATES[s] or workspace:GetAttribute("MatchPhase") == "Countdown" then
		return
	end
	if workspace:GetServerTimeNow() < attrNum("EmpUntil", 0) then
		return -- EMP Pulse: no Dash
	end
	local ok, s2 = Rules.dashUse(dash, workspace:GetServerTimeNow())
	if not ok then
		return
	end
	dash = s2
	local r = root :: BasePart
	local b = Flight.dash(
		{ pos = r.Position, vel = r.AssemblyLinearVelocity, heading = heading, grounded = false, dashT = 0, dashDir = dashDir },
		input,
		m
	)
	heading, dashT, dashDir = b.heading, b.dashT, b.dashDir
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local re = remotes and remotes:FindFirstChild("Dash")
	if re and re:IsA("RemoteEvent") then
		re:FireServer(dashDir)
	end
	Pilot.dashed:Fire(dashDir)
end

local function update(dt: number)
	local r, l, o, h = root, lv, ao, hum
	if not r or not l or not o or not h or not r.Parent then
		return
	end
	local s = state()
	if not FLY_STATES[s] or r.Anchored then
		l.Enabled = false
		o.Enabled = false
		Input.takeFlapPress()
		Input.takeDash()
		return
	end
	l.Enabled = true
	o.Enabled = true
	if not h.PlatformStand then
		h.PlatformStand = true
	end
	local pos = r.Position
	local m = Flight.live(function(k: string): any
		return player:GetAttribute(k)
	end, function(k: string): any
		return workspace:GetAttribute(k)
	end, workspace:GetServerTimeNow(), pos)
	local hit = workspace:Raycast(pos, Vector3.new(0, -F.GroundProbe, 0), rayParams)
	local input: Flight.Input = { move = Input.move(), flap = Input.flapHeld(), flapPressed = Input.takeFlapPress() }
	if Input.takeDash() then
		tryDash(input, m, s)
	end
	local before = heading
	local b: Flight.Body = {
		pos = pos,
		vel = r.AssemblyLinearVelocity,
		heading = heading,
		grounded = hit ~= nil,
		dashT = dashT,
		dashDir = dashDir,
	}
	local vel, hd, dt2 = Flight.velocity(b, input, m, dt, zoneFor(s), boundsFor(s))
	heading, dashT = hd, dt2
	l.VectorVelocity = vel
	-- face the heading; pitch from vy, bank from the turn rate
	local turn = math.atan2(before:Cross(heading).Y, before:Dot(heading)) / math.max(dt, 1 / 240)
	bank += (math.clamp(turn * 0.25, -1, 1) * math.rad(F.BankMax) - bank) * math.min(1, dt * 8)
	local pitch = math.clamp(vel.Y / math.max(m.climb, 1), -1, 1) * math.rad(F.PitchMax)
	if hit and not input.flap then
		pitch = 0
	end
	o.CFrame = CFrame.lookAt(Vector3.zero, heading) * CFrame.Angles(pitch, 0, bank)
end

function Pilot.Start()
	player.CharacterAdded:Connect(function(c)
		task.spawn(bind, c)
	end)
	player.CharacterRemoving:Connect(unbind)
	if player.Character then
		task.spawn(bind, player.Character)
	end
	for _, k in { "DashCharges", "DashMax", "DashCooldown", "DashNextAt" } do
		player:GetAttributeChangedSignal(k):Connect(syncDash)
	end
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(update, math.min(dt, 0.1))
		if not ok then
			local l = lv
			if l then
				pcall(function()
					l.VectorVelocity = Vector3.zero
				end)
			end
			if not warned then
				warned = true
				warn("[Pilot] " .. tostring(err))
			end
		end
	end)
end

return Pilot
