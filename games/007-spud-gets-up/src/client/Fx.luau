--!strict
--[[
	Fx: world feedback drawn from parts we make (no particle textures, no assets) (ui-engineer). Everything lives in
	the sim plane (Plane.point) just in front of the play surfaces, fades by itself and is capped.

	Fx.new(parent): Fx
	Fx.burst(fx, x, y, color, count, speed, size, opts?)   chips / crumbs / sparkles flying out and falling
	    opts { up: number? (bias upward), gravity: number?, life: number?, neon: boolean?, dirX, dirY: number? }
	Fx.ring(fx, x, y, color, radius, life)      a flat ring that grows and fades (dust ring, landing thud)
	Fx.streak(fx, x1, y1, x2, y2, color, life)  a thin line that fades (the skid scratch)
	Fx.splat(fx, x, y, color, size)             a flat blob that stays a moment, then fades (the cake splat)
	Fx.text(fx, x, y, text, color, size?)       a number / word pop that floats up and fades (Content strings)
	Fx.update(fx, dt)
	Fx.count(fx): number                        live pieces (tests)
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plane = require(script.Parent.Plane)
local Theme: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme"))

local Fx = {}

Fx.MaxPieces = 90
local Z = Theme.PlayPlane.SurfaceFront - 0.4 -- just in front of the play surfaces

export type Fx = { [string]: any }

local function newPart(fx: Fx, size: Vector3, color: Color3, neon: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = fx.folder
	return p
end

function Fx.new(parent: Instance): Fx
	local folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = parent
	return { folder = folder, pieces = {}, rnd = Random.new() }
end

local function add(fx: Fx, piece: { [string]: any })
	if #fx.pieces >= Fx.MaxPieces then
		local old = table.remove(fx.pieces, 1)
		if old and old.part then
			old.part:Destroy()
		end
	end
	table.insert(fx.pieces, piece)
end

function Fx.burst(fx: Fx, x: number, y: number, color: Color3, count: number, speed: number, size: number, opts: { [string]: any }?)
	local o = opts or {}
	local r = fx.rnd
	for _ = 1, math.clamp(math.floor(count), 0, 40) do
		local a = r:NextNumber(0, math.pi * 2)
		local s = speed * r:NextNumber(0.5, 1)
		local vx, vy = math.cos(a) * s, math.sin(a) * s + (o.up or 0)
		if o.dirX then
			vx += o.dirX * speed * 0.6
			vy += (o.dirY or 0) * speed * 0.6
		end
		local sz = size * r:NextNumber(0.7, 1.2)
		local p = newPart(fx, Vector3.new(sz, sz, sz), color, o.neon)
		p.CFrame = CFrame.new(Plane.point(x, y, Z)) * CFrame.Angles(0, 0, a)
		add(fx, { part = p, kind = "chip", x = x, y = y, vx = vx, vy = vy, spin = r:NextNumber(-12, 12), a = a, g = o.gravity or 40, life = o.life or 0.6, t = 0, size = sz })
	end
end

function Fx.ring(fx: Fx, x: number, y: number, color: Color3, radius: number, life: number)
	local p = newPart(fx, Vector3.new(0.15, 1, 1), color, false, Enum.PartType.Cylinder)
	p.Transparency = 0.25
	-- a flat disc lying on the ground plane, seen edge-on it reads as a dust line spreading both ways
	p.CFrame = CFrame.new(Plane.point(x, y + 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	add(fx, { part = p, kind = "ring", x = x, y = y, r = radius, life = life, t = 0 })
end

function Fx.streak(fx: Fx, x1: number, y1: number, x2: number, y2: number, color: Color3, life: number)
	local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	if len < 0.05 then
		return
	end
	local p = newPart(fx, Vector3.new(len, 0.12, 0.05), color)
	p.CFrame = CFrame.new(Plane.point((x1 + x2) / 2, (y1 + y2) / 2, Z)) * CFrame.Angles(0, 0, Plane.dirAngle(x2 - x1, y2 - y1))
	add(fx, { part = p, kind = "fade", life = life, t = 0, base = 0 })
end

function Fx.splat(fx: Fx, x: number, y: number, color: Color3, size: number)
	local p = newPart(fx, Vector3.new(0.2, size, size), color, false, Enum.PartType.Cylinder)
	p.CFrame = CFrame.new(Plane.point(x, y + 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	add(fx, { part = p, kind = "fade", life = 2.5, t = 0, base = 0, hold = 1.5 })
end

function Fx.text(fx: Fx, x: number, y: number, text: string, color: Color3, size: number?)
	local anchor = newPart(fx, Vector3.new(0.1, 0.1, 0.1), color)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(Plane.point(x, y, Z - 1))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 60)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.UI.Font
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size or Theme.UI.TextSizes.Title
	label.TextStrokeColor3 = Theme.UI.TextStroke
	label.TextStrokeTransparency = 0
	label.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = label
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	add(fx, { part = anchor, kind = "text", label = label, x = x, y = y, life = 1.2, t = 0 })
end

function Fx.update(fx: Fx, dt: number)
	local keep = {}
	for _, pc in fx.pieces do
		pc.t += dt
		local k = pc.t / pc.life
		local p: Part = pc.part
		if k >= 1 or not p.Parent then
			p:Destroy()
		else
			if pc.kind == "chip" then
				pc.vy -= pc.g * dt
				pc.x += pc.vx * dt
				pc.y += pc.vy * dt
				pc.a += pc.spin * dt
				p.CFrame = CFrame.new(Plane.point(pc.x, pc.y, Z)) * CFrame.Angles(0, 0, pc.a)
				p.Transparency = math.max(0, (k - 0.6) / 0.4)
			elseif pc.kind == "ring" then
				local r = pc.r * (0.3 + 0.7 * (1 - (1 - k) ^ 3))
				p.Size = Vector3.new(0.15, r * 2, r * 2)
				p.Transparency = 0.25 + 0.75 * k
			elseif pc.kind == "fade" then
				local hold = pc.hold or 0
				local f = math.clamp((pc.t - hold) / math.max(pc.life - hold, 1e-3), 0, 1)
				p.Transparency = pc.base + (1 - pc.base) * f
			elseif pc.kind == "text" then
				p.CFrame = CFrame.new(Plane.point(pc.x, pc.y + 2.5 * k, Z - 1))
				local l: TextLabel = pc.label
				local f = math.max(0, (k - 0.55) / 0.45)
				l.TextTransparency = f
				l.TextStrokeTransparency = f
			end
			table.insert(keep, pc)
		end
	end
	fx.pieces = keep
end

function Fx.count(fx: Fx): number
	return #fx.pieces
end

return Fx
