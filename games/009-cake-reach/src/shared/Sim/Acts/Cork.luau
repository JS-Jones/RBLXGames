--!strict
--[[
	Acts/Cork: lights down (scene 14). Pull back the fizzy bottle and pop corks at the switches. Corks bounce. The cat strolls
	about in the way. The last switch is behind a row of books: knock the first one over hard enough.
	opts = { switches: { { x, y, r } }, books: { x: number, n: number, gap: number }, cat: { x0, x1 } }
	Act: n (switch), cork { p, v, bounces }?, fall (the falling book), light 0..1
]]
local Kit = require(script.Parent.Kit)
local Slingshot = require(script.Parent.Slingshot)
local Shared = script.Parent.Parent.Parent

local Cork = {}
Cork.__index = Cork

Cork.Power = 8.4
Cork.Gravity = 44
Cork.Bounce = 0.62
Cork.Books = 6.5 -- studs/s needed to topple a book

local REST = Vector3.new(4.6, 5, Kit.Z)

function Cork.new(s: any, o: any): any
	local self = setmetatable({
		s = s, o = o, n = 1, cork = nil, fall = 0, fallT = 0, light = 1, clock = 0, done = false, shots = 0, hand = REST, tip = REST,
		sling = Slingshot.new(s, { power = Cork.Power, gravity = Cork.Gravity }), switches = {}, books = {}, catX = o.cat.x0, catDir = 1,
	}, Cork)
	for i, w in o.switches do
		self.switches[i] = Kit.Prop(s, "Switch", nil, CFrame.new(w.x, w.y, Kit.Z))
	end
	for i = 1, o.books.n do
		self.books[i] = Kit.Prop(s, "Domino", (i - 1) % 5 + 1, CFrame.new(o.books.x - (i - 1) * o.books.gap, 0, Kit.Z))
	end
	self.bottle = Kit.Prop(s, "Bottle", nil, CFrame.new(REST))
	self.corkProp = Kit.Prop(s, "Cork", nil, CFrame.new(REST))
	self.catProp = Kit.Prop(s, "Biscuit", nil, CFrame.new(self.catX, 0, Kit.Z + 0.9))
	return self
end

function Cork.Hit(self: any)
	local i = self.n
	local lever = self.switches[i]:FindFirstChild("Lever", true)
	if lever and lever:IsA("BasePart") then
		lever.CFrame *= CFrame.Angles(math.rad(50), 0, 0)
	end
	self.n += 1
	Kit.Tell(self.s, "switch", i)
	if self.n > #self.o.switches then
		self.done = true
		self.s.attempt.lazy = self.shots <= #self.o.switches
	end
end

