--!strict
--[[
	Acts/Tray: the tea train (scene 10). The train runs along the high shelf and drops cups; slide the tray under them.
	Moving the tray fast tilts it, and then the cups on it slide.
	opts = { need, drops: { number } (where each cup falls), shelfY }
	Act: x, v, tilt (radians), cups { { off, v } } on the tray, falling { x, y, vy }, trainX
	The old chipped cup never slides and is never filled (lore).
]]
local Kit = require(script.Parent.Kit)

local Tray = {}
Tray.__index = Tray

Tray.Half = 2.2
Tray.Y = 3.9
Tray.Min, Tray.Max = -0.6, 4.6
Tray.Gravity = 34
Tray.CupHalf = 0.36
Tray.Speed = 4.4 -- the train
Tray.Grip = math.rad(5) -- below this tilt nothing slides

function Tray.new(s: any, o: any): any
	local self = setmetatable({
		s = s, o = o, x = 3, v = 0, tilt = 0, cups = {}, falling = nil, trainX = -12, dropAt = 1, clock = 0, done = false, missed = 0, full = 0,
		hand = Vector3.new(3, Tray.Y, Kit.Z),
	}, Tray)
	self.shelf = Kit.Cord(s, Color3.fromRGB(150, 100, 60), 0.22)
	Kit.Stretch(self.shelf, Vector3.new(-10, o.shelfY - 0.12, Kit.Z - 0.6), Vector3.new(13, o.shelfY - 0.12, Kit.Z - 0.6))
	self.train = Kit.Prop(s, "Engine", nil, CFrame.new(-12, o.shelfY, Kit.Z - 0.6))
	self.tray = Kit.Prop(s, "Tray", nil, CFrame.new(3, Tray.Y, Kit.Z))
	self.old = Kit.Prop(s, "Cup", 2, CFrame.new(3, Tray.Y, Kit.Z))
	self.riding = Kit.Prop(s, "Cup", 1, CFrame.new(-12, o.shelfY + 0.9, Kit.Z - 0.6))
	self.riding:SetAttribute("Kind", "RidingCup")
	self.riding.Name = "RidingCup"
	return self
end

function Tray.Lose(self: any, x: number, y: number)
	self.missed += 1
	self.s.attempt.spills += 1
	Kit.Tell(self.s, "spill", Vector3.new(x, y, Kit.Z))
end

