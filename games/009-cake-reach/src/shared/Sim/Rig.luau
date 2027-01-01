--!strict
--[[
	Rig: the shared physical arm every character uses (gameplay engineer). A sphere "hand" driven by a spring toward
	the target, grabbing with constraints. Bodies (Bodies.luau) are only visuals posed from Rig:Pose().
	Characters never change these numbers: they all come from Config.

	Rig.new(parent, cfg, ignore): Rig     ignore = parts the hand passes through (the chair)
	rig:SetTarget(worldPos)               where the player wants the hand (clamped to reach here)
	rig:SetTipTarget(worldPos)            holding a long object: where the player wants its TIP (the hand follows,
	                                      the grip slides along the shaft when the tip comes close or goes far)
	rig:TipPosition(): Vector3?           the held long object's tip
	rig.pullFrom: number?                 set while the fork is caught (the hand's distance from the arm pivot at
	                                      the catch): the grip stops sliding and the hand comes in PullStroke at most
	rig:Target(): Vector3                 the clamped target
	rig:Candidate(): (Model?, BasePart?)  what Grab would take right now (for the highlight)
	rig:Grab(): boolean                   grab what the hand touches; false if nothing
	rig:Release()                         let go; a moving release throws
	rig:Held(): Model?                    the held prop's model
	rig:Step(dt)                          per frame: re-applies Config, steers a held long object
	rig:Pose(look): IK.Pose               the body pose for the hand's real position
	rig:ArmDir() / rig:LongDir()          the arm line (flat in depth) / where a held long object is steered
	rig.hand: BasePart                    the physical hand
	rig.ik: IK.Rig
	rig.onGrab: ((Model) -> ())?          called after every grab
	Grab modes (the prop model's Grab attribute):
	  Rigid  welded where it was grabbed (small things)
	  Long   on a ball joint where it was grabbed, steered by a torque-limited aligner to point along the arm
	         (from the upright shoulder through the hand), its longer side outward: heavy tips sag, swing and lag
	  Drag   on a free ball joint (rug, trolley, crate, lamp): pulled, never steered
]]

local IK = require(script.Parent.IK)

local Rig = {}
Rig.__index = Rig

export type Rig = typeof(setmetatable({} :: {
	cfg: any,
	ik: IK.Rig,
	atX: number?, -- where the chair is, if it has moved
	face: number, -- -1 left, 1 right
	hand: BasePart,
	handAtt: Attachment,
	align: AlignPosition,
	orient: AlignOrientation,
	target: Vector3,
	parent: Instance,
	ignore: { Instance },
	held: Model?,
	heldPart: BasePart?,
	joints: { Instance },
	longAlign: AlignOrientation?,
	longSign: number,
	longLen: number,
	longTotal: number,
	tipLocal: Vector3,
	grabAtt: Attachment?,
	slideAt: number,
	pullFrom: number?,
	grabLocal: Vector3,
	grabAt: number,
	trail: { { t: number, v: Vector3 } },
	onGrab: ((Model) -> ())?,
}, Rig))

local function propOf(p: Instance): Model?
	local cur: Instance? = p
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:GetAttribute("Grab") ~= nil and cur:GetAttribute("Grab") ~= "None" then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

function Rig.new(parent: Instance, cfg: any, ignore: { Instance }): Rig
	local ik = IK.rig(cfg)
	local hand = Instance.new("Part")
	hand.Name = "Hand"
	hand.Shape = Enum.PartType.Ball
	hand.Size = Vector3.one * cfg.HandRadius * 2
	hand.Color = Color3.fromRGB(120, 96, 84)
	hand.Material = Enum.Material.SmoothPlastic
	local vol = (4 / 3) * math.pi * cfg.HandRadius ^ 3
	hand.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(cfg.HandMass / vol, 0.01, 100), 0.9, 0, 2, 1)
	local start = IK.clampTarget(ik, Vector3.new(ik.hip.X - 2.2, ik.hip.Y + 0.6, if cfg.PlaneLock then cfg.PlaneZ else ik.hip.Z + 1.2))
	if cfg.PlaneLock then
		start = Vector3.new(start.X, start.Y, cfg.PlaneZ)
	end
	hand.CFrame = CFrame.new(start)
	hand.TopSurface = Enum.SurfaceType.Smooth
	hand.BottomSurface = Enum.SurfaceType.Smooth
	hand.Parent = parent
	local att = Instance.new("Attachment")
	att.Name = "HandAtt"
	att.Parent = hand
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.Position = start
	align.Parent = hand
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.CFrame = CFrame.identity
	orient.Parent = hand
	for _, p in ignore do
		for _, d in (if p:IsA("BasePart") then { p } else p:GetDescendants()) :: { Instance } do
			if d:IsA("BasePart") then
				local nc = Instance.new("NoCollisionConstraint")
				nc.Part0 = hand
				nc.Part1 = d
				nc.Parent = hand
			end
		end
	end
	local self = setmetatable({
		cfg = cfg,
		ik = ik,
		atX = nil,
		face = -1,
		hand = hand,
		handAtt = att,
		align = align,
		orient = orient,
		target = start,
		parent = parent,
		ignore = ignore,
		held = nil,
		heldPart = nil,
		joints = {},
		longAlign = nil,
		longSign = 1,
		longLen = 0,
		longTotal = 0,
		tipLocal = Vector3.zero,
		grabAtt = nil,
		slideAt = 0,
		pullFrom = nil,
		grabLocal = Vector3.zero,
		grabAt = 0,
		trail = {},
		onGrab = nil,
	}, Rig)
	self:Step(0)
	return self
