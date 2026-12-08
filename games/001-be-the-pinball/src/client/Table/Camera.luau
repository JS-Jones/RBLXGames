--!strict
--[[
	Table/Camera: the scripted camera (GDD 7; design/contract.md 4.2 step 7). Owner: gameplay-engineer (WP-Table).
	The camera is Scriptable (set every frame, so the parked character is never seen and nothing else can take the
	camera back), except in "Lobby", where the default Custom camera follows the walking avatar.

	Modes:
	  "Play"  CameraMath.target (Plunger mode while the ball is in the plunger, Auto otherwise), then critically damped
	          springs (SpringHzX / SpringHzY; CatchUpHz while the ball leaves the SafeBox). While the sim is in Ramp the
	          view blends (RampBlendBack s) to a chase camera RampFollowBack behind and RampFollowUp above the orb.
	  "Ramp"  the chase camera only.
	  "Hub"   a 30 s ping-pong drift between Anchors.HubCameraA and HubCameraB.
	  "Spectate" (contract 16.2, OUT and still on the table) the Play camera (same springs and framing) on the ball that
	          Camera.setSpectateSource returns (Table/init: the round leader, tap to cycle); the Hub drift while there
	          is none.
	  "Lobby" (GDD 26.3, the Rim terrace) the default Custom camera on the local Humanoid, so the avatar walks and the
	          player looks around normally. Used whenever the player is not in a round (RoundState Lobby or Results,
	          or OUT and back on the terrace). While the character is missing, dead or parked (root anchored) it falls
	          back to the Hub drift. Leaving it blends from the Custom camera's last pose.
	  "Intro" / "Nest"  driven by Table/Intro and Table/Nest through Camera.setDriver.
	A mode change blends from the last pose over 0.7 s (Intro and Nest cut).
	On top: shake (amplitude decays over its time), rumble (0.05 + 0.45c, continuous), FOV punch (decays).
	CameraFade: parts tagged Theme.Fx.CameraFadeTag fade to Theme.Fx.CameraFadeTransparency (LocalTransparencyModifier)
	while they sit between the camera and the ball (checked at 10 Hz), and are restored after.

	Camera.init()
	Camera.update(dt)
	Camera.setMode(mode) / Camera.getMode(): string
	Camera.setDriver(mode, fn: (() -> (CFrame?, number?))?)   -- pose + vertical FOV for "Intro" / "Nest"
	Camera.setSpectateSource(fn: (() -> (number?, number?, number?))?)  -- the followed ball (x, y, vy) or nil
	Camera.playPose(): (CFrame, number)                       -- the live Play target pose (no springs; intro blend-in)
	Camera.shake(amplitude, seconds) / Camera.punch(fovDeg, seconds) / Camera.setRumble(c)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local CameraMath = require(Shared:WaitForChild("CameraMath"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local Camera = {}

local C = Config.Camera
local HUB_PERIOD = 30
local BLEND_TIME = 0.7

local mode = "Lobby"
local drivers: { [string]: () -> (CFrame?, number?) } = {}
local lastCF: CFrame? = nil
local lastFov = C.FovDesktop
local blendFrom: CFrame? = nil
local blendFromFov = C.FovDesktop
local blendT = 0
local blendDur = 0

local LOBBY_FOV = 70 -- the Roblox default, so the terrace feels like a normal Roblox place

-- Play springs
local springInit = false
local fx, fxv = 0, 0
local fy, fyv = 0, 0
local pitch, pitchv = 0, 0
local dist, distv = 0, 0
local rampW = 0

-- shake / punch / rumble
local shakeAmp, shakeTime, shakeLeft = 0, 0, 0
local punchFov, punchTime, punchLeft = 0, 0, 0
local rumble = 0
local rng = Random.new()

-- camera fade
local fadeTag = Theme.Fx.CameraFadeTag
local fadeTarget = Theme.Fx.CameraFadeTransparency
local faded: { [BasePart]: boolean } = {}
local fadeClock = 0
local fadeParts: { BasePart } = {}
local fadeListAt = -math.huge

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function aspect(cam: Camera): number
	local vp = cam.ViewportSize
	if vp.Y < 1 then
		return 16 / 9
	end
	return vp.X / vp.Y
end

local spectateSource: (() -> (number?, number?, number?))? = nil

local function spectateBall(): (number?, number?, number?)
	local fn = spectateSource
	if not fn then
		return nil, nil, nil
	end
	local ok, x, y, vy = pcall(fn)
	if ok and type(x) == "number" and type(y) == "number" then
		return x, y, if type(vy) == "number" then vy else 0
	end
	return nil, nil, nil
end

local function ballInput(): (number, number, number, string)
	if mode == "Spectate" then
		local x, y, vy = spectateBall()
		if x then
			return x :: number, y :: number, vy :: number, "Auto"
		end
	end
	local sim = Ctx.sim
	local st = sim.state
	if st == "Off" or st == "Tunnel" or st == "Nest" then
		local rest = sim.layout.plungerRest
		if Ctx.inGame and st ~= "Off" then
			return sim.x, sim.y, 0, "Auto"
		end
		return rest.X, rest.Y, 0, "Plunger"
	end
	return sim.x, sim.y, sim.vy, if st == "Plunger" then "Plunger" else "Auto"
end

function Camera.playPose(): (CFrame, number)
	local cam = workspace.CurrentCamera
	local bx, by, bvy, m = ballInput()
	local t = CameraMath.target({
		ballX = bx,
		ballY = by,
		ballVY = bvy,
		touch = Ctx.isTouch(),
		aspect = if cam then aspect(cam) else 16 / 9,
		mode = m :: any,
	})
	return CameraMath.cframe(t), t.vFov
end

local function rampPose(): CFrame
	local sim = Ctx.sim
	local u = if sim.state == "Ramp" then math.clamp(sim.stateT / Config.Ramp.RideTime, 0, 1) else 1
	local p = Layout.rampPoint(u)
	local q = Layout.rampPoint(math.min(1, u + 0.03))
	local pw = Layout.toWorld(p.X, p.Y, p.Z)
	local qw = Layout.toWorld(q.X, q.Y, q.Z)
	local dir = qw - pw
	if dir.Magnitude < 1e-3 then
		dir = Layout.tableCFrame().LookVector
	end
	local up = Vector3.yAxis
	local eye = pw - dir.Unit * C.RampFollowBack + up * C.RampFollowUp
	return CFrame.lookAt(eye, pw)
end

local function playCF(cam: Camera, dt: number): (CFrame, number)
	local bx, by, bvy, m = ballInput()
	local asp = aspect(cam)
	local t = CameraMath.target({
		ballX = bx,
		ballY = by,
		ballVY = bvy,
		touch = Ctx.isTouch(),
		aspect = asp,
		mode = m :: any,
	})
	if not springInit then
		springInit = true
		fx, fy, pitch, dist = t.focusX, t.focusY, t.pitchDeg, t.distance
		fxv, fyv, pitchv, distv = 0, 0, 0, 0
	end
	local hzX, hzY = C.SpringHzX, C.SpringHzY
	-- catch up while the ball is leaving the safe box of the current view
	if lastCF and mode == "Play" then
		local sim = Ctx.sim
		local u, v, inFront = CameraMath.project(lastCF, t.vFov, asp, Layout.toWorld(sim.x, sim.y, sim.radius))
		local half = C.SafeBox / 2
		if not inFront or math.abs(u - 0.5) > half or math.abs(v - 0.5) > half then
			hzX, hzY = C.CatchUpHz, C.CatchUpHz
		end
	end
	fx, fxv = CameraMath.springStep(fx, fxv, t.focusX, hzX, dt)
	fy, fyv = CameraMath.springStep(fy, fyv, t.focusY, hzY, dt)
	pitch, pitchv = CameraMath.springStep(pitch, pitchv, t.pitchDeg, hzY, dt)
	dist, distv = CameraMath.springStep(dist, distv, t.distance, hzY, dt)
	local cf = CameraMath.cframe({
		focusX = fx,
		focusY = fy,
		pitchDeg = pitch,
		halfWidth = t.halfWidth,
		distance = dist,
		vFov = t.vFov,
	})
	local wantRamp = Ctx.sim.state == "Ramp" or mode == "Ramp"
	local rate = dt / math.max(0.05, C.RampBlendBack)
	rampW = math.clamp(rampW + (if wantRamp then rate else -rate), 0, 1)
	if rampW > 0 then
		cf = cf:Lerp(rampPose(), smooth(rampW))
	end
	return cf, t.vFov
end

local function hubCF(): (CFrame, number)
	local a = Ctx.anchor("HubCameraA")
	local b = Ctx.anchor("HubCameraB")
	local target = Layout.toWorld(0, 150, 0)
	local ca = if a then a.CFrame else CFrame.lookAt(Layout.toWorld(-50, 360, 70), target)
	local cb = if b then b.CFrame else CFrame.lookAt(Layout.toWorld(50, 360, 70), target)
	local phase = (os.clock() % HUB_PERIOD) / HUB_PERIOD
	local w = 0.5 - 0.5 * math.cos(phase * 2 * math.pi)
	return ca:Lerp(cb, w), C.FovDesktop
end

local function restoreFades()
	for part in faded do
		if part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	table.clear(faded)
end

local function segmentHitsBox(part: BasePart, a: Vector3, b: Vector3): boolean
	local cf = part.CFrame
	local la = cf:PointToObjectSpace(a)
	local lb = cf:PointToObjectSpace(b)
	local half = part.Size / 2
	local d = lb - la
	local t0, t1 = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local p = (la :: any)[axis] :: number
		local v = (d :: any)[axis] :: number
		local h = (half :: any)[axis] :: number
		if math.abs(v) < 1e-6 then
			if p < -h or p > h then
				return false
			end
		else
			local e0 = (-h - p) / v
			local e1 = (h - p) / v
			if e0 > e1 then
				e0, e1 = e1, e0
			end
			t0 = math.max(t0, e0)
			t1 = math.min(t1, e1)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

local function updateFades(camPos: Vector3)
	local sim = Ctx.sim
	local ball = Ctx.ownOrbWorld or Layout.toWorld(sim.x, sim.y, sim.radius)
	local now: { [BasePart]: boolean } = {}
	local clock = os.clock()
	if clock - fadeListAt > 5 then
		fadeListAt = clock
		table.clear(fadeParts)
		for _, inst in CollectionService:GetTagged(fadeTag) do
			if inst:IsA("BasePart") then
				table.insert(fadeParts, inst)
			elseif inst:IsA("Model") then
				for _, d in inst:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(fadeParts, d)
					end
				end
			end
		end
	end
	for _, part in fadeParts do
		if part.Parent and segmentHitsBox(part, camPos, ball) then
			now[part] = true
		end
	end
	for part in faded do
		if not now[part] and part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	for part in now do
		local tr = part.Transparency
		part.LocalTransparencyModifier = if tr < fadeTarget then (fadeTarget - tr) / (1 - tr) else 0
	end
	faded = now
end

function Camera.init() end

function Camera.getMode(): string
	return mode
end

function Camera.setMode(m: string)
	if type(m) ~= "string" or m == mode then
		return
	end
	if m ~= "Play" and m ~= "Hub" and m ~= "Lobby" and m ~= "Spectate" and m ~= "Intro" and m ~= "Nest" and m ~= "Ramp" then
		return
	end
	local prev = mode
	mode = m
	if m == "Intro" or m == "Nest" then
		blendFrom = nil
		blendDur = 0
	else
		blendFrom = lastCF
		blendFromFov = lastFov
		blendT = 0
		blendDur = BLEND_TIME
	end
	if (m == "Play" and prev ~= "Ramp") or m == "Spectate" then
		springInit = false
		rampW = 0
	end
	if m ~= "Play" and m ~= "Ramp" then
		restoreFades()
	end
end

function Camera.setSpectateSource(fn: (() -> (number?, number?, number?))?)
	spectateSource = fn
end

function Camera.setDriver(m: string, fn: (() -> (CFrame?, number?))?)
	drivers[m] = fn :: any
end

function Camera.shake(amplitude: number, seconds: number)
	if type(amplitude) ~= "number" or type(seconds) ~= "number" or amplitude ~= amplitude or seconds <= 0 then
		return
	end
	local cur = if shakeTime > 0 then shakeAmp * (shakeLeft / shakeTime) else 0
	if amplitude >= cur then
		shakeAmp, shakeTime, shakeLeft = math.min(amplitude, 5), seconds, seconds
	end
end

function Camera.punch(fovDeg: number, seconds: number)
	if type(fovDeg) ~= "number" or type(seconds) ~= "number" or fovDeg ~= fovDeg or seconds <= 0 then
		return
	end
	punchFov, punchTime, punchLeft = math.clamp(fovDeg, -20, 20), seconds, seconds
end

function Camera.setRumble(c: number)
	if type(c) ~= "number" or c ~= c then
		c = 0
	end
	rumble = math.clamp(c, 0, 1)
end

-- the local Humanoid the Lobby camera follows, or nil while there's no walkable character
local function lobbyHumanoid(): Humanoid?
	local player = Ctx.player
	local ch = player and player.Character
	if not ch then
		return nil
	end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local root = ch:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") or root.Anchored then
		return nil
	end
	return hum
end

function Camera.update(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if mode == "Lobby" then
		local hum = lobbyHumanoid()
		if hum then
			if cam.CameraType ~= Enum.CameraType.Custom then
				cam.CameraType = Enum.CameraType.Custom
				cam.FieldOfView = LOBBY_FOV
			end
			if cam.CameraSubject ~= hum then
				cam.CameraSubject = hum
			end
			-- the next mode change blends from wherever the player left the camera
			lastCF, lastFov = cam.CFrame, cam.FieldOfView
			blendFrom = nil
			shakeLeft, punchLeft = 0, 0
			return
		end
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local cf: CFrame? = nil
	local fov: number? = nil
	if mode == "Play" or mode == "Ramp" or (mode == "Spectate" and spectateBall() ~= nil) then
		cf, fov = playCF(cam, dt)
	elseif mode == "Hub" or mode == "Lobby" or mode == "Spectate" then
		cf, fov = hubCF()
	else
		local fn = drivers[mode]
		if fn then
			local ok, a, b = pcall(fn)
			if ok then
				cf, fov = a, b
			else
				Ctx.warnOnce("camera:driver", "camera driver " .. mode .. " failed: " .. tostring(a))
			end
		end
	end
	if not cf then
		cf = lastCF or cam.CFrame
	end
	local outCF = cf :: CFrame
	local outFov = fov or lastFov
	if blendFrom and blendDur > 0 then
		blendT += dt
		local w = smooth(blendT / blendDur)
		outCF = (blendFrom :: CFrame):Lerp(outCF, w)
		outFov = blendFromFov + (outFov - blendFromFov) * w
		if blendT >= blendDur then
			blendFrom = nil
		end
	end
	lastCF, lastFov = outCF, outFov

	-- shake and rumble (camera-space offsets), FOV punch
	local amp = 0
	if shakeLeft > 0 then
		shakeLeft = math.max(0, shakeLeft - dt)
		amp += shakeAmp * (shakeLeft / math.max(1e-3, shakeTime))
	end
	if rumble > 0 then
		amp += 0.05 + 0.45 * rumble
	end
	local shaken = outCF
	if amp > 0 then
		shaken = outCF * CFrame.new(rng:NextNumber(-1, 1) * amp, rng:NextNumber(-1, 1) * amp, 0)
	end
	local addFov = 0
	if punchLeft > 0 then
		punchLeft = math.max(0, punchLeft - dt)
		addFov = punchFov * (punchLeft / math.max(1e-3, punchTime))
	end
	cam.CFrame = shaken
	cam.FieldOfView = math.clamp(outFov + addFov, 20, 110)

	if mode == "Play" or mode == "Ramp" then
		fadeClock += dt
		if fadeClock >= 0.1 then
			fadeClock = 0
			updateFades(outCF.Position)
		end
	end
end

return Camera
