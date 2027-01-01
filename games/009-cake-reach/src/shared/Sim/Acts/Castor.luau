--!strict
--[[
	Acts/Castor: the chair on castors, driven by a leaf blower (Ride and Nudge share it). Blowing one way rolls him the
	other. He swivels to face what he blows at, and blowing too long in one go tips the chair.
	Castor.new(session, x, { left, right }): Castor
	c:Step(dt, input)      c.x, c.v, c.blowing (-1 | 0 | 1: which way the air goes), c.seat (for Session), c.puffs, c.falls
	onEvents through Kit.Tell: "puff", "bump", "fell", "up"
]]
local Kit = require(script.Parent.Kit)
local Config: any = require(script.Parent.Parent.Parent.Config)

local Castor = {}
Castor.__index = Castor

Castor.Push = 8.5 -- studs/s^2 while blowing
Castor.Roll = 1.5 -- studs/s^2 lost to the castors
Castor.Drag = 0.12 -- and to the air, per second
Castor.Lift = 21 -- degrees per second the chair tips while he blows
Castor.Tip = 28

function Castor.new(s: any, x: number, limits: { number }, face: number?): any
	local self = setmetatable({
		s = s, x = x, v = 0, angle = 0, yaw = if face == 1 then math.pi else 0, face = face or -1, blowing = 0, puffs = 0, mode = "roll", t = 0, limits = limits, clock = 0,
		seat = { x = x, yaw = if face == 1 then math.pi else 0, angle = 0, hop = 0 },
	}, Castor)
	self.feet = Kit.Prop(s, "Castors", nil, CFrame.new(x, 0, Config.HipZ))
	self.blower = Kit.Prop(s, "Blower", nil, CFrame.new(x, 5, Kit.Z))
	self.hand = Vector3.new(x + (face or -1) * 2.6, 4.7, Kit.Z)
	self.air = {}
	for i = 1, 6 do
		local p = Instance.new("Part")
		p.Name = "Air"
		p.Shape = Enum.PartType.Ball
		p.Color = Color3.fromRGB(246, 250, 250)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = s.folder
		self.air[i] = p
	end
	return self
end

function Castor.Step(self: any, dt: number, input: Kit.Input)
	local s = self.s
	self.clock += dt
	local wantFace = if input.at.X > self.x + 0.5 then 1 elseif input.at.X < self.x - 0.5 then -1 else self.face
	self.blowing = 0
	if self.mode == "roll" then
		if wantFace ~= self.face and not input.down then
			self.face = wantFace
		end
		local goal = if self.face == 1 then math.pi else 0
		self.yaw = Kit.Near(self.yaw, goal, 9, dt)
		local settled = math.abs(self.yaw - goal) < 0.5
		if input.down then
			self.least = 0.22 -- a puff is never shorter than this
		end
		self.least = math.max(0, (self.least or 0) - dt)
		if self.least > 0 and settled then
			self.blowing = self.face
			self.v -= self.face * Castor.Push * dt
			self.angle -= self.face * Castor.Lift * dt
			if not self.wasBlowing then
				self.puffs += 1
				Kit.Huff(s)
				Kit.Tell(s, "puff")
			end
		else
			self.angle = Kit.Near(self.angle, 0, 7, dt)
		end
		self.wasBlowing = self.blowing ~= 0
		local a = math.abs(self.v)
		a = math.max(0, a - (Castor.Roll + Castor.Drag * a) * dt)
		self.v = math.sign(self.v) * a
		self.x += self.v * dt
		if self.x < self.limits[1] or self.x > self.limits[2] then
			self.x = math.clamp(self.x, self.limits[1], self.limits[2])
			if math.abs(self.v) > 1 then
				Kit.Tell(s, "bump", math.abs(self.v))
				s.attempt.spills += 1
			end
			if math.abs(self.v) > 7 then
				self.mode, self.t = "fall", 0
				self.fallDir = math.sign(self.v)
			end
			self.v *= -0.45
		end
		if math.abs(self.angle) > Castor.Tip then
			self.mode, self.t = "fall", 0
			self.fallDir = math.sign(self.angle)
		end
	elseif self.mode == "fall" then
		self.t += dt
		self.v = Kit.Near(self.v, 0, 5, dt)
		self.x = math.clamp(self.x + self.v * dt, self.limits[1], self.limits[2])
		self.angle = self.fallDir * math.min(84, math.abs(self.angle) + 240 * self.t * dt + 60 * dt)
		if math.abs(self.angle) >= 84 then
			self.mode, self.t = "down", Config.ShimmyDown
			s.attempt.falls += 1
			s.attempt.spills += 1
			Kit.Tell(s, "fell")
		end
	else
		self.t -= dt
		self.v = 0
		if self.t <= 0 then
			self.mode, self.angle = "roll", 0
			Kit.Tell(s, "up")
		end
	end
	self:Draw()
end

function Castor.Draw(self: any, leaving: boolean?)
	local s = self.s
	local facing = if self.yaw > math.pi / 2 then 1 else -1
	local d = Vector3.new(facing, -0.12, 0).Unit
	self.seat.x, self.seat.yaw, self.seat.angle = self.x, self.yaw, math.rad(self.angle)
	local tip = Kit.Tip(self.x, math.rad(self.angle))
	self.feet:PivotTo(tip * CFrame.new(self.x, 0, Config.HipZ) * CFrame.Angles(0, self.yaw, 0))
	local at = self.hand
	self.hand = Vector3.new(self.x - math.cos(self.yaw) * 2.6, 4.7, Kit.Z) -- it swings round with the chair
	local hand = tip * (Kit.Hand(s) + Vector3.new(self.hand.X - (self.wasHand or at.X), 0, 0)) -- where it will be this frame
	self.wasHand = self.hand.X
	d = tip:VectorToWorldSpace(d)
	if self.blowing ~= 0 then
		hand += Vector3.new(0, math.sin(self.clock * 70) * 0.03, 0)
	end
	if not leaving then
		self.blower:PivotTo(Kit.Held(hand, d))
	end
	for i, p in self.air do
		local k = (self.clock * 1.8 + i / #self.air) % 1
		p.Transparency = if self.blowing ~= 0 then 0.45 + 0.55 * k else 1
		p.Size = Vector3.one * (0.3 + 0.9 * k)
		p.CFrame = CFrame.new(hand + d * (2.3 + 5 * k) + Vector3.new(0, math.sin(i * 2.4 + k * 5) * 0.35 * k, 0))
	end
end

-- The scene is over: he rolls to a stop at home, facing the room.
function Castor.Leave(self: any, dt: number)
	self.blowing, self.mode, self.v = 0, "roll", 0
	self.x = Kit.Near(self.x, Config.HipX, 2.4, dt)
	if math.abs(self.x - Config.HipX) < 0.02 then
		self.x = Config.HipX
	end
	self.yaw = Kit.Near(self.yaw, 0, 4, dt)
	if self.yaw < 0.01 then
		self.yaw = 0
	end
	self.face = if self.yaw > math.pi / 2 then 1 else -1
	self.angle = Kit.Near(self.angle, 0, 7, dt)
	self:Draw(true)
end

return Castor
