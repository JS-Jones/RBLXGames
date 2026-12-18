--!strict
--[[
	Theme: every visual token for Rock Tycoon (owner: art-director). Mirrors design/style.md.
	Follows game 002's Theme pattern. Pass it straight to Kit builders: Kit.World.Util.theme(Theme) and
	Kit.Shared.Theme.merge(Theme) pick up the kit token names (Floor, Panel, Accent, Glow, Shop, Text, ...) in Theme.Colors.

	Theme.Colors            { [token]: Color3 }  (core palette, support tokens, kit aliases)
	Theme.BinTierColors     { Color3 } x 6, edge (1) to centre (6)
	Theme.BinTier(i, n)     -> 1..6 for bin i of n (symmetric; centre = 6, edges = 1)
	Theme.BinColor(i, n)    -> Color3 for bin i of n
	Theme.Jackpot           { Body, Rim, Light, LightRange }
	Theme.Materials         { [token]: Enum.Material }
	Theme.Ores              { [tier]: { Label, Rock, RockMaterial, Ore, OreMaterial, Neon, Reflectance?, Light?, Emit?, Sparkles? } }
	Theme.OreOrder          { tier names, Stone .. Diamond }
	Theme.Balls             { [kind]: { Color, Material, Reflectance?, Band?, Emit?, Light?, Sparkles?, Cycle? } }
	Theme.Gates             { Color3 } multiplier gate inner-frame colours, by gate index along the belt
	Theme.Pads              tycoon pad look: categories, states, label, build-in animation
	Theme.Factory, Theme.Belt, Theme.Platform, Theme.Ledge, Theme.Board, Theme.Elements   core machine pieces
	Theme.Pickaxes, Theme.Backpacks   gear colours by level (index = level)
	Theme.Areas             { [area]: { Name, Accent, Landmark } } trail lanterns, gate signs, banners
	Theme.Elementals        { [element]: { Name, Body, Accent, ... } } late-game producers
	Theme.Lighting          { Base, GoldHour, DoubleSmelt, Fever }: { Lighting, Atmosphere, ColorCorrection, Bloom, SunRays? }
	Theme.Zones             { [zone]: partial preset over Lighting.Base } applied by the client from ZoneVolume parts
	Theme.Fall, Theme.Combo, Theme.Ball   002's drop visuals, retinted
	Theme.Offers, Theme.Goals, Theme.Tooltip, Theme.Rebirth, Theme.Banner
	Theme.UI                fonts, radius, stroke, padding, text sizes, button sizes
	Theme.Font, Theme.FontBody, Theme.Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

Theme.Colors = {
	-- Core palette (style.md "Palette")
	Cliff = rgb(126, 120, 114), -- warm grey (v40 art fix: was cool blue-grey and read flat)
	Marble = rgb(228, 222, 210),
	MarbleAlt = rgb(210, 202, 188),
	Board = rgb(38, 42, 58),
	Gold = rgb(232, 186, 70),
	Forge = rgb(196, 110, 62),
	Ember = rgb(255, 130, 50),
	Buy = rgb(96, 196, 120),
	Gate = rgb(96, 196, 220),
	-- Support (scenery only)
	BoardStone = rgb(214, 206, 192), -- pale warm marble board backing (v40 fix: 74, 80, 96 rendered near-black)
	Strata = rgb(176, 146, 112), -- muted sandstone cliff bands
	StrataClay = rgb(150, 118, 100), -- third band tone (clay), so bands don't alternate 2 colours only
	PegGold = rgb(196, 140, 36), -- deeper antique gold so pegs read on the pale backing
	CliffDark = rgb(94, 88, 86),
	CliffLight = rgb(164, 154, 140),
	Grass = rgb(118, 150, 100),
	GrassDark = rgb(92, 124, 84),
	Pine = rgb(70, 110, 80),
	Snow = rgb(232, 236, 242),
	Wood = rgb(130, 92, 64),
	Rubber = rgb(48, 48, 56),
	Steel = rgb(150, 156, 170),
	Brick = rgb(150, 80, 60),
	River = rgb(90, 130, 170),
	Haze = rgb(120, 140, 170),
	Flash = rgb(255, 255, 255),
	BinRed = rgb(215, 85, 100),
	Gear = rgb(90, 170, 170),
	Unaffordable = rgb(220, 110, 100),
	StrokeSlate = rgb(70, 74, 92),
	-- Kit World aliases (Kit.World.Util tokens)
	Floor = rgb(228, 222, 210),
	FloorAlt = rgb(210, 202, 188),
	Trim = rgb(232, 186, 70),
	Wall = rgb(126, 120, 114),
	WallDark = rgb(94, 88, 86),
	Panel = rgb(38, 42, 58),
	Accent = rgb(232, 186, 70),
	Glow = rgb(96, 196, 220),
	Shop = rgb(96, 196, 120),
	Collection = rgb(90, 170, 170),
	Play = rgb(196, 110, 62),
	Silver = rgb(205, 212, 225),
	Bronze = rgb(205, 135, 80),
	Text = rgb(255, 255, 255),
	TextStroke = rgb(38, 42, 58),
	Plant = rgb(118, 150, 100),
	Pot = rgb(130, 92, 64),
	Spawn = rgb(232, 186, 70),
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = rgb(96, 196, 220),
	TextDim = rgb(200, 204, 218),
	PanelDark = rgb(26, 28, 40),
	Good = rgb(96, 196, 120),
	Bad = rgb(220, 90, 100),
	Warn = rgb(240, 150, 60),
	Coin = rgb(232, 186, 70),
}

-- Bin tier colours, edge (1) to centre (6): 002's toned ramp
local BinTier = {
	rgb(85, 140, 235), -- 1 blue
	rgb(70, 190, 215), -- 2 teal
	rgb(95, 205, 120), -- 3 green
	rgb(240, 210, 75), -- 4 yellow
	rgb(240, 140, 55), -- 5 orange
	rgb(235, 60, 95), -- 6 red (centre)
}
Theme.BinTierColors = BinTier

-- Bin i of n (left to right). Distance from the centre maps onto the 6 tiers, so any bin count (3..15+) reads the same.
function Theme.BinTier(i: number, n: number): number
	local count = math.max(1, math.floor(n))
	if count <= 1 then
		return 6
	end
	local idx = math.clamp(math.floor(i), 1, count)
	local centre = (count + 1) / 2
	local d = math.abs(idx - centre) / (centre - 1) -- 0 at the centre, 1 at the edges
	return math.clamp(6 - math.floor(d * 5 + 0.5), 1, 6)
end

function Theme.BinColor(i: number, n: number): Color3
	return BinTier[Theme.BinTier(i, n)]
end

Theme.Jackpot = {
	Body = rgb(232, 186, 70),
	Rim = rgb(255, 255, 255),
	Light = rgb(255, 210, 110),
	LightRange = 14,
}

Theme.BinLook = {
	DividerHeight = 6,
	DividerMaterial = Enum.Material.Neon,
	Plinth = rgb(228, 222, 210),
	LabelText = rgb(255, 255, 255),
	LabelStroke = rgb(38, 42, 58),
	Pop = 1.4,
	FlashColor = rgb(232, 186, 70),
	FlashTime = 0.4,
	SplitTime = 0.4, -- new dividers rise out of the floor
	LandPulse = 0.3,
}

Theme.Materials = {
	Default = Enum.Material.SmoothPlastic,
	Rock = Enum.Material.Slate,
	Marble = Enum.Material.Marble,
	Metal = Enum.Material.Metal,
	Neon = Enum.Material.Neon,
	-- No Glass anywhere (002 lesson: it hides semi-transparent parts). Panes are invisible colliders.
	Glass = Enum.Material.SmoothPlastic,
	-- Kit World aliases
	Floor = Enum.Material.Marble,
	Trim = Enum.Material.SmoothPlastic,
	Wall = Enum.Material.Slate,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.SmoothPlastic,
}

-- Ores (style.md "Ores and rocks"). Rock = vein body (Slate); Ore = nuggets; Neon = nuggets glow.
Theme.OreOrder = { "Stone", "Iron", "Gold", "Crystal", "Magma", "Diamond" }
Theme.Ores = {
	Stone = { Label = "STONE", Rock = rgb(104, 98, 96), Ore = rgb(205, 205, 210), OreMaterial = Enum.Material.SmoothPlastic, Neon = false },
	Iron = { Label = "IRON", Rock = rgb(110, 100, 96), Ore = rgb(196, 112, 72), OreMaterial = Enum.Material.Metal, Neon = false },
	Gold = { Label = "GOLD", Rock = rgb(110, 100, 96), Ore = rgb(240, 190, 60), OreMaterial = Enum.Material.SmoothPlastic, Reflectance = 0.25, Neon = false, Light = { color = rgb(255, 210, 110), range = 6 } },
	Crystal = { Label = "CRYSTAL", Rock = rgb(70, 64, 96), Ore = rgb(165, 120, 240), OreMaterial = Enum.Material.Neon, Neon = true, Light = { color = rgb(165, 120, 240), range = 8 } },
	Magma = { Label = "MAGMA", Rock = rgb(40, 34, 38), Ore = rgb(255, 110, 40), OreMaterial = Enum.Material.Neon, Neon = true, Light = { color = rgb(255, 120, 50), range = 10 }, Emit = { color = rgb(255, 140, 50), rate = 4, life = 1, rise = 5 } },
	Diamond = { Label = "DIAMOND", Rock = rgb(70, 80, 100), Ore = rgb(200, 245, 255), OreMaterial = Enum.Material.Neon, Neon = true, Light = { color = rgb(220, 245, 255), range = 10 }, Sparkles = true },
}
Theme.OreLabelDistance = 70
Theme.Stump = { Color = rgb(94, 88, 86), Material = Enum.Material.Slate, Height = 0.8 }
Theme.MineFx = { ChipCubes = 3, ChipSize = 0.5, BreakCubes = 8 }

-- Balls (style.md "Balls"). All dropped balls are Ø Theme.Ball.Diameter. Band = a Cylinder ring; neon = Neon band.
Theme.Balls = {
	-- Starter: dark night marble so it pops on the pale board
	Starter = { Color = rgb(60, 72, 100), Material = Enum.Material.Marble, Band = { color = rgb(232, 186, 70), neon = true } },
	Stone = { Color = rgb(150, 150, 155), Material = Enum.Material.Slate },
	Iron = { Color = rgb(170, 105, 75), Material = Enum.Material.Metal },
	Gold = { Color = rgb(240, 190, 60), Material = Enum.Material.SmoothPlastic, Reflectance = 0.3 },
	Crystal = { Color = rgb(165, 120, 240), Material = Enum.Material.Neon },
	Magma = { Color = rgb(255, 110, 30), Material = Enum.Material.Neon, Band = { color = rgb(60, 20, 10) }, Emit = { color = rgb(255, 140, 40), rate = 6, life = 0.4, rise = 4 } },
	Diamond = { Color = rgb(215, 250, 255), Material = Enum.Material.Neon, Sparkles = true },
	Water = { Color = rgb(70, 160, 230), Material = Enum.Material.SmoothPlastic, Reflectance = 0.3, Emit = { color = rgb(170, 220, 255), rate = 5, life = 0.5, rise = -3 } },
	Fire = { Color = rgb(255, 80, 40), Material = Enum.Material.Neon, Emit = { color = rgb(255, 170, 60), rate = 10, life = 0.35, rise = 6 }, Light = { color = rgb(255, 120, 50), range = 6 } },
	Lightning = { Color = rgb(255, 235, 80), Material = Enum.Material.Neon, Band = { color = rgb(255, 255, 255), neon = true }, Cycle = { a = rgb(255, 235, 80), b = rgb(255, 255, 220), period = 0.25 }, Emit = { color = rgb(255, 250, 180), rate = 8, life = 0.15 } },
	Void = { Color = rgb(30, 15, 50), Material = Enum.Material.SmoothPlastic, Band = { color = rgb(170, 70, 255), neon = true }, Light = { color = rgb(170, 70, 255), range = 6 } },
}
Theme.BallWorth = { Color = rgb(232, 186, 70), Distance = 30 } -- "$1.2K" billboard on platform balls
Theme.GatePassFlash = { Color = rgb(255, 255, 255), Time = 0.12 }

-- Multiplier gates along the belt (index = gate order): green, cyan, blue, violet, pink, gold, orange, white.
Theme.Gates = {
	rgb(120, 200, 130),
	rgb(96, 196, 220),
	rgb(90, 140, 235),
	rgb(160, 110, 235),
	rgb(225, 90, 150),
	rgb(232, 186, 70),
	rgb(240, 120, 60),
	rgb(250, 250, 255),
}
Theme.GateLook = { Post = rgb(150, 156, 170), Beam = rgb(196, 110, 62), SignFace = rgb(38, 42, 58), Width = 8, Height = 9 }

-- Tycoon pads (style.md "Tycoon pads")
Theme.Pads = {
	Base = rgb(228, 222, 210),
	BaseMaterial = Enum.Material.Marble,
	Diameter = 8,
	TopDiameter = 6.5,
	Categories = {
		Factory = rgb(196, 110, 62),
		Belt = rgb(96, 196, 220),
		Board = rgb(232, 186, 70),
		Bins = rgb(215, 85, 100),
		Gear = rgb(90, 170, 170),
		Rebirth = rgb(255, 240, 200),
		-- Area pads use Theme.Areas[area].Accent; Elemental pads use Theme.Elementals[e].Accent
	},
	Unaffordable = { Top = rgb(82, 86, 100), TopMaterial = Enum.Material.SmoothPlastic, Price = rgb(220, 110, 100) },
	Affordable = { TopMaterial = Enum.Material.Neon, Price = rgb(96, 196, 120), PulsePeriod = 1.2, PulseDim = 0.75, LightRange = 8, LightBrightness = 1 },
	Label = { Offset = 3, MaxDistance = 80, Name = rgb(255, 255, 255), Stroke = rgb(38, 42, 58) },
	Buy = { Sink = 0.6, SinkTime = 0.3, RiseFrom = 4, ScaleFrom = 0.6, Stagger = 0.04, PartTime = 0.35, PuffCubes = 8, PuffColor = rgb(228, 222, 210) },
}

-- Core machine pieces
Theme.Factory = {
	Tank = { Body = rgb(196, 110, 62), Band = rgb(150, 156, 170), Legs = rgb(150, 156, 170), Panel = rgb(38, 42, 58), CountText = rgb(232, 186, 70) },
	Furnace = { Body = rgb(150, 80, 60), BodyMaterial = Enum.Material.Slate, Roof = rgb(82, 86, 100), Mouth = rgb(255, 130, 50), MouthLight = 12, Chimney = rgb(82, 86, 100), Smoke = rgb(200, 200, 205), SmeltFlash = rgb(255, 200, 120) },
}
Theme.Belt = { Surface = rgb(48, 48, 56), Rail = rgb(196, 110, 62), RailMaterial = Enum.Material.Metal, Leg = rgb(150, 156, 170), Roller = rgb(150, 156, 170), Chevron = rgb(110, 110, 125), Width = 6, LegEvery = 16 }
Theme.Platform = { Dais = rgb(228, 222, 210), Rim = rgb(232, 186, 70), Bumper = rgb(210, 202, 188), Diameter = 16 }
Theme.Ledge = { Deck = rgb(228, 222, 210), Rail = rgb(232, 186, 70), Post = rgb(150, 156, 170), DropLine = rgb(96, 196, 220), Sign = rgb(38, 42, 58) }
Theme.Railing = { Post = rgb(150, 156, 170), Rail = rgb(150, 156, 170), Height = 3.5, Every = 8 }

-- The cliff board (style.md "The drop")
Theme.Board = {
	Panel = rgb(214, 206, 192), -- BoardStone
	PanelMaterial = Enum.Material.Marble,
	Border = rgb(176, 164, 146), -- 4-stud inner border, darker warm stone so it frames the pale panel
	BorderWidth = 4,
	RowTick = rgb(232, 186, 70),
	RowTickEvery = 8,
	Frame = rgb(232, 186, 70),
	FrameWidth = 3,
	Buttress = rgb(126, 120, 114),
	Peg = { Color = rgb(196, 140, 36), Material = Enum.Material.SmoothPlastic, Diameter = 1.6, Length = 6 },
	FrontPane = { Transparency = 1 }, -- invisible collider; the Gold frame shows the edge
}

-- Peg types (board upgrades): 002 Elements, retinted
Theme.Elements = {
	Bumper = { Body = rgb(215, 85, 100), Ring = rgb(255, 255, 255), Pop = 1.15 },
	Spinner = { Bar = rgb(232, 186, 70), Tips = rgb(255, 255, 255), Pin = rgb(38, 42, 58), DegPerSec = 180 },
	BouncePad = { Body = rgb(96, 196, 120), Strip = rgb(180, 245, 190), Spring = rgb(150, 156, 170), Squash = 0.7 },
	Splitter = { Body = rgb(96, 196, 220), Glyph = rgb(255, 255, 255) },
	Portal = { Entry = rgb(255, 130, 50), Exit = rgb(90, 140, 235), Disc = rgb(38, 42, 58) },
	CometPeg = { Body = rgb(255, 255, 235), Tail = rgb(120, 225, 245) },
	Vortex = { Disc = rgb(70, 20, 120), Arms = rgb(160, 90, 240), Core = rgb(255, 255, 255), DegPerSec = 270 },
}

-- Gear by level (index = level). Pickaxe head colour; backpack body colour.
Theme.Pickaxes = {
	{ Name = "Wood", Head = rgb(130, 92, 64), Material = Enum.Material.SmoothPlastic },
	{ Name = "Stone", Head = rgb(150, 150, 155), Material = Enum.Material.Slate },
	{ Name = "Iron", Head = rgb(196, 112, 72), Material = Enum.Material.Metal },
	{ Name = "Gold", Head = rgb(240, 190, 60), Material = Enum.Material.Metal },
	{ Name = "Crystal", Head = rgb(165, 120, 240), Material = Enum.Material.Neon },
	{ Name = "Diamond", Head = rgb(200, 245, 255), Material = Enum.Material.Neon },
}
Theme.PickaxeHandle = rgb(130, 92, 64)
Theme.Backpacks = {
	rgb(130, 92, 64),
	rgb(90, 140, 110),
	rgb(90, 130, 180),
	rgb(150, 100, 190),
	rgb(232, 186, 70),
}
Theme.BackpackStrap = rgb(60, 50, 45)

-- Areas: Accent lights trail lantern caps, gate signs, the unlock banner and Area pads.
Theme.Areas = {
	Edge = { Name = "THE EDGE", Accent = rgb(205, 205, 210), Landmark = rgb(130, 92, 64) },
	Quarry = { Name = "QUARRY LEDGE", Accent = rgb(196, 112, 72), Landmark = rgb(130, 92, 64) },
	Crystal = { Name = "CRYSTAL CAVE", Accent = rgb(165, 120, 240), Landmark = rgb(165, 120, 240) },
	Magma = { Name = "MAGMA VENT", Accent = rgb(255, 110, 40), Landmark = rgb(255, 110, 40) },
	Diamond = { Name = "DIAMOND CORE", Accent = rgb(200, 245, 255), Landmark = rgb(200, 245, 255) },
}
Theme.AreaGate = { Boulder = rgb(126, 120, 114), Plank = rgb(130, 92, 64), SignFace = rgb(38, 42, 58), TumbleTime = 0.8 }
Theme.Trail = { Path = rgb(164, 154, 140), Post = rgb(130, 92, 64), LanternEvery = 30, MaxSlopeDeg = 30 }

-- Late-game elemental producers (at the core, behind the furnace)
Theme.Elementals = {
	Water = { Name = "WATER WELL", Body = rgb(228, 222, 210), Roof = rgb(130, 92, 64), Accent = rgb(70, 160, 230) },
	Fire = { Name = "FIRE BRAZIER", Body = rgb(150, 156, 170), Plinth = rgb(228, 222, 210), Accent = rgb(255, 80, 40) },
	Lightning = { Name = "LIGHTNING COIL", Body = rgb(150, 156, 170), Accent = rgb(255, 235, 80), Zap = rgb(255, 255, 220) },
	Void = { Name = "VOID RIFT", Body = rgb(82, 86, 100), Disc = rgb(30, 15, 50), Accent = rgb(170, 70, 255), DegPerSec = 40 },
}

Theme.Rebirth = { Plinth = rgb(228, 222, 210), Pillar = rgb(232, 186, 70), Orb = rgb(255, 220, 120), Sign = rgb(38, 42, 58), Bar = rgb(232, 186, 70) }

-- Scenery (world-builder)
Theme.Scenery = {
	Rock = { rgb(126, 120, 114), rgb(94, 88, 86), rgb(164, 154, 140), rgb(176, 146, 112), rgb(150, 118, 100) },
	Snow = rgb(232, 236, 242),
	Grass = { rgb(118, 150, 100), rgb(92, 124, 84) },
	Pine = { rgb(70, 110, 80), rgb(62, 98, 74) },
	Trunk = rgb(130, 92, 64),
	River = rgb(90, 130, 170),
	Hills = { rgb(120, 140, 170), rgb(108, 126, 158) },
	Cart = rgb(130, 92, 64),
	CartWheel = rgb(60, 60, 68),
	Lava = rgb(255, 110, 40),
}

Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 15.2,
			Brightness = 2.0,
			Ambient = rgb(105, 108, 125),
			OutdoorAmbient = rgb(140, 142, 160),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.2,
			GlobalShadows = true,
			FogEnd = 100000,
		},
		Atmosphere = {
			Density = 0.25,
			Offset = 0.1,
			Color = rgb(205, 215, 230),
			Decay = rgb(120, 135, 165),
			Glare = 0.1,
			Haze = 1.0,
		},
		ColorCorrection = { Saturation = -0.05, Contrast = 0.08, Brightness = 0, TintColor = rgb(255, 250, 245) },
		Bloom = { Intensity = 0.3, Size = 24, Threshold = 1.7 },
		SunRays = { Intensity = 0.03, Spread = 0.6 },
	},
	GoldHour = {
		Lighting = { ClockTime = 17.4, Brightness = 1.8, OutdoorAmbient = rgb(190, 150, 120) },
		Atmosphere = { Color = rgb(255, 210, 160) },
		ColorCorrection = { TintColor = rgb(255, 235, 200), Saturation = 0.05 },
		Bloom = { Intensity = 0.4 },
		Tween = 3,
	},
	DoubleSmelt = {
		ColorCorrection = { TintColor = rgb(255, 238, 220), Saturation = 0.05 },
		Bloom = { Intensity = 0.45 },
		Tween = 2,
	},
	Fever = {
		ColorCorrection = { Saturation = 0.2, TintColor = rgb(255, 235, 235) },
		Bloom = { Intensity = 0.55 },
		PegRest = rgb(215, 85, 100),
		Tween = 1,
	},
}

