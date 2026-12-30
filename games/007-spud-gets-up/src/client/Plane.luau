--!strict
--[[
	Plane: the one mapping between the fork simulation's 2D plane and the 3D world (ui-engineer). PURE.

	The camera sits at world -Z looking +Z (style.md), so Spud, the chair and every play surface's front face look at
	it. Seen from there, world +X is the SCREEN'S LEFT, so the world is drawn MIRRORED in X: world X = -sim x.
	Then sim +x is screen right, sim +y is up, and a sim rotation of +theta (counter-clockwise) shows as
	counter-clockwise on screen. Everything the client draws goes through these helpers; tests/12_camera.luau checks
	the result by projecting points through the real camera CFrame.

	Plane.point(x, y, z?): Vector3        sim (x, y) at depth z (default 0, the play plane)
	Plane.chairAngle(cos, sin): number    the world Z rotation for the chair (Rig.setPose)
	Plane.dirAngle(dx, dy): number        the world angle of a sim direction (Rig.setFork's aim)
	Plane.cameraCFrame(x, y, dist): CFrame   the side-on camera looking at sim (x, y) from dist studs away
]]

local Plane = {}

function Plane.point(x: number, y: number, z: number?): Vector3
	return Vector3.new(-x, y, z or 0)
end

function Plane.chairAngle(c: number, s: number): number
	return -math.atan2(s, c)
end

function Plane.dirAngle(dx: number, dy: number): number
	return math.pi - math.atan2(dy, dx)
end

function Plane.cameraCFrame(x: number, y: number, dist: number): CFrame
	local at = Vector3.new(-x, y, 0)
	return CFrame.lookAt(at - Vector3.new(0, 0, dist), at, Vector3.yAxis)
end

return Plane
