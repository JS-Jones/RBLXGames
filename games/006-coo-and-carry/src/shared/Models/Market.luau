--!strict
--[[
	Models/Market: the market read (owner: world-builder; style.md "Towns, market, Post Board").
	Pivot = base centre at y 0, front = -Z; unanchored + welded by default (opts.anchored = true anchors).

	Market.stall(town, opts?): Model   <= 12 parts: WoodPlanks stall, 4 awning stripes (town colour / Cream), the
		perch rail "Perch" (town colour) along the roof's front edge: its top centre = base * (0, 14, -5) (Layout pad).
	Market.pile(good, opts?): Model    <= 12 parts: a crate pyramid, the 2x goods icon on top, a little price flag
		(part "Flag", SurfaceGui "Price" TextLabel "Text" for the price). Scale with Model:ScaleTo(Theme.Market
		PileScaleMin .. PileScaleMax) by stock (pivot stays on the ground).
	Market.bubble(good, opts?): Model  <= 6 parts + icon: a Cream thought bubble ("Bubble", 12 x 9 x 4) + 2 tail balls,
		the wanted good's icon inside, BillboardGui "Mult" (TextLabel "Text", "x2.1"). Pivot = the bubble centre.
		Client throb: Model:ScaleTo(1 + ThrobPerMult x (mult - 1) x sin(...)). Flash: part "Bubble" gets the rim.
	Market.chute(opts?): Model         <= 8 parts: brass post + hopper, the rim "Perch" (top = base * (0, 14, 0), Layout
		pad; client sets Neon CoinGold while paying), a slanted pipe, a coin cart. Attachment "Exit" at the pipe's end.
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)
local Goods = require(script.Parent.Goods)

local Market = {}

local C = Theme.Colors
local M = Theme.Materials
local rad = math.rad

local function T(town: string): any
	return (Theme.Towns :: any)[town] or Theme.Towns.Crumbsby
end

function Market.stall(town: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local t = T(town)
	local m = Instance.new("Model")
	m.Name = "Stall"
	local wood = Theme.Market.Stall
	local back = Util.add(m, "Back", "Block", Vector3.new(24, 15, 1), CFrame.new(0, 7.5, 4.5), wood, M.Wood)
	Util.add(m, "SideL", "Block", Vector3.new(1, 12, 9), CFrame.new(-11.5, 6, 0), wood, M.Wood)
	Util.add(m, "SideR", "Block", Vector3.new(1, 12, 9), CFrame.new(11.5, 6, 0), wood, M.Wood)
	Util.add(m, "Counter", "Block", Vector3.new(22, 4.4, 3.6), CFrame.new(0, 2.2, -3), wood, M.Wood)
	Util.add(m, "CounterTop", "Block", Vector3.new(23, 0.6, 4.4), CFrame.new(0, 4.7, -3), t.Trim)
	for i = 0, 3 do
		local col = if i % 2 == 0 then t.Awning[1] else t.Awning[2]
		Util.add(m, "Awning", "Wedge", Vector3.new(6, 3, 10), CFrame.new(-9 + i * 6, 13.5, 0), col)
	end
	Util.add(m, "PostL", "Block", Vector3.new(1, 13.2, 1), CFrame.new(-11.5, 6.6, -5), wood, M.Wood)
	Util.add(m, "PostR", "Block", Vector3.new(1, 13.2, 1), CFrame.new(11.5, 6.6, -5), wood, M.Wood)
	Util.add(m, "Perch", "Cylinder", Vector3.new(25, 1.2, 1.2), CFrame.new(0, 13.4, -5), t.Roof)
	return Util.finish(m, back, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Market.pile(good: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local g = (Theme.Goods :: any)[good] or Theme.Goods.Crusts
	local m = Instance.new("Model")
	m.Name = "Pile"
	local root: BasePart? = nil
	local s = 4
	for ix = 0, 1 do
		for iz = 0, 1 do
			local p = Util.add(m, "Crate", "Block", Vector3.new(s, 3, s), CFrame.new((ix - 0.5) * (s + 0.2), 1.5, (iz - 0.5) * (s + 0.2)) * CFrame.Angles(0, rad((ix + iz) * 4 - 4), 0), g.Crate, M.Wood)
			root = root or p
		end
	end
	Util.add(m, "Crate", "Block", Vector3.new(s, 3, s), CFrame.new(0, 4.5, 0) * CFrame.Angles(0, rad(40), 0), g.Crate, M.Wood)
	local icon = Goods.icon(good, 1.5, { anchored = true })
	icon:PivotTo(CFrame.new(0, 6, 0))
	for _, d in icon:GetChildren() do
		d.Parent = m
	end
	icon:Destroy()
	Util.add(m, "FlagPole", "Cylinder", Vector3.new(9, 0.4, 0.4), Util.vcyl(4.6, 4.5, -4.6), C.Bark, M.Wood)
	local flag = Util.add(m, "Flag", "Block", Vector3.new(3.4, 2.2, 0.2), CFrame.new(4.6, 7.6, -4.6) * CFrame.Angles(0, rad(-30), 0) * CFrame.new(1.7, 0, 0), C.Cream)
	local lbl = Util.text(flag, Enum.NormalId.Front, "", C.Ink, { name = "Price", stroke = false })
	lbl.TextColor3 = C.Ink
	m:SetAttribute("Good", good)
	return Util.finish(m, root :: BasePart, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Market.bubble(good: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local B = Theme.Market.Bubble
	local m = Instance.new("Model")
	m.Name = "Bubble"
	local b = Util.ellipsoid(m, "Bubble", Vector3.new(B.Size.X, B.Size.Y, B.Size.Z), CFrame.new(), B.Color)
	Util.add(m, "TailA", "Ball", Vector3.one * 2.4, CFrame.new(-3.5, -6.2, 0), B.Color)
	Util.add(m, "TailB", "Ball", Vector3.one * 1.4, CFrame.new(-5, -8.6, 0), B.Color)
	local icon = Goods.icon(good, 1.3, { anchored = true })
	icon:PivotTo(CFrame.new(0, -2, -1.2) * CFrame.Angles(0, rad(20), 0))
	for _, d in icon:GetChildren() do
		d.Parent = m
	end
	icon:Destroy()
	local bb = Instance.new("BillboardGui")
	bb.Name = "Mult"
	bb.Size = UDim2.fromScale(8, 3.4)
	bb.StudsOffset = Vector3.new(0, 7, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 600
	bb.Parent = b
	local tl = Instance.new("TextLabel")
	tl.Name = "Text"
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Theme.UI.Font
	tl.TextScaled = true
	tl.TextColor3 = B.Text
	tl.TextStrokeColor3 = B.TextStroke
	tl.TextStrokeTransparency = 0
	tl.Text = ""
	tl.Parent = bb
	m:SetAttribute("Good", good)
	return Util.finish(m, b, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Market.chute(opts: { [string]: any }?): Model
	local o = opts or {}
	local K = Theme.Market.Chute
	local m = Instance.new("Model")
	m.Name = "Chute"
	local post = Util.add(m, "Post", "Block", Vector3.new(1.6, 10, 1.6), CFrame.new(0, 5, 1.6), C.Bark, M.Wood)
	Util.add(m, "Hopper", "Cylinder", Vector3.new(3.4, 7, 7), Util.vcyl(0, 12, 0), K.Color, K.Material)
	Util.add(m, "Funnel", "Cylinder", Vector3.new(2.4, 3.6, 3.6), Util.vcyl(0, 9.4, 0), K.Color, K.Material)
	Util.add(m, "Perch", "Cylinder", Vector3.new(0.6, 7.6, 7.6), Util.vcyl(0, 13.7, 0), K.Color, K.Material)
	local pipe = Util.add(m, "Pipe", "Cylinder", Vector3.new(11, 2.2, 2.2), CFrame.new(0, 6, -4.4) * CFrame.Angles(0, rad(90), 0) * CFrame.Angles(0, 0, rad(-38)), K.Color, K.Material)
	Util.add(m, "Cart", "Block", Vector3.new(6, 3, 5), CFrame.new(0, 2.2, -9.2), K.Cart, M.Wood)
	Util.add(m, "WheelL", "Cylinder", Vector3.new(0.6, 2.2, 2.2), CFrame.new(-3.2, 1.1, -9.2), C.Ink)
	Util.add(m, "WheelR", "Cylinder", Vector3.new(0.6, 2.2, 2.2), CFrame.new(3.2, 1.1, -9.2), C.Ink)
	local a = Instance.new("Attachment")
	a.Name = "Exit"
	a.Parent = pipe
	a.WorldPosition = Vector3.new(0, 3.8, -8.6)
	local sign = Content.Places.Chute.Sign
	m:SetAttribute("Label", sign[1])
	return Util.finish(m, post, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

return Market