-- Area lighting (client): partial presets over Lighting.Base, chosen by the ZoneVolume the camera is in.
Theme.ZoneTween = 1.5
Theme.Zones = {
	Core = {},
	Edge = {},
	Quarry = {
		Lighting = { ClockTime = 16.3, OutdoorAmbient = rgb(160, 140, 120) },
		Atmosphere = { Density = 0.3, Color = rgb(225, 205, 175), Decay = rgb(150, 125, 100) },
		ColorCorrection = { TintColor = rgb(255, 245, 230) },
	},
	Crystal = {
		Lighting = { Brightness = 0.6, Ambient = rgb(95, 80, 140), OutdoorAmbient = rgb(80, 70, 120) },
		Atmosphere = { Density = 0.35, Color = rgb(120, 100, 170), Decay = rgb(60, 40, 110), Haze = 1 },
		ColorCorrection = { TintColor = rgb(235, 225, 255), Saturation = 0.05 },
		Bloom = { Intensity = 0.55, Threshold = 1.3 },
	},
	Magma = {
		Lighting = { ClockTime = 17.8, Brightness = 1.4, Ambient = rgb(140, 80, 60), OutdoorAmbient = rgb(150, 90, 70) },
		Atmosphere = { Density = 0.42, Color = rgb(255, 150, 100), Decay = rgb(120, 50, 40), Haze = 2 },
		ColorCorrection = { TintColor = rgb(255, 225, 205), Saturation = 0.08 },
		Bloom = { Intensity = 0.55 },
	},
	Diamond = {
		Lighting = { Brightness = 0.8, Ambient = rgb(100, 125, 155), OutdoorAmbient = rgb(90, 115, 150) },
		Atmosphere = { Density = 0.3, Color = rgb(170, 210, 240), Decay = rgb(70, 100, 150) },
		ColorCorrection = { TintColor = rgb(230, 242, 255), Saturation = -0.05 },
		Bloom = { Intensity = 0.6, Threshold = 1.3 },
	},
}

