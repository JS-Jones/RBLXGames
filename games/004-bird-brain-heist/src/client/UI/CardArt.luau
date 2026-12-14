--!strict
--[[
	CardArt: card icons and card faces drawn from UI frames (style.md "Card art": no images needed). Client only.

	CardArt.icon(parent, id, props?): Frame       a navy icon disc with the card's mark (shapes + a FredokaOne glyph)
	CardArt.card(parent, card: HudMath.Card, props?): (Frame, Map)
		the draft card: navy face, rarity frame + ribbon (rarity name), side header strip (magenta pigeon / red
		turret), icon disc, name, one-line effect, a stack badge. Returns (root, parts { face, badge, effect, glow,
		back, scale }) so Draft can animate the deal, flip and pick.
	CardArt.chip(parent, card, n, props?): Frame  a 36 px owned-card chip (icon + "x2")
]]

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local CardArt = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local C = Theme.Colors
local UI = Theme.UI

local function apply(inst: Instance, props: Map?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

local function dot(parent: Instance, x: number, y: number, s: number, color: Color3, hollow: boolean?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(s, s)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = if hollow then 1 else 0
	Style.round(f)
	if hollow then
		local st = Instance.new("UIStroke")
		st.Color = color
		st.Thickness = 3
		st.Parent = f
	end
	f.Parent = parent
	return f
end

local function glyph(parent: Instance, text: string, color: Color3, size: number?, y: number?)
	Style.text(parent, text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y or 0.5),
		Size = UDim2.fromScale(size or 0.8, size or 0.8),
		TextColor3 = color,
		TextStrokeColor3 = C.Ink,
	}, UI.Font, 60)
end

-- every M1 card has its own mark; M2 / unknown ids fall back to the first letter
local MARKS: { [string]: (Frame) -> () } = {
	SpeedFeathers = function(f)
		glyph(f, ">>>", C.KeyCyan, 0.8)
	end,
	FeatherShield = function(f)
		dot(f, 0.5, 0.5, 0.7, C.KeyCyan, true)
		glyph(f, "+", C.White, 0.5)
	end,
	PoopBomb = function(f)
		dot(f, 0.5, 0.68, 0.5, C.SplatWhite)
		dot(f, 0.5, 0.46, 0.36, C.SplatWhite)
		dot(f, 0.5, 0.28, 0.22, C.SplatWhite)
	end,
	DashPlus = function(f)
		glyph(f, ">>", C.KeyCyan, 0.62, 0.46)
		glyph(f, "+1", C.White, 0.38, 0.78)
	end,
	SmallerBird = function(f)
		dot(f, 0.5, 0.5, 0.72, C.PigeonSlate, true)
		dot(f, 0.5, 0.5, 0.3, C.KeyCyan)
	end,
	Invisibility = function(f)
		local r = dot(f, 0.5, 0.5, 0.66, C.KeyCyan, true)
		local st = r:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = 0.5
		end
		glyph(f, "?", C.White, 0.5)
	end,
	SecondChance = function(f)
		dot(f, 0.5, 0.5, 0.7, C.White, true)
		glyph(f, "+1", C.White, 0.5)
	end,
	FasterReload = function(f)
		dot(f, 0.5, 0.5, 0.72, C.LaserRed, true)
		glyph(f, "<<", C.White, 0.44)
	end,
	BiggerShells = function(f)
		dot(f, 0.5, 0.5, 0.64, C.SplatWhite)
	end,
	FasterShot = function(f)
		dot(f, 0.66, 0.5, 0.34, C.SplatWhite)
		glyph(f, "=", C.LaserRed, 0.5)
		local l = f:FindFirstChildOfClass("TextLabel")
		if l then
			l.Position = UDim2.fromScale(0.32, 0.5)
		end
	end,
	SplashShot = function(f)
		dot(f, 0.5, 0.5, 0.76, C.LaserRed, true)
		dot(f, 0.5, 0.5, 0.3, C.SplatWhite)
	end,
	RadarPing = function(f)
		dot(f, 0.5, 0.5, 0.8, C.LaserRed, true)
		dot(f, 0.5, 0.5, 0.46, C.LaserRed, true)
		dot(f, 0.5, 0.5, 0.14, C.White)
	end,
	DoubleShot = function(f)
		dot(f, 0.34, 0.42, 0.3, C.SplatWhite)
		dot(f, 0.66, 0.42, 0.3, C.SplatWhite)
		glyph(f, "V", C.LaserRed, 0.36, 0.78)
	end,
	Barrage = function(f)
		for i, p in { { 0.3, 0.32 }, { 0.62, 0.28 }, { 0.46, 0.52 }, { 0.74, 0.58 }, { 0.32, 0.72 } } do
			dot(f, p[1], p[2], if i == 3 then 0.26 else 0.2, C.SplatWhite)
		end
	end,
}

function CardArt.icon(parent: Instance, id: string, props: Map?): Frame
	local disc = Instance.new("Frame")
	disc.Name = "Icon"
	disc.BackgroundColor3 = C.Ink
	disc.BorderSizePixel = 0
	Style.round(disc)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = disc
	apply(disc, props)
	disc.Parent = parent
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.BackgroundTransparency = 1
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(0.8, 0.8)
	mark.Parent = disc
	local fn = MARKS[id] or MARKS[HudMath.canon(id)]
	if fn then
		local ok = pcall(fn, mark)
		if not ok then
			glyph(mark, string.sub(id, 1, 1), C.White)
		end
	else
		glyph(mark, string.sub(id, 1, 1), C.White)
	end
	return disc
end

