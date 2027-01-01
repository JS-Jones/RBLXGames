--!strict
--[[
	Acts/Carry: many happy returns (scene 15). The shimmy again, with the lit cake on a tray: a step tipped too high blows a
	candle out; a fall drops the cake. Feet to step over ask for a good tip, so the middle way wins. Each friend he passes
	relights the candles and keeps his place.
	opts = { from, to, feet: { { x, need } }, puff (degrees), friends: { { who, x } } }
	Act: sh (Sim/Shimmy), lit 0..5, mark (where he starts again)
]]
local Kit = require(script.Parent.Kit)
local Shimmy = require(script.Parent.Parent.Shimmy)
local Config: any = require(script.Parent.Parent.Parent.Config)

local Carry = {}
Carry.__index = Carry

Carry.Dz = 4.2 -- he goes by in front of his friends

function Carry.new(s: any, o: any): any
	local blocks = {}
	for _, f in o.feet do
		table.insert(blocks, { x = f.x, need = math.rad(f.need) })
	end
	local self = setmetatable({
		s = s, o = o, sh = Shimmy.new(Config, o.from, o.from, o.to, blocks), lit = 5, mark = o.from, clock = 0, done = false, puffs = 0, intro = 1.1,
		seat = { x = o.from, yaw = 0, angle = 0, hop = 0, dz = Carry.Dz }, hand = Vector3.new(o.from + 3, 4.4, Kit.Z), light = 0.25, passed = 0,
	}, Carry)
	self.cake = Kit.Prop(s, "PartyCake", nil, CFrame.new(o.from, 4, Kit.Z))
	self.tray = Kit.Prop(s, "Tray", nil, CFrame.new(o.from, 4, Kit.Z))
	for _, f in o.friends do
		s:Guest(f.who, f.x)
	end
	return self
end

function Carry.Flames(self: any)
	for i = 1, 5 do
		local f = self.cake:FindFirstChild("Flame" .. i, true)
		if f and f:IsA("BasePart") then
			f.Transparency = if i <= self.lit then 0 else 1
			local l = f:FindFirstChildWhichIsA("Light")
			if l then
				l.Enabled = i <= self.lit
			end
		end
	end
end

function Carry.Step(self: any, dt: number, _input: Kit.Input)
	local s, sh, seat = self.s, self.sh, self.seat
	self.clock += dt
	if self.intro > 0 then
		self.intro = math.max(0, self.intro - dt)
		seat.yaw = math.pi * (1 - self.intro / 1.1)
		seat.hop = math.abs(math.sin(seat.yaw * 3)) * 0.35
	elseif not self.done then
		seat.hop = 0
		for _, e in Shimmy.step(sh, math.clamp(s.leanInput, -1, 1), dt) do
			if e == "land" or e == "bonk" then
				Kit.Huff(s)
				if self.lastPeak > math.rad(self.o.puff) then
					self.lit -= 1
					self.puffs += 1
					Kit.Tell(s, "candle", self.lit)
					if self.lit <= 0 then
						-- all out: back to the last friend, who lights them again
						self.lit = 5
						s.attempt.spills += 1
						sh.goalX = self.mark
						Kit.Tell(s, "out")
					end
				end
			elseif e == "fell" then
				s.attempt.falls += 1
				s.attempt.spills += 1
				self.lit = 0
			elseif e == "up" then
				self.lit = 5
				sh.goalX = self.mark
			elseif e == "arrived" then
				self.done = true
				s.attempt.lazy = self.puffs == 0 and s.attempt.falls == 0
			end
			s.onEvent("shimmy", if e == "arrived" then "land" else e)
		end
		for i, f in self.o.friends do
			if i > self.passed and sh.goalX > f.x + 0.5 and sh.mode == "sit" then
				self.passed = i
				self.mark = sh.goalX
				if self.lit < 5 then
					self.lit = 5
				end
				Kit.Tell(s, "friend", f.who)
			end
		end
	end
	self.lastPeak = sh.peak
	seat.x, seat.angle = sh.x, sh.angle
	self:Flames()
	self.hand = Vector3.new(sh.x + 2.9, 4.3, Kit.Z)
	local foot = sh.x + math.sign(sh.angle) * Config.ShimmyBase
	local tip = CFrame.new(foot, 0, 0) * CFrame.Angles(0, 0, -sh.angle) * CFrame.new(-foot, 0, 0)
	local cf = tip * CFrame.new(sh.x + 2.9, 4.6, Kit.Z + Carry.Dz)
	if sh.mode == "down" then
		cf = CFrame.new(sh.x + 7.2, 0.3, Kit.Z + Carry.Dz)
	end
	self.tray:PivotTo(cf)
	self.cake:PivotTo(cf)
end

return Carry