-- Fall feedback (client): 002's stages, retinted. Vignette = 4 edge Frames with UIGradient.
Theme.Fall = {
	Pour = { Vignette = rgb(96, 196, 220), VignetteT = 0.85, Fov = 78, Shake = 0 },
	Fall = { Vignette = rgb(96, 196, 220), VignetteT = 0.8, Shake = 0.05, Sparks = 4 },
	Hot = { Vignette = rgb(215, 85, 100), VignetteT = 0.7, Shake = 0.15, Sparks = 4, Bloom = 0.55, TintFlash = true },
	Blazing = { Vignette = rgb(232, 186, 70), VignetteT = 0.6, Shake = 0.3, Sparks = 6, Saturation = 0.2, TintFlash = true },
	LastRows = { VignetteT = 0.5, Dolly = 0.4, Contrast = 0.18 },
	BinReveal = { FlashT = 0.75, FlashTime = 0.12 }, -- colour = that bin's Theme.BinColor
	Slam = { Flash = rgb(255, 255, 255), FlashTo = rgb(232, 186, 70), FlashT = 0.6, FlashTime = 0.15, Shake = 0.5 },
	Jackpot = {
		Freeze = 0.6,
		Saturation = -0.7,
		Highlight = rgb(232, 186, 70),
		Flash = rgb(255, 255, 255),
		FlashFade = 0.25,
		Vignette = rgb(232, 186, 70),
		VignetteT = 0.4,
	},
	PegFlash = { Color = rgb(255, 214, 90), Hold = 0.08, Fade = 0.25 },
	TintFlashFromCombo = 25,
	HotAt = 25,
	BlazingAt = 50,
	LastRowsCount = 3,
	ParticleCap = 300,
	Confetti = BinTier,
	Coins = { rgb(232, 186, 70), rgb(250, 250, 255) },
}

