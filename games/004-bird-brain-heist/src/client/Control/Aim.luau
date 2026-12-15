--!strict
--[[
	Control/Aim: the turret player's aim and fire (contract §4.3, GDD §6). Active while PigeonState == "turret".
	Desktop: mouse locked at the centre (aim), left click fire, hold right click zoom, E = Barrage (UI/Abilities).
	Touch: drag on the right 3/4 of the screen aims; a quick tap (< 0.2 s, < 12 px) fires at the tapped point; FIRE /
	ZOOM buttons (Control/Buttons). Gamepad: right stick (40 % slowdown near a pigeon), RT fire, LT zoom.
	Sends TurretAim(dir, assist) at a steady 15 Hz while seated (advice #1 fix 5); fire plays locally at once via
	Aim.fired (TurretView: muzzle puff, recoil, FOOMP) and the server spawns the shells.

	Aim.Start()   Aim.active(): boolean   Aim.dir(): Vector3   Aim.yawPitch(): (yawDeg, pitchDeg)  (world degrees)
	Aim.fire(dir?)   Aim.setZoom(on) / Aim.toggleZoom() / Aim.zoomed(): boolean   Aim.ready(): boolean
	Aim.fired: BindableEvent (dir)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Aim = {}

Aim.fired = Instance.new("BindableEvent")

local player = Players.LocalPlayer
local TC = Config.Turret

local yaw = 180 -- faces +Z (toward the Start nest) at rest
local pitch = -10
local zoom = false
local zoomHeld = false
local lastSend = 0
local assist = false
local touchStart: { [InputObject]: { pos: Vector3, t: number, moved: number } } = {}

local function remote(name: string): Instance?
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	return r and r:FindFirstChild(name)
end

function Aim.active(): boolean
	return player:GetAttribute("PigeonState") == "turret"
end

function Aim.yawPitch(): (number, number)
	return yaw, pitch
end

function Aim.dir(): Vector3
	return CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), 0).LookVector
end

function Aim.pivot(): Vector3
	local w = workspace:FindFirstChild("World")
	local t = w and w:FindFirstChild("Tower")
	local p = t and t:FindFirstChild("Pivot")
	return if p and p:IsA("BasePart") then p.Position else Config.Field.TowerPivot
end

function Aim.zoomed(): boolean
	return zoom or zoomHeld
end

function Aim.setZoom(on: boolean)
	zoomHeld = on
end

function Aim.toggleZoom()
	zoom = not zoom
end

function Aim.ready(): boolean
	local r = workspace:GetAttribute("TurretReadyAt")
	local storm = workspace:GetAttribute("StormUntil")
	local now = workspace:GetServerTimeNow()
	return workspace:GetAttribute("MatchPhase") == "Crossing"
		and (type(r) ~= "number" or now >= r)
		and (type(storm) ~= "number" or now >= storm)
end

local function turn(dYaw: number, dPitch: number)
	yaw = (yaw + dYaw) % 360
	pitch = math.clamp(pitch + dPitch, TC.PitchMin, TC.PitchMax)
end

local function lookAt(dir: Vector3)
	local d = dir.Unit
	yaw = math.deg(math.atan2(-d.X, -d.Z)) % 360
	pitch = math.clamp(math.deg(math.asin(math.clamp(d.Y, -1, 1))), TC.PitchMin, TC.PitchMax)
end

function Aim.fire(dir: Vector3?)
	if not Aim.active() or not Aim.ready() then
		return
	end
	if dir then
		lookAt(dir)
	end
	local d = Aim.dir()
	local re = remote("TurretFire")
	if re and re:IsA("RemoteEvent") then
		re:FireServer(d)
	end
	Aim.fired:Fire(d)
end

-- the crosshair near a pigeon: gamepad aim slows down (GDD §6)
local function nearPigeon(): boolean
	local cam = workspace.CurrentCamera
	local d = Aim.dir()
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("PigeonState") == "fly" then
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				local to = (r.Position - cam.CFrame.Position).Unit
				if to:Dot(d) > math.cos(math.rad(3)) then
					return true
				end
			end
		end
	end
	return false
end

local function sens(): number
	return if Aim.zoomed() then 0.12 else 0.25
end

-- every input / frame handler runs in a pcall (M1 gate item 7): one bad frame never kills aiming
local warned = false
local function safe(fn: (...any) -> ()): (...any) -> ()
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok and not warned then
			warned = true
			warn("[DSP] Aim: " .. tostring(err))
		end
	end
end

-- Rules.intercept(pivot, p, v, speed): the shared true-intercept (gameplay-engineer); local copy of the same math
-- until it lands in Rules
local Rules: any = nil
do
	local m = ReplicatedStorage.Shared:FindFirstChild("Rules")
	if m and m:IsA("ModuleScript") then
		local ok, r = pcall(require, m)
		Rules = if ok then r else nil
	end
end
local function intercept(pivot: Vector3, p: Vector3, v: Vector3, speed: number): Vector3
	if Rules and type(Rules.intercept) == "function" then
		local ok, d = pcall(Rules.intercept, pivot, p, v, speed)
		if ok and typeof(d) == "Vector3" then
			return d
		end
	end
	local barrel = TC.Barrel or 17
	local r = p - pivot
	local a = v:Dot(v) - speed * speed
	local b = 2 * r:Dot(v) - 2 * barrel * speed
	local c = r:Dot(r) - barrel * barrel
	if math.abs(a) < 1e-6 then
		return r.Unit
	end
	local disc = math.max(0, b * b - 4 * a * c)
	local t = (-b - math.sqrt(disc)) / (2 * a)
	if t < 0 then
		t = (-b + math.sqrt(disc)) / (2 * a)
	end
	t = math.max(0, t)
	return (p + v * t - pivot).Unit
end

-- the flying pigeon closest to a tapped ray (within 6 deg or 12 studs of it), led by its horizontal velocity
local function tapLead(ray: Ray): Vector3?
	local best: BasePart? = nil
	local bestScore = math.huge
	local dir = ray.Direction.Unit
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("PigeonState") == "fly" then
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				local to = r.Position - ray.Origin
				local along = to:Dot(dir)
				if along > 0 then
					local off = (to - dir * along).Magnitude
					local ang = math.deg(math.acos(math.clamp(to.Unit:Dot(dir), -1, 1)))
					if (ang < 6 or off < 12) and off < bestScore then
						best = r
						bestScore = off
					end
				end
			end
		end
	end
	local b = best
	if not b then
		return nil
	end
	local v = b.AssemblyLinearVelocity
	local speed = tonumber(workspace:GetAttribute("BallSpeed")) or Config.Shell.Speed or 140
	return intercept(Aim.pivot(), b.Position, Vector3.new(v.X, 0, v.Z), speed)
end

function Aim.Start()
	UserInputService.InputBegan:Connect(safe(function(io, processed)
		if not Aim.active() then
			return
		end
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 and not processed then
			assist = false
			Aim.fire()
		elseif t == Enum.UserInputType.MouseButton2 or io.KeyCode == Enum.KeyCode.ButtonL2 then
			zoomHeld = true
		elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
			assist = true
			Aim.fire()
		elseif t == Enum.UserInputType.Touch and not processed then
			local vp = workspace.CurrentCamera.ViewportSize
			if io.Position.X >= vp.X * 0.25 then
				touchStart[io] = { pos = io.Position, t = os.clock(), moved = 0 }
			end
		end
	end))
	UserInputService.InputChanged:Connect(safe(function(io)
		if not Aim.active() then
			return
		end
		if io.UserInputType == Enum.UserInputType.MouseMovement then
			turn(-io.Delta.X * sens(), -io.Delta.Y * sens())
		elseif touchStart[io] then
			local s = touchStart[io]
			s.moved += io.Delta.Magnitude
			turn(-io.Delta.X * sens(), -io.Delta.Y * sens())
		end
	end))
	UserInputService.InputEnded:Connect(safe(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton2 or io.KeyCode == Enum.KeyCode.ButtonL2 then
			zoomHeld = false
		end
		local s = touchStart[io]
		if s then
			touchStart[io] = nil
			if Aim.active() and os.clock() - s.t < 0.2 and s.moved < 12 then
				-- tap-to-shoot: aim from the muzzle at what the tapped ray hits
				assist = true
				local ray = workspace.CurrentCamera:ViewportPointToRay(io.Position.X, io.Position.Y)
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				local w = workspace:FindFirstChild("World")
				local tower = w and w:FindFirstChild("Tower")
				params.FilterDescendantsInstances = if tower then { tower } else {}
				-- a flying pigeon near the tapped ray: lead it (the shell needs time to get there; M1 gate item 3)
				local lead = tapLead(ray)
				if lead then
					Aim.fire(lead)
					return
				end
				local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
				local target = if hit then hit.Position else ray.Origin + ray.Direction * 300
				Aim.fire(target - Aim.pivot())
			end
		end
	end))
	RunService.RenderStepped:Connect(safe(function(dt)
		if not Aim.active() then
			if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
			return
		end
		if not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
		local ok, pads = pcall(UserInputService.GetGamepadState, UserInputService, Enum.UserInputType.Gamepad1)
		if ok and pads then
			for _, io in pads do
				if io.KeyCode == Enum.KeyCode.Thumbstick2 and io.Position.Magnitude > 0.15 then
					assist = true
					local rate = 120 * dt * (if nearPigeon() then 1 - TC.AimSlowdown else 1) * (if Aim.zoomed() then 0.5 else 1)
					turn(-io.Position.X * rate, io.Position.Y * rate)
				end
			end
		end
		local now = os.clock()
		if now - lastSend >= 1 / TC.AimHz then
			lastSend = now
			local re = remote("TurretAim")
			if re and re:IsA("UnreliableRemoteEvent") then
				re:FireServer(Aim.dir(), assist)
			end
		end
	end))
end

return Aim
