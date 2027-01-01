--!strict
--[[
	Plane: the one play plane (gameplay engineer; owner decision 9). Every playable body moves only left-right and
	up-down on z = Config.PlaneZ and only turns about the plane's normal (world Z), with real constraints, so contacts,
	stacking, tipping and sliding stay real physics (nothing is reset each frame):
	- a PlaneConstraint holds an attachment at the body's middle on the plane (the plane is Attachment0's primary
	  axis, world Z, through an anchored point)
	- an AlignOrientation in PrimaryAxisParallel mode (rigid) keeps the body's own depth axis along world Z, leaving
	  the in-plane turn free
	Shards are not locked (they scatter in depth, for show only) and collide only with the room (collision groups).

	Plane.Anchor(parent, cfg): Attachment              the plane's anchored reference (one per room)
	Plane.Lock(part, anchor, cfg): { Instance }        lock a body (its assembly root part); returns what it made
	Plane.Groups()                                     registers the collision groups (server; a no-op elsewhere)
	Plane.SHARD = "CakeShard", Plane.ROOM = "CakeRoom" collision group names (shards touch the room only)
	Plane.Off(p, cfg): number                          how far a point is off the plane (studs)
]]

local PhysicsService = game:GetService("PhysicsService")

local Plane = {}

Plane.SHARD = "CakeShard"
Plane.ROOM = "CakeRoom"
Plane.RIDE = "CakeRide" -- what stands on tables (cake, china, books)
Plane.GHOST = "CakeGhost" -- the fork and the hand while they haul: they pass what stands on the table

function Plane.Groups()
	pcall(function()
		for _, g in { Plane.SHARD, Plane.ROOM, Plane.RIDE, Plane.GHOST } do
			if not PhysicsService:IsCollisionGroupRegistered(g) then
				PhysicsService:RegisterCollisionGroup(g)
			end
		end
		PhysicsService:CollisionGroupSetCollidable(Plane.SHARD, "Default", false)
		PhysicsService:CollisionGroupSetCollidable(Plane.SHARD, Plane.SHARD, false)
		PhysicsService:CollisionGroupSetCollidable(Plane.SHARD, Plane.ROOM, true)
		PhysicsService:CollisionGroupSetCollidable(Plane.SHARD, Plane.RIDE, false)
		PhysicsService:CollisionGroupSetCollidable(Plane.SHARD, Plane.GHOST, false)
		PhysicsService:CollisionGroupSetCollidable(Plane.GHOST, Plane.RIDE, false)
	end)
end

-- The frame whose primary axis (X) is world Z and whose secondary axis (Y) is world Y.
local DEPTH = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis)

function Plane.Anchor(parent: Instance, cfg: any): Attachment
	local p = Instance.new("Part")
	p.Name = "PlaneAnchor"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(0, -3, cfg.PlaneZ)
	p.Parent = parent
	local a = Instance.new("Attachment")
	a.Name = "Plane"
	a.CFrame = DEPTH
	a.Parent = p
	return a
end

function Plane.Lock(part: BasePart, anchor: Attachment, cfg: any): { Instance }
	local made: { Instance } = {}
	if not cfg.PlaneLock then
		return made
	end
	-- the body's middle, pulled onto the plane (the layout already puts every prop's middle on it)
	local mid = part.Position
	local onPlane = Vector3.new(mid.X, mid.Y, cfg.PlaneZ)
	local a1 = Instance.new("Attachment")
	a1.Name = "PlaneLock"
	a1.Parent = part
	a1.WorldCFrame = CFrame.new(onPlane) * DEPTH
	table.insert(made, a1)
	local pc = Instance.new("PlaneConstraint")
	pc.Name = "OnPlane"
	pc.Attachment0 = anchor
	pc.Attachment1 = a1
	pc.Parent = part
	table.insert(made, pc)
	local ao = Instance.new("AlignOrientation")
	ao.Name = "InPlane"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = a1
	ao.AlignType = Enum.AlignType.PrimaryAxisParallel
	ao.PrimaryAxis = Vector3.zAxis
	ao.RigidityEnabled = true
	ao.Parent = part
	table.insert(made, ao)
	return made
end

function Plane.Off(p: Vector3, cfg: any): number
	return math.abs(p.Z - cfg.PlaneZ)
end

return Plane
