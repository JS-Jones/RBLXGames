--!strict
--[[
	Acts/Rope: Dolores lowers a present (scene 12). It swings. Hold it to steady it (his arm tires); let go when she takes a
	breath, because a high note shakes the rope and anyone hanging on gets yanked. It comes down only while it hangs still.
	opts = { x, top, len, down, every }
	Act: len, a (radians), w, grip 0..1 (strength left), holding, note "calm" | "breath" | "note"
]]
local Kit = require(script.Parent.Kit)
local IK = require(script.Parent.Parent.IK)

local Rope = {}
Rope.__index = Rope

Rope.Lower = 0.4 -- studs/s
Rope.Pull = 5.5 -- the swing's stiffness
Rope.Steady = 3.4 -- how fast a hand stills it
Rope.Tire = 0.42
Rope.Rest = 0.5

local REST = Vector3.new(4.8, 4.6, Kit.Z)

function Rope.new(s: any, o: any): any
	local self = setmetatable({
		s = s, o = o, len = -1.5, a = 0.34, w = 0, grip = 1, holding = false, note = "calm", clock = 0, done = false, yanks = 0, singes = 0, notes = 0,
		hand = REST,
	}, Rope)
	self.cord = Kit.Cord(s, Color3.fromRGB(214, 190, 140), 0.12)
	self.gift = Kit.Prop(s, "Gift", nil, CFrame.new(o.x, o.top - o.len, Kit.Z))
	self.sticks = { Kit.Prop(s, "Candlestick", nil, CFrame.new(o.x - 4.1, 0, Kit.Z)) }
	return self
end

function Rope.At(self: any): Vector3
	return Vector3.new(self.o.x + math.sin(self.a) * self.len, self.o.top - math.cos(self.a) * self.len, Kit.Z)
end

function Rope.Step(self: any, dt: number, input: Kit.Input)
	local s, o = self.s, self.o
	self.clock += dt
	if self.len < o.len then
		self.len = math.min(o.len, self.len + 3.4 * dt) -- down through the ceiling
		self.clock = 0
	end
	local p = self.clock % o.every
	local was = self.note
	self.note = if p > o.every - 0.75 then "note" elseif p > o.every - 1.75 then "breath" else "calm"
	if was ~= self.note and not self.done then
		Kit.Tell(s, self.note, self.notes)
		if self.note == "note" then
			self.notes += 1
			local way = if self.notes % 2 == 0 then 1 else -1
			if self.holding then
				self.w += way * 2.6
				self.len = math.max(o.len, self.len - 1.1)
				self.grip = 0
				self.yanks += 1
				s.attempt.spills += 1
				Kit.Tell(s, "yanked")
			else
				self.w += way * (0.9 + 0.12 * self.notes)
			end
		end
	end
	local at = self:At()
	local middle = at - Vector3.new(0, 1.1, 0)
	local reach = (Vector3.new(input.at.X, input.at.Y, Kit.Z) - middle).Magnitude < 2.4
	local grab = at - Vector3.new(-1.1, 1.1, 0)
	local arm = (IK.clampTarget(s.rig.ik, grab) - grab).Magnitude < 1.3 -- only while it swings within his reach
	local can = input.down and reach and arm and self.grip > 0.02 and not self.tired and not self.done
	if can and not self.holding then
		Kit.Huff(s)
		Kit.Tell(s, "steady")
	end
	self.holding = can
	if can then
		self.grip = math.max(0, self.grip - Rope.Tire * dt)
		if self.grip <= 0.02 then
			self.tired = true
			Kit.Tell(s, "tired")
		end
	else
		self.grip = math.min(1, self.grip + Rope.Rest * dt)
		if self.grip > 0.45 then
			self.tired = false
		end
	end
	if self.done then
		self.w *= math.exp(-6 * dt)
		self.a *= math.exp(-6 * dt)
	else
		self.w += -Rope.Pull * math.sin(self.a) * dt
		self.w *= math.exp(-(if self.holding then Rope.Steady else 0.07) * dt)
		self.a = math.clamp(self.a + self.w * dt, -1.1, 1.1)
		if math.abs(self.a) < 0.17 and self.note ~= "note" then
			self.len += Rope.Lower * dt
		end
	end
	at = self:At()
	-- the candle on one side, his own face on the other
	if not self.done and self.len > 4.6 then
		local off = at.X - o.x
		if off < -3.1 then
			self.singes += 1
			s.attempt.spills += 1
			self.len = o.len
			self.w, self.a = 0.4, -0.3
			Kit.Tell(s, "singed")
		elseif off > 1.9 then
			self.w = -math.abs(self.w) * 0.6
			self.a = math.asin(1.9 / self.len) - 0.01
			Kit.Tell(s, "boop")
		end
	end
	if not self.done and self.len >= o.down and math.abs(self.a) < 0.12 then
		self.done = true
		s.attempt.lazy = self.yanks == 0 and self.singes == 0
		Kit.Tell(s, "present")
	end
	local hold = at - Vector3.new(-1.1, 1.1, 0)
	self.hand = if self.holding or self.done then hold elseif input.down then Vector3.new(input.at.X, input.at.Y, Kit.Z) else REST
	self.gift:PivotTo(CFrame.new(at) * CFrame.Angles(0, 0, self.a * 0.8 + (if self.note == "note" then math.sin(self.clock * 60) * 0.03 else 0)))
	Kit.Stretch(self.cord, Vector3.new(o.x, o.top, Kit.Z), at)
end

function Rope.Leave(self: any, k: number)
	local top = Vector3.new(self.o.x, self.o.top, Kit.Z)
	Kit.Stretch(self.cord, top, top - Vector3.new(0, self.len * (1 - Kit.Ease(k * 2)), 0))
	self.cord.Transparency = if k > 0.45 then 1 else 0
end

return Rope
