--!strict
--[[
	Fx: world feedback made from our own parts and BillboardGuis (ui-engineer; no textures, no assets).
	Pieces are anchored, moved by Fx.update, fade by themselves and are capped at MaxPieces.

	Fx.new(parent): Fx
	Fx.burst(fx, pos, color, count, speed, size, opts?)   sparks / crumbs flying out and falling
	    opts { up = 0.6, gravity = 60, life = 0.6, neon = false, shape = "Ball" | "Block" }
	Fx.ring(fx, pos, color, radius, life)      a flat ring that grows and fades (the knock shockwave, a hook)
	Fx.flash(fx, pos, color, size, life)       a neon ball that swells and fades (the knock spark core)
	Fx.text(fx, pos, text, color, size?)       a word / number pop that rises and fades
	Fx.update(fx, dt)     Fx.count(fx): number     Fx.clear(fx)
]]

local Style = require(script.Parent.Style)

local Fx = {}

Fx.MaxPieces = 120

export type Fx = { folder: Folder, pieces: { any }, texts: { any } }

function Fx.new(parent: Instance): Fx
	local f = Instance.new("Folder")
	f.Name = "DuelFx"
	f.Parent = parent
	return { folder = f, pieces = {}, texts = {} }
end

local function part(fx: Fx, size: Vector3, color: Color3, neon: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Ball
	p.Parent = fx.folder
	return p
end

local function add(fx: Fx, piece: any)
	table.insert(fx.pieces, piece)
	while #fx.pieces > Fx.MaxPieces do
		local old = table.remove(fx.pieces, 1)
		if old and old.part then
			old.part:Destroy()
		end
	end
end

function Fx.burst(fx: Fx, pos: Vector3, color: Color3, count: number, speed: number, size: number, opts: { [string]: any }?)
	local o = opts or {}
	local up = o.up or 0.6
	local rnd = Random.new()
	for _ = 1, math.min(count, 40) do
		local a = rnd:NextNumber(0, math.pi * 2)
		local s = speed * rnd:NextNumber(0.5, 1)
		local v = Vector3.new(math.cos(a) * s, (up + rnd:NextNumber(0, 0.6)) * speed, math.sin(a) * s)
		local sz = size * rnd:NextNumber(0.6, 1.2)
		local shape = if o.shape == "Block" then Enum.PartType.Block else Enum.PartType.Ball
		local p = part(fx, Vector3.one * sz, color, o.neon, shape)
		p.CFrame = CFrame.new(pos)
		add(fx, { part = p, kind = "fly", pos = pos, v = v, g = o.gravity or 60, life = (o.life or 0.6) * rnd:NextNumber(0.7, 1.2), age = 0, size = sz, spin = rnd:NextNumber(-8, 8) })
	end
end

function Fx.ring(fx: Fx, pos: Vector3, color: Color3, radius: number, life: number)
	local p = part(fx, Vector3.new(0.15, 1, 1), color, true, Enum.PartType.Cylinder)
	p.Transparency = 0.2
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	add(fx, { part = p, kind = "ring", pos = pos, life = life, age = 0, radius = radius })
end

function Fx.flash(fx: Fx, pos: Vector3, color: Color3, size: number, life: number)
	local p = part(fx, Vector3.one * size * 0.3, color, true, Enum.PartType.Ball)
	p.CFrame = CFrame.new(pos)
	add(fx, { part = p, kind = "flash", pos = pos, life = life, age = 0, size = size })
end

function Fx.text(fx: Fx, pos: Vector3, text: string, color: Color3?, size: number?)
	local anchor = part(fx, Vector3.one * 0.1, Style.White, false)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(pos)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(8 * (size or 1), 2.4 * (size or 1))
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = anchor
	bb.Parent = anchor
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Style.Font
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color or Style.White
	l.TextStrokeColor3 = Style.Ink
	l.TextStrokeTransparency = 0
	l.Parent = bb
	add(fx, { part = anchor, kind = "text", pos = pos, life = 1.1, age = 0, label = l, bb = bb })
end

function Fx.update(fx: Fx, dt: number)
	local keep = {}
	for _, pc in fx.pieces do
		pc.age += dt
		local k = pc.age / pc.life
		if k >= 1 or not pc.part.Parent then
			pc.part:Destroy()
			continue
		end
		if pc.kind == "fly" then
			pc.v -= Vector3.new(0, pc.g * dt, 0)
			pc.pos += pc.v * dt
			local s = pc.size * (1 - k * 0.7)
			pc.part.Size = Vector3.one * s
			pc.part.CFrame = CFrame.new(pc.pos) * CFrame.Angles(pc.age * pc.spin, pc.age * pc.spin * 0.7, 0)
		elseif pc.kind == "ring" then
			local r = pc.radius * (0.3 + 0.7 * math.sqrt(k)) * 2
			pc.part.Size = Vector3.new(0.15, r, r)
			pc.part.Transparency = 0.2 + 0.8 * k
		elseif pc.kind == "flash" then
			local s = pc.size * (0.3 + 0.9 * math.sqrt(k))
			pc.part.Size = Vector3.one * s
			pc.part.Transparency = k
		elseif pc.kind == "text" then
			local rise = 3 * math.sqrt(k)
			pc.part.CFrame = CFrame.new(pc.pos + Vector3.new(0, rise, 0))
			local pop = if pc.age < 0.12 then 0.6 + pc.age / 0.12 * 0.6 elseif pc.age < 0.22 then 1.2 - (pc.age - 0.12) / 0.1 * 0.2 else 1
			pc.label.Size = UDim2.fromScale(pop, pop)
			pc.label.Position = UDim2.fromScale((1 - pop) / 2, (1 - pop) / 2)
			local fade = math.clamp((k - 0.6) / 0.4, 0, 1)
			pc.label.TextTransparency = fade
			pc.label.TextStrokeTransparency = fade
		end
		table.insert(keep, pc)
	end
	fx.pieces = keep
end

function Fx.count(fx: Fx): number
	return #fx.pieces
end

function Fx.clear(fx: Fx)
	for _, pc in fx.pieces do
		pc.part:Destroy()
	end
	fx.pieces = {}
end

return Fx
