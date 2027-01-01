--!strict
--[[
	Acts/Ride: full blast (scene 7). Roll the chair to a stop inside each chalk circle in turn.
	opts = { from, stops: { number }, slack, hold, left, right }
	Act: castor (Acts/Castor), n, still
]]
local Kit = require(script.Parent.Kit)
local Castor = require(script.Parent.Castor)

local Ride = {}
Ride.__index = Ride

function Ride.new(s: any, o: any): any
	local c = Castor.new(s, o.from, { o.left, o.right })
	local self = setmetatable({ s = s, o = o, castor = c, seat = c.seat, hand = c.hand, n = 1, still = 0, done = false, rings = {}, puffsAt = 0, lazy = true }, Ride)
	for i, x in o.stops do
		self.rings[i] = Kit.Prop(s, "Chalk", nil, CFrame.new(x, 0.03, -1.1))
	end
	Kit.Prop(s, "Scuttle", nil, CFrame.new(o.right + 3.3, 0, 0.6))
	self:Show()
	return self
end

function Ride.Show(self: any)
	for i, m in self.rings do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = if i == self.n then 0 elseif i > self.n then 0.75 else 1
			end
		end
	end
end

function Ride.Step(self: any, dt: number, input: Kit.Input)
	local c = self.castor
	c:Step(dt, input)
	self.hand = c.hand
	if self.done then
		return
	end
	local goal = self.o.stops[self.n]
	if c.mode == "roll" and math.abs(c.x - goal) < self.o.slack and math.abs(c.v) < 0.4 then
		self.still += dt
		if self.still > self.o.hold then
			self.lazy = self.lazy and c.puffs - self.puffsAt <= 2
			self.puffsAt = c.puffs
			self.still = 0
			self.n += 1
			Kit.Tell(self.s, "stop", self.n - 1)
			if self.n > #self.o.stops then
				self.done = true
				self.s.attempt.lazy = self.lazy
				self.n = #self.o.stops
			end
			self:Show()
		end
	else
		self.still = 0
	end
end

return Ride