Theme.Combo = {
	{ at = 10, color = rgb(96, 196, 220) },
	{ at = 25, color = rgb(215, 85, 100) },
	{ at = 50, color = rgb(232, 186, 70) },
	{ at = 100, color = rgb(255, 245, 200) },
}

-- Carried and dropped balls (002 sizes and carry stack)
Theme.Ball = {
	Diameter = 5,
	HeadGap = 0.3,
	StackScale = 0.9,
	StackVisible = 6,
	WobbleDeg = 6,
	WobblePeriod = 1.2,
	RockSize = 2, -- carried rock chunks
	Smelted = { Color = rgb(255, 200, 120), Glow = 0.8 }, -- a fresh ball glows Ember-warm for Glow seconds
}

-- Purchase signs and booths (Kit v2 booths), reusing palette colours only
Theme.Offers = {
	Robux = rgb(96, 196, 120),
	SignFace = rgb(38, 42, 58),
	SignFrameNeon = rgb(232, 186, 70),
	Booth = { Counter = rgb(228, 222, 210), Awning = { rgb(232, 186, 70), rgb(250, 245, 235) }, Trim = rgb(232, 186, 70) },
	DealRibbon = rgb(215, 85, 100),
	DealPulse = 1.2,
	Starter = { Body = rgb(240, 150, 50), Rays = rgb(255, 210, 90), Timer = rgb(255, 255, 255) },
	PromptHold = 0,
}
Theme.Products = { PriceTag = rgb(96, 196, 120), Owned = rgb(96, 196, 120), Header = rgb(232, 186, 70) }