end

-- The chair has moved or turned: the arm works from there. The hand goes to rest in front of him.
function Rig.Place(self: Rig, x: number, face: number)
	self.atX, self.face = x, face
	self.ik = IK.rig(self.cfg, x, face)
	local rest = IK.clampTarget(self.ik, Vector3.new(x + face * 2.2, self.ik.hip.Y + 0.6, self.cfg.PlaneZ))
	rest = Vector3.new(rest.X, rest.Y, self.cfg.PlaneZ)
	self.target = rest
	self.align.Position = rest
	self.hand.CFrame = CFrame.new(rest)
	self.hand.AssemblyLinearVelocity = Vector3.zero
end

function Rig.SetTarget(self: Rig, pos: Vector3)
	self.ik = IK.rig(self.cfg, self.atX, self.face)
	local t = IK.clampTarget(self.ik, pos)
	if self.cfg.PlaneLock then
		t = Vector3.new(t.X, t.Y, self.cfg.PlaneZ)
	end
	self.target = t
	self.align.Position = self.target
end

-- Aim mode for a held long object: p is where the TIP should go. The hand goes on the line from the shoulder
-- pivot to p, the object's length short of it (then the usual reach clamp). SLIDING GRIP: when the tip is wanted
-- closer than the arm can bring it, the grip slides along the shaft toward the tip (he takes the fork in hand over
-- hand), and slides back toward the handle when he reaches out again; no button. Config.GripSlideSpeed studs/s.
function Rig.SetTipTarget(self: Rig, p: Vector3)
	local cfg = self.cfg
	local pivot = Vector3.new(self.ik.hip.X, self.ik.hip.Y + self.ik.torsoLen + 0.4, p.Z)
	local d = p - pivot
	local dist = d.Magnitude
	local dir = if dist > 1e-4 then d / dist else Vector3.new(-1, 0, 0)
	local rMin = cfg.GripReachMin
	local far = IK.clampTarget(self.ik, pivot + dir * 30)
	local rMax = math.max(rMin + 0.5, (far - pivot).Magnitude - 0.3)
	local now = os.clock()
	local dt = math.clamp(now - self.slideAt, 0, 0.1)
	self.slideAt = now
	-- caught on the table: the grip holds where it is and the hand comes in at most Config.PullStroke
	local pullFrom = self.pullFrom
	if self.grabAtt and self.longTotal > 0 and not pullFrom then
		local want = self.longLen
		local r = dist - self.longLen
		if r < rMin then
			want = dist - rMin
		elseif r > rMax then
			want = dist - rMax
		end
		local minL = cfg.ForkHeadL + 0.5
		local maxL = self.longTotal - 0.2
		want = math.clamp(want, minL, maxL)
		local step = cfg.GripSlideSpeed * dt
		local newL = self.longLen + math.clamp(want - self.longLen, -step, step)
		if math.abs(newL - self.longLen) > 1e-4 then
			self.longLen = newL
			self.grabLocal = self.tipLocal - Vector3.new(self.longSign * newL, 0, 0)
			;(self.grabAtt :: Attachment).Position = self.grabLocal
		end
	end
	local r = math.clamp(dist - self.longLen, 0.8, rMax)
	if pullFrom then
		r = math.max(r, pullFrom - (cfg.PullStroke or 3))
	end
	self:SetTarget(pivot + dir * r)
