--!strict
--[[
	Models/Offers: the plaza purchase pieces (owner: world-builder; style.md "Plaza purchase signs", GDD rev 10 §18.5).
	Same arcade kit: Cabinet bodies, Backboard faces with SurfaceGuis, ONE Neon frame each (toned down so the machine
	stays the brightest thing), Robux prices in the green Theme.Offers.Robux pill. Every builder: built at the origin,
	base at y = 0, FRONT = local -Z; PrimaryPart "Face" (or "Counter") is where World puts the ProximityPrompt.
	Purchases open ONLY from the prompt tap (World/Offers adds it). Text from Content.Robux; prices from Config.

	buildPassSign(passKey)   "PassSign_<Key>"  6 W x 8 H board on a post, pass-accent Neon frame, name / perk / price,
	                                           a pedestal in front with the item (coil, gold ball, 2 balls); "Item"
	                                           parts carry attribute Spin (the client turns them)
	buildTicketBooth()       "TicketBooth"     16 W x 11 H x 8 D: counter, Gold/cream awning, Gold Neon trim, a 4-slot
	                                           menu board (Handful, Bucket, Crate, Vault: name + price; MenuGui.Slot_<Key>
	                                           TextLabel "Amount" for the client's live amount), a "DealRibbon" part, 3
	                                           gold ticket Blocks
	buildDealBoard()         "DealBoard"       10 W x 6 H: Pink Neon frame, "DAILY DEAL", TextLabels "Pack", "Badge",
	                                           "EndsIn" (the client writes today's pack and the real countdown)
	buildStarterKiosk()      "StarterKiosk"    5 W x 9 H: Cylinder plinth, the Sunburst ball with 6 Gold rays, a sign
	                                           (TextLabel "EndsIn" for the live timer) and its price
	buildCarpetSign()        "CarpetSign"      7 W x 5 H Pink-framed "SKIP THE STAIRS!" board with a half-scale carpet
	                                           hovering above it ("Carpet" parts, attribute Bob for the client)
	buildVipRope()           "VipRope"         3 Gold posts, 2 red ropes, a gold carpet patch and a "VIP" sign
]]

local Mk = require(script.Parent.Mk)
local Robux = require(script.Parent.Robux)
local Shared = script.Parent.Parent
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local O = Theme.Offers
local R = Content.Robux

local Offers = {}

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function finish(m: Model, primary: BasePart, opts: Opts?): Model
	primary.PivotOffset = primary.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, primary, opts)
end

local function price(key: string): string
	local M2 = Config.Monetization
	local d = M2.Passes[key] or M2.Products[key]
	return string.format(R.Buy, d and d.robux or 0)
end

local function gui(part: BasePart, name: string, pps: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = name
	g.Face = Enum.NormalId.Front
	g.LightInfluence = 0
	g.Brightness = 1.6
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 40
	g.Parent = part
	return g
end

local function text(parent: Instance, name: string, t: string, x: number, y: number, w: number, h: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(x, y)
	l.Size = UDim2.fromScale(w, h)
	l.Font = Theme.Font
	l.TextScaled = true
	l.Text = t
	l.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Color = C.TextStroke
	s.Thickness = 3
	s.Parent = l
	l.Parent = parent
	return l
end

-- a green Robux price pill
local function pill(parent: Instance, name: string, t: string, x: number, y: number, w: number, h: number): TextLabel
	local l = text(parent, name, t, x, y, w, h, C.Flash)
	l.BackgroundTransparency = 0
	l.BackgroundColor3 = O.Robux
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = l
	return l
end

-- a 4-part Neon frame round a w x h face centred at cf (in the face plane)
local function frame(m: Model, cf: CFrame, w: number, h: number, color: Color3)
	for _, s in { -1, 1 } do
		Mk.neon(m, "Frame", Vector3.new(w + 0.5, 0.25, 0.3), cf * CFrame.new(0, s * (h / 2 + 0.1), -0.05), color).CastShadow = false
		Mk.neon(m, "Frame", Vector3.new(0.25, h, 0.3), cf * CFrame.new(s * (w / 2 + 0.1), 0, -0.05), color).CastShadow = false
	end
end

local function first(s: string): string
	return (string.split(s, "\n"))[1]
end

-- Pass signs -----------------------------------------------------------------------------------------------------------

function Offers.buildPassSign(key: string, opts: Opts?): Model
	local m = model("PassSign_" .. key)
	m:SetAttribute("Pass", key)
	local accent = O.PassAccent[key] or O.SignFrameNeon
	local info = R.Passes[key] or { Name = key, Desc = "" }
	Mk.block(m, "Post", Vector3.new(0.8, 4, 0.8), CFrame.new(0, 2, 0.4), C.Cabinet)
	local faceCf = CFrame.new(0, 7, 0)
	local face = Mk.block(m, "Face", Vector3.new(6, 6, 0.5), faceCf, O.SignFace)
	frame(m, faceCf * CFrame.new(0, 0, -0.25), 6, 6, accent)
	local g = gui(face, "SignGui", 40)
	local tile = text(g, "Glyph", "", 0.3, 0.05, 0.4, 0.3, C.Flash)
	tile.BackgroundTransparency = 0
	tile.BackgroundColor3 = accent
	text(g, "Name", string.upper(info.Name), 0.04, 0.38, 0.92, 0.2, C.Flash)
	text(g, "Perk", info.Desc, 0.06, 0.58, 0.88, 0.17, C.Flash)
	pill(g, "Price", price(key), 0.25, 0.8, 0.5, 0.15)
	-- the item on a small pedestal in front
	Mk.Util.cylinder(m, { Name = "Pedestal", Height = 1.2, Diameter = 2.4, CFrame = CFrame.new(0, 0.6, -2.4), Color = C.Cabinet, Material = M.Default }, true)
	local itemAt = CFrame.new(0, 1.2, -2.4)
	local items: { BasePart } = {}
	if key == "SpeedCoil" or key == "JumpCoil" then
		local coil: Model = (if key == "SpeedCoil" then Robux.buildSpeedCoil else Robux.buildJumpCoil)({ scale = 1.4, anchored = true })
		coil:PivotTo(itemAt)
		for _, d in coil:GetChildren() do
			d.Parent = m
			if d:IsA("BasePart") then
				table.insert(items, d)
			end
		end
		coil:Destroy()
	elseif key == "DoubleBalls" then
		for _, x in { -0.6, 0.6 } do
			table.insert(items, Mk.ball(m, "Item", 1.3, itemAt * CFrame.new(x, 0.65, 0), C.MegaBall, Theme.Ball.Material, false))
		end
	else
		table.insert(items, Mk.ball(m, "Item", 1.8, itemAt * CFrame.new(0, 0.9, 0), accent, M.Default, false))
	end
	for _, p in items do
		p:SetAttribute("Spin", 45)
	end
	return finish(m, face, opts)
end

-- Ticket Booth -----------------------------------------------------------------------------------------------------------

local PACKS = { "TicketHandful", "TicketBucket", "TicketCrate", "TicketVault" }

function Offers.buildTicketBooth(opts: Opts?): Model
	local m = model("TicketBooth")
	local B = O.Booth
	local counter = Mk.block(m, "Counter", Vector3.new(16, 4, 4), CFrame.new(0, 2, -1.5), B.Counter)
	Mk.block(m, "CounterTop", Vector3.new(16.6, 0.5, 4.6), CFrame.new(0, 4.25, -1.6), C.Backboard)
	Mk.block(m, "Back", Vector3.new(16, 9, 1), CFrame.new(0, 4.5, 3.5), B.Counter)
	for _, x in { -7.6, 7.6 } do
		Mk.block(m, "Post", Vector3.new(0.8, 9, 0.8), CFrame.new(x, 4.5, -3.2), B.Counter)
	end
	for i = 1, 4 do
		local x = -6 + (i - 1) * 4
		Mk.wedge(m, "Awning", Vector3.new(4, 1.5, 8.5), CFrame.new(x, 9.75, -0.25), B.Awning[(i - 1) % 2 + 1], M.Default, false)
	end
	Mk.neon(m, "RoofTrim", Vector3.new(16.4, 0.3, 0.3), CFrame.new(0, 9, -4.4), B.Trim).CastShadow = false
	-- the menu board on the back wall, facing the customers
	local menu = Mk.block(m, "Menu", Vector3.new(14, 4.4, 0.3), CFrame.new(0, 6.6, 2.85), O.SignFace, M.Default, false)
	local g = gui(menu, "MenuGui", 36)
	text(g, "Title", first(R.Signs.TicketBooth), 0.05, 0.02, 0.9, 0.22, B.Trim)
	for i, key in PACKS do
		local slot = Instance.new("Frame")
		slot.Name = "Slot_" .. key
		slot.BackgroundTransparency = 1
		slot.Position = UDim2.fromScale(0.02 + (i - 1) * 0.245, 0.28)
		slot.Size = UDim2.fromScale(0.23, 0.7)
		slot.Parent = g
		text(slot, "Name", string.upper((R.Products[key] or { Name = key }).Name), 0, 0, 1, 0.3, C.Flash)
		text(slot, "Amount", "", 0, 0.32, 1, 0.3, C.Gold)
		pill(slot, "Price", price(key), 0.1, 0.68, 0.8, 0.28)
	end
	-- the Daily Deal ribbon, tilted across the menu's corner (the client pulses it and moves it to today's slot)
	local rib = Mk.block(m, "DealRibbon", Vector3.new(4, 0.8, 0.2), CFrame.new(5.6, 8.6, 2.6) * CFrame.Angles(0, 0, math.rad(-14)), O.DealRibbon, M.Default, false)
	local rg = gui(rib, "RibbonGui", 40)
	text(rg, "Badge", R.Deal.Badge, 0, 0, 1, 1, C.Flash)
	-- a pile of 3 gold tickets on the counter
	for i, p in { Vector3.new(-5, 4.75, -1.8), Vector3.new(-4, 4.75, -1.2), Vector3.new(-4.5, 5.15, -1.5) } do
		Mk.block(m, "Ticket", Vector3.new(1.6, 0.3, 0.9), CFrame.new(p) * CFrame.Angles(0, math.rad(i * 25), 0), C.Gold, M.Default, false)
	end
	return finish(m, counter, opts)
end

-- Daily Deal board ---------------------------------------------------------------------------------------------------------

function Offers.buildDealBoard(opts: Opts?): Model
	local m = model("DealBoard")
	for _, x in { -4, 4 } do
		Mk.block(m, "Post", Vector3.new(0.6, 4, 0.6), CFrame.new(x, 2, 0.4), C.Cabinet)
	end
	local faceCf = CFrame.new(0, 7, 0)
	local face = Mk.block(m, "Face", Vector3.new(10, 6, 0.5), faceCf, O.SignFace)
	frame(m, faceCf * CFrame.new(0, 0, -0.25), 10, 6, O.DealRibbon)
	local g = gui(face, "DealGui", 36)
	text(g, "Title", R.Deal.Title, 0.05, 0.03, 0.9, 0.24, C.Flash)
	text(g, "Pack", "", 0.05, 0.3, 0.6, 0.22, C.Flash)
	text(g, "Badge", R.Deal.Badge, 0.66, 0.28, 0.3, 0.28, C.Gold)
	text(g, "EndsIn", "", 0.05, 0.62, 0.9, 0.2, C.Flash)
	return finish(m, face, opts)
end

-- Starter kiosk ---------------------------------------------------------------------------------------------------------

function Offers.buildStarterKiosk(opts: Opts?): Model
	local m = model("StarterKiosk")
	local S = O.Starter
	Mk.Util.cylinder(m, { Name = "Plinth", Height = 3, Diameter = 4, CFrame = CFrame.new(0, 1.5, 0), Color = C.Cabinet, Material = M.Default }, true)
	local ball = Mk.ball(m, "Sunburst", 3.2, CFrame.new(0, 4.8, 0), S.Body, M.Neon, false)
	ball:SetAttribute("Spin", 30)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Mk.wedge(m, "Ray", Vector3.new(0.3, 1.6, 1), CFrame.new(0, 4.8, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.pi / 2, 0), S.Rays, M.Default, false)
	end
	Mk.block(m, "SignPost", Vector3.new(0.5, 3, 0.5), CFrame.new(0, 3, 1.4), C.Cabinet, M.Default, false)
	local faceCf = CFrame.new(0, 8, 1.4)
	local face = Mk.block(m, "Face", Vector3.new(5, 2.4, 0.4), faceCf, O.SignFace)
	local g = gui(face, "KioskGui", 48)
	local lines = string.split(R.Starter.KioskSign, "\n")
	text(g, "Title", lines[1], 0.03, 0.02, 0.94, 0.34, S.Body)
	text(g, "EndsIn", "", 0.03, 0.38, 0.6, 0.26, S.Timer)
	pill(g, "Price", price("StarterBundle"), 0.62, 0.38, 0.35, 0.26)
	text(g, "Line", lines[2] or "", 0.03, 0.7, 0.94, 0.26, C.Flash)
	return finish(m, face, opts)
end

-- Carpet sign ------------------------------------------------------------------------------------------------------------

function Offers.buildCarpetSign(opts: Opts?): Model
	local m = model("CarpetSign")
	local accent = O.PassAccent.FlyingCarpet
	for _, x in { -3, 3 } do
		Mk.block(m, "Post", Vector3.new(0.6, 3, 0.6), CFrame.new(x, 1.5, 0.3), C.Cabinet)
	end
	local faceCf = CFrame.new(0, 5.5, 0)
	local face = Mk.block(m, "Face", Vector3.new(7, 5, 0.5), faceCf, O.SignFace)
	frame(m, faceCf * CFrame.new(0, 0, -0.25), 7, 5, accent)
	local g = gui(face, "SignGui", 40)
	local lines = string.split(R.Signs.CarpetSign, "\n")
	text(g, "Title", lines[1], 0.04, 0.05, 0.92, 0.3, C.Flash)
	text(g, "Name", lines[2] or "", 0.04, 0.38, 0.92, 0.24, accent)
	pill(g, "Price", price("FlyingCarpet"), 0.25, 0.7, 0.5, 0.22)
	local carpet: Model = Robux.buildCarpet({ scale = 0.5, anchored = true })
	carpet:PivotTo(CFrame.new(0, 9, -0.5) * CFrame.Angles(0, math.rad(90), 0))
	for _, d in carpet:GetChildren() do
		d.Parent = m
		if d:IsA("BasePart") then
			d:SetAttribute("Bob", true)
		end
	end
	carpet:Destroy()
	return finish(m, face, opts)
end

-- VIP rope ----------------------------------------------------------------------------------------------------------------

function Offers.buildVipRope(opts: Opts?): Model
	local m = model("VipRope")
	local V = O.VipRope
	Mk.block(m, "Carpet", Vector3.new(10, 0.2, 6), CFrame.new(0, 0.1, 0), C.Gold)
	local posts = { Vector3.new(-5, 0, -3), Vector3.new(0, 0, -3.6), Vector3.new(5, 0, -3) }
	for _, p in posts do
		Mk.Util.cylinder(m, { Name = "RopePost", Height = 3, Diameter = 0.5, CFrame = CFrame.new(p + Vector3.new(0, 1.5, 0)), Color = V.Post, Material = M.Default }, true)
		Mk.ball(m, "Cap", 0.8, CFrame.new(p + Vector3.new(0, 3.2, 0)), V.Post, M.Default, false)
	end
	for i = 1, 2 do
		Mk.beam(m, "Rope", posts[i] + Vector3.new(0, 2.6, 0), posts[i + 1] + Vector3.new(0, 2.6, 0), 0.3, 0.3, V.Rope, M.Default, false)
	end
	Mk.block(m, "SignPost", Vector3.new(0.5, 5, 0.5), CFrame.new(0, 2.5, 2.8), C.Cabinet, M.Default, false)
	local faceCf = CFrame.new(0, 6.2, 2.8)
	local face = Mk.block(m, "Face", Vector3.new(5, 2.4, 0.4), faceCf, O.SignFace)
	Mk.neon(m, "Frame", Vector3.new(5.4, 0.25, 0.3), faceCf * CFrame.new(0, -1.3, -0.2), V.Post).CastShadow = false
	local g = gui(face, "SignGui", 48)
	local lines = string.split(R.Signs.VipRope, "\n")
	text(g, "Title", lines[1], 0.03, 0.02, 0.6, 0.55, V.Post)
	pill(g, "Price", price("Vip"), 0.62, 0.12, 0.35, 0.36)
	text(g, "Line", lines[2] or "", 0.03, 0.6, 0.94, 0.36, C.Flash)
	return finish(m, face, opts)
end

return Offers
