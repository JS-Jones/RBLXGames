--!strict
--[[
	Models/Robux: the Robux pass items and the Pass Stand (owner: world-builder). style.md model list, Theme.Tools,
	Theme.PassStand. Every builder returns a Model built at the origin, base on y = 0, PrimaryPart set, welded,
	unanchored unless opts.anchored. opts.scale (default 1) scales every size and offset.

	buildSpeedCoil(opts?)  "SpeedCoil"  1.2 x 2.6 x 1.2 held tool. PrimaryPart "Handle" (the grip, the Tool's Handle
	buildJumpCoil(opts?)   "JumpCoil"   when the engineer parents the parts into a Tool): a Cabinet Cylinder grip, 6
	                       stacked Neon "Ring"s (O1.2 x 0.18, 0.25 gaps) in the coil colour, a Ball "Cap". Every part is
	                       Massless, CanCollide/CanQuery/CanTouch off. Pivot = the grip's bottom; the coil points +Y.
	buildCarpet(opts?)     "FlyingCarpet" 6 W x 0.4 x 9 L. PrimaryPart "Body" (Pink); Violet "Inner", Gold "Centre",
	                       4 Gold Neon "Trim" edges, 4 Gold Ball "Tassel"s, a white sparkle Trail "Sparkle" at the back
	                       (+Z; the carpet flies toward -Z). Massless, non-colliding (the server pivots the rider).
	                       Pivot = the body's bottom centre; a rider stands on y = 0.4.
	Robux.carpetBob(t): number   the gentle bob offset (Theme.Tools.Carpet.BobAmp, BobPeriod) a client adds while it flies
	buildPassStand(opts?)  "PassStand"  16 W x 10.6 H x 8 D, front = local -Z. PrimaryPart "Counter" (Cabinet), Gold Neon
	                       "Trim", 4 alternating Pink/Gold awning Wedges, a back "Board" with one "Pass_<Key>" display
	                       tile per Config.Monetization.Passes key (attributes Pass = key, KitAction = "Passes"; SurfaceGui
	                       "PassGui" with the name, the price and an "Icon" ImageLabel filled from Shared.ImageIds[key]
	                       when that module exists, else the coloured tile + text), and 3 "Pedestal"s on the counter
	                       showing a Speed Coil, a Jump Coil and a half-size carpet. World adds the prompt and the sign.
]]

local Shared = script.Parent.Parent
local Mk = require(script.Parent.Mk)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local Util = Mk.Util
local TT = Theme.Tools

local Robux = {}

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function held(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

-- Coils -----------------------------------------------------------------------------------------------------------------

local function coil(name: string, T: any, opts: Opts?): Model
	local s = (opts and opts.scale) or 1
	local m = model(name)
	local grip = Util.cylinder(m, {
		Name = "Handle",
		Height = 1.0 * s,
		Diameter = 0.55 * s,
		CFrame = CFrame.new(0, 0.5 * s, 0),
		Color = T.Grip,
		Material = M.Default,
	}, false)
	local y = 1.0 * s
	for _ = 1, T.Rings do
		Util.cylinder(m, {
			Name = "Ring",
			Height = 0.18 * s,
			Diameter = 1.2 * s,
			CFrame = CFrame.new(0, y + 0.09 * s, 0),
			Color = T.Coil,
			Material = M.Neon,
		}, false)
		y += 0.25 * s
	end
	Mk.ball(m, "Cap", 0.6 * s, CFrame.new(0, y + 0.3 * s, 0), T.Cap, M.Default, false)
	held(m)
	grip.PivotOffset = grip.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, grip, opts)
end

function Robux.buildSpeedCoil(opts: Opts?): Model
	return coil("SpeedCoil", TT.SpeedCoil, opts)
end

function Robux.buildJumpCoil(opts: Opts?): Model
	return coil("JumpCoil", TT.JumpCoil, opts)
end

-- Flying carpet ---------------------------------------------------------------------------------------------------------

function Robux.buildCarpet(opts: Opts?): Model
	local s = (opts and opts.scale) or 1
	local T = TT.Carpet
	local m = model("FlyingCarpet")
	local body = Mk.block(m, "Body", Vector3.new(6, 0.4, 9) * s, CFrame.new(0, 0.2 * s, 0), T.Body)
	Mk.block(m, "Inner", Vector3.new(4.6, 0.42, 7.6) * s, CFrame.new(0, 0.2 * s, 0), T.Inner)
	Mk.block(m, "Centre", Vector3.new(2, 0.44, 3) * s, CFrame.new(0, 0.2 * s, 0), T.Centre)
	for _, sx in { -1, 1 } do
		Mk.neon(m, "Trim", Vector3.new(0.3, 0.46, 9) * s, CFrame.new(sx * 2.85 * s, 0.2 * s, 0), T.Trim)
		Mk.neon(m, "Trim", Vector3.new(5.4, 0.46, 0.3) * s, CFrame.new(0, 0.2 * s, sx * 4.35 * s), T.Trim)
		for _, sz in { -1, 1 } do
			Mk.ball(m, "Tassel", 0.7 * s, CFrame.new(sx * 3.1 * s, 0.1 * s, sz * 4.7 * s), T.Trim, M.Default, false)
		end
	end
	-- a short white sparkle trail off the back edge
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA"
	a0.Position = Vector3.new(-2.4, 0.3, 4.5) * s
	a0.Parent = body
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailB"
	a1.Position = Vector3.new(2.4, 0.3, 4.5) * s
	a1.Parent = body
	local trail = Instance.new("Trail")
	trail.Name = "Sparkle"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.35
	trail.Color = ColorSequence.new(C.Flash)
	trail.LightEmission = 1
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Parent = body
	held(m)
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, body, opts)
end

