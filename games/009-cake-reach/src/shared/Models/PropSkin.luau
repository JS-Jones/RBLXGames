--!strict
--[[
	Models/PropSkin: mesh skins for the physical props (owner: world-builder). Used by Models/Chair, Table, Fork.

	PropSkin.Build(pack, pivot: CFrame, parent?): Model
		A visual-only model of the prop at `pivot` (the Props pivot: base centre; the fork's handle end). Plain
		blocks in each node's box until the meshes load, then the meshes. Unanchored, massless, no collision, no
		query, no touch; PrimaryPart set, welded to it.
	PropSkin.Skin(pack, prop: Model): Model
		Dresses a physical prop built by Sim/Props: the skin is welded to prop.PrimaryPart at the prop's current
		pivot. While the meshes are loading the prop's own parts stay visible (they are the plain fallback); when
		the meshes land those parts turn invisible (Transparency 1, LocalTransparencyModifier untouched) and keep
		all their physics. Idempotent per prop (returns prop.Skin).
]]
local Mesh = require(script.Parent.Mesh)
local MeshNodes = require(script.Parent.MeshNodes)

local PropSkin = {}

local COLOR: { [string]: Color3 } = {
	Chair = Color3.fromRGB(98, 66, 44), Table = Color3.fromRGB(112, 74, 48), Fork = Color3.fromRGB(222, 222, 218),
}

-- each pack's own frame -> the Props frame, and per-node tweaks (the fork's shaft stretches to Config.ForkLen)
local function frameOf(pack: string): CFrame
	if pack == "Chair" then
		return CFrame.Angles(0, math.rad(90), 0) -- the chair mesh faces -Z; the Props chair faces -X
	end
	return CFrame.new()
end

local function cfgNum(key: string, default: number): number
	local ok, cfg = pcall(function()
		return require(game:GetService("ReplicatedStorage").Shared.Config) :: any
	end)
	return if ok and type(cfg) == "table" and type(cfg[key]) == "number" then cfg[key] else default
end

local function forkLen(): number
	return cfgNum("ForkLen", 11.2)
end

-- node -> (local CFrame in the prop frame, size)
local function layout(pack: string): { [string]: { cf: CFrame, s: Vector3, stretch: number? } }
	local nodes = (MeshNodes :: any)[pack]
	local F = frameOf(pack)
	local out = {}
	local dx = 0
	local tips = 0
	if pack == "Fork" then
		tips = nodes.Tines.c.X + nodes.Tines.s.X / 2
		dx = forkLen() - tips
	end
	-- the table mesh follows Config.TableW along X (the mesh is built at Config's width; this covers later tuning)
	local kx = 1
	if pack == "Table" and nodes.TableTop then
		kx = cfgNum("TableW", nodes.TableTop.s.X) / nodes.TableTop.s.X
		if math.abs(kx - 1) < 0.01 then
			kx = 1
		end
	end
	for name, info in nodes do
		local c: Vector3 = info.c
		local s: Vector3 = info.s
		local stretch: number? = nil
		if kx ~= 1 then
			c = Vector3.new(c.X * kx, c.Y, c.Z)
			s = Vector3.new(s.X * kx, s.Y, s.Z)
			stretch = kx
		end
		if pack == "Fork" then
			if name == "Tines" or name == "Neck" then
				c = c + Vector3.new(dx, 0, 0)
			elseif name == "Shaft" then
				local x0 = c.X - s.X / 2
				local len = math.max(0.5, s.X + dx)
				stretch = len / s.X
				c = Vector3.new(x0 + len / 2, c.Y, c.Z)
				s = Vector3.new(len, s.Y, s.Z)
			end
		end
		out[name] = { cf = F * CFrame.new(c), s = s, stretch = stretch }
	end
	return out
end

local function visual(p: BasePart)
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

local function fill(m: Model, pack: string, pivot: CFrame, src: Model?)
	for _, c in m:GetChildren() do
		if c:IsA("BasePart") then
			c:Destroy()
		end
	end
	local first: BasePart? = nil
	for name, L in layout(pack) do
		local p: BasePart
		if src then
			local mp = src:FindFirstChild(name) :: MeshPart?
			if not mp then
				continue
			end
			p = mp:Clone()
			local base = (mp:GetAttribute("BaseSize") :: Vector3?) or mp.Size
			p.Size = if L.stretch then Vector3.new(base.X * L.stretch, base.Y, base.Z) else base
		else
			local b = Instance.new("Part")
			b.Size = L.s
			b.Color = COLOR[pack]
			b.Material = if pack == "Fork" then Enum.Material.Metal else Enum.Material.Wood
			b.Transparency = if name == "ChairBack" or name == "ChairArms" or name == "TableFrame" then 0.6 else 0
			p = b
		end
		p.Name = name
		visual(p)
		p.CFrame = pivot * L.cf
		p.Parent = m
		if not first then
			first = p
		end
	end
	local root = m.PrimaryPart
	if not root or not root.Parent then
		root = first
		m.PrimaryPart = first
	end
	for _, c in m:GetChildren() do
		if c:IsA("BasePart") and c ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = c
			w.Parent = c
		end
	end
	m:SetAttribute("Meshes", src ~= nil)
end

function PropSkin.Build(pack: string, pivot: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = pack .. "Skin"
	fill(m, pack, pivot, Mesh.get(pack))
	m.Parent = parent
	if not Mesh.get(pack) then
		Mesh.onReady(pack, function(src)
			if m.Parent then
				local pv = m:GetPivot()
				local root = m.PrimaryPart
				local at = if root then root.CFrame * layout(pack)[root.Name].cf:Inverse() else pv
				m.PrimaryPart = nil
				fill(m, pack, at, src)
			end
		end)
	end
	return m
end

local function hideProp(prop: Model, skin: Model)
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(skin) and d.Name ~= "Wheel" then -- On Castors' wheels stay
			d.Transparency = 1
			d.CastShadow = false
		end
	end
end

function PropSkin.Skin(pack: string, prop: Model): Model
	local have = prop:FindFirstChild("Skin")
	if have and have:IsA("Model") then
		return have
	end
	local skin = Instance.new("Model")
	skin.Name = "Skin"
	skin.Parent = prop
	local function dress(src: Model)
		if not prop.Parent or not prop.PrimaryPart then
			return
		end
		skin.PrimaryPart = nil
		fill(skin, pack, prop:GetPivot(), src)
		local root = skin.PrimaryPart
		if root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = prop.PrimaryPart
			w.Part1 = root
			w.Parent = root
		end
		hideProp(prop, skin)
	end
	local src = Mesh.get(pack)
	if src then
		dress(src)
	else
		Mesh.onReady(pack, dress)
	end
	return skin
end

return PropSkin
