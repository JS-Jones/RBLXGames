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
	Theme.Gems, Theme.GemAccent(k), Theme.Ring, Theme.DropLine   the 10 floor rings and the drop line
	Theme.Floors, Theme.Bands, Theme.Backdrop   floor names/bands, height-band lighting, sky-to-space backdrop
	Theme.Stairs, Theme.Stats, Theme.Abilities, Theme.FloorBanner, Theme.Teleport, Theme.BinLabel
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
	Mint = rgb(90, 230, 170),
	StairsLanding = rgb(225, 120, 40),
	Moon = rgb(225, 225, 240),
	MoonShade = rgb(180, 180, 205),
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

-- Gem ring shape (advisor ruling): faces the camera, in the board plane. Width scales with the upgrade.
Theme.Ring = { Width = 9, MaxHeight = 5, Tube = 0.6, Depth = 1, Segments = 12, MoveTime = 1.5, GuideTransparency = 0.8 }

-- Slide (restored by the owner, 2026-12-09): east side, outside the east stairs; ends by the Pile.
Theme.Slide = { Floor = rgb(255, 64, 160), Lip = rgb(255, 64, 160), CatchPad = rgb(255, 150, 50), RunOutMaxHeight = 1.5 }

-- Gem rings, one per floor (style.md "The 10 gems"). Index = floor. Names are proposals; Content owns the shown names.
-- Cycle = client hue tween: { a: Color3, b: Color3, period } or "Hue" (full rainbow, period). Inner = the Neon inner rim of a dark-bodied ring (Obsidian, Stardust).
Theme.Gems = {
	{ Name = "Golden", Color = rgb(255, 200, 40), Material = Enum.Material.Neon },
	{ Name = "Emerald", Color = rgb(40, 220, 110), Material = Enum.Material.Neon },
	{ Name = "Ruby", Color = rgb(240, 30, 70), Material = Enum.Material.Neon },
	{ Name = "Obsidian", Color = rgb(30, 20, 45), Material = Enum.Material.SmoothPlastic, Inner = rgb(255, 70, 200) },
	{ Name = "Diamond", Color = rgb(215, 250, 255), Material = Enum.Material.Neon, Sparkles = true },
	{ Name = "Sapphire", Color = rgb(40, 110, 255), Material = Enum.Material.Neon },
	{ Name = "Amethyst", Color = rgb(170, 80, 255), Material = Enum.Material.Neon },
	{ Name = "Moonstone", Color = rgb(200, 210, 255), Material = Enum.Material.Neon, Pulse = { 0.1, 0.35, 2 } },
	{ Name = "Stardust", Color = rgb(25, 20, 50), Material = Enum.Material.SmoothPlastic, Inner = rgb(150, 240, 255), Sparkles = true, SparkleColors = { rgb(255, 255, 255), rgb(150, 240, 255) } },
	{ Name = "Rainbow", Color = rgb(255, 80, 80), Material = Enum.Material.Neon, Cycle = { hue = true, period = 3, segmentOffset = true } },
}
-- The tag/accent colour for a gem (Obsidian and Stardust use their Neon inner rim so it reads on dark backgrounds).
function Theme.GemAccent(k: number): Color3
	local g = Theme.Gems[math.clamp(math.floor(k), 1, #Theme.Gems)]
	return g.Inner or g.Color
end
Theme.RingRestTransparency = 0.25
Theme.DropLine = { Width = 0.3, Above = rgb(255, 255, 255), Below = rgb(255, 200, 40), LitLight = 1.5, LitRange = 10 }

-- Floors: Theme.Floors[k] = { Name, Band }. The client tweens Theme.Bands[band] for the local player's floor.
Theme.Floors = {
	{ Name = "LOW", Band = "Sky" },
	{ Name = "MID", Band = "Sky" },
	{ Name = "HIGH", Band = "Sky" },
	{ Name = "EXTRA HIGH", Band = "Clouds" },
	{ Name = "REALLY HIGH", Band = "Clouds" },
	{ Name = "CRAZY HIGH", Band = "High" },
	{ Name = "SKY HIGH", Band = "High" },
	{ Name = "OVER THE MOON", Band = "Moon" },
	{ Name = "IN SPACE", Band = "Space" },
	{ Name = "AT THE TOP", Band = "Top" },
}

-- Height bands (style.md "Height bands"). Partial presets layered over Lighting.Base; Sky = Base. Tween 2 s.
-- Events (GoldenHour, Fever) add only ColorCorrection tint/saturation on top; the band owns ClockTime.
Theme.BandTween = 2
Theme.Bands = {
	Sky = {},
	Clouds = {
		Atmosphere = { Density = 0.1, Color = rgb(170, 210, 255) },
	},
	High = {
		Lighting = { ClockTime = 16.5 },
		Atmosphere = { Density = 0.05, Color = rgb(150, 170, 255) },
		ColorCorrection = { Saturation = 0.25 },
	},
	Moon = {
		Lighting = { ClockTime = 18.6, Brightness = 1.6 },
		Atmosphere = { Density = 0.03, Color = rgb(140, 120, 220) },
		ColorCorrection = { TintColor = rgb(230, 220, 255) },
	},
	Space = {
		Lighting = { ClockTime = 0.5, Brightness = 0.8, Ambient = rgb(90, 90, 140), OutdoorAmbient = rgb(110, 110, 160) },
		Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
		Sky = { StarCount = 5000 },
	},
	Top = {
		Lighting = { ClockTime = 0.5, Brightness = 0.8, Ambient = rgb(110, 100, 140), OutdoorAmbient = rgb(120, 115, 160) },
		Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
		Sky = { StarCount = 5000 },
		Bloom = { Intensity = 0.9 },
		ColorCorrection = { TintColor = rgb(255, 240, 220) },
	},
}

-- Backdrop (world-builder): cloud deck, moon, planets, stars, crown halo.
Theme.Backdrop = {
	CloudDeckY = 140,
	CloudDeckRadius = { 150, 400 },
	Moon = { Color = rgb(225, 225, 240), Shade = rgb(180, 180, 205), Diameter = 60 },
	Planets = { rgb(170, 90, 255), rgb(255, 64, 160) },
	Stars = { rgb(255, 255, 255), rgb(120, 235, 255) },
	StarRadius = { 300, 500 },
	Halo = rgb(255, 200, 40),
}

-- Stairs (style.md "Stair form"): two 10-wide lanes, mirrored per side.
Theme.Stairs = {
	Tread = rgb(255, 150, 50),
	Landing = rgb(225, 120, 40),
	Rail = rgb(190, 200, 220),
	Post = rgb(58, 40, 130),
	Rise = 1.5,
	Run = 3,
	LaneWidth = 10,
}

-- Stats (training stations, HUD bars, level-up pops)
Theme.Stats = {
	Strength = rgb(255, 64, 160),
	Speed = rgb(255, 150, 50),
	Jump = rgb(90, 230, 170),
}

-- Shop sections
Theme.Abilities = { Header = rgb(170, 90, 255), Card = rgb(40, 26, 80), UltimateStroke = "Hue" }

-- Screen banners and transitions
Theme.FloorBanner = { SlideIn = 0.15, Hold = 2.5, EdgeFlash = rgb(255, 255, 255) } -- colour = Theme.GemAccent(floor)
Theme.Teleport = { Fade = 0.15, FadeColor = rgb(22, 20, 54), Burst = rgb(255, 255, 255) }
-- Robux items (style.md model list). Icons: store/products/<id>.png; ImageIds holds uploaded ids (0 = not yet).
Theme.Tools = {
	SpeedCoil = { Coil = rgb(255, 150, 50), Grip = rgb(58, 40, 130), Cap = rgb(255, 200, 40), Rings = 6 },
	JumpCoil = { Coil = rgb(90, 230, 170), Grip = rgb(58, 40, 130), Cap = rgb(255, 255, 255), Rings = 6 },
	Carpet = { Body = rgb(255, 64, 160), Inner = rgb(170, 90, 255), Centre = rgb(255, 200, 40), Trim = rgb(255, 200, 40), BobAmp = 0.3, BobPeriod = 1.5 },
}
Theme.PassStand = { Counter = rgb(58, 40, 130), Trim = rgb(255, 200, 40), Awning = { rgb(255, 64, 160), rgb(255, 200, 40) } }
Theme.Products = { PriceTag = rgb(90, 220, 120), Owned = rgb(90, 230, 170), Header = rgb(255, 200, 40) }
Theme.BinLabel = { Pop = 1.4, FlashColor = rgb(255, 200, 40), FlashTime = 0.4 }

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