end

-- Where the held long object's tip is now (nil if not holding one).
function Rig.TipPosition(self: Rig): Vector3?
	local p = self.heldPart
	if not p or not self.longAlign then
		return nil
	end
	return p.CFrame:PointToWorldSpace(self.grabLocal) + p.CFrame.XVector * self.longSign * self.longLen
end

function Rig.Target(self: Rig): Vector3
	return self.target
end

function Rig.Held(self: Rig): Model?
	return self.held
end

local function overlapParams(self: Rig): OverlapParams
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { self.hand }
	for _, i in self.ignore do
		table.insert(ex, i)
	end
	if self.held then
		table.insert(ex, self.held)
	end
	op.FilterDescendantsInstances = ex
	return op
end

-- The grabbable part nearest the hand surface, within GrabRadius.
function Rig.Candidate(self: Rig): (Model?, BasePart?)
	if self.held then
		return nil, nil
	end
	local c = self.hand.Position
	local r = self.cfg.HandRadius + self.cfg.GrabRadius
	local bonus = self.cfg.LongGrabBonus or 0
	local best: BasePart? = nil
	local bestModel: Model? = nil
	local bestD = math.huge
	for _, p in workspace:GetPartBoundsInRadius(c, r + bonus, overlapParams(self)) do
		local m = propOf(p)
		if m and not p.Anchored then
			-- distance from the hand centre to the part's box surface
			local lp = p.CFrame:PointToObjectSpace(c)
			local h = p.Size / 2
			local q = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
			local d = (lp - q).Magnitude
			-- the fork (Long) counts as LongGrabBonus nearer than it is: a hand on the fork always takes the fork,
			-- even with the rug or a cup just under it (picking up the fork must always work)
			-- so does the thing this level is about (Wanted), over the table or plate it stands on
			if m:GetAttribute("Grab") == "Long" or m:GetAttribute("Wanted") then
				d -= bonus
			end
			if d <= r and d < bestD then
				bestD, best, bestModel = d, p, m
			end
		end
	end
	return bestModel, best
end

-- Where on the part the hand holds it: the point of the part's box nearest the hand.
local function holdPoint(p: BasePart, c: Vector3): Vector3
	local lp = p.CFrame:PointToObjectSpace(c)
	local h = p.Size / 2
	return Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
end

