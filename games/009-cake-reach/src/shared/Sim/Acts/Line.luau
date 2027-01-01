--!strict
--[[
	Acts/Line: the fishing line (scenes 3 and 9). Pull back and let go to cast; a hook that passes through a ring holds it.
	Then hold to reel and ease off before the line strains too far.
	opts = { targets: { Target }, decoys: { { x, y, r } }?, gusts: boolean?, drapes: boolean? }
	Target = { kind = "cord", x, y, r, drape = 1|2 }                      a ring on a cord: reeling pulls it down
	       | { kind = "hamper", x, y, r, swing, period }                  a basket swinging along the washing line
	Act: mode "aim" | "fly" | "reel" | "back"; n (the target's number); tension, progress 0..1; gust "calm" | "warn" | "blow"
]]
local Kit = require(script.Parent.Kit)
local Slingshot = require(script.Parent.Slingshot)

local Line = {}
Line.__index = Line

Line.Power = 8.6 -- studs/s per stud pulled back
Line.Gravity = 46
Line.Reel = 0.27 -- of the way, per second held
Line.Strain = 0.5 -- of the line, per second held
Line.GustStrain = 1.25
Line.Ease = 0.85
Line.RodLen = 3.4

local REST = Vector3.new(5.4, 4.4, Kit.Z) -- where he holds the rod

function Line.new(s: any, o: any): any
	local self = setmetatable({
		s = s, o = o, mode = "aim", n = 1, t = 0, clock = 0, tension = 0, progress = 0, misses = 0, done = false,
		hand = REST, light = if o.drapes then 0.15 else 1, gust = "calm",
		sling = Slingshot.new(s, { power = Line.Power, gravity = Line.Gravity }),
		from = REST, v = Vector3.zero, hook = REST, tip = REST, caught = REST, rings = {}, cords = {}, drapes = {},
	}, Line)
	self.rod = Kit.Prop(s, "Rod", nil, CFrame.new(REST))
	self.hookProp = Kit.Prop(s, "Hook", nil, CFrame.new(REST))
	self.line = Kit.Cord(s, Color3.fromRGB(250, 246, 236), 0.05)
	for i, t in o.targets do
		self.rings[i] = Kit.Prop(s, if t.kind == "hamper" then "Hamper" else "PullRing", nil, CFrame.new(t.x, t.y, Kit.Z))
		self.cords[i] = Kit.Cord(s, if t.kind == "hamper" then Color3.fromRGB(226, 214, 190) else Color3.fromRGB(196, 150, 60), 0.08)
	end
	if o.drapes then
		for i, x in { -4.45, -1.55 } do
			self.drapes[i] = { model = Kit.Prop(s, "Drape", nil, CFrame.new(x, 9.55, -4.42)), open = 0, x = x, side = if i == 1 then -1 else 1 }
		end
		self:Hang()
	end
	return self
end

-- where target i is now (on the plane)
function Line.Where(self: any, i: number): Vector3
	local t = self.o.targets[i]
	if self.mode == "reel" and i == self.n then
		if t.kind == "hamper" then
			return self.caught:Lerp(Vector3.new(3.4, 5.4, Kit.Z), self.progress)
		end
		return Vector3.new(t.x, t.y - 1.6 * self.progress, Kit.Z)
	end
	if t.kind == "hamper" then
		if i > self.n then
			return Vector3.new(-14, t.y, Kit.Z) -- waiting outside
		end
		-- the first one blows in from outside
		local come = if i == 1 then 12 * (1 - Kit.Ease(self.clock / 2.2)) else 0
		return Vector3.new(t.x - come + math.sin(self.clock * 2 * math.pi / t.period) * t.swing, t.y + 0.25 * math.sin(self.clock * 3), Kit.Z)
	end
	return Vector3.new(t.x + math.sin(self.clock * 1.3 + i) * 0.12, t.y, Kit.Z)
end

-- the curtains: squashed toward their own side as they open
function Line.Hang(self: any)
	for _, d in self.drapes do
		local w = 1 - 0.72 * d.open
		for _, p in d.model:GetDescendants() do
			if p:IsA("BasePart") then
				if not p:GetAttribute("X0") then
					p:SetAttribute("X0", p.Position.X - d.x)
					p:SetAttribute("W0", p.Size)
				end
				local x0 = p:GetAttribute("X0") :: number
				local out = d.side * 1.5
				p.CFrame = p.CFrame - Vector3.new(p.Position.X, 0, 0) + Vector3.new(d.x + out + (x0 - out) * w + d.side * 0.35 * d.open, 0, 0)
			end
		end
	end
end

function Line.StepGust(self: any)
	if not self.o.gusts then
		return
	end
	local p = self.clock % 5
	local was = self.gust
	self.gust = if p > 3.7 then "blow" elseif p > 2.9 then "warn" else "calm"
	self.s.gust = self.gust -- the curtains and the wisps (Show/Weather)
	if was ~= self.gust then
		if self.gust == "blow" then
			self.s.attempt.gusts += 1
		end
		self.s.onEvent("gust", self.gust)
	end
end

function Line.Miss(self: any, why: string)
	self.mode = "back"
	self.t = 0.45
	self.misses += 1
	Kit.Tell(self.s, "miss", why)
end

function Line.Step(self: any, dt: number, input: Kit.Input)
	local s = self.s
	self.clock += dt
	self.lift = 7 * (1 - Kit.Ease(self.clock / 1.1)) -- it all comes down on its cords as the scene begins
	self:StepGust()
	local target = self.o.targets[self.n]
	local aimDir = Vector3.new(-0.86, 0.5, 0)
	if self.mode == "aim" then
		local v = self.sling:Aim(input, self.tip)
		if self.sling.aiming and self.sling.pull.Magnitude > 0.2 then
			aimDir = self.sling.pull.Unit
			self.hand = REST - self.sling.pull * 0.45
		else
			self.hand = REST
		end
		if v then
			self.mode = "fly"
			self.t = 0
			self.from, self.v = self.tip, v
			self.hook = self.tip
			Kit.Huff(s)
			Kit.Tell(s, "cast", v.Magnitude)
		end
	elseif self.mode == "fly" then
		self.hand = REST + Vector3.new(-0.9, 0.2, 0)
		local steps = math.max(1, math.ceil(dt * 120))
		for _ = 1, steps do
			self.t += dt / steps
			self.hook = Slingshot.At(self.from, self.v, Line.Gravity, self.t)
			local at = self:Where(self.n)
			if (self.hook - at).Magnitude <= target.r then
				self.mode = "reel"
				self.caught = at
				self.tension = 0.2
				self.progress = math.max(0, self.progress)
				Kit.Tell(s, "hooked", self.n)
				break
			end
			local decoy = false
			for _, d in self.o.decoys or {} do
				decoy = decoy or (self.hook - Vector3.new(d.x, d.y, Kit.Z)).Magnitude < d.r
			end
			if decoy or self.hook.Y < 0.3 or self.hook.X < -9.6 or self.hook.X > 12 or self.hook.Y > 11.2 then
				self:Miss(if decoy then "decoy" else "floor")
				break
			end
		end
	elseif self.mode == "reel" then
		self.hand = REST + Vector3.new(0.5 * self.tension, 0.5 * self.tension, 0)
		if self.tension > 0.7 then
			self.hand += Vector3.new(math.sin(self.clock * 50) * 0.08, 0, 0)
		end
		if input.down then
			local rate = if self.gust == "blow" then Line.GustStrain else Line.Strain
			self.tension += rate * dt
			self.progress += Line.Reel * dt * (if self.gust == "blow" then 0.3 else 1)
			if input.pressed then
				Kit.Huff(s)
			end
		else
			self.tension = math.max(0, self.tension - Line.Ease * dt)
			self.progress = math.max(0, self.progress - 0.04 * dt)
		end
		if self.tension >= 1 then
			s.attempt.spills += 1
			self.progress *= 0.5
			self:Miss("snap")
		elseif self.progress >= 1 then
			Kit.Tell(s, "reeled", self.n)
			if self.drapes[target.drape or 0] then
				self.drapes[target.drape].open = 1
				self:Hang()
			end
			self.progress = 0
			self.mode = "back"
			self.t = 0.6
			if self.n >= #self.o.targets then
				self.mode = "over"
				self.done = true
				s.attempt.lazy = self.misses == 0
			else
				self.n += 1
			end
		end
		aimDir = (self:Where(math.min(self.n, #self.o.targets)) - self.tip).Unit
	elseif self.mode == "back" then
		self.t -= dt
		self.hand = REST
		self.hook = self.hook:Lerp(self.tip, 1 - math.exp(-9 * dt))
		if self.t <= 0 then
			self.mode = "aim"
			self.sling:Hide()
		end
	end
	-- the picture
	if self.o.drapes then
		local open = 0
		for i, d in self.drapes do
			if i == (target.drape or 0) and self.mode == "reel" then
				d.open = math.max(d.open, self.progress)
			end
			open += d.open
		end
		self:Hang()
		self.light = Kit.Near(self.light, 0.15 + 0.85 * open / #self.drapes, 4, dt)
	end
	local hand = Kit.Hand(s)
	self.dir = (self.dir or aimDir):Lerp(aimDir, 1 - math.exp(-14 * dt))
	local dir = if self.dir.Magnitude > 0.1 then self.dir.Unit else aimDir
	self.rod:PivotTo(Kit.Held(hand, dir))
	self.tip = Vector3.new(hand.X, hand.Y, Kit.Z) + dir * Line.RodLen
	if self.mode == "aim" or self.mode == "over" then
		self.hook = self.tip - Vector3.new(0, 0.7 + 0.1 * math.sin(self.clock * 3), 0)
	elseif self.mode == "reel" then
		self.hook = self:Where(self.n) + Vector3.new(0, 0.4, 0)
	end
	self.hookProp:PivotTo(CFrame.new(self.hook))
	Kit.Stretch(self.line, self.tip, self.hook)
	self.line.Color = Color3.fromRGB(250, 246, 236):Lerp(Color3.fromRGB(214, 60, 44), if self.mode == "reel" then self.tension else 0)
	self:Hanging()
end

function Line.Hanging(self: any)
	local up = Vector3.new(0, self.lift or 0, 0)
	for i, m in self.rings do
		local at = self:Where(i)
		local t = self.o.targets[i]
		if t.kind == "hamper" and (i < self.n or self.mode == "over") then
			at = Vector3.new(2.6 - 2.1 * i, 1.4, Kit.Z - 1.5) -- on the floor by his feet
		end
		if t.kind == "hamper" then
			if not self.left then
				m:PivotTo(CFrame.new(at))
			end
			Kit.Stretch(self.cords[i], Vector3.new(-9.8, t.y + 0.25, Kit.Z) + up, Vector3.new(12.5, t.y + 0.75, Kit.Z) + up)
		else
			m:PivotTo(CFrame.new(at + up))
			Kit.Stretch(self.cords[i], at + up + Vector3.new(0, 0.5, 0), Vector3.new(t.x, 11.4, Kit.Z) + up)
		end
	end
end

function Line.Leave(self: any, k: number)
	self.left = true
	self.lift = 7 * Kit.Ease(k)
	self:Hanging()
	self.line.Transparency = 1
	for _, d in self.drapes do
		for _, p in d.model:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "Root" then
				p.Transparency = math.max(p.Transparency, k) -- the room's own curtains are behind them
			end
		end
	end
end

return Line
