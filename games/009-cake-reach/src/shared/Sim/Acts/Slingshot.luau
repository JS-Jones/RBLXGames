--!strict
--[[
	Acts/Slingshot: pull back, aim, let go (the fishing line and the fizzy bottle share it).
	Slingshot.new(session, { power, gravity, min }): Sling
	sling:Aim(input, from): Vector3?      call every frame it may aim; the launch velocity on the frame it's let go
	sling:Hide()        sling.pull: Vector3 (how far it's pulled back)        sling.aiming: boolean
	Slingshot.At(from, v, g, t): Vector3      where the thing is t seconds after the launch
]]
local Kit = require(script.Parent.Kit)

local Slingshot = {}
Slingshot.__index = Slingshot

Slingshot.MaxPull = 4

export type Opts = { power: number, gravity: number, min: number? }
export type Sling = typeof(setmetatable({} :: {
	o: Opts,
	from: Vector3?,
	pull: Vector3,
	aiming: boolean,
	dots: { Part },
}, Slingshot))

function Slingshot.At(from: Vector3, v: Vector3, g: number, t: number): Vector3
	return from + v * t - Vector3.new(0, g * t * t / 2, 0)
end

function Slingshot.new(s: any, o: Opts): Sling
	local dots = {}
	for i = 1, 7 do
		local p = Instance.new("Part")
		p.Name = "AimDot"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * (0.3 - i * 0.025)
		p.Color = Color3.fromRGB(255, 244, 214)
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = s.folder
		dots[i] = p
	end
	return setmetatable({ o = o, from = nil, pull = Vector3.zero, aiming = false, dots = dots }, Slingshot)
end

function Slingshot.Hide(self: Sling)
	for _, d in self.dots do
		d.Transparency = 1
	end
	self.aiming = false
	self.from = nil
	self.pull = Vector3.zero
end

function Slingshot.Aim(self: Sling, input: Kit.Input, from: Vector3): Vector3?
	if input.pressed then
		self.from = input.at
	end
	local p0 = self.from
	if not p0 then
		return nil
	end
	local d = p0 - input.at
	d = Vector3.new(d.X, d.Y, 0)
	if d.Magnitude > Slingshot.MaxPull then
		d = d.Unit * Slingshot.MaxPull
	end
	if input.down then
		self.pull = d
		self.aiming = true
		local v = d * self.o.power
		for i, dot in self.dots do
			dot.Transparency = if d.Magnitude > (self.o.min or 0.5) then 0.1 + i * 0.1 else 1
			dot.CFrame = CFrame.new(Slingshot.At(from, v, self.o.gravity, i * 0.05))
		end
		return nil
	end
	local v = self.pull * self.o.power
	local enough = self.pull.Magnitude > (self.o.min or 0.5)
	self:Hide()
	return if enough then v else nil
end

return Slingshot
