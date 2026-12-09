--!strict
--[[
	Theme: every visual token for Mega Ball Drop (owner: art-director). Mirrors design/style.md.
	Pass this table straight to Kit builders: Kit.World.Util.theme(Theme) and Kit.Shared.Theme.merge(Theme) pick up
	the kit token names (Floor, Panel, Accent, Glow, Shop, Text, ...) that are included in Theme.Colors below.

	Theme.Colors         { [token]: Color3 }  (core palette, support tokens, kit aliases)
	Theme.Bins           { Color3 } x 11, index 1..11 left to right (symmetric ramp; 6 = centre)
	Theme.BinTier(i)     -> number 1..6 (edge = 1, centre = 6)
	Theme.Jackpot        { Body, Rim, Light }
	Theme.Materials      { [token]: Enum.Material }
	Theme.Lighting       { Base, GoldenHour, Fever }: each { Lighting = {props}, Atmosphere = {props},
	                     ColorCorrection = {props}, Bloom = {props}, SunRays = {props}? } for the environment to apply
	Theme.Fall           fall-stage visuals (vignette colour/transparency, shake, flash) keyed by stage name
	Theme.Combo          { { at: number, color: Color3 } } combo ladder colours
	Theme.Ball           Mega Ball sizes, stack rules and Supersize tier colours
	Theme.UI             fonts, radius, stroke, padding, text sizes, button sizes
	Theme.Font, Theme.FontBody, Theme.Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

Theme.Colors = {
	-- Core palette (style.md "Palette")
	Cabinet = rgb(58, 40, 130),
	Backboard = rgb(22, 20, 54),
	Peg = rgb(120, 235, 255),
	Pink = rgb(255, 64, 160),
	Gold = rgb(255, 200, 40),
	Stairs = rgb(255, 150, 50),
	Plaza = rgb(248, 234, 206),
	PlazaAlt = rgb(236, 214, 180),
	MegaBall = rgb(250, 250, 255),
	-- Support (scenery only)
	Grass = rgb(110, 205, 120),
	GrassDark = rgb(80, 170, 105),
	Hill = rgb(130, 175, 215),
	TreeTrunk = rgb(150, 100, 70),
	Cloud = rgb(255, 255, 255),
	Metal = rgb(190, 200, 220),
	Flash = rgb(255, 255, 255),
	Violet = rgb(170, 90, 255),
	-- Kit World aliases (Kit.World.Util tokens)
	Floor = rgb(248, 234, 206),
	FloorAlt = rgb(236, 214, 180),
	Trim = rgb(255, 64, 160),
	Wall = rgb(58, 40, 130),
	WallDark = rgb(22, 20, 54),
	Panel = rgb(22, 20, 54),
	Accent = rgb(255, 200, 40),
	Glow = rgb(120, 235, 255),
	Shop = rgb(255, 64, 160),
	Collection = rgb(170, 90, 255),
	Play = rgb(255, 150, 50),
	Silver = rgb(205, 218, 235),
	Bronze = rgb(222, 140, 80),
	Text = rgb(255, 255, 255),
	TextStroke = rgb(22, 20, 54),
	Plant = rgb(110, 205, 120),
	Pot = rgb(255, 150, 50),
	Spawn = rgb(255, 150, 50),
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = rgb(255, 64, 160),
	TextDim = rgb(200, 205, 235),
	PanelDark = rgb(14, 12, 36),
	Good = rgb(90, 220, 120),
	Bad = rgb(255, 80, 100),
	Warn = rgb(255, 150, 50),
	Coin = rgb(255, 200, 40),
}

-- Prize Bin tier colours, edge (1) to centre (6)
local BinTier = {
	rgb(80, 140, 255), -- 1 blue
	rgb(60, 200, 230), -- 2 teal
	rgb(90, 220, 120), -- 3 green
	rgb(250, 220, 60), -- 4 yellow
	rgb(255, 140, 40), -- 5 orange
	rgb(255, 50, 90), -- 6 hot red (centre)
}
Theme.BinTierColors = BinTier

function Theme.BinTier(i: number): number
	return 6 - math.abs(6 - math.clamp(math.floor(i), 1, 11))
end

Theme.Bins = {} :: { Color3 }
for i = 1, 11 do
	Theme.Bins[i] = BinTier[Theme.BinTier(i)]
end

Theme.Jackpot = {
	Body = rgb(255, 200, 40),
	Rim = rgb(255, 255, 255),
	Light = rgb(255, 210, 90),
	LightRange = 14,
}

Theme.Materials = {
	Default = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Metal = Enum.Material.Metal,
	Glass = Enum.Material.Glass,
	-- Kit World aliases
	Floor = Enum.Material.SmoothPlastic,
	Trim = Enum.Material.SmoothPlastic,
	Wall = Enum.Material.SmoothPlastic,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.SmoothPlastic,
}

-- Gold Ring look (advisor ruling): faces the camera, in the board plane at y 34. Width scales with the upgrade.
Theme.Ring = { Width = 9, MaxHeight = 5, Tube = 0.6, Depth = 1, Segments = 12, MoveTime = 1.5, GuideTransparency = 0.8 }

-- Slide and run-out (style.md "Layout notes")
Theme.Slide = { Floor = rgb(255, 64, 160), Lip = rgb(255, 64, 160), CatchPad = rgb(255, 150, 50), RunOutMaxHeight = 1.5 }

Theme.GlassFront = { Transparency = 0.9, Color = rgb(120, 235, 255) }

Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 14,
			Brightness = 2.6,
			Ambient = rgb(110, 110, 135),
			OutdoorAmbient = rgb(150, 150, 175),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.2,
			GlobalShadows = true,
			FogEnd = 100000,
		},
		Atmosphere = {
			Density = 0.22,
			Offset = 0.05,
			Color = rgb(200, 225, 255),
			Decay = rgb(110, 150, 215),
			Glare = 0.15,
			Haze = 0.8,
		},
		ColorCorrection = { Saturation = 0.15, Contrast = 0.08, Brightness = 0.02, TintColor = rgb(255, 255, 255) },
		Bloom = { Intensity = 0.5, Size = 24, Threshold = 1.4 },
		SunRays = { Intensity = 0.04, Spread = 0.6 },
	},
	GoldenHour = {
		Lighting = { ClockTime = 17.4, Brightness = 2.2, OutdoorAmbient = rgb(190, 150, 120) },
		Atmosphere = { Color = rgb(255, 210, 160) },
		ColorCorrection = { TintColor = rgb(255, 235, 200), Saturation = 0.2 },
		Bloom = { Intensity = 0.6 },
		Tween = 3,
	},
	Fever = {
		ColorCorrection = { Saturation = 0.35, TintColor = rgb(255, 230, 245) },
		Bloom = { Intensity = 0.9 },
		PegRest = rgb(255, 64, 160),
		Tween = 1,
	},
}