function Tray.Step(self: any, dt: number, input: Kit.Input)
	local s, o = self.s, self.o
	self.clock += dt
	-- the tray follows the cursor, with some weight
	local want = math.clamp(input.at.X, Tray.Min, Tray.Max)
	local a = math.clamp((want - self.x) * 40 - self.v * 11, -60, 60)
	self.v += a * dt
	self.x += self.v * dt
	self.tilt = Kit.Near(self.tilt, math.clamp(-self.v * 0.034, -0.36, 0.36), 9, dt)
	self.huff = (self.huff or 0) + math.abs(self.v) * dt
	if self.huff > 4 then
		self.huff -= 4
		Kit.Huff(s)
	end
	-- the train, and the next cup off its back
	self.trainX += Tray.Speed * dt
	if self.trainX > 15 then
		self.trainX = -12
	end
	local wagon = self.trainX - 1
	local dropX = o.drops[self.dropAt]
	if not self.falling and not self.done and math.abs(wagon - dropX) < Tray.Speed * dt and self.trainX > -9 then
		self.falling = { x = dropX, y = o.shelfY + 0.9, vy = 2, model = Kit.Prop(s, "Cup", 1, CFrame.new(dropX, o.shelfY, Kit.Z)) }
		self.dropAt = self.dropAt % #o.drops + 1
		Kit.Tell(s, "drop")
	end
	local f = self.falling
	if f then
		f.vy -= Tray.Gravity * dt
		f.y += f.vy * dt
		local off = f.x - self.x
		local top = Tray.Y + math.sin(self.tilt) * off
		if f.y <= top and f.y > top - 1 and math.abs(off) < Tray.Half then
			table.insert(self.cups, { off = off, v = 0, model = f.model })
			self.falling = nil
			Kit.Tell(s, "cup", #self.cups)
		elseif f.y < 0.1 then
			f.model:Destroy()
			self.falling = nil
			self:Lose(f.x, 0)
		else
			f.model:PivotTo(CFrame.new(f.x, f.y, Kit.Z) * CFrame.Angles(0, 0, math.sin(self.clock * 9) * 0.2))
		end
	end
	-- what's on the tray: slides when it tilts, bumps into its neighbours and the old cup at the near end
	local slide = if math.abs(self.tilt) > Tray.Grip then -math.sin(self.tilt) * Tray.Gravity * 0.55 else 0
	table.sort(self.cups, function(p, q)
		return p.off < q.off
	end)
	local oldAt = Tray.Half - 0.45
	for i = #self.cups, 1, -1 do
		local c = self.cups[i]
		c.v += slide * dt
		if slide == 0 then
			c.v = math.sign(c.v) * math.max(0, math.abs(c.v) - 9 * dt)
		end
		c.off += c.v * dt
	end
	for _ = 1, 3 do
		for i = 1, #self.cups do
			local c = self.cups[i]
			if c.off > oldAt - Tray.CupHalf * 2 then
				c.off = oldAt - Tray.CupHalf * 2
				c.v = math.min(0, c.v)
			end
			local n = self.cups[i + 1]
			if n and n.off - c.off < Tray.CupHalf * 2 then
				local mid = (n.off + c.off) / 2
				c.off, n.off = mid - Tray.CupHalf, mid + Tray.CupHalf
				local v = (c.v + n.v) / 2
				c.v, n.v = v, v
			end
		end
	end
	for i = #self.cups, 1, -1 do
		local c = self.cups[i]
		if c.off < -Tray.Half - 0.1 then
			c.model:Destroy()
			table.remove(self.cups, i)
			self:Lose(self.x + c.off, Tray.Y)
		end
	end
	-- enough cups, held steady for a moment
	if #self.cups >= o.need and math.abs(self.v) < 1.2 then
		self.full += dt
		if self.full > 0.8 and not self.done then
			self.done = true
			s.attempt.lazy = self.missed == 0
			Kit.Tell(s, "tea")
		end
	else
		self.full = 0
	end
	-- the picture
	self:Shelf(6 * (1 - Kit.Ease(self.clock / 1.1)))
	local cf = CFrame.new(self.x, Tray.Y, Kit.Z) * CFrame.Angles(0, 0, self.tilt)
	self.tray:PivotTo(cf)
	self.old:PivotTo(cf * CFrame.new(oldAt, 0, 0))
	for _, c in self.cups do
		c.model:PivotTo(cf * CFrame.new(c.off, 0, 0))
	end
	local near = math.abs(wagon - dropX) < 2.4 and wagon < dropX -- the next cup shakes before it goes
	self.riding:PivotTo(CFrame.new(wagon, o.shelfY + 0.9, Kit.Z - 0.6) * CFrame.Angles(0, 0, if near then math.sin(self.clock * 30) * 0.25 else 0))
	self.hand = Vector3.new(self.x + Tray.Half - 0.2, Tray.Y - 0.3, Kit.Z)
end

-- the shelf and the train on it, `lift` above their places
function Tray.Shelf(self: any, lift: number)
	local y = self.o.shelfY + lift
	Kit.Stretch(self.shelf, Vector3.new(-10, y - 0.12, Kit.Z - 0.6), Vector3.new(13, y - 0.12, Kit.Z - 0.6))
	self.train:PivotTo(CFrame.new(self.trainX, y, Kit.Z - 0.6))
end

function Tray.Leave(self: any, k: number, dt: number)
	self.trainX += Tray.Speed * dt
	self:Shelf(6 * Kit.Ease(k * 1.4))
	self.riding:PivotTo(CFrame.new(self.trainX - 1, self.o.shelfY + 0.9 + 6 * Kit.Ease(k * 1.4), Kit.Z - 0.6))
	if self.falling then
		self.falling.model:Destroy()
		self.falling = nil
	end
end

return Tray