function CardArt.card(parent: Instance, card: Map, props: Map?): (Frame, Map)
	local D = UI.Draft
	local rc = Theme.Rarity[card.rarity] or Theme.Rarity.Common
	local fx = Theme.RarityFx[card.rarity] or {}

	local root = Instance.new("Frame")
	root.Name = "Card_" .. card.id
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	apply(root, props)
	root.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Name = "CardScale"
	scale.Parent = root

	-- soft glow behind (Rare+)
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.new(1, 22, 1, 22)
	glow.BackgroundColor3 = rc
	glow.BackgroundTransparency = if fx.Glow then 0.55 else 1
	glow.BorderSizePixel = 0
	Style.corner(glow, UI.Radius + 8)
	glow.Parent = root

	-- the face (rarity frame = background colour; navy inset)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = rc
	face.BorderSizePixel = 0
	Style.corner(face, UI.Radius)
	Style.stroke(face, C.Ink, 3)
	face.Parent = root
	if fx.Gradient then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(fx.Gradient[1], fx.Gradient[2])
		g.Rotation = 60
		g.Parent = face
	end
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.new(0, D.FrameThickness, 0, D.FrameThickness)
	inner.Size = UDim2.new(1, -2 * D.FrameThickness, 1, -2 * D.FrameThickness)
	inner.BackgroundColor3 = D.Face
	inner.BorderSizePixel = 0
	inner.ClipsDescendants = true
	Style.corner(inner, UI.Radius - 4)
	inner.Parent = face

	-- side header strip + rarity ribbon
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.fromScale(1, 0.13)
	header.BackgroundColor3 = if card.side == "turret" then D.TurretHeader else D.PigeonHeader
	header.BorderSizePixel = 0
	header.Parent = inner
	Style.text(header, Ctx.Content.Rarity[card.rarity] or card.rarity, {
		Name = "Rarity",
		Position = UDim2.fromScale(0.05, 0.12),
		Size = UDim2.fromScale(0.9, 0.76),
	}, UI.FontBody, 20)
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.Position = UDim2.fromScale(0, 0.13)
	ribbon.Size = UDim2.fromScale(1, 0.025)
	ribbon.BackgroundColor3 = rc
	ribbon.BorderSizePixel = 0
	ribbon.Parent = inner

	-- icon disc
	CardArt.icon(inner, card.id, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromScale(0.46, 0.46),
	})
	local name = Style.text(inner, card.name, {
		Name = "CardName",
		Position = UDim2.fromScale(0.05, 0.56),
		Size = UDim2.fromScale(0.9, 0.13),
	}, UI.Font, D.NameSize)
	name.TextWrapped = true
	local effect = Style.text(inner, card.desc, {
		Name = "Effect",
		Position = UDim2.fromScale(0.07, 0.7),
		Size = UDim2.fromScale(0.86, 0.15),
		TextColor3 = UI.TextDim,
		TextStrokeTransparency = 1,
	}, UI.FontBody, D.EffectSize)
	effect.TextWrapped = true

	-- stack badge
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.fromScale(0.5, 0.865)
	badge.Size = UDim2.fromScale(0.6, 0.1)
	badge.BackgroundColor3 = C.Ink
	badge.BorderSizePixel = 0
	Style.corner(badge, 8)
	badge.Parent = inner
	local badgeText = Style.text(badge, "", {
		Name = "Text",
		Position = UDim2.fromScale(0.05, 0.1),
		Size = UDim2.fromScale(0.9, 0.8),
	}, UI.FontBody, 20)

	-- the card back (shown during the deal, before the flip)
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = C.PanelNavyDark or C.Ink
	back.BorderSizePixel = 0
	back.ZIndex = 5
	Style.corner(back, UI.Radius)
	Style.stroke(back, if card.side == "turret" then D.TurretHeader else D.PigeonHeader, 4)
	back.Parent = root
	local mark = Style.text(back, "?", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.4),
		TextColor3 = if card.side == "turret" then D.TurretHeader else D.PigeonHeader,
		ZIndex = 6,
	}, UI.Font, 120)
	mark.ZIndex = 6

	-- shine sweep (Epic+)
	local shine: Frame? = nil
	if fx.Shine then
		local sh = Instance.new("Frame")
		sh.Name = "Shine"
		sh.BackgroundColor3 = C.White
		sh.BackgroundTransparency = 0.75
		sh.BorderSizePixel = 0
		sh.Rotation = 20
		sh.Size = UDim2.new(0.18, 0, 1.6, 0)
		sh.Position = UDim2.fromScale(-0.4, -0.3)
		sh.ZIndex = 4
		sh.Parent = inner
		shine = sh
	end

	return root, {
		face = face,
		inner = inner,
		badge = badge,
		badgeText = badgeText,
		effect = effect,
		glow = glow,
		back = back,
		scale = scale,
		shine = shine,
		rarityColor = rc,
	}
end

function CardArt.chip(parent: Instance, card: Map, n: number, props: Map?): Frame
	local rc = Theme.Rarity[card.rarity] or Theme.Rarity.Common
	local f = Instance.new("Frame")
	f.Name = "Chip_" .. card.id
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = 0.05
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(UI.PassiveChip.Size, UI.PassiveChip.Size)
	Style.round(f)
	Style.stroke(f, rc, 2)
	apply(f, props)
	f.Parent = parent
	CardArt.icon(f, card.id, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
	})
	if n > 1 then
		local b = Style.text(f, "x" .. tostring(n), {
			Name = "Count",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1.15, 1.1),
			Size = UDim2.fromScale(0.62, 0.46),
			ZIndex = 3,
		}, UI.Font, 18)
		b.ZIndex = 3
	end
	return f
end

return CardArt
