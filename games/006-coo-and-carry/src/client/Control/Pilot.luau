--!strict
--[[
	Control/Pilot: the client flight controller (contract §4.1-4.2; copied from game 004 and retuned for the open
	world). PlatformStand + LinearVelocity + AlignOrientation, rebuilt on every CharacterAdded. Each frame it reads
	the root's real position/velocity (physics is the truth), runs Shared/Flight.velocity with the mods from the
	replicated attrs + Shared/Sky (ribbons) + local stamina, and feeds the result to the LinearVelocity. Any error =
	plain hover (velocity 0), never a frozen bird. The ground never disappears: when the down-ray misses (the floor
	not streamed in yet) Sky.groundY holds the bird up.

	Pilot.Start()
	Pilot.dashed: BindableEvent      (dir) the instant a local DASH starts (View: streak; Cam: FOV kick)
	Pilot.puffed: BindableEvent      (on: boolean) stamina ran out / came back (UI: "PUFFED!")
	Pilot.heading(): Vector3         Pilot.dashing(): boolean     Pilot.root(): BasePart?
	Pilot.speed(): number            horizontal speed now         Pilot.cruise(): number   the current max (ribbon incl.)
	Pilot.inRibbon(): boolean        Pilot.lane(): Sky.Lane?
	Pilot.stamina(): { value, max, puffed }
	Pilot.dashState(): Rules.DashState   the locally predicted dash (Buttons draws the cooldown wipe)
	Pilot.snap(pos?)                 reset after a server snap (GameEvent "snap")
	Pilot.knock(dir, dist?)          a shove (GameEvent "knock": hawk hit, sea bounce)
	Pilot.lunge(getPos, seconds)     the SNATCH lunge: homes on getPos() at dash speed (advice 3: starts locally)
	Pilot.abortLunge()               the server refused (GameEvent snatchEnd "refused")
	Pilot.glint(untilT)              a snatch glint: until untilT a DASH goes out even on cooldown (decision 18)
	Pilot.warn(untilT)               a hawk telegraph on me: until untilT a DASH press always goes out as a DASH (even
	                                 on cooldown, never a SNATCH): the dodge
	Pilot.diving(): boolean          Pilot.diveT(): number (s in the tuck)   Pilot.swooping(): boolean
	The Dive (decision 38): DASH held past Dive.Hold s (after the dash itself, or on cooldown) = the tuck; the server
	gets Dive(on) on each change (public attr Diving). A press that became a SNATCH dives once the lunge is over,
	if it's still held (core gate: hold SNATCH to dive).
	Pilot.snatchHook: (() -> boolean)?   asked first when DASH is pressed; true = it became a SNATCH (Control/Snatcher)
	Pilot.snatch(id, pos?)           fire Snatch(id) + start the local lunge (set by Control/Snatcher; View/SnatchView calls it)
	Pilot.rayParams: RaycastParams   every flight probe: CollisionGroup "Birds" (other birds' roots and every Look part
	                                 are ignored; advice core gate must-fix 1) + your own character excluded
	Pilot.ground(pos): (grounded, hit?, floor)   the down-probe + the Layout floor (tests call it headless)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Input = require(script.Parent.Input)

local Pilot = {}

Pilot.dashed = Instance.new("BindableEvent")
Pilot.puffed = Instance.new("BindableEvent")

local player = Players.LocalPlayer
local F = Config.Flight

local root: BasePart? = nil
local hum: Humanoid? = nil
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil
local heading = Vector3.new(0, 0, -1)
local dashT = 0
local ease = 0
local dashDir = Vector3.new(0, 0, -1)
local bank = 0
local dash: Rules.DashState = { charges = 1, max = 1, cooldown = Config.Dash.Cooldown[1], nextAt = 0 }
local stam: Flight.Stamina = { value = Config.Stamina.Max[1], puffed = false }
local lastSpeed = 0
local lastCruise = F.MaxH
local lastLane: Sky.Lane? = nil
local DV = Config.Dive
local diveT = 0
local swoopT = 0
local pressAt: number? = nil
local warnUntil = 0
local sentDive = false
local warned = false
local lungeT = 0
local lungeGet: (() -> Vector3?)? = nil
local glintUntil = 0
Pilot.snatchHook = nil :: (() -> boolean)?
Pilot.snatch = nil :: ((string, Vector3?) -> ())?
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "Birds" -- birds don't collide with birds: another bird under you is never ground
Pilot.rayParams = rayParams

function Pilot.ground(pos: Vector3): (boolean, RaycastResult?, number)
	local half = F.RootSize / 2
	local hit = workspace:Raycast(pos, Vector3.new(0, -F.GroundProbe, 0), rayParams)
	local floor = Sky.groundY(pos.X, pos.Z)
	return hit ~= nil or pos.Y - half <= floor + 0.3, hit, floor
end

local function attrNum(key: string, default: number): number
	if not player then
		return default -- headless (no LocalPlayer): defaults
	end
	local v = player:GetAttribute(key)
	return if type(v) == "number" and v == v then v else default
end

function Pilot.diving(): boolean
	return diveT > 0
end

function Pilot.diveT(): number
	return diveT
end

function Pilot.swooping(): boolean
	return diveT <= 0 and swoopT > 0
end

function Pilot.warn(untilT: number)
	warnUntil = math.max(warnUntil, untilT)
	glintUntil = math.max(glintUntil, untilT)
end

local function sendDive(on: boolean)
	if on == sentDive then
		return
	end
	sentDive = on
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local re = remotes and remotes:FindFirstChild("Dive")
	if re and re:IsA("RemoteEvent") then
		re:FireServer(on)
	end
end

function Pilot.heading(): Vector3
	return heading
end

function Pilot.dashing(): boolean
	return dashT > 0
end

function Pilot.root(): BasePart?
	return root
end

function Pilot.speed(): number
	return lastSpeed
end

function Pilot.cruise(): number
	return lastCruise
end

function Pilot.inRibbon(): boolean
	return lastLane ~= nil
end

function Pilot.lane(): Sky.Lane?
	return lastLane
end

function Pilot.stamina(): { value: number, max: number, puffed: boolean }
	return { value = stam.value, max = attrNum("StaminaMax", Config.Stamina.Max[1]), puffed = stam.puffed }
end

function Pilot.dashState(): Rules.DashState
	return dash
end

local function syncDash()
	local nextAt = attrNum("DashNextAt", 0)
	local cd = attrNum("DashCd", Config.Dash.Cooldown[1])
	-- the server's nextAt wins only when it is later than our prediction (never un-spend a local dash)
	if nextAt > dash.nextAt then
		dash = { charges = 0, max = 1, cooldown = cd, nextAt = nextAt }
	else
		dash = { charges = dash.charges, max = 1, cooldown = cd, nextAt = dash.nextAt }
	end
end

local function unbind()
	root, hum, lv, ao = nil, nil, nil, nil
	dashT = 0
	diveT, swoopT = 0, 0
	sendDive(false)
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
	stam = { value = attrNum("StaminaMax", Config.Stamina.Max[1]), puffed = false }
	syncDash()
end

function Pilot.snap(_pos: Vector3?)
	dashT = 0
	ease = 0
	diveT, swoopT = 0, 0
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
		diveT, swoopT = 0, 0
		local d = if type(dist) == "number" and dist == dist then math.clamp(dist, 0, 80) else 20
		-- the speed that carries the bird about d studs before Flight's decel (OverDecel / SinkAccel) eats it
		r.AssemblyLinearVelocity += dir.Unit * math.sqrt(2 * Config.Flight.OverDecel * d)
	end
end

function Pilot.lunge(getPos: () -> Vector3?, seconds: number)
	lungeGet = getPos
	lungeT = seconds
	dashT = 0
end

function Pilot.abortLunge()
	lungeT = 0
	lungeGet = nil
end

function Pilot.glint(untilT: number)
	glintUntil = untilT
end

local function nearPad(pos: Vector3): boolean
	local range = Config.Perch.BrakeRange
	for _, p in Sky.pads() do
		if (pos - p).Magnitude <= range then
			return true
		end
	end
	return false
end

local function tryDash(input: Flight.Input, m: Flight.Mods, pos: Vector3, vel: Vector3)
	if m.noDash then
		return
	end
	local now = workspace:GetServerTimeNow()
	local ok, s2 = Rules.dashUse(dash, now)
	if not ok then
		if now > glintUntil then
			return
		end
		-- a counter at the glint goes out even on cooldown (it still spends the dash)
		s2 = { charges = 0, max = 1, cooldown = dash.cooldown, nextAt = now + dash.cooldown }
	end
	if now > warnUntil then
		glintUntil = 0
	end
	dash = s2
	local b = Flight.dash({ pos = pos, vel = vel, heading = heading, grounded = false, dashT = 0, dashDir = dashDir, ease = 0 }, input, m)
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
	if r.Anchored then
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
	local vel = r.AssemblyLinearVelocity
	local move = Input.move()
	local hover = move.Magnitude <= 0.05 and nearPad(pos)
	local m = Flight.live(function(k: string): any
		return player:GetAttribute(k)
	end, workspace:GetServerTimeNow(), pos, heading, { puffed = stam.puffed, hover = hover })
	-- grounded: the down-ray, or the Layout floor when the ground hasn't streamed in
	local half = F.RootSize / 2
	local grounded, hit, floor = Pilot.ground(pos)
	if not hit and pos.Y - half < floor then
		r.CFrame = r.CFrame + Vector3.new(0, floor - (pos.Y - half), 0)
		pos = r.Position
		if vel.Y < 0 then
			vel = Vector3.new(vel.X, 0, vel.Z)
		end
	end
	local input: Flight.Input = { move = move, flap = Input.flapHeld(), flapPressed = Input.takeFlapPress() }
	local now = workspace:GetServerTimeNow()
	local pressed = Input.takeDash()
	if pressed then
		pressAt = now
	end
	if not Input.dashHeld() and not pressed then
		pressAt = nil
	end
	-- the Dive: DASH held past Dive.Hold, after the dash itself, airborne, not lunging or dizzy
	local wantDive = pressAt ~= nil and now - (pressAt :: number) >= DV.Hold and dashT <= 0 and lungeT <= 0
		and not grounded and not m.noDash
	if wantDive then
		input.dive = true
		-- the floor for the pull-out: ground, roofs (a down-ray) and perch pads
		local clr = Flight.clearance(pos, floor) - half
		local down = workspace:Raycast(pos, Vector3.new(0, -DV.Probe, 0), rayParams)
		if down then
			clr = math.min(clr, pos.Y - down.Position.Y - half)
		end
		input.clear = clr
	elseif swoopT > 0 then
		local down = workspace:Raycast(pos, Vector3.new(0, -DV.Probe, 0), rayParams)
		input.clear = math.min(Flight.clearance(pos, floor), if down then pos.Y - down.Position.Y else math.huge) - half
	end
	sendDive(wantDive)
	-- stamina (client-simulated, contract §4.2; the dive costs none)
	local climbing = (input.flap or input.flapPressed) and not stam.puffed and not wantDive and (m.lift or 0) <= 0 -- thermals are free
	local was = stam.puffed
	stam = Flight.stamina(stam, climbing, attrNum("Fill", 0), attrNum("StaminaMax", Config.Stamina.Max[1]), dt)
	if stam.puffed ~= was then
		Pilot.puffed:Fire(stam.puffed)
		m.noFlap = m.noFlap or stam.puffed
	end
	if pressed then
		local hook = Pilot.snatchHook
		local snatched = false
		-- during a hawk warning a press is always the dodge (never a SNATCH)
		if hook and not m.noDash and now > warnUntil then
			local okH, res = pcall(hook)
			snatched = okH and res == true
		end
		if not snatched then
			tryDash(input, m, pos, vel)
		end -- a SNATCH press still held dives once the lunge is over
	end
	local before = heading
	local b: Flight.Body = {
		pos = pos,
		vel = vel,
		heading = heading,
		grounded = grounded,
		dashT = dashT,
		dashDir = dashDir,
		ease = ease,
		dive = diveT,
		swoop = swoopT,
	}
	local nv, hd, dt2, e2, dv2, sw2 = Flight.velocity(b, input, m, dt, nil)
	heading, dashT, ease, diveT, swoopT = hd, dt2, e2, dv2, sw2
	if lungeT > 0 then
		lungeT -= dt
		local tp = lungeGet and lungeGet()
		if tp then
			local d = tp - pos
			if d.Magnitude > 0.5 then
				nv = d.Unit * math.max(m.maxH * m.ribbon * Config.Dash.Mult, d.Magnitude / math.max(lungeT, 0.05) * 0.5)
				local f = Rules.flat(d)
				if f.Magnitude > 0.1 then
					heading = f.Unit
				end
			end
		end
		if lungeT <= 0 then
			lungeGet = nil
		end
	end
	l.VectorVelocity = nv
	lastSpeed = Vector3.new(nv.X, 0, nv.Z).Magnitude
	lastCruise = m.maxH * m.ribbon
	lastLane = if m.ribbon > 1 then Sky.lane(pos, heading) else nil
	-- face the heading; pitch from vy, bank from the turn rate (a loaded bird banks a little less)
	local turn = math.atan2(before:Cross(heading).Y, before:Dot(heading)) / math.max(dt, 1 / 240)
	local bankMax = math.rad(F.BankMax) * (1 - 0.3 * attrNum("Fill", 0))
	bank += (math.clamp(turn * 0.25, -1, 1) * bankMax - bank) * math.min(1, dt * 8)
	local pitch = math.clamp(nv.Y / math.max(m.climb, 1), -1, 1) * math.rad(F.PitchMax)
	if grounded and not input.flap then
		pitch = 0
	end
	o.CFrame = CFrame.lookAt(Vector3.zero, heading) * CFrame.Angles(pitch, 0, bank)
end

function Pilot.Start()
	if not player then
		return -- headless (no LocalPlayer)
	end
	player.CharacterAdded:Connect(function(c)
		task.spawn(bind, c)
	end)
	player.CharacterRemoving:Connect(unbind)
	if player.Character then
		task.spawn(bind, player.Character)
	end
	for _, k in { "DashNextAt", "DashCd" } do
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