-- The direction a held long object points: from the upright shoulder out through the hand, flat in depth (the
-- pivot is taken at the hand's own depth), so a held fork lies in the plane the player is pointing in.
function Rig.ArmDir(self: Rig): Vector3
	local hp = self.hand.Position
	local pivot = Vector3.new(self.ik.hip.X, self.ik.hip.Y + self.ik.torsoLen + 0.4, hp.Z)
	local d = hp - pivot
	if d.Magnitude < 0.5 then
		return Vector3.new(-1, 0, 0)
	end
	return d.Unit
end

-- Where a held long object points: along the arm, its tip dropping below the arm line the further the arm reaches
-- (up to Config.LongDroop at full stretch), so reaching out and lowering the hand dips the tip behind things.
function Rig.LongDir(self: Rig): Vector3
	local hp = self.hand.Position
	local pivot = Vector3.new(self.ik.hip.X, self.ik.hip.Y + self.ik.torsoLen + 0.4, hp.Z)
	local dist = (hp - pivot).Magnitude
	local d = self:ArmDir() * self.longSign
	local a = math.rad(self.cfg.LongDroop) * math.clamp((dist - 2) / 4.5, 0, 1)
	local down = Vector3.new(0, -1, 0)
	local perp = down - d * down:Dot(d)
	if perp.Magnitude < 1e-3 or a <= 0 then
		return d
	end
	return (d * math.cos(a) + perp.Unit * math.sin(a)).Unit
end

local function frameAlong(x: Vector3, normal: Vector3?): CFrame
	if normal then
		-- on the play plane: the long axis in the plane, the object's depth axis kept on the plane's normal
		local xp = Vector3.new(x.X, x.Y, 0)
		xp = if xp.Magnitude > 1e-4 then xp.Unit else Vector3.new(-1, 0, 0)
		local y = normal:Cross(xp).Unit
		return CFrame.fromMatrix(Vector3.zero, xp, y, normal)
	end
	local up = Vector3.new(0, 1, 0)
	if math.abs(x:Dot(up)) > 0.97 then
		up = Vector3.new(0, 0, 1)
	end
	local z = x:Cross(up).Unit
	local y = z:Cross(x).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, z)
end

