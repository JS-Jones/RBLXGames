--!strict
--[[
	Control/Cam: the chase camera (contract §4, §8; copied from game 004's pigeon mode). Behind and above the bird,
	following the heading with a short lag; right-drag (mouse), a free touch drag or the right stick orbits, and it
	recentres after Config.Cam.Recenter s idle. It pulls back by Tower.CameraPullPerStud x the tower height (attr
	Tower) so the whole stack stays in view, widens the FOV with speed above cruise (ribbons, dash) and kicks on DASH. In the Dive it tips down
	(Dive.CamPitch) and widens (Dive.Fov), easing back through the swoop.

	Wall hits: the camera ray uses CollisionGroup "Birds" (other birds never push it in; advice core gate must-fix 1),
	snaps in at once when something is in the way and eases back out over about Cam.OutEase s.

	Cam.Start()      Cam.kick()
	Cam.solve(target, desired, dt): Vector3   the camera position after the wall check + easing (tests: headless)
	Cam.reset()      forget the eased distance (tests)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Pilot = require(script.Parent.Pilot)

local Cam = {}

local C = Config.Cam
local player = Players.LocalPlayer

local yaw = 0
local orbitYaw = 0
local orbitPitch = 0
local lastOrbit = 0
local kickT = 0
local pull = 0
local dragging = false
local diveK = 0
local dragTouch: InputObject? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "Birds"
local dist: number? = nil -- the eased camera distance (nil = at the desired distance)

function Cam.reset()
	dist = nil
end

function Cam.solve(target: Vector3, desired: Vector3, dt: number): Vector3
	local off = desired - target
	local full = off.Magnitude
	if full < 1e-3 then
		return desired
	end
	local hit = workspace:Raycast(target, off, rayParams)
	local want = if hit then math.max(0.5, (hit.Position - target).Magnitude - 0.8) else full
	local cur = dist or full
	if want < cur then
		cur = want -- fast in: never through a wall
	else
		cur += (want - cur) * (1 - math.exp(-dt / ((C.OutEase or 0.3) / 3))) -- about OutEase s out
	end
	if cur >= full - 0.05 then
		dist = nil
		return desired
	end
	dist = cur
	return target + off.Unit * cur
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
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
	local root = Pilot.root()
	if not root then
		return
	end
	local ok, pads = pcall(UserInputService.GetGamepadState, UserInputService, Enum.UserInputType.Gamepad1)
	if ok and pads then
		for _, io in pads do
			if io.KeyCode == Enum.KeyCode.Thumbstick2 and io.Position.Magnitude > 0.2 then
				local s = C.PadOrbit * dt / C.OrbitSens
				orbit(io.Position.X * s, -io.Position.Y * s)
			end
		end
	end
	local want = yawOf(Pilot.heading())
	yaw = wrap(yaw + wrap(want - yaw) * (1 - math.exp(-dt / C.Lag)))
	if os.clock() - lastOrbit > C.Recenter and not dragging then
		local k = 1 - math.exp(-dt / 0.35)
		orbitYaw -= orbitYaw * k
		orbitPitch -= orbitPitch * k
	end
	-- the tower: one crate per char of attr Tower
	local tower = player:GetAttribute("Tower")
	local height = (if type(tower) == "string" then #tower else 0) * Config.Tower.CrateHeight
	pull += (height * Config.Tower.CameraPullPerStud - pull) * math.min(1, dt * 3)
	local DV = Config.Dive
	local wantK = if Pilot.diving() then math.clamp(Pilot.diveT() / 0.35, 0, 1) else 0
	diveK += (wantK - diveK) * math.min(1, dt * (if wantK > diveK then 6 else 3))
	local rot = CFrame.Angles(0, yaw + orbitYaw, 0) * CFrame.Angles(-math.rad(C.Down + DV.CamPitch * diveK) - orbitPitch, 0, 0)
	local target = root.Position + Vector3.new(0, height * 0.4, 0)
	local back = C.Back + pull + (if kickT > 0 then 0.6 else 0)
	local desired = target + Vector3.new(0, C.Up + pull * 0.3, 0) - rot.LookVector * back
	local char = player.Character
	rayParams.FilterDescendantsInstances = if char then { char } else {}
	local camPos = Cam.solve(target, desired, dt)
	cam.CFrame = CFrame.new(camPos) * rot
	kickT = math.max(0, kickT - dt)
	local base = Config.Flight.MaxH
	local over = math.clamp((Pilot.speed() - base) / base, 0, 1) -- 0 at Wings I cruise, 1 at x2 (a ribbon)
	local fov = C.Fov + over * C.FovFast + (if kickT > 0 then Config.Dash.FovKick else 0) + DV.Fov * diveK
	cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 8)
end

function Cam.Start()
	Pilot.dashed.Event:Connect(Cam.kick)
	UserInputService.InputBegan:Connect(function(io, processed)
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
	RunService:BindToRenderStep("BirdCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok = pcall(update, math.min(dt, 0.1))
		if not ok then
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		end
	end)
end

return Cam