Theme.Goals = {
	Button = rgb(232, 186, 70), Badge = rgb(215, 85, 100), Border = rgb(232, 186, 70),
	TabOn = rgb(232, 186, 70), TabOff = rgb(70, 74, 92), Row = rgb(70, 74, 92), RowTransparency = 0.2, RowHeight = 72,
	Claim = rgb(96, 196, 120), StreakDone = rgb(96, 196, 120), StreakToday = rgb(232, 186, 70), StreakFuture = rgb(70, 74, 92),
}
Theme.Tooltip = { Panel = rgb(38, 42, 58), Transparency = 0.04, BarHeight = 6, MaxWidth = 360, Close = 44 }
Theme.Banner = { SlideIn = 0.15, Hold = 2.5, EdgeFlash = rgb(255, 255, 255) } -- colour = Theme.Areas[area].Accent
Theme.Backpack = { Slot = 44, Empty = rgb(38, 42, 58), EmptyTransparency = 0.4, Stroke = rgb(232, 186, 70) } -- filled = Theme.Ores[tier].Ore

Theme.UI = {
	Font = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	Radius = 12,
	StrokeThickness = 3,
	StrokeColor = rgb(70, 74, 92),
	ValueStroke = rgb(232, 186, 70),
	TextStroke = rgb(38, 42, 58),
	TextStrokeThickness = 2,
	Padding = 12,
	PanelColor = rgb(38, 42, 58),
	PanelTransparency = 0.08,
	Primary = rgb(96, 196, 120),
	Buy = rgb(96, 196, 120),
	Value = rgb(232, 186, 70),
	Factory = rgb(196, 110, 62),
	Secondary = rgb(96, 196, 220),
	ButtonStroke = rgb(255, 255, 255),
	ButtonStrokeTransparency = 0.45,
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
