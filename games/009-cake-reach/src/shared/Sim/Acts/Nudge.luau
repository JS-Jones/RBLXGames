--!strict
--[[
	Acts/Nudge: Yuzu's nap (scene 11). Blow her beanbag onto the mat without waking her; every puff rolls him back too.
	opts = { from, at, mat, slack }
	Act: castor, x / v (the beanbag), wake 0..1, still
]]
local Kit = require(script.Parent.Kit)
local Castor = require(script.Parent.Castor)

local Nudge = {}
Nudge.__index = Nudge

Nudge.Push = 13
Nudge.Reach = 12
Nudge.Roll = 3.2
Nudge.Wake = 2.1 -- per second of air, close up
Nudge.Calm = 0.3

function Nudge.new(s: any, o: any): any
	local c = Castor.new(s, o.from, { -1, 15 })
	local self = setmetatable({ s = s, o = o, castor = c, seat = c.seat, hand = c.hand, x = o.at, v = 0, wake = 0, still = 0, clock = 0, back = 0, woke = 0, done = false }, Nudge)
	Kit.Prop(s, "Mat", nil, CFrame.new(o.mat, 0.05, Kit.Z))
	self.bag = Kit.Prop(s, "Beanbag", nil, CFrame.new(o.at, 0, Kit.Z))
	self.belly = self.bag:FindFirstChild("Belly", true)
	self.bellySize = if self.belly then self.belly.Size else Vector3.one
	return self
end

function Nudge.Rouse(self: any, why: string)
	self.back = 1.6
	self.woke += 1
	self.wake = 0
	self.v = 0
	self.s.attempt.spills += 1
	Kit.Tell(self.s, "woke", why)
end

function Nudge.Step(self: any, dt: number, input: Kit.Input)
	local c, o = self.castor, self.o
	self.clock += dt
	c:Step(dt, input)
	self.hand = c.hand
	if self.back > 0 then
		-- "Mm?" She wriggles back to where she was, and is asleep again at once
		self.back -= dt
		self.x = Kit.Near(self.x, o.at, 2.5, dt)
	elseif not self.done then
		local dist = c.x - self.x
		local near = math.clamp(1 - (dist - 4) / (Nudge.Reach - 4), 0, 1)
		if c.blowing == -1 then
			self.v -= Nudge.Push * near * dt
			self.wake += Nudge.Wake * near * dt
		else
			self.wake = math.max(0, self.wake - Nudge.Calm * dt)
		end
		self.v = math.sign(self.v) * math.max(0, math.abs(self.v) - Nudge.Roll * dt)
		self.x += self.v * dt
		if c.x - self.x < 4.6 then -- his feet
			c.x = self.x + 4.6
			c.v = math.max(c.v, 0)
		end
		if self.x < -8 or self.x < o.mat - o.slack and math.abs(self.v) < 0.05 then
			self:Rouse("past") -- bare floorboards: she wriggles back to where it was warm
		elseif self.wake >= 1 then
			self:Rouse("air")
		end
		if math.abs(self.x - o.mat) < o.slack and math.abs(self.v) < 0.2 then
			self.still += dt
			if self.still > 0.7 then
				self.done = true
				self.s.attempt.lazy = self.woke == 0 and c.puffs <= 4
				Kit.Tell(self.s, "tucked")
			end
		else
			self.still = 0
		end
	end
	local wob = if self.back > 0 then math.sin(self.clock * 22) * 0.06 else math.clamp(-self.v * 0.02, -0.12, 0.12)
	self.bag:PivotTo(CFrame.new(self.x, 0, Kit.Z) * CFrame.Angles(0, 0, wob))
	if self.belly then
		self.belly.Size = self.bellySize * (1 + 0.05 * math.sin(self.clock * 2.2))
	end
end

function Nudge.Leave(self: any, _k: number, dt: number)
	self.castor:Leave(dt)
end

return Nudge
