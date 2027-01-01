--!strict
--[[
	CamMath: the fixed film-set camera, as pure functions (gameplay engineer).

	CamMath.Box = { min: Vector3, max: Vector3 }   what must always be in shot (chair to trolley, floor to lamp)
	CamMath.frame(aspect, fovDeg): (CFrame, number) the camera CFrame and vertical FOV that fit the box for a screen
	                                                 aspect (width / height): wide monitors and phones in landscape
	CamMath.fits(cf, fovDeg, aspect, point): boolean is a world point inside the view (tests)
	CamMath.roomShift(x, home): number                how far the camera stands right of its usual place to follow him
	CamMath.look(t, far): number                      the look along the wall: left, glide right to `far`, stay, come back
	CamMath.pushIn(cf, toward, t): CFrame             a slow push toward a point (0 = none, 1 = all the way)
]]

local CamMath = {}

CamMath.Box = { min = Vector3.new(-10.0, 0, -1.5), max = Vector3.new(12.6, 9.6, 3.2) } -- the table now stands by the left wall

local MARGIN = 1.06
local LIFT = 1.4 -- the camera sits a little above the box centre, looking slightly down

function CamMath.frame(aspect: number, fovDeg: number): (CFrame, number)
	local b = CamMath.Box
	local c = (b.min + b.max) / 2
	local halfW = (b.max.X - b.min.X) / 2
	local halfH = (b.max.Y - b.min.Y) / 2
	local a = math.clamp(aspect, 0.5, 3)
	local need = math.max(halfH, halfW / a) * MARGIN
	local dist = need / math.tan(math.rad(fovDeg) / 2) + (b.max.Z - c.Z)
	local eye = Vector3.new(c.X, c.Y + LIFT, b.max.Z + dist)
	return CFrame.lookAt(eye, Vector3.new(c.X, c.Y, c.Z)), fovDeg
end

function CamMath.fits(cf: CFrame, fovDeg: number, aspect: number, point: Vector3): boolean
	local lp = cf:PointToObjectSpace(point)
	if lp.Z >= 0 then
		return false
	end
	local depth = -lp.Z
	local tv = math.tan(math.rad(fovDeg) / 2)
	return math.abs(lp.Y) <= depth * tv + 1e-6 and math.abs(lp.X) <= depth * tv * aspect + 1e-6
end

CamMath.RightWall = 33 -- the long room's far end

function CamMath.farShift(): number
	return CamMath.RightWall + 0.6 - CamMath.Box.max.X
end

-- He sits right of the middle facing left, and left of the middle once he faces right: the way ahead is in shot.
function CamMath.roomShift(x: number, home: number): number
	return math.clamp(x - home + 6, 0, CamMath.farShift())
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (6 * t - 15) + 10)
end

function CamMath.look(t: number, far: number): number
	return far * (ease((t - 0.5) / 2.4) - ease((t - 4.2) / 1.8))
end

function CamMath.pushIn(cf: CFrame, toward: Vector3, t: number): CFrame
	local tt = math.clamp(t, 0, 1)
	if tt <= 0 then
		return cf
	end
	local eye = cf.Position:Lerp(toward, tt)
	local look = cf.Position + cf.LookVector * 20
	return CFrame.lookAt(eye, look:Lerp(toward, tt * 0.6))
end

return CamMath
