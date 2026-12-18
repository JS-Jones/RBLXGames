--!strict
--[[
	Models/Pad: the classic step-on tycoon button (owner: world-builder; style.md "Tycoon pads").

	Pad.build(category, label, price, opts?): Model "Pad"
	        category: "Factory" | "Belt" | "Board" | "Bins" | "Gear" | "Rebirth" (Theme.Pads.Categories), or pass
	        opts.color (Area / Elemental pads use their area / element accent).
	        Parts (3): "Base" (Marble d 8.4 x 0.5, PrimaryPart), "Rim" (category colour d 7.6), "Top" (d 6.5 disc,
	        top at y 0.8). Starts in the NOT-affordable look (Top CliffDark SmoothPlastic, price red); the client
	        flips "Top" to Neon + pulse and enables the PointLight "Glow" when affordable (Pad.setAffordable).
	        BillboardGui "Label" (MaxDistance 80): TextLabels "Name" and "Price". ProximityPrompt "BuyPrompt" on
	        Base (HoldDuration 0, distance 12, no line of sight): the accessibility path.
	        Attribute Category, Color (the category colour). Base at y 0.
	Pad.setAffordable(model, on)   swaps the look (client or server)
	Pad.rebirth(opts?): Model "Rebirth"   the Rebirth Altar (see the function header). Parts: 14.
	opts: { anchored: boolean?, color: Color3? }
]]

local Mk = require(script.Parent.Mk)
local Content: any = require(script.Parent.Parent:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean?, color: Color3? }

local C, M = Mk.C, Mk.M
local TP = Mk.Theme.Pads
local UP = CFrame.Angles(0, 0, math.pi / 2)

local Pad = {}

function Pad.build(category: string?, label: string, price: number?, opts: Opts?): Model
	local o = opts or {}
	local color = o.color or TP.Categories[category or "Board"] or C.Gold
	local m = Instance.new("Model")
	m.Name = "Pad"
	local base = Mk.cyl(m, "Base", 0.5, TP.Diameter + 0.4, CFrame.new(0, 0.25, 0) * UP, TP.Base, TP.BaseMaterial)
	Mk.cyl(m, "Rim", 0.2, TP.Diameter - 0.4, CFrame.new(0, 0.6, 0) * UP, color, M.Default)
	local top = Mk.cyl(m, "Top", 0.3, TP.TopDiameter, CFrame.new(0, 0.65, 0) * UP, TP.Unaffordable.Top, TP.Unaffordable.TopMaterial)
	local glow = Mk.Util.light(top, color, TP.Affordable.LightRange, TP.Affordable.LightBrightness)
	glow.Name = "Glow"
	glow.Enabled = false
	local bb = Mk.board(base, "Label", Vector3.new(0, TP.Label.Offset + 1.5, 0), Vector2.new(9, 3.4), TP.Label.MaxDistance)
	Mk.text(bb, "Name", label, TP.Label.Name, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.56))
	Mk.text(bb, "Price", if price then Mk.money(price) else "", TP.Unaffordable.Price, UDim2.fromScale(0.1, 0.58), UDim2.fromScale(0.8, 0.42))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = "Buy"
	prompt.ObjectText = label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = base
	m:SetAttribute("Category", category or "")
	m:SetAttribute("Color", color)
	Mk.pivotAt(m, base, CFrame.new())
	return Mk.finish(m, base, o)
end

function Pad.setAffordable(m: Model, on: boolean)
	local top = m:FindFirstChild("Top")
	local base = m:FindFirstChild("Base")
	local color = m:GetAttribute("Color")
	if not (top and top:IsA("BasePart")) or typeof(color) ~= "Color3" then
		return
	end
	top.Color = if on then color else TP.Unaffordable.Top
	top.Material = if on then TP.Affordable.TopMaterial else TP.Unaffordable.TopMaterial
	local glow = top:FindFirstChild("Glow")
	if glow and glow:IsA("Light") then
		glow.Enabled = on
	end
	local bb = base and base:FindFirstChild("Label")
	local price = bb and bb:FindFirstChild("Price")
	if price and price:IsA("TextLabel") then
		price.TextColor3 = if on then TP.Affordable.Price else TP.Unaffordable.Price
	end
end

-- The Rebirth Altar (owner: GDD §8): a stepped Marble plinth (3 blocks), 4 Gold pillars, a Gold lintel ring, a
-- floating Gold orb with a light (attribute Spin for the client) and a sign: "Sign" SurfaceGui "Gui" (Front, toward
-- local -Z = the player) Line1/2 = Content.Signs.RebirthAltar; "Count" SurfaceGui (Line1) for the client's
-- RebirthCount ("$X / $1T"). 14 x 12 x 14, base y 0, front = local -Z. Parts: 14.
function Pad.rebirth(opts: Opts?): Model
	local R = Mk.Theme.Rebirth
	local m = Instance.new("Model")
	m.Name = "Rebirth"
	local base = Mk.block(m, "Step1", Vector3.new(14, 1, 14), CFrame.new(0, 0.5, 0), R.Plinth, M.Marble)
	Mk.block(m, "Step2", Vector3.new(11, 1, 11), CFrame.new(0, 1.5, 0), C.MarbleAlt, M.Marble)
	Mk.block(m, "Step3", Vector3.new(8, 1, 8), CFrame.new(0, 2.5, 0), R.Plinth, M.Marble)
	for _, p in { { -5.5, -5.5 }, { 5.5, -5.5 }, { -5.5, 5.5 }, { 5.5, 5.5 } } do
		Mk.cyl(m, "Pillar", 9, 1.4, CFrame.new(p[1], 1 + 4.5, p[2]) * UP, R.Pillar, M.Default)
	end
	for _, s in { -1, 1 } do
		Mk.block(m, "Lintel", Vector3.new(12.4, 0.8, 1.2), CFrame.new(0, 10.4, s * 5.5), R.Pillar, M.Default)
		Mk.block(m, "Lintel", Vector3.new(1.2, 0.8, 12.4), CFrame.new(s * 5.5, 10.4, 0), R.Pillar, M.Default)
	end
	local orb = Mk.ball(m, "Orb", 3.6, CFrame.new(0, 6.5, 0), R.Orb, M.Neon, false)
	orb.CastShadow = false
	local l = Mk.Util.light(orb, R.Orb, 18, 1.6)
	l.Name = "Glow"
	local sign = Mk.block(m, "Sign", Vector3.new(8, 2.6, 0.4), CFrame.new(0, 12.4, -5.5), R.Sign, M.Default)
	Mk.surface(sign, Enum.NormalId.Front, string.split(Content.Signs.RebirthAltar, "\n"), { R.Pillar, C.Text })
	local count = Mk.block(m, "Count", Vector3.new(6, 1.2, 0.3), CFrame.new(0, 3.6, -4.2), R.Sign, M.Default)
	Mk.surface(count, Enum.NormalId.Front, { "" }, { R.Bar }).Name = "Count"
	m:SetAttribute("Spin", 30)
	Mk.pivotAt(m, base, CFrame.new())
	return Mk.finish(m, base, opts)
end

return Pad
