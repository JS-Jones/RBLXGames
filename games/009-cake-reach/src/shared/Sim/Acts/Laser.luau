--!strict
--[[
	Acts/Laser: Biscuit and the red dot (scenes 5 and 13). The cat does the work: he runs after the dot and shoves along
	whatever is in his way, overshoots, leaps when the dot is high (that's how to get behind things), and naps when it
	rests. He can only shove one thing at a time: if it meets another he is stuck, so the order matters. Things shoved past opts.goalX are in.
	opts = { toys: { { kind, variant, x, half, drag, heavy } }, goalX, box: boolean?, nap: number, sofa: { x0, x1 }?,
	         tempt: number? (index of the toy the cat can't resist), photo: Vector3? }
	Act: cat { x, v, y, vy, dir, state }, toys[i] { x, v, done }, count
]]
local Kit = require(script.Parent.Kit)
local Shared = script.Parent.Parent.Parent

local Laser = {}
Laser.__index = Laser

Laser.Run = 11
Laser.Accel = 30
Laser.Brake = 17 -- less than Accel: he overshoots
Laser.Half = 1.0
Laser.High = 2.4 -- a dot above this makes him leap
Laser.Gravity = 70
Laser.Wall = -9.2

local PEN = Vector3.new(4.3, 5.2, Kit.Z)

function Laser.new(s: any, o: any): any
	local toys = {}
	for i, t in o.toys do
		toys[i] = {
			x = t.x, v = 0, half = t.half, drag = t.drag, heavy = t.heavy or 0, done = false, doneT = 0, round = t.round, spin = 0,
			model = Kit.Prop(s, t.kind, t.variant, CFrame.new(t.x, 0, Kit.Z)),
		}
	end
	local self = setmetatable({
		s = s, o = o, toys = toys, count = 0, done = false, hand = PEN, clock = 0, still = 0, travel = 0, woken = 0, tempted = 0, stared = false,
		at = Vector3.new(0, 1, Kit.Z), dot = Vector3.new(0, 1, Kit.Z), need = 0,
		cat = { x = o.catX or 0.5, v = 0, y = 0, vy = 0, dir = -1, state = "sit", t = 0, stun = 0 },
	}, Laser)
	for i in o.toys do
		if i ~= o.tempt then
			self.need += 1
		end
	end
	if o.box then
		self.box = Kit.Prop(s, "ToyBox", nil, CFrame.new(o.goalX + 1.5, 0, Kit.Z - 0.2))
	else
		self.box = Kit.Prop(s, "Mat", nil, CFrame.new(o.goalX + 1.2, 0.08, Kit.Z))
	end
	if o.sofa then
		Kit.Prop(s, "Sofa", nil, CFrame.new((o.sofa.x0 + o.sofa.x1) / 2, 0, Kit.Z - 1.2))
	end
	if o.photo then
		-- (the photograph itself is always there: Sim/Stage)
		self.photoAt = Kit.OnPlane(o.photo + Vector3.new(0, 0.4, 0))
	end
	self.catProp = Kit.Prop(s, "Biscuit", nil, CFrame.new(self.cat.x, 0, Kit.Z))
	self.pen = Kit.Prop(s, "LaserPen", nil, CFrame.new(PEN))
	self.dotProp = Kit.Prop(s, "LaserDot", nil, CFrame.new(self.dot))
	self.beam = Kit.Cord(s, Color3.fromRGB(255, 70, 60), 0.04)
	self.beam.Material = Enum.Material.Neon
	self.beam.Transparency = 0.65
	return self
end

function Laser.UnderSofa(self: any, x: number): boolean
	local f = self.o.sofa
	return f ~= nil and x > f.x0 - 0.6 and x < f.x1 + 0.6
end

-- move a toy by d, as far as the next one; returns how far it really went
function Laser.Shove(self: any, i: number, d: number): number
	local t = self.toys[i]
	local want = math.max(t.x + d, math.min(t.x, Laser.Wall + 1.6 + t.half)) -- always room for him behind it
	for j, u in self.toys do
		if j ~= i and not u.done and j ~= self.o.tempt and i ~= self.o.tempt then -- the wool rolls about in front of it all
			local gap = t.half + u.half
			if d > 0 and u.x > t.x and want + gap > u.x then
				want = math.max(t.x, u.x - gap)
				self.met = self.clock
			elseif d < 0 and u.x < t.x and want - gap < u.x then
				want = math.min(t.x, u.x + gap)
				self.met = self.clock
			end
		end
	end
	local moved = want - t.x
	t.x = want
	return moved
end

function Laser.StepToys(self: any, dt: number)
	for i, t in self.toys do
		if t.done then
			t.doneT += dt
			continue
		end
		if t.v ~= 0 then
			local moved = self:Shove(i, t.v * dt)
			if math.abs(moved) < math.abs(t.v * dt) * 0.5 then
				t.v = if t.round then -t.v * 0.5 else 0 -- a ball comes back off the wall
			end
			t.v = math.sign(t.v) * math.max(0, math.abs(t.v) - t.drag * dt)
		end
		if t.x > self.o.goalX then
			if i == self.o.tempt then
				t.x, t.v = self.o.goalX, -math.abs(t.v) * 0.6 -- the wool doesn't count: it rolls back out
			else
				t.done = true
				self.count += 1
				Kit.Tell(self.s, "toyin", self.count)
				if self.count >= self.need then
					self.done = true
					self.s.attempt.lazy = self.naps == nil and self.travel < self.o.lazy
				end
			end
		end
	end
end

function Laser.StepCat(self: any, dt: number)
	local c = self.cat
	local s = self.s
	c.t += dt
	if c.stun > 0 then
		c.stun -= dt
		c.v = Kit.Near(c.v, 0, 8, dt)
		c.state = "sit"
		return
	end
	if c.state == "nap" then
		if self.woken > 5 then
			c.state = "sit"
			self.still = 0
			Kit.Tell(s, "catwake")
		end
		c.v = 0
		return
	end
	if c.state == "stare" then
		if c.t > 3.2 then
			c.state = "sit"
		end
		c.v = 0
		return
	end
	if c.y > 0 or c.vy > 0 then
		c.vy -= Laser.Gravity * dt
		c.y += c.vy * dt
		c.x = math.clamp(c.x + c.v * dt, Laser.Wall + Laser.Half, self.o.goalX - 0.2)
		c.state = "leap"
		if c.y <= 0 then
			c.y, c.vy = 0, 0
			c.v *= 0.35
			c.state = "sit"
			c.t = 0
			if self:UnderSofa(c.x) then
				-- on top of the sofa: he slides off the side he was going to, or back if that's too far
				local f = self.o.sofa
				local side = if c.x < (f.x0 + f.x1) / 2 then -1 else 1
				c.v, c.vy, c.dir = side * 9, 16, side
				c.y = 0.01
				return
			end
			Kit.Tell(s, "pounce")
			-- landing on a toy squirts it out sideways
			for i, t in self.toys do
				if not t.done and math.abs(t.x - c.x) < t.half + 0.5 then
					local side = if t.x >= c.x then 1 else -1
					self:Shove(i, side * (t.half + Laser.Half - math.abs(t.x - c.x)))
				end
			end
		end
		return
	end
	-- the photograph: he won't chase the dot onto that. He sits and looks at it
	if self.photoAt and not self.stared and (self.dot - self.photoAt).Magnitude < 0.9 then
		self.stared = true
		c.state = "stare"
		c.t = 0
		c.dir = if self.photoAt.X > c.x then 1 else -1
		Kit.Tell(s, "stare")
		return
	end
	local aim = self.dot
	if self.tempted > 0 then
		self.tempted -= dt
		local w = self.toys[self.o.tempt]
		aim = Vector3.new(w.x, 0.5, Kit.Z)
	end
	local dx = aim.X - c.x
	if aim.Y > Laser.High and c.t > 0.35 then
		if self:UnderSofa(c.x) then
			c.stun = 0.7
			c.t = 0
			s.attempt.spills += 1
			Kit.Tell(s, "catbonk")
			return
		end
		local h = math.clamp(aim.Y - 0.6, 2, 4.6)
		c.vy = math.sqrt(2 * Laser.Gravity * h)
		c.v = math.clamp(dx / (2 * c.vy / Laser.Gravity), -13, 13)
		c.dir = if dx >= 0 then 1 else -1
		c.state = "leap"
		c.t = 0
		Kit.Tell(s, "leap")
		return
	end
	if aim.Y <= Laser.High and math.abs(dx) > 0.35 then
		local a = if math.sign(c.v) == math.sign(dx) or c.v == 0 then Laser.Accel else Laser.Brake
		c.v = math.clamp(c.v + math.sign(dx) * a * dt, -Laser.Run, Laser.Run)
		c.dir = if c.v >= 0 then 1 else -1
		c.state = "run"
	else
		c.v = math.sign(c.v) * math.max(0, math.abs(c.v) - Laser.Brake * dt)
		c.state = if math.abs(c.v) > 1 then "run" else "sit"
	end
	local d = c.v * dt
	-- shoving: whatever his front meets goes along, heavy things slow him
	for i, t in self.toys do
		if t.done or d == 0 then
			continue
		end
		local front = c.x + math.sign(d) * Laser.Half
		local face = t.x - math.sign(d) * t.half
		if (t.x - c.x) * math.sign(d) > 0 and (front + d - face) * math.sign(d) > 0 then
			c.v *= math.exp(-t.heavy * dt)
			d = c.v * dt
			local moved = self:Shove(i, d)
			t.v = c.v
			d = moved
			if math.abs(moved) < 1e-4 then
				c.v = 0
				if self.met == self.clock and self.clock > (self.stuckAt or 0) then
					self.stuckAt = self.clock + 2
					Kit.Tell(s, "stuck") -- it's against the next one: he looks round for help
				end
			end
		end
	end
	c.x = math.clamp(c.x + d, Laser.Wall + Laser.Half, self.o.goalX - 0.2)
end

function Laser.Step(self: any, dt: number, input: Kit.Input)
	local s = self.s
	self.clock += dt
	local at = Vector3.new(math.clamp(input.at.X, -9.4, 6), math.clamp(input.at.Y, 0.2, 9.5), Kit.Z)
	local moved = (at - self.dot).Magnitude
	self.dot = at
	self.travel += moved
	self.huff = (self.huff or 0) + moved
	if self.huff > 20 then
		self.huff -= 20
		Kit.Huff(s)
	end
	self.still = if moved > 2 * dt then 0 else self.still + dt
	self.woken = if self.cat.state == "nap" then self.woken + moved else 0
	local c = self.cat
	if self.still > self.o.nap and c.y == 0 and c.state ~= "nap" and c.state ~= "stare" and not self.done then
		c.state = "nap"
		c.v = 0
		self.naps = (self.naps or 0) + 1
		Kit.Tell(s, "nap")
	end
	local w = self.o.tempt and self.toys[self.o.tempt]
	if w and self.tempted <= 0 and math.abs(w.v) > 1.5 and math.abs(w.x - c.x) < 5 and self.clock > (self.temptAt or 0) then
		self.tempted = 1.3
		self.temptAt = self.clock + 5
		Kit.Tell(s, "tempted")
	end
	if not self.done then
		self:StepCat(dt)
	else
		c.v, c.state = 0, "sit"
	end
	self:StepToys(dt)
	-- the picture
	for i, t in self.toys do
		t.spin -= t.v * dt / math.max(t.half, 0.2)
		local cf = CFrame.new(t.x, 0, Kit.Z)
		if t.round then
			cf = CFrame.new(t.x, t.half, Kit.Z + (if i == self.o.tempt then 0.9 else 0)) * CFrame.Angles(0, 0, t.spin) * CFrame.new(0, -t.half, 0)
		end
		if t.done then
			local k = math.clamp(t.doneT / 0.45, 0, 1)
			local to = if self.o.box then Vector3.new(self.o.goalX + 1.1 + (i % 3) * 0.5, 0.7, Kit.Z - 0.3) else Vector3.new(self.o.goalX + 0.6 + (i % 2) * 1.2, 0.15, Kit.Z)
			cf = CFrame.new(Vector3.new(self.o.goalX, 0, Kit.Z):Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 1.6, 0))
		end
		t.model:PivotTo(cf)
	end
	self.catProp:PivotTo(CFrame.new(c.x, c.y, Kit.Z))
	local mod = Shared.Models:FindFirstChild("DayProps")
	if mod then
		(require(mod) :: any).PoseCat(self.catProp, c.state, self.clock, c.dir)
	end
	local hand = Kit.Hand(s)
	local dir = self.dot - hand
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(-1, 0, 0)
	self.hand = PEN + dir * 0.5
	self.pen:PivotTo(Kit.Held(hand, dir))
	self.dotProp:PivotTo(CFrame.new(self.dot))
	Kit.Stretch(self.beam, hand + dir * 0.9, self.dot)
end

function Laser.Leave(self: any, _k: number)
	self.beam.Transparency = 1
end

return Laser
