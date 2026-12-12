--!strict
--[[
	Models/Locker: Locker Room (lobby) pieces. Owner: world-builder. Pivot = base centre at y = 0, FRONT toward -Z.

	RingRopes(w?, opts?): Model "RingRopes"   14 parts: 4 Brass corner posts (solid), 2 Cream rope rows on 3 sides (the
		FRONT, -Z, is open: walk in from there), 4 corner pads (2 FightRed at the back, 2 SuctionBlue at the front: the
		only scenery use of red/blue, as boxing-corner colours). w = inner width (default 20).
	LockerBank(n?, opts?): Model "LockerBank"   n DenTealDark lockers 4 x 14 x 4 (vents + a number on the door) and one
		Walnut bench in front: n + 1 parts (default n = 4).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local MT = Theme.Materials
local add = Util.add
local at = Util.at
local v = Vector3.new

local Locker = {}

function Locker.RingRopes(w: number?, opts: Util.Opts?): Model
	local W = w or 20
	local h = W / 2
	local m = Instance.new("Model")
	m.Name = "RingRopes"
	local first: BasePart? = nil
	for _, c in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } do
		local p = Util.solid(add(m, "Post", "Cylinder", v(6, 1, 1), Util.vcyl(c[1] * h, 3, c[2] * h), C.Brass, MT.Metal, "RingPost"))
		first = first or p
		add(m, "Pad", "Block", v(1.5, 2.6, 1.5), at(c[1] * h, 4.2, c[2] * h), if c[2] > 0 then C.FightRed else C.SuctionBlue, MT.Default, "CornerPad")
	end
	for _, y in { 2.6, 4.6 } do
		add(m, "Rope", "Block", v(W, 0.35, 0.35), at(0, y, h), C.Cream, MT.Fabric, "Rope")
		add(m, "Rope", "Block", v(0.35, 0.35, W), at(-h, y, 0), C.Cream, MT.Fabric, "Rope")
		add(m, "Rope", "Block", v(0.35, 0.35, W), at(h, y, 0), C.Cream, MT.Fabric, "Rope")
	end
	-- pivot at the base centre (the first post is the PrimaryPart)
	local primary = first :: BasePart
	return Util.finish(m, primary, opts)
end

function Locker.LockerBank(n: number?, opts: Util.Opts?): Model
	local count = n or 4
	local m = Instance.new("Model")
	m.Name = "LockerBank"
	local width = 4 * count
	local first: BasePart? = nil
	for i = 1, count do
		local x = -width / 2 + 4 * (i - 0.5)
		local p = Util.solid(add(m, "Locker", "Block", v(3.9, 14, 4), at(x, 7, 0), C.DenTealDark, MT.Metal, "Locker"))
		first = first or p
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Door"
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 1
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.Parent = p
		for k = 1, 4 do
			Util.frame(gui, { 0.5, 0.06 + k * 0.035 }, { 0.6, 0.015 }, C.Ink)
		end
		Util.frame(gui, { 0.82, 0.5 }, { 0.08, 0.06 }, C.Brass, { round = 0.3 })
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.32)
		t.Size = UDim2.fromScale(0.5, 0.1)
		t.Font = Theme.UI.FontLabel
		t.TextScaled = true
		t.TextColor3 = C.Cream
		t.Text = tostring(i)
		t.Parent = gui
	end
	Util.solid(add(m, "Bench", "Block", v(width, 2.4, 2.4), at(0, 1.2, -4.4), C.Walnut, MT.Wood, "Bench"))
	return Util.finish(m, first :: BasePart, opts)
end

return Locker
