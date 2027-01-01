--!strict
--[[
	Acts/Rise: the one scene where he gets up (the secret ending, design/lore.md). He is by the telephone with the receiver at
	his ear; held long enough, he stands. Then the friends stand, one after another.
	opts = { x, friends: { { who, x } } }
	Act: ready (may he get up yet?), up 0..1, friendsUp 0..n
]]
local Kit = require(script.Parent.Kit)

local Rise = {}
Rise.__index = Rise

Rise.Seconds = 4.5
Rise.Height = 2.3

function Rise.new(s: any, o: any): any
	local self = setmetatable({
		s = s, o = o, ready = false, up = 0, friendsUp = 0, done = false, clock = 0,
		seat = { x = o.x, yaw = math.pi, angle = 0, hop = 0, rise = 0 }, hand = Vector3.new(o.x + 2.2, 7.4, Kit.Z), lifted = {},
	}, Rise)
	for i, f in o.friends do
		s:Guest(f.who, f.x)
		self.lifted[i] = 0
	end
	return self
end

function Rise.Step(self: any, dt: number, input: Kit.Input)
	self.clock += dt
	if self.ready and self.up < 1 then
		if input.down then
			self.up = math.min(1, self.up + dt / Rise.Seconds)
		else
			self.up = math.max(0, self.up - dt / (Rise.Seconds * 1.5)) -- it's not too late to sit back down
		end
		if self.up >= 1 then
			Kit.Tell(self.s, "stood")
		end
	end
	local k = self.up * self.up * (3 - 2 * self.up)
	self.seat.rise = Rise.Height * k + (if self.up > 0 and self.up < 1 then math.sin(self.clock * 23) * 0.03 else 0)
	self.hand = Vector3.new(self.o.x + 2.2, 7.4 + Rise.Height * k, Kit.Z)
	for i, g in self.s.guests do
		local want = if i <= self.friendsUp then Rise.Height else 0
		local was = self.lifted[i]
		local now = Kit.Near(was, want, 1.4, dt)
		self.lifted[i] = now
		if math.abs(now - was) > 1e-4 then
			for _, p in g.body.model:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame += Vector3.new(0, now - was, 0)
				end
			end
		end
	end
end

return Rise
