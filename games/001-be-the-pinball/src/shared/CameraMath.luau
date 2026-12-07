--!strict
--!native
--!optimize 2
--[[
	CameraMath: the pure GDD 7 camera solve (design/contract.md 3.6). Owner: gameplay-engineer (WP-Table).
	No services; headless tests call it directly.

	CameraMath.target(input: CamInput): CamTarget
		-- GDD 7 before smoothing: Low/Up blend by ball y, lead, clamps, distance from the horizontal FOV
	CameraMath.cframe(target: CamTarget): CFrame
		-- world camera CFrame: looking up-table (+y) at (focusX, focusY, h 0), pitchDeg below the table plane
	CameraMath.eye(target): Vector3                      -- the eye in TABLE coordinates (x, y, h)
	CameraMath.project(cam, vFovDeg, aspect, world): (u, v, inFront)
		-- normalised screen u (0 left .. 1 right), v (0 top .. 1 bottom)
	CameraMath.springStep(pos, vel, goal, hz, dt): (pos, vel)   -- critically damped, exact for any dt
	CameraMath.fov(touch): number                       -- vertical FOV in degrees
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)

export type CamMode = "Auto" | "Plunger" | "Low" | "Up"
export type CamInput = { ballX: number, ballY: number, ballVY: number, touch: boolean, aspect: number, mode: CamMode }
export type CamTarget = {
	focusX: number,
	focusY: number,
	pitchDeg: number,
	halfWidth: number,
	distance: number,
	vFov: number,
}

local CameraMath = {}

local C = Config.Camera

local function smoothstep(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function CameraMath.fov(touch: boolean): number
	return if touch then C.FovTouch else C.FovDesktop
end

function CameraMath.target(input: CamInput): CamTarget
	local touch = input.touch
	local vFov = CameraMath.fov(touch)
	local ballX, ballY = input.ballX, input.ballY
	if ballX ~= ballX then
		ballX = 0
	end
	if ballY ~= ballY then
		ballY = 0
	end
	local vy = if input.ballVY == input.ballVY then input.ballVY else 0
	local low = C.Low
	local up = C.Up
	local lowFocusY = if touch then low.FocusYTouch else low.FocusY
	local lowHalf = if touch then low.HalfWidthTouch else low.HalfWidth
	local upHalf = if touch then up.HalfWidthTouch else up.HalfWidth

	-- Low mode
	local lfx = ballX * low.FocusXFactor
	local lfy = lowFocusY
	-- Up mode
	local lead = up.LeadBase + math.clamp(vy * up.LeadPerSpeed, up.LeadMin, up.LeadMax)
	local ufx = ballX * up.FocusXFactor
	local ufy = ballY + lead

	local w
	local mode = input.mode
	if mode == "Low" or mode == "Plunger" then
		w = 0
	elseif mode == "Up" then
		w = 1
	else
		w = smoothstep((ballY - C.BlendY0) / (C.BlendY1 - C.BlendY0))
	end
	local fx = lerp(lfx, ufx, w)
	local fy = lerp(lfy, ufy, w)
	local pitch = lerp(low.PitchDeg, up.PitchDeg, w)
	local half = lerp(lowHalf, upHalf, w)
	if mode == "Plunger" then
		fx = C.PlungerFocusX
	end
	fx = math.clamp(fx, -C.FocusXClamp, C.FocusXClamp)
	fy = math.clamp(fy, lowFocusY, C.FocusYMax)

	local aspect = if input.aspect > 0.1 then input.aspect else 16 / 9
	local tanH = math.tan(math.rad(vFov) / 2) * aspect
	local dist = math.clamp(half / tanH, C.DistMin, C.DistMax)
	return { focusX = fx, focusY = fy, pitchDeg = pitch, halfWidth = half, distance = dist, vFov = vFov }
end

function CameraMath.eye(target: CamTarget): Vector3
	local p = math.rad(target.pitchDeg)
	return Vector3.new(
		target.focusX,
		target.focusY - target.distance * math.cos(p),
		target.distance * math.sin(p)
	)
end

function CameraMath.cframe(target: CamTarget): CFrame
	local e = CameraMath.eye(target)
	local eyeW = Layout.toWorld(e.X, e.Y, e.Z)
	local focusW = Layout.toWorld(target.focusX, target.focusY, 0)
	local up = Layout.tableCFrame().UpVector
	return CFrame.lookAt(eyeW, focusW, up)
end

function CameraMath.project(cam: CFrame, vFovDeg: number, aspect: number, world: Vector3): (number, number, boolean)
	local l = cam:PointToObjectSpace(world)
	local depth = -l.Z
	if depth <= 1e-4 then
		return 0.5, 0.5, false
	end
	local th = math.tan(math.rad(vFovDeg) / 2)
	local nx = l.X / (depth * th * aspect)
	local ny = l.Y / (depth * th)
	return 0.5 + nx / 2, 0.5 - ny / 2, true
end

function CameraMath.springStep(pos: number, vel: number, goal: number, hz: number, dt: number): (number, number)
	if dt <= 0 or hz <= 0 then
		return pos, vel
	end
	local w = 2 * math.pi * hz
	local x0 = pos - goal
	local ex = math.exp(-w * dt)
	local c = vel + w * x0
	local newX = (x0 + c * dt) * ex
	local newV = (vel - w * c * dt) * ex
	return goal + newX, newV
end

return CameraMath