-- Fall feedback (client). Vignette = 4 edge Frames with UIGradient; transparency is the edge's strongest value.
Theme.Fall = {
	Pour = { Vignette = rgb(120, 235, 255), VignetteT = 0.85, Fov = 78, Shake = 0 },
	Fall = { Vignette = rgb(120, 235, 255), VignetteT = 0.8, Shake = 0.05, Sparks = 4 },
	Hot = { Vignette = rgb(255, 64, 160), VignetteT = 0.7, Shake = 0.15, Sparks = 4, Bloom = 0.8, TintFlash = true },
	Blazing = { Vignette = rgb(255, 200, 40), VignetteT = 0.6, Shake = 0.3, Sparks = 6, Saturation = 0.35, TintFlash = true },
	LastRows = { VignetteT = 0.5, Dolly = 0.4, Contrast = 0.18 }, -- applies when the lowest ball is within LastRowsCount rows of the bins,
	BinReveal = { FlashT = 0.75, FlashTime = 0.12 }, -- colour = that bin's Theme.Bins colour
	Slam = { Flash = rgb(255, 255, 255), FlashTo = rgb(255, 200, 40), FlashT = 0.6, FlashTime = 0.15, Shake = 0.5 },
	Jackpot = {
		Freeze = 0.6,
		Saturation = -0.7,
		Highlight = rgb(255, 200, 40),
		Flash = rgb(255, 255, 255),
		FlashFade = 0.25,
		Vignette = rgb(255, 200, 40),
		VignetteT = 0.4,
	},
	PegFlash = { Color = rgb(255, 255, 255), Hold = 0.08, Fade = 0.25 },
	TintFlashFromCombo = 25,
	HotAt = 25,
	BlazingAt = 50,
	LastRowsCount = 3,
	ParticleCap = 300,
	Confetti = BinTier,
	Tickets = { rgb(255, 200, 40), rgb(250, 250, 255) },
}

Theme.Combo = {
	{ at = 10, color = rgb(120, 235, 255) },
	{ at = 25, color = rgb(255, 64, 160) },
	{ at = 50, color = rgb(255, 200, 40) },
	{ at = 100, color = rgb(255, 245, 200) },
}

Theme.Ball = {
	Diameter = 5, -- dropped balls are always this size
	HeadGap = 0.3, -- carried ball bottom above the head
	StackScale = 0.9, -- each ball up the stack
	StackVisible = 6,
	WobbleDeg = 6,
	WobblePeriod = 1.2,
	SupersizeGrow = 0.4,
	SupersizeMax = 7,
	Material = Enum.Material.SmoothPlastic,
	Gold = { Color = rgb(255, 200, 40), Material = Enum.Material.Neon },
	Tiers = { -- Supersize level 0..5+ (index = level + 1)
		rgb(250, 250, 255),
		rgb(90, 220, 120),
		rgb(60, 200, 230),
		rgb(80, 140, 255),
		rgb(170, 90, 255),
		rgb(255, 200, 40),
	},
	TierNeonBandFrom = 5,
}

Theme.UI = {
	Font = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	Radius = 14,
	StrokeThickness = 3,
	StrokeColor = rgb(58, 40, 130),
	TextStroke = rgb(22, 20, 54),
	TextStrokeThickness = 2,
	Padding = 12,
	PanelColor = rgb(22, 20, 54),
	PanelTransparency = 0.08,
	Primary = rgb(255, 64, 160),
	Buy = rgb(255, 200, 40),
	Secondary = rgb(120, 235, 255),
	ButtonStroke = rgb(255, 255, 255),
	ButtonStrokeTransparency = 0.4,
	TextSizes = { Slam = 110, Tally = 64, Big = 40, Body = 24, Small = 18 },
	ButtonHeight = 56,
	MinTouch = 44,
	DropButton = 132,
	PopScale = 1.25,
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
