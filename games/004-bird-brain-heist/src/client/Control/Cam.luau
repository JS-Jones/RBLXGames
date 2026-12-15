--!strict
--[[
	Control/Cam: every camera (contract §4.3). Build step 2 ships the pigeon chase camera; turret and spectate modes
	join in steps 3-4 through Cam.setMode.
	Pigeon: 14 behind, 5 up, 12 deg down, FOV 75, follows the heading with 0.25 s lag; right-drag (mouse), a free
	touch drag or the right stick orbits, and it recentres after 1.5 s idle; DASH kicks the FOV +8 for the dash.

	Turret (PigeonState "turret"): 6 up / 10 behind World.Tower.Pivot along the client-predicted aim (Control/Aim),
	FOV 70, zoom 40. Spectate (out / spectate): chases a living pigeon; Cam.spectate(+1 | -1) cycles (UI arrows).

	Cam.Start()      Cam.kick()   (FOV kick; Pilot.dashed calls it)      Cam.spectate(dir)   Cam.watching(): Player?
	Cam.mode(): "pigeon" | "turret" | "spectate"
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Pilot = require(script.Parent.Pilot)
local Aim = require(script.Parent.Aim)

local Cam = {}

local C = Config.Cam
local player = Players.LocalPlayer

local mode = "pigeon"
local yaw = 0
local orbitYaw = 0
local orbitPitch = 0
local lastOrbit = 0
local kickT = 0
local dragging = false
local dragTouch: InputObject? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local watchIndex = 1
local watched: Player? = nil

function Cam.mode(): string
	return mode
end

function Cam.watching(): Player?
	return watched
end

local function living(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local s = p:GetAttribute("PigeonState")
		if p ~= player and (s == "fly" or s == "nest" or s == "crossed") then
			table.insert(out, p)
		end
	end
	return out
end

function Cam.spectate(dir: number)
	local list = living()
	if #list == 0 then
		watched = nil
		return
	end
	watchIndex = ((watchIndex - 1 + (if dir < 0 then -1 else 1)) % #list) + 1
	watched = list[watchIndex]
end

local function turretView(cam: Camera, dt: number)
	local pivot = Aim.pivot()
	local d = Aim.dir()
	local flat = Vector3.new(d.X, 0, d.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, 1)
	local pos = pivot + Vector3.new(0, Config.Turret.CamUp, 0) - flat * Config.Turret.CamBack
	cam.CFrame = CFrame.lookAt(pos, pos + d)
	local zf = workspace:GetAttribute("ZoomFov") -- Scope upgrade
	local fov = if Aim.zoomed() then (if type(zf) == "number" then zf else Config.Turret.ZoomFov) else Config.Turret.Fov
	cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 12)
end

local function spectateView(cam: Camera, dt: number)
	local list = living()
	if not watched or not table.find(list, watched) then
		watched = list[1]
		watchIndex = 1
	end
	local c = watched and watched.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	local target: Vector3
	local look: Vector3
	if r and r:IsA("BasePart") then
		target = r.Position
		local v = Vector3.new(r.AssemblyLinearVelocity.X, 0, r.AssemblyLinearVelocity.Z)
		look = if v.Magnitude > 2 then v.Unit else Vector3.new(0, 0, -1)
	else
		target = Aim.pivot()
		look = Vector3.new(math.sin(os.clock() * 0.2), 0, math.cos(os.clock() * 0.2))
	end
	yaw = wrap(yaw + wrap(yawOf(look) - yaw) * (1 - math.exp(-dt / 0.5)))
	local rot = CFrame.Angles(0, yaw, 0) * CFrame.Angles(-math.rad(18), 0, 0)
	local back = if r then 22 else 120
	cam.CFrame = CFrame.new(target + Vector3.new(0, 8, 0) - rot.LookVector * back) * rot
	cam.FieldOfView += (C.Fov - cam.FieldOfView) * math.min(1, dt * 6)
end

function Cam.kick()
	kickT = Config.Dash.Time + 0.1
end

local function orbit(dx: number, dy: number)
	orbitYaw = wrap(orbitYaw - math.rad(dx * C.OrbitSens))
	orbitPitch = math.clamp(orbitPitch - math.rad(dy * C.OrbitSens), math.rad(-30), math.rad(50))
	lastOrbit = os.clock()
end

local function update(dt: number)
	local cam = workspace.CurrentCamera
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local st = player:GetAttribute("PigeonState")
	mode = if st == "turret" then "turret" elseif st == "out" or st == "spectate" then "spectate" else "pigeon"
	if mode == "turret" then
		turretView(cam, dt)
		return
	elseif mode == "spectate" then
		spectateView(cam, dt)
		return
	end
	local root = Pilot.root()
	if not root then
		return
	end
	-- right stick orbit
	local ok, pads = pcall(UserInputService.GetGamepadState, UserInputService, Enum.UserInputType.Gamepad1)
	if ok and pads then
		for _, io in pads do
			if io.KeyCode == Enum.KeyCode.Thumbstick2 and io.Position.Magnitude > 0.2 then
				local s = C.PadOrbit * dt / C.OrbitSens
				orbit(io.Position.X * s, -io.Position.Y * s)
			end
		end
	end
	-- follow the heading with lag; recentre the orbit after idle
	local want = yawOf(Pilot.heading())
	yaw = wrap(yaw + wrap(want - yaw) * (1 - math.exp(-dt / C.Lag)))
	if os.clock() - lastOrbit > C.Recenter and not dragging then
		local k = 1 - math.exp(-dt / 0.35)
		orbitYaw -= orbitYaw * k
		orbitPitch -= orbitPitch * k
	end
	local rot = CFrame.Angles(0, yaw + orbitYaw, 0) * CFrame.Angles(-math.rad(C.Down) - orbitPitch, 0, 0)
	local target = root.Position
	local back = C.Back + (if kickT > 0 then 0.5 else 0)
	local desired = target + Vector3.new(0, C.Up, 0) - rot.LookVector * back
	-- keep walls from swallowing the view
	local char = player.Character
	rayParams.FilterDescendantsInstances = if char then { char } else {}
	local hit = workspace:Raycast(target, desired - target, rayParams)
	local camPos = if hit then hit.Position + (target - desired).Unit * 0.8 else desired
	cam.CFrame = CFrame.new(camPos) * rot
	kickT = math.max(0, kickT - dt)
	local fov = C.Fov + (if kickT > 0 then Config.Dash.FovKick else 0)
	cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 12)
end

function Cam.Start()
	Pilot.dashed.Event:Connect(Cam.kick)
	UserInputService.InputBegan:Connect(function(io, processed)
		if mode ~= "pigeon" then
			return
		end
		if io.UserInputType == Enum.UserInputType.MouseButton2 then
			dragging = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif io.UserInputType == Enum.UserInputType.Touch and not processed and not dragTouch then
			dragTouch = io
			dragging = true
		end
	end)
	UserInputService.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton2 then
			dragging = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif io == dragTouch then
			dragTouch = nil
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(io)
		local mouse = io.UserInputType == Enum.UserInputType.MouseMovement and dragging and not dragTouch
		if mouse or io == dragTouch then
			orbit(io.Delta.X, io.Delta.Y)
		end
	end)
	RunService:BindToRenderStep("PigeonCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok = pcall(update, math.min(dt, 0.1))
		if not ok then
			local cam = workspace.CurrentCamera
			cam.CameraType = Enum.CameraType.Custom
		end
	end)
end

return Cam