function Cork.Step(self: any, dt: number, input: Kit.Input)
	local s, o = self.s, self.o
	self.clock += dt
	local last = self.n == #o.switches -- the one behind the books
	local dir = Vector3.new(-0.9, 0.42, 0).Unit
	if not self.cork and not self.done and self.fall == 0 then
		local v = self.sling:Aim(input, self.tip)
		if self.sling.aiming and self.sling.pull.Magnitude > 0.2 then
			dir = self.sling.pull.Unit
			self.hand = REST - self.sling.pull * 0.3
		else
			self.hand = REST
		end
		if v then
			self.cork = { p = self.tip, v = v, bounces = 0 }
			self.shots += 1
			Kit.Huff(s)
			Kit.Tell(s, "pop")
			self.hand = REST - v.Unit * 0.9
		end
	end
	-- the cat, out for a stroll along the floor
	self.catX += self.catDir * 1.7 * dt
	if self.catX > o.cat.x1 then
		self.catDir = -1
	elseif self.catX < o.cat.x0 then
		self.catDir = 1
	end
	local c = self.cork
	if c then
		local steps = math.max(1, math.ceil(dt * 180))
		for _ = 1, steps do
			local h = dt / steps
			c.v -= Vector3.new(0, Cork.Gravity * h, 0)
			c.p += c.v * h
			local hit = false
			if c.p.X < -9.7 or c.p.X > 13 then
				c.p = Vector3.new(math.clamp(c.p.X, -9.7, 13), c.p.Y, Kit.Z)
				c.v = Vector3.new(-c.v.X * Cork.Bounce, c.v.Y, 0)
				hit = true
			end
			if c.p.Y > 11.2 or c.p.Y < 0.18 then
				c.p = Vector3.new(c.p.X, math.clamp(c.p.Y, 0.18, 11.2), Kit.Z)
				c.v = Vector3.new(c.v.X * 0.8, -c.v.Y * Cork.Bounce, 0)
				hit = true
			end
			if math.abs(c.p.X - self.catX) < 1 and c.p.Y < 1.3 and not c.cat then
				c.cat = true
				c.v = Vector3.new(-c.v.X * 0.5, math.abs(c.v.Y) * 0.5 + 6, 0)
				Kit.Tell(s, "catbonk")
			end
			if hit then
				c.bounces += 1
				Kit.Tell(s, "bounce")
			end
			local w = o.switches[self.n]
			if w and not last and (c.p - Vector3.new(w.x, w.y, Kit.Z)).Magnitude < w.r then
				self:Hit()
				self.cork = nil
				break
			end
			local b = o.books
			if last and self.fall == 0 and c.v.X < 0 and math.abs(c.p.X - b.x - 0.1) < 0.3 and c.p.Y > 0.7 and c.p.Y < 2 then
				if -c.v.X > Cork.Books then
					self.fall = 1
					self.fallT = 0
					self.cork = nil
					Kit.Tell(s, "topple", 1)
					break
				end
				c.v = Vector3.new(-c.v.X * 0.4, c.v.Y, 0)
			end
			if c.bounces >= 5 or c.p.Y < 0.3 and c.v.Magnitude < 7 then
				self.cork = nil
				Kit.Tell(s, "miss", "cork")
				break
			end
		end
	end
	-- the books go down one after another, the last one onto the switch
	if self.fall > 0 and self.fall <= #self.books then
		self.fallT += dt
		for i = 1, self.fall do
			local t = math.clamp((self.fallT + (self.fall - i) * 0.16) / 0.34, 0, 1)
			local lean = if i == #self.books then 84 else 62
			self.books[i]:PivotTo(CFrame.new(o.books.x - (i - 1) * o.books.gap - 0.4, 0, Kit.Z) * CFrame.Angles(0, 0, math.rad(lean) * t * t) * CFrame.new(0.4, 0, 0))
		end
		if self.fallT > 0.16 then
			self.fallT -= 0.16
			self.fall += 1
			if self.fall > #self.books then
				if not self.done then
					self:Hit()
				end
			else
				Kit.Tell(s, "topple", self.fall)
			end
		end
	end
	self.light = Kit.Near(self.light, 1 - 0.27 * (self.n - 1), 5, dt)
	local hand = Kit.Hand(s)
	self.dir = (self.dir or dir):Lerp(dir, 1 - math.exp(-16 * dt))
	local d = if self.dir.Magnitude > 0.1 then self.dir.Unit else dir
	self.bottle:PivotTo(Kit.Held(hand, d))
	self.tip = Vector3.new(hand.X, hand.Y, Kit.Z) + d * 1.1
	self.corkProp:PivotTo(if self.cork then CFrame.new(self.cork.p) * CFrame.Angles(0, 0, self.clock * 20) else CFrame.new(self.tip))
	self.catProp:PivotTo(CFrame.new(self.catX, 0, Kit.Z + 0.9))
	local mod = Shared.Models:FindFirstChild("DayProps")
	if mod then
		(require(mod) :: any).PoseCat(self.catProp, "run", self.clock * 0.35, self.catDir)
	end
end

return Cork
