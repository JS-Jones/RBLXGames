--!strict
--[[
	Acts/Bunting: up the bunting (scene 8). The fork is the real one; the loops ride its tines. Lift a loop off the stool and
	hang it on a hook, smoothly: a jerk drops it back.
	opts = { nails: { { x, y } }, stool: { x, y }, text }
	Act: rig = true, hung, carrying
]]
local Kit = require(script.Parent.Kit)
local Shared = script.Parent.Parent.Parent

local Bunting = {}
Bunting.__index = Bunting

Bunting.Take = 0.95
Bunting.Hang = 0.85
Bunting.Jerk = 17 -- studs/s: faster than this the loop flies off

function Bunting.new(s: any, o: any): any
	local self = setmetatable({ s = s, o = o, rig = true, hung = 0, carrying = false, done = false, clock = 0, drops = 0, flags = {}, loops = {}, up = {}, air = nil }, Bunting)
	for i, n in o.nails do
		table.insert(self.up, Kit.Prop(s, "Nail", nil, CFrame.new(n.x, n.y, Kit.Z)))
		local c = Kit.Cord(s, Color3.fromRGB(150, 110, 70), 0.07)
		Kit.Stretch(c, Vector3.new(n.x, n.y, Kit.Z), Vector3.new(n.x, 11.4, Kit.Z))
		table.insert(self.up, c)
		self.loops[i] = Kit.Prop(s, "Loop", nil, CFrame.new(self:Stool(i)))
		for _, p in self.loops[i]:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = Color3.fromRGB(196, 62, 48) -- red string: easy to see against the white boards
			end
		end
	end
	return self
end

function Bunting.Stool(self: any, i: number): Vector3
	return Vector3.new(self.o.stool.x + (i - 2) * 0.55, self.o.stool.y + 0.35, Kit.Z)
end

function Bunting.Nail(self: any, i: number): Vector3
	local n = self.o.nails[i]
	return Vector3.new(n.x, n.y, Kit.Z)
end

-- the flags along the string between hooks i and i + 1 (a soft sag), and the last one that nobody mentions
function Bunting.String(self: any, i: number)
	local text, per = self.o.text, math.ceil(#self.o.text / (#self.o.nails - 1))
	local a, b = self:Nail(i), self:Nail(i + 1)
	local last = nil
	local DayProps = Shared.Models:FindFirstChild("DayProps")
	for k = 0, per do
		local t = k / per
		local p = a:Lerp(b, t) - Vector3.new(0, 1.1 * 4 * t * (1 - t), 0)
		if last then
			local c = Kit.Cord(self.s, Color3.fromRGB(244, 236, 214), 0.06)
			Kit.Stretch(c, last, p)
			Kit.Shift(c, self.off or Vector3.zero)
			table.insert(self.up, c)
			local letter = string.sub(text, (i - 1) * per + k, (i - 1) * per + k)
			local ghost = letter == "*"
			if letter ~= "" and letter ~= " " then
				local f = Kit.Prop(self.s, "Flag", if ghost then 5 else (k + i) % 4 + 1, CFrame.new((last + p) / 2))
				Kit.Shift(f, self.off or Vector3.zero)
				table.insert(self.up, f)
				if DayProps and not ghost then
					(require(DayProps) :: any).Letter(f, letter)
				end
			end
		end
		last = p
	end
end

function Bunting.Step(self: any, dt: number, _input: Kit.Input)
	local s = self.s
	self.clock += dt
	self:Lift(Vector3.new(0, 5 * (1 - Kit.Ease(self.clock / 1.1)), 0))
	local tip = s.rig:TipPosition()
	local held = s.rig:Held()
	if not (held and held:GetAttribute("Kind") == "Fork") then
		tip = nil
	end
	local i = self.hung + 1
	local loop = self.loops[i]
	local speed = if tip and self.last and dt > 0 then (tip - self.last).Magnitude / dt else 0
	self.last = tip
	self.fast = Kit.Near(self.fast or 0, speed, 12, dt)
	if loop and not self.done then
		if self.air then
			self.air.v -= 60 * dt
			self.air.y += self.air.v * dt
			loop:PivotTo(CFrame.new(self.air.x, self.air.y, Kit.Z))
			if self.air.y < 0.3 then
				self.air = nil
				loop:PivotTo(CFrame.new(self:Stool(i)))
				Kit.Tell(s, "loopback")
			end
		elseif self.carrying then
			if not tip or self.fast > Bunting.Jerk then
				self.carrying = false
				self.drops += 1
				s.attempt.spills += 1
				local p = loop:GetPivot().Position
				self.air = { x = p.X, y = p.Y, v = 6 }
				Kit.Tell(s, "loopdrop")
			else
				loop:PivotTo(CFrame.new(tip - Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.sin(self.clock * 5) * 0.15))
				if (tip - self:Nail(i)).Magnitude < Bunting.Hang then
					self.carrying = false
					self.hung = i
					loop:PivotTo(CFrame.new(self:Nail(i) - Vector3.new(0, 0.25, 0)))
					Kit.Tell(s, "hung", i)
					if i > 1 then
						self:String(i - 1)
					end
					if i == #self.o.nails then
						self.done = true
						s.attempt.lazy = self.drops == 0
					end
				end
			end
		elseif tip and (tip - self:Stool(i)).Magnitude < Bunting.Take then
			self.carrying = true
			Kit.Huff(s)
			Kit.Tell(s, "loop")
		end
	end
end

-- Everything that hangs, moved together: `off` from where it belongs.
function Bunting.Lift(self: any, off: Vector3)
	local was = self.off or Vector3.zero
	if (off - was).Magnitude < 1e-4 then
		return
	end
	self.off = off
	for _, x in self.up do
		Kit.Shift(x, off - was)
	end
end

Bunting.Away = Vector3.new(0, 1.5, -5.6) -- for the rest of the day it hangs along the back wall, under the beams

function Bunting.Leave(self: any, k: number)
	if not self.packed then
		self.packed = true
		for _, l in self.loops do
			table.insert(self.up, l)
		end
	end
	self:Lift(Bunting.Away * Kit.Ease(k * 1.5 - 0.3))
end

-- The bunting as it hangs in the scenes after its own.
function Bunting.Hung(s: any, o: any): any
	local self = Bunting.new(s, o)
	for i in o.nails do
		self.loops[i]:PivotTo(CFrame.new(self:Nail(i) - Vector3.new(0, 0.25, 0)))
		if i > 1 then
			self:String(i - 1)
		end
	end
	self:Leave(1)
	return self
end

return Bunting