function Rig.Grab(self: Rig): boolean
	if self.held then
		return true
	end
	local m, p = self:Candidate()
	if not m or not p then
		return false
	end
	local mode = m:GetAttribute("Grab")
	local c = self.hand.Position
	local nc = Instance.new("NoCollisionConstraint")
	nc.Part0 = self.hand
	nc.Part1 = p
	nc.Parent = self.hand
	table.insert(self.joints, nc)
	if mode == "Rigid" then
		local w = Instance.new("WeldConstraint")
		w.Part0 = self.hand
		w.Part1 = p
		w.Parent = self.hand
		table.insert(self.joints, w)
		-- no collisions with any part of the held prop
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d ~= p then
				local n2 = Instance.new("NoCollisionConstraint")
				n2.Part0 = self.hand
				n2.Part1 = d
				n2.Parent = self.hand
				table.insert(self.joints, n2)
			end
		end
	else
		-- long things are held on the model's primary part (so the grip can slide anywhere along it)
		local host = if mode == "Long" and m.PrimaryPart then m.PrimaryPart :: BasePart else p
		local a1 = Instance.new("Attachment")
		a1.Name = "GrabAtt"
		a1.Position = host.CFrame:PointToObjectSpace(p.CFrame:PointToWorldSpace(holdPoint(p, c)))
		a1.Parent = host
		table.insert(self.joints, a1)
		local a0 = Instance.new("Attachment")
		a0.Name = "GrabHandAtt"
		a0.Parent = self.hand
		table.insert(self.joints, a0)
		local bs = Instance.new("BallSocketConstraint")
		bs.Attachment0 = a0
		bs.Attachment1 = a1
		bs.Parent = self.hand
		table.insert(self.joints, bs)
		if mode == "Long" then
			-- steer the long axis (the primary part's X axis) along the arm
			local ax = Instance.new("Attachment")
			ax.Name = "LongAtt"
			ax.Parent = host
			table.insert(self.joints, ax)
			local al = Instance.new("AlignOrientation")
			al.Mode = Enum.OrientationAlignmentMode.OneAttachment
			al.Attachment0 = ax
			al.Parent = host
			table.insert(self.joints, al)
			self.longAlign = al
			self.grabAtt = a1
			-- the longer side (toward the middle of the object) points out along the arm
			local mid = m:GetBoundingBox().Position
			local axis = host.CFrame.XVector
			local gp = host.CFrame:PointToWorldSpace(a1.Position)
			self.longSign = if m:GetAttribute("Kind") == "Fork" or axis:Dot(mid - gp) >= 0 then 1 else -1 -- a fork always points its tines
			-- the far end (the tip) along the axis, in the host's space (fixed while the grip slides)
			local len, back = 0, 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					local along = (d.Position - gp):Dot(axis * self.longSign)
					local half = math.max(d.Size.X, d.Size.Y, d.Size.Z) / 2
					len = math.max(len, along + half)
					back = math.max(back, -along + half)
				end
			end
			self.longLen = len
			self.longTotal = len + back
			self.tipLocal = a1.Position + Vector3.new(self.longSign * len, 0, 0)
			self.grabLocal = a1.Position
			p = host
		end
	end
	self.held = m
	self.heldPart = p
	self.grabAt = os.clock()
	self:Step(0)
	if self.onGrab then
		self.onGrab(m)
	end
	return true
end

function Rig.Release(self: Rig)
	if not self.held then
		return
	end
	local m = self.held :: Model
	local p = self.heldPart
	-- the throw: the hand's fastest moment in the last Config.ThrowWindow seconds
	local v = self.hand.AssemblyLinearVelocity
	local now = os.clock()
	for _, h in self.trail do
		if now - h.t <= self.cfg.ThrowWindow and h.t >= self.grabAt and h.v.Magnitude > v.Magnitude then
			v = h.v
		end
	end
	table.clear(self.trail)
	local thrown = v.Magnitude >= self.cfg.ThrowMin
	for _, j in self.joints do
		if thrown and j:IsA("NoCollisionConstraint") then
			task.delay(0.3, j.Destroy, j) -- a thrown thing never bumps the hand on its way out
		else
			j:Destroy()
		end
	end
	table.clear(self.joints)
	self.longAlign = nil
	self.grabAtt = nil
	self.longTotal = 0
	self.pullFrom = nil
	self.held = nil
	self.heldPart = nil
	if m:GetAttribute("Grab") == "Rigid" and p and p.Parent then
		if thrown then
			p.AssemblyLinearVelocity = v.Unit * math.min(v.Magnitude * self.cfg.ThrowBoost, self.cfg.ThrowMax)
		else
			p.AssemblyLinearVelocity = self.hand.AssemblyLinearVelocity
		end
	end
end

function Rig.Step(self: Rig, _dt: number)
	local cfg = self.cfg
	-- the hand's recent speeds, for throwing
	local t = os.clock()
	table.insert(self.trail, { t = t, v = self.hand.AssemblyLinearVelocity })
	while #self.trail > 0 and t - self.trail[1].t > cfg.ThrowWindow do
		table.remove(self.trail, 1)
	end
	local a = self.align
	a.MaxForce = cfg.HandForce
	a.Responsiveness = cfg.HandResponse
	a.MaxVelocity = cfg.HandMaxSpeed
	local o = self.orient
	o.MaxTorque = cfg.HandTorque
	o.Responsiveness = 30
	local al = self.longAlign
	if al then
		al.MaxTorque = cfg.LongTorque
		al.Responsiveness = cfg.LongResponse
		local normal: Vector3? = nil
		if cfg.PlaneLock and self.heldPart then
			-- keep the held object's own depth axis on whichever side of the plane it already faces
			normal = if (self.heldPart :: BasePart).CFrame.ZVector.Z >= 0 then Vector3.zAxis else -Vector3.zAxis
		end
		al.CFrame = frameAlong(self:LongDir(), normal)
	end
	-- a part that was destroyed while held (a smashed cup) is let go
	if self.held and (self.heldPart == nil or (self.heldPart :: BasePart).Parent == nil) then
		self:Release()
	end
end

function Rig.Pose(self: Rig, look: Vector3): IK.Pose
	return IK.solve(self.ik, self.hand.Position, look)
end

return Rig
