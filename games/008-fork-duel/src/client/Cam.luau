--!strict
--[[
	Cam: the duel camera (ui-engineer). Seated: Scriptable, behind and above your own head, looking down the table
	(DuelMath.frame; the same view from either side, refitted when the screen changes). Leaving restores the
	player's camera exactly as it was (type, subject, FOV).

	Cam.new(camera): Cam
	Cam.enter(cam, originCF, T, side)    remembers the old camera and switches to the duel view
	Cam.exit(cam)                         restores it
	Cam.step(cam, dt, w, h, headY?)       one frame (eases in over EaseIn seconds)
	Cam.shake(cam, amp, seconds)          decaying shake (studs); stacks by max
	Cam.punch(cam, zoom, seconds)         a quick FOV punch-in (knock, match point)
	cam fields: active, side, cf (table-space camera), fov, saved
]]

local DuelMath = require(script.Parent.DuelMath)

local Cam = {}

Cam.EaseIn = 0.6

export type Cam = { [string]: any }

function Cam.new(camera: Camera): Cam
	return { camera = camera, active = false, side = 1, shakeAmp = 0, shakeT = 0, shakeLen = 0.3, punch = 0, punchT = 0, punchLen = 0.3, ease = 0, rnd = Random.new() }
end

function Cam.enter(cam: Cam, originCF: CFrame, T: any, side: number)
	local c: Camera = cam.camera
	if not cam.active then
		cam.saved = { type = c.CameraType, subject = c.CameraSubject, fov = c.FieldOfView, cf = c.CFrame }
	end
	cam.active = true
	cam.side = side
	cam.origin = originCF
	cam.T = T
	cam.ease = 0
	cam.from = c.CFrame
	cam.fromFov = c.FieldOfView
	c.CameraType = Enum.CameraType.Scriptable
end

function Cam.exit(cam: Cam)
	if not cam.active then
		return
	end
	cam.active = false
	local c: Camera = cam.camera
	local s = cam.saved
	if s then
		c.CameraType = if s.type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else s.type
		if s.subject and s.subject.Parent then
			c.CameraSubject = s.subject
		end
		c.FieldOfView = s.fov
	else
		c.CameraType = Enum.CameraType.Custom
		c.FieldOfView = 70
	end
	cam.saved = nil
end

function Cam.shake(cam: Cam, amp: number, seconds: number)
	local now = os.clock()
	local left = if now < cam.shakeT then cam.shakeAmp * (cam.shakeT - now) / cam.shakeLen else 0
	if amp >= left then
		cam.shakeAmp, cam.shakeLen, cam.shakeT = amp, seconds, now + seconds
	end
end

function Cam.punch(cam: Cam, zoom: number, seconds: number)
	cam.punch, cam.punchLen, cam.punchT = zoom, seconds, os.clock() + seconds
end

-- the target camera in WORLD space (no shake), for a w x h screen
function Cam.target(cam: Cam, w: number, h: number, headY: number?): (CFrame, number)
	local eye, look, fov = DuelMath.frame(cam.T, cam.side, w, h, headY)
	return cam.origin * DuelMath.camCFrame(eye, look), fov
end

function Cam.step(cam: Cam, dt: number, w: number, h: number, headY: number?)
	if not cam.active then
		return
	end
	local c: Camera = cam.camera
	if c.CameraType ~= Enum.CameraType.Scriptable then
		c.CameraType = Enum.CameraType.Scriptable
	end
	local cf, fov = Cam.target(cam, w, h, headY)
	cam.cf, cam.fov = cf, fov
	cam.ease = math.min(cam.ease + dt / Cam.EaseIn, 1)
	local e = 1 - (1 - cam.ease) ^ 3
	if e < 1 and cam.from then
		cf = cam.from:Lerp(cf, e)
		fov = cam.fromFov + (fov - cam.fromFov) * e
	end
	local now = os.clock()
	if now < cam.shakeT then
		local a = cam.shakeAmp * (cam.shakeT - now) / cam.shakeLen
		local r = cam.rnd
		cf = cf * CFrame.new(r:NextNumber(-a, a), r:NextNumber(-a, a), 0) * CFrame.Angles(0, 0, r:NextNumber(-a, a) * 0.05)
	end
	if now < cam.punchT then
		local k = (cam.punchT - now) / cam.punchLen
		fov -= cam.punch * math.sin(k * math.pi)
	end
	c.CFrame = cf
	c.FieldOfView = math.clamp(fov, 20, 100)
end

return Cam