function Robux.carpetBob(t: number): number
	local T = TT.Carpet
	return math.sin(t / T.BobPeriod * math.pi * 2) * T.BobAmp
end

-- Pass stand -------------------------------------------------------------------------------------------------------------

-- display order and tile colours (item colours from Theme)
-- (Auto-Pour is off sale: no tile)
local PASS_ORDER = { "DoubleTickets", "DoubleBalls", "SpeedCoil", "JumpCoil", "FlyingCarpet", "AllFloors", "Vip" }
local PASS_COLOR = {
	DoubleTickets = C.Gold,
	DoubleBalls = C.MegaBall,
	SpeedCoil = TT.SpeedCoil.Coil,
	JumpCoil = TT.JumpCoil.Coil,
	FlyingCarpet = TT.Carpet.Body,
	AllFloors = C.Pink,
	Vip = C.Violet,
}
Robux.PassOrder = PASS_ORDER

local function imageIds(): any
	local mod = Shared:FindFirstChild("ImageIds")
	if mod and mod:IsA("ModuleScript") then
		local ok, ids = pcall(require, mod)
		if ok and type(ids) == "table" then
			return ids
		end
	end
	return nil
end

local function tile(part: BasePart, key: string, ids: any)
	local info = Content.Robux.Passes[key]
	local pass = Config.Monetization.Passes[key]
	local color = PASS_COLOR[key] or C.Gold
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PassGui"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = C.Backboard
	frame.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 8
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundColor3 = color
	icon.BackgroundTransparency = 0.25
	icon.Size = UDim2.fromScale(0.62, 0.48)
	icon.Position = UDim2.fromScale(0.19, 0.07)
	local id = ids and ids[key]
	if type(id) == "number" and id > 0 then
		icon.Image = "rbxassetid://" .. id
		icon.BackgroundTransparency = 1
	end
	icon.Parent = frame
	local function label(name: string, text: string, y: number, h: number, c: Color3)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.92, h)
		t.Position = UDim2.fromScale(0.04, y)
		t.Font = Theme.Font
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = c
		local st = Instance.new("UIStroke")
		st.Color = C.TextStroke
		st.Thickness = 2
		st.Parent = t
		t.Parent = frame
	end
	label("PassName", info and info.Name or key, 0.58, 0.2, C.Text)
	label("Price", string.format(Content.Robux.Buy, pass and pass.robux or 0), 0.78, 0.18, Theme.Products.PriceTag)
	gui.Parent = part
end

function Robux.buildPassStand(opts: Opts?): Model
	local m = model("PassStand")
	local P = Theme.PassStand
	local counter = Mk.block(m, "Counter", Vector3.new(16, 4, 4), CFrame.new(0, 2, 0), P.Counter)
	Mk.block(m, "CounterTop", Vector3.new(17, 0.6, 5), CFrame.new(0, 4.3, -0.2), C.Backboard)
	local trim = Mk.neon(m, "Trim", Vector3.new(16.2, 0.4, 0.3), CFrame.new(0, 3.3, -2.05), P.Trim)
	trim.CastShadow = false
	for _, sx in { -1, 1 } do
		Mk.block(m, "Post", Vector3.new(1.2, 9.8, 1.2), CFrame.new(sx * 8, 4.9, 3), P.Counter)
	end
	local board = Mk.block(m, "Board", Vector3.new(16, 5.4, 0.6), CFrame.new(0, 7.1, 3.1), C.Backboard)
	board.CastShadow = true
	-- the awning: 4 Wedges sloping down toward the customers, alternating Pink / Gold
	for i = 1, 4 do
		local x = -6.75 + (i - 1) * 4.5
		Mk.wedge(m, "Awning", Vector3.new(4.5, 1.4, 7.5), CFrame.new(x, 10.5, -0.4), P.Awning[(i - 1) % 2 + 1], M.Default, false)
	end
	-- one display tile per pass on the back board, facing the customers
	local ids = imageIds()
	local n = #PASS_ORDER
	local tw = 2.0
	for i, key in PASS_ORDER do
		local x = (i - (n + 1) / 2) * (tw + 0.2)
		local t = Mk.block(m, "Pass_" .. key, Vector3.new(tw, 2.6, 0.2), CFrame.new(x, 8.2, 2.7), C.Backboard, M.Default, false)
		t:SetAttribute("Pass", key)
		t:SetAttribute("KitAction", "Passes")
		tile(t, key, ids)
	end
	-- 3 pedestals on the counter with the real items
	local items = {
		{ x = -5, build = Robux.buildSpeedCoil, s = 1.3 },
		{ x = 0, build = Robux.buildCarpet, s = 0.5 },
		{ x = 5, build = Robux.buildJumpCoil, s = 1.3 },
	}
	for _, it in items do
		Util.cylinder(m, {
			Name = "Pedestal",
			Height = 0.8,
			Diameter = 2.6,
			CFrame = CFrame.new(it.x, 5.0, 0.4),
			Color = P.Trim,
			Material = M.Default,
		}, false)
		local item: Model = it.build({ scale = it.s, anchored = true })
		local cf = CFrame.new(it.x, 5.4, 0.4)
		if it.build == Robux.buildCarpet then
			cf = cf * CFrame.Angles(0, math.rad(90), math.rad(-12)) * CFrame.new(0, 0.6, 0)
		end
		item:PivotTo(cf)
		for _, d in item:GetChildren() do
			d.Parent = m
		end
		item:Destroy()
	end
	counter.PivotOffset = counter.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, counter, opts)
end

return Robux
