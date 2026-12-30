--!strict
--[[
	Cam: applies CamMath to workspace.CurrentCamera (ui-engineer). Scriptable, FieldOfView from Theme.Camera, never
	rotates. A landing shake only after a big fall (style.md: no shake ever in normal play).

	Cam.new(cfg, x, y): Cam
	Cam.update(cam, dt, mode, chairX, chairY, tipX, tipY, camera?)   camera defaults to workspace.CurrentCamera
	Cam.shake(cam, amplitude, time)
	Cam.cframe(cam, vw, vh): CFrame     where the camera goes for the current state (no shake), for tests
]]

local CamMath = require(script.Parent.CamMath)
local Plane = require(script.Parent.Plane)

local Cam = {}

export type Cam = { [string]: any }

function Cam.new(cfg: any, x: number, y: number): Cam
	return { cfg = cfg, st = CamMath.new(cfg, x, y), shakeAmp = 0, shakeT = 0, shakeLen = 0, t = 0 }
end

function Cam.shake(cam: Cam, amplitude: number, time: number)
	if amplitude > cam.shakeAmp * (cam.shakeT / math.max(cam.shakeLen, 1e-3)) then
		cam.shakeAmp, cam.shakeT, cam.shakeLen = amplitude, time, time
	end
end

function Cam.cframe(cam: Cam, _vw: number, _vh: number): CFrame
	local st = cam.st
	return Plane.cameraCFrame(st.x, st.y, CamMath.dist(cam.cfg, st.h))
end

function Cam.update(cam: Cam, dt: number, mode: string, chairX: number, chairY: number, tipX: number, tipY: number, camera: Camera?)
	local c = camera or workspace.CurrentCamera
	if not c then
		return
	end
	local vp = c.ViewportSize
	local vw, vh = math.max(vp.X, 1), math.max(vp.Y, 1)
	CamMath.step(cam.cfg, cam.st, dt, mode, chairX, chairY, tipX, tipY, vw, vh)
	cam.t += dt
	local ox, oy = 0, 0
	if cam.shakeT > 0 then
		cam.shakeT = math.max(0, cam.shakeT - dt)
		local a = cam.shakeAmp * cam.shakeT / math.max(cam.shakeLen, 1e-3)
		ox = math.sin(cam.t * 71) * a
		oy = math.cos(cam.t * 53) * a
	end
	local st = cam.st
	if c.CameraType ~= Enum.CameraType.Scriptable then
		c.CameraType = Enum.CameraType.Scriptable
	end
	c.FieldOfView = cam.cfg.fov
	c.CFrame = Plane.cameraCFrame(st.x + ox, st.y + oy, CamMath.dist(cam.cfg, st.h))
	c.Focus = CFrame.new(Plane.point(chairX, chairY, 0))
end

return Cam
