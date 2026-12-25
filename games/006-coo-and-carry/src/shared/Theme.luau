--!strict
--[[
	Theme: every visual token for Coo & Carry (owner: art-director). Mirrors design/style.md v1.
	Kit format: pass this table to Kit.World.Util.theme(Theme) / Kit.World.Lobby.Build(..., Theme) /
	Kit.Shared.Theme.merge(Theme). Kit token names (Floor, Wall, Panel, Accent, Accent2, Glow, Good, Bad, ...) are
	aliases inside Theme.Colors / Theme.Materials.

	COLOUR JOBS (never break these; style.md "Palette"):
		SealRed     = LETTERS only (wax seals, the letter target, the tube cap with a letter inside, DELIVERED!)
		CoinGold    = MONEY only (coins, the best-buyer target, payouts, SELL, Market Flash, Big Order beacon)
		DashCyan    = pigeon MOVES (DASH, DODGE!, tailwinds, intro rings)
		SproutGreen = SAFETY (Fledgling sprout, SAFE / Ruffled chips, HOME, ON THE WAY +)
		PostBlue    = the POST service (pigeon cap, board headers, Post Office, BUY)
		Threats (hawk ring, snatch glint, edge arrows) = WHITE flash + INK outline + motion, never red.
		Towns: one colour each (Theme.Towns). Goods: Theme.Goods. Recipients: Theme.Recipients.

	Colors      { [token]: Color3 }  core 8, towns, goods, support, kit World + UI aliases
	Materials   { [token]: Enum.Material }
	Lighting    { Base, HighSky, Delivery, BigOrder, Home }: Base is a full preset { Lighting, Atmosphere,
	            ColorCorrection, Bloom, SunRays }; the others are partial client layers over Base (Tween = seconds)
	Clouds      Terrain.Clouds settings
	Towns, TownOrder     per-town palette, landmark, glyph, anchor
	Goods, GoodsOrder    crate tint, icon colours, glyph
	Recipients, Skin, Reactions   the 12 townsfolk looks and the text-free reactions
	Pigeon, Tower, Postbird, Hawk, Snatch, Loose, Markers, Sky, Market, Mail, Roost, World, Fx
	UI          fonts, radius, strokes, padding, text sizes, buttons, HUD, trade panel, letter card, stamps
	Font, FontBody, Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- Core (8)
	SealRed = rgb(220, 38, 56),
	CoinGold = rgb(255, 196, 40),
	DashCyan = rgb(64, 214, 255),
	SproutGreen = rgb(110, 220, 90),
	PostBlue = rgb(52, 96, 200),
	Cream = rgb(250, 240, 218),
	Meadow = rgb(124, 196, 84),
	Ink = rgb(44, 36, 60),
	-- Towns (roof + dark trim)
	Toast = rgb(245, 140, 44),
	ToastDark = rgb(184, 90, 28),
	Lavender = rgb(150, 112, 226),
	LavenderDark = rgb(100, 70, 170),
	SeaTeal = rgb(24, 184, 178),
	SeaTealDark = rgb(14, 126, 122),
	Rose = rgb(246, 110, 170),
	RoseDark = rgb(188, 62, 120),
	Cheese = rgb(255, 206, 60),
	CheeseDark = rgb(214, 154, 28),
	-- Support
	Bark = rgb(108, 76, 52),
	Leaf = rgb(60, 156, 72),
	Hedge = rgb(46, 128, 64),
	Straw = rgb(220, 180, 110),
	Sand = rgb(236, 214, 160),
	Sea = rgb(52, 160, 226),
	SeaDeep = rgb(36, 120, 192),
	Foam = rgb(244, 250, 255),
	Rock = rgb(128, 122, 142),
	RockDark = rgb(90, 84, 104),
	Cloud = rgb(255, 255, 255),
	CloudShade = rgb(228, 236, 248),
	Brass = rgb(210, 162, 60),
	Leather = rgb(150, 96, 58),
	Smoke = rgb(232, 234, 238),
	Window = rgb(58, 70, 120),
	Cobble = rgb(214, 200, 176),
	ThermalCream = rgb(255, 236, 180),
	White = rgb(255, 255, 255),
	Navy = rgb(40, 52, 96),
	Pink = rgb(255, 170, 180),
	TearBlue = rgb(120, 190, 255),
	TextDim = rgb(110, 100, 124),
	-- Mesh-detail support (v2: painted into textures; also part fallbacks)
	HoneyStone = rgb(226, 196, 140),
	Brick = rgb(180, 88, 60),
	DryStone = rgb(190, 182, 166),
	Wheat = rgb(232, 192, 96),
	Mud = rgb(140, 106, 72),
	Moss = rgb(110, 154, 70),
	Thatch = rgb(210, 168, 96),
	-- Hawk
	HawkBrown = rgb(122, 78, 48),
	HawkCream = rgb(236, 214, 170),
	HawkBeak = rgb(255, 180, 40),
	-- Pigeon (004 default slate)
	PigeonSlate = rgb(104, 116, 150),
}

Theme.Colors = {
	White = P.White,
	SealRed = P.SealRed,
	CoinGold = P.CoinGold,
	DashCyan = P.DashCyan,
	SproutGreen = P.SproutGreen,
	PostBlue = P.PostBlue,
	Cream = P.Cream,
	Meadow = P.Meadow,
	Ink = P.Ink,
	Toast = P.Toast,
	ToastDark = P.ToastDark,
	Lavender = P.Lavender,
	LavenderDark = P.LavenderDark,
	SeaTeal = P.SeaTeal,
	SeaTealDark = P.SeaTealDark,
	Rose = P.Rose,
	RoseDark = P.RoseDark,
	Cheese = P.Cheese,
	CheeseDark = P.CheeseDark,
	Bark = P.Bark,
	Leaf = P.Leaf,
	Hedge = P.Hedge,
	Straw = P.Straw,
	Sand = P.Sand,
	Sea = P.Sea,
	SeaDeep = P.SeaDeep,
	Foam = P.Foam,
	Rock = P.Rock,
	RockDark = P.RockDark,
	Cloud = P.Cloud,
	CloudShade = P.CloudShade,
	Brass = P.Brass,
	Leather = P.Leather,
	Smoke = P.Smoke,
	Window = P.Window,
	Cobble = P.Cobble,
	ThermalCream = P.ThermalCream,
	PigeonSlate = P.PigeonSlate,
	HoneyStone = P.HoneyStone,
	Brick = P.Brick,
	DryStone = P.DryStone,
	Wheat = P.Wheat,
	Mud = P.Mud,
	Moss = P.Moss,
	Thatch = P.Thatch,
	HawkBrown = P.HawkBrown,
	HawkCream = P.HawkCream,
	HawkBeak = P.HawkBeak,
	-- Kit World aliases (Kit.World.Util tokens): Roost Row / Post Office
	Floor = P.Cobble,
	FloorAlt = P.Sand,
	Trim = P.Bark,
	Wall = P.Cream,
	WallDark = P.PostBlue,
	Panel = P.Cream,
	Accent = P.CoinGold,
	Glow = P.CoinGold,
	Shop = P.PostBlue,
	Collection = P.DashCyan,
	Play = P.SproutGreen,
	Gold = P.CoinGold,
	Silver = rgb(205, 214, 228),
	Bronze = rgb(205, 128, 72),
	Text = P.Ink,
	TextStroke = P.White,
	Plant = P.Leaf,
	Pot = P.Toast,
	Spawn = P.SproutGreen,
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = P.DashCyan,
	TextDim = P.TextDim,
	PanelDark = rgb(236, 222, 196),
	Good = P.SproutGreen,
	Bad = P.SealRed,
	Warn = P.Toast,
	Coin = P.CoinGold,
}

Theme.Materials = {
	Default = Enum.Material.SmoothPlastic,
	Wood = Enum.Material.WoodPlanks, -- crates, boards, stalls, docks, boats, roosts, fences, cart
	Grass = Enum.Material.Grass, -- ground slabs and hills only
	Rock = Enum.Material.Slate, -- cliffs, Hawk Crag, rock ledges, mountain base
	Brass = Enum.Material.Metal, -- leg tube, chute, bells, clock hands, weathervanes (Brass colour only)
	Neon = Enum.Material.Neon, -- accents only (< 2 % of world volume)
	-- No Glass, no ForceField.
	Glass = Enum.Material.SmoothPlastic,
	-- Kit World aliases
	Floor = Enum.Material.SmoothPlastic,
	Trim = Enum.Material.WoodPlanks,
	Wall = Enum.Material.SmoothPlastic,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Metal = Enum.Material.Metal,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.SmoothPlastic,
}

-- Lighting presets (style.md "Lighting"). Technology = Future is set in default.project.json.
Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 14,
			GeographicLatitude = 35,
			Brightness = 3.2,
			Ambient = rgb(132, 126, 120),
			OutdoorAmbient = rgb(162, 156, 148),
			EnvironmentDiffuseScale = 1.0,
			EnvironmentSpecularScale = 0.25,
			GlobalShadows = true,
			ShadowSoftness = 0.2,
			ExposureCompensation = 0,
			FogStart = 0,
			FogEnd = 100000,
			FogColor = rgb(200, 226, 255),
		},
		Atmosphere = {
			Density = 0.2,
			Offset = 0.05,
			Color = rgb(200, 226, 255),
			Decay = rgb(120, 160, 214),
			Glare = 0.25,
			Haze = 0.9,
		},
		ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.25, TintColor = rgb(255, 250, 240) },
		Bloom = { Intensity = 0.6, Size = 24, Threshold = 1.4 },
		SunRays = { Intensity = 0.1, Spread = 0.6 },
	},
	-- above the Cloud Line: crisper and cooler
	HighSky = {
		Tween = 0.6,
		ColorCorrection = { Saturation = 0.32, Contrast = 0.12, TintColor = rgb(240, 248, 255) },
		Atmosphere = { Density = 0.15 },
	},
	-- below the Cloud Line again
	LowSky = {
		Tween = 0.6,
		ColorCorrection = { Saturation = 0.25, Contrast = 0.1, TintColor = rgb(255, 250, 240) },
		Atmosphere = { Density = 0.2 },
	},
	-- a delivery: a short warm glow, never a camera lock
	Delivery = { Tween = 0.2, Hold = 1, Bloom = { Intensity = 0.8 } },
	-- the last 30 s of a Big Order: pulse between TintColor and TintPulse at PulseHz
	BigOrder = {
		Tween = 0.25,
		PulseHz = 1,
		LastSeconds = 30,
		ColorCorrection = { TintColor = rgb(255, 240, 210) },
		TintPulse = rgb(255, 250, 240),
	},
	-- flying HOME (under the iris-out)
	Home = { Tween = 1.5, ColorCorrection = { Saturation = 0.15, Brightness = 0.05 } },
}

Theme.Clouds = { Cover = 0.45, Density = 0.55, Color = P.Cloud }

-- Towns (style.md "Town colours"). Anchor = town centre (style.md "Layout"; the GDD's numbers win).
local function town(roof: Color3, dark: Color3, landmark: string, glyph: string, anchor: Vector3)
	return {
		Roof = roof,
		Trim = dark,
		Wall = P.Cream,
		Door = P.Bark,
		Window = P.Window,
		Banner = roof,
		BannerEmblem = P.Cream,
		Awning = { roof, P.Cream },
		Bunting = { roof, P.Cream },
		Shutters = roof,
		Landmark = landmark,
		Glyph = glyph,
		Anchor = anchor,
	}
end
Theme.Towns = {
	Crumbsby = town(P.Toast, P.ToastDark, "ClockTower", "Clock", Vector3.new(0, 0, 850)),
	Millwhistle = town(P.Lavender, P.LavenderDark, "Windmill", "Windmill", Vector3.new(-1000, 0, 250)),
	Gullhaven = town(P.SeaTeal, P.SeaTealDark, "Lighthouse", "Lighthouse", Vector3.new(1000, 0, 250)),
	Saucerton = town(P.Rose, P.RoseDark, "Teapot", "Teapot", Vector3.new(600, 0, -850)),
	Rindleford = town(P.Cheese, P.CheeseDark, "CheeseMountain", "Cheese", Vector3.new(-650, 230, -800)),
}
Theme.TownOrder = { "Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford" }

Theme.Landmarks = {
	ClockTower = {
		Size = Vector3.new(26, 110, 26),
		Face = P.White,
		Hands = P.Ink,
		HandsMaterial = Enum.Material.Metal,
		Parts = 60,
	},
	Windmill = { Size = Vector3.new(30, 90, 30), SailDiameter = 70, Sails = P.White, SailStripe = P.Lavender, SpinDegPerSec = 6, Parts = 50 },
	Lighthouse = { Size = Vector3.new(22, 100, 22), Bands = { P.SeaTeal, P.White }, Lamp = P.ThermalCream, Cliff = P.Rock, Parts = 50 },
	Teapot = { Size = Vector3.new(60, 70, 60), Body = P.Rose, Lid = P.White, Spout = P.Rose, Parts = 50 },
	CheeseMountain = {
		Size = Vector3.new(420, 300, 420),
		Cheese = P.Cheese,
		Holes = P.CheeseDark,
		Base = P.Rock,
		PlateauY = 230,
		Parts = 70,
	},
	Scarecrow = {
		Size = Vector3.new(90, 130, 20),
		Post = P.Bark,
		Straw = P.Straw,
		Coat = P.PostBlue,
		Patches = { P.Toast, P.Lavender, P.SeaTeal, P.Rose, P.Cheese },
		Head = P.Sand,
		Stitches = P.Ink,
		Hat = P.Bark,
		PocketButton = P.Brass,
		Parts = 70,
	},
	Crag = { Size = Vector3.new(80, 220, 80), Rock = P.Rock, Bands = P.RockDark, Nest = P.Straw, Twigs = P.Bark, Parts = 70 },
}

-- Goods (style.md "Goods"). Crate = 1 WoodPlanks Block tinted Crate, glyph on 2 faces.
Theme.Goods = {
	Crusts = { Crate = rgb(232, 168, 92), Icon = rgb(200, 122, 52), IconLight = rgb(244, 210, 150), Glyph = "Loaf" },
	Seeds = { Crate = rgb(200, 176, 124), Icon = rgb(216, 192, 140), IconLight = rgb(110, 190, 70), Glyph = "Sack" },
	Fish = { Crate = rgb(110, 168, 220), Icon = rgb(140, 184, 224), IconLight = rgb(230, 240, 250), Glyph = "Fish" },
	Teacups = {
		Crate = rgb(244, 160, 196),
		Icon = P.White,
		IconLight = P.Rose,
		Glyph = "Teacup",
		Fragile = true, -- white crack glyph on the crate; shatters into ShardColors
		ShardColors = { P.White, P.Rose },
	},
	Cheese = { Crate = rgb(255, 210, 80), Icon = rgb(255, 210, 80), IconLight = rgb(224, 168, 44), Glyph = "Cheese" },
}
Theme.GoodsOrder = { "Crusts", "Seeds", "Fish", "Teacups", "Cheese" }

-- Townsfolk (style.md "The 12 recipients"). Keys follow the pitch's names; Content.luau's ids win (map by key).
Theme.Skin = {
	rgb(255, 220, 192),
	rgb(240, 190, 150),
	rgb(210, 154, 110),
	rgb(160, 110, 74),
	rgb(110, 74, 50),
}
local function folk(townId: string, skin: number, hair: Color3, outfit: Color3, hat: string, prop: string, full: boolean?)
	return { Town = townId, Skin = skin, Hair = hair, Outfit = outfit, Hat = hat, Prop = prop, FullBody = full == true }
end
Theme.Recipients = {
	GrannyPip = folk("Crumbsby", 1, P.White, P.Lavender, "Bun", "Knitting"),
	BakerCrumble = folk("Crumbsby", 2, P.Bark, P.PostBlue, "ChefTall", "RollingPin"),
	PostmasterGus = folk("Crumbsby", 3, P.Cream, P.PostBlue, "PostCap", "Satchel"),
	Barnaby = folk("Millwhistle", 2, P.Toast, P.SeaTeal, "CapBackwards", "Whistle"),
	FarmerOats = folk("Millwhistle", 4, P.Bark, P.PostBlue, "StrawHat", "Turnip", true),
	BakerDough = folk("Millwhistle", 5, P.Ink, P.Rose, "ChefSquat", "Spoon"),
	CaptainFlounder = folk("Gullhaven", 2, P.Cream, P.Toast, "CaptainHat", "Telescope", true),
	KeeperWick = folk("Gullhaven", 4, P.Bark, P.Cheese, "Souwester", "Lantern"),
	Bess = folk("Saucerton", 1, P.Toast, P.SeaTeal, "Bunches", "Teapot"),
	MadameBrew = folk("Saucerton", 5, P.Ink, P.Lavender, "BigFlowerHat", "Teacup"),
	MayorBrie = folk("Rindleford", 3, P.Smoke, P.PostBlue, "TopHat", "MagnifyingGlass"),
	ShepherdFennel = folk("Rindleford", 2, P.Straw, P.Leaf, "BobbleHat", "Crook"),
}
-- hat/hair colours that aren't the person's Hair colour
Theme.HatColors = {
	ChefTall = P.White,
	ChefSquat = P.Toast,
	PostCap = P.PostBlue,
	CapBackwards = P.Toast,
	StrawHat = P.Straw,
	CaptainHat = P.Navy,
	Souwester = P.Cheese,
	BigFlowerHat = P.SeaTeal,
	TopHat = P.Ink,
	BobbleHat = P.Lavender,
	Sash = P.CoinGold,
	Glasses = P.Brass,
	Flower = P.Rose,
}
Theme.Folk = {
	HeadDiameter = 2.6,
	Eye = P.White,
	Pupil = P.Ink,
	Mouth = P.Ink,
	Cheek = P.Pink,
	MaxParts = 14,
	Spot = { Sill = P.Cream, FlowerBox = P.Bark, Flowers = { P.Rose, P.Cheese, P.White }, ShutterOpen = 0.3, LeanOut = 1.5 },
}
-- text-free reactions (style.md "How reactions read without text")
Theme.Reactions = {
	Cheer = { Face = "BigSmile", Glyph = "Confetti", Hops = 2 },
	Gasp = { Face = "O", Glyph = "Bang", LeanBack = 15 },
	Stomp = { Face = "Frown", Glyph = "Steam", Stomps = 3, Cheeks = true },
	Faint = { Face = "XEyes", Glyph = "Spirals", TiltBack = 70, TiltTime = 0.4 },
	Laugh = { Face = "Squint", Glyph = "Notes", ShakeHz = 6 },
	HappyCry = { Face = "Wobbly", Glyph = "Tears", TearColor = P.TearBlue },
	Deadpan = { Face = "Flat", Glyph = "Dots", Hold = 1 },
	Sniff = { Face = "Suspicious", Glyph = "Question" },
	GlyphColor = P.White,
	GlyphStroke = P.Ink,
}

-- The player pigeon (004 mesh) and what it wears
Theme.Pigeon = {
	Wingspan = 7.2,
	DefaultSkin = "Classic",
	Skins = { Classic = P.PigeonSlate },
	Cap = { Crown = P.PostBlue, Brim = P.PostBlue, Badge = P.CoinGold },
	Satchel = { Bag = P.Leather, Strap = P.Bark },
	LegTube = { Tube = P.Brass, Material = Enum.Material.Metal, CapEmpty = P.Brass, CapLetter = P.SealRed, Size = Vector3.new(0.35, 1, 0.35) },
	Fledgling = { Sprout = P.SproutGreen, Stem = P.Leaf },
	Ruffled = { PuffScale = 1.1, Feathers = P.White },
	Dizzy = { Stars = P.Cheese, Count = 3 },
	-- extra code poses on top of 004's (Glide, Flap, Dash, Dive, Idle)
	Poses = {
		Perch = { WingRoll = -30, WingYaw = 80, HeadBobHz = 1.5 },
		Strain = { FlapRatePerQuarterLoad = 0.2 },
	},
	GlideTrail = { Color = P.White, Transparency = 0.7, Lifetime = 0.25, Width = 0.4 },
	NameTag = P.PostBlue,
}

-- The crate tower (style.md "The crate tower")
Theme.Tower = {
	CrateSize = Vector3.new(1.6, 1.2, 1.6),
	WeightPerCrate = 3,
	MaxCrates = 15,
	Material = Enum.Material.WoodPlanks,
	Edge = P.Bark,
	Wobble = { Freq = 2.2, Phase = 0.45, Base = 0.04, TurnGain = 0.12, Exponent = 1.3, Stiffness = 40, Damping = 6 },
	TopGlint = { Color = P.White, Every = 2 }, -- high sky only
	PopUp = 3,
	CameraPullPerStud = 0.6,
}

Theme.Postbird = {
	Looks = { "Dove", "Sparrow", "Crow" }, -- 004 Plain looks
	Cap = { Crown = P.Cream, Brim = P.PostBlue },
	Tag = P.PostBlue,
}

-- Hawks (mesh; fallback parts) and the telegraph (white + Ink, never red)
Theme.Hawk = {
	Size = Vector3.new(4, 3.4, 7),
	Wingspan = 16,
	Back = P.HawkBrown,
	Chest = P.HawkCream,
	WingTips = P.Ink,
	Beak = P.HawkBeak,
	Brow = P.Ink,
	Eye = P.Cheese,
	Pupil = P.Ink,
	Telegraph = {
		Shadow = P.Ink,
		ShadowTransparency = 0.5,
		Ring = P.White,
		RingStroke = P.Ink,
		RingFrom = 14,
		RingTo = 5,
		FlashHzFrom = 3,
		FlashHzTo = 10,
		EdgeArrow = P.White,
	},
}

-- The Snatch and loose items
Theme.Snatch = {
	Glint = { Color = P.White, Stroke = P.Ink, Size = 6, Time = 0.4 },
	EdgeArrow = { Color = P.White, Stroke = P.Ink, Size = 56 },
	Poof = { P.White, P.PigeonSlate },
}
Theme.Loose = {
	Outline = P.White,
	Light = P.ThermalCream,
	LightRange = 10,
	Sparkle = P.White,
	TimerRing = P.White,
	YoursChevron = P.DashCyan,
	SpinDegPerSec = 180,
	Letter = { Envelope = P.Cream, Seal = P.SealRed, Trail = P.White, Size = Vector3.new(1.4, 0.2, 1) },
}

-- The two targets (style.md "Markers"): shape + glyph + motion + luminance, never hue alone
Theme.Markers = {
	Letter = { Color = P.SealRed, Shape = "Diamond", Glyph = "Envelope", GlyphColor = P.White, BlinkHz = 2, BeamWidth = 3 },
	Buyer = { Color = P.CoinGold, Shape = "Circle", Glyph = "Crate", GlyphColor = P.Ink, SpinDegPerSec = 45, BeamWidth = 3 },
	OnTheWay = { Color = P.SproutGreen, Text = P.Ink, AngleDeg = 25 },
	Size = 40,
	Stroke = P.Ink,
	BeamHeight = 220,
}

-- The sky (style.md "The sky")
Theme.Sky = {
	CloudLineY = 180, -- the GDD's height wins
	CloudBank = { Top = P.Cloud, Bottom = P.CloudShade, Count = 50, MinY = 170, MaxY = 195, MinD = 60, MaxD = 140, TownClear = 200 },
	Wisps = { Color = P.White, Count = 20 },
	Streaks = { Color = P.White, Count = 12, Transparency = 0.6 },
	Tailwind = {
		Edge = P.White,
		Core = P.DashCyan,
		Width = 10,
		Transparency = 0.5,
		PulseMin = 0.45,
		PulseMax = 0.7,
		PulseHz = 1.5,
		MinY = 200,
		MaxY = 280,
	},
	Thermal = { Color = P.ThermalCream, Diameter = 40, TopY = 280, Sunflower = P.Cheese, SunflowerCentre = P.Bark },
}

-- Markets, boards, bells (style.md "Towns, market, Post Board")
Theme.Market = {
	Stall = P.Bark,
	PileScaleMin = 0.5,
	PileScaleMax = 1.6,
	Bubble = { Color = P.Cream, Size = Vector3.new(12, 9, 4), Height = 40, ThrobHz = 1.2, ThrobPerMult = 0.08, Text = P.CoinGold, TextStroke = P.Ink },
	Flash = { Rim = P.CoinGold, Outline = P.CoinGold, ShakeStuds = 0.6 },
	Chute = { Color = P.Brass, Material = Enum.Material.Metal, Glow = P.CoinGold, Cart = P.Bark },
}
Theme.Mail = {
	Board = P.Bark,
	Header = P.PostBlue,
	HeaderText = P.Cream,
	Envelope = P.Cream,
	Seal = P.SealRed,
	StripeWidth = 0.25, -- envelope stripe in the destination town's Roof colour
	Bell = P.Brass,
	Beacon = { Color = P.CoinGold, Height = 600, Width = 12 },
}
Theme.Roost = {
	PlotSize = 24,
	Plots = 12,
	PostOffice = { Facade = P.PostBlue, Sign = P.CoinGold, SignText = P.Ink },
	Tiers = {
		Twig = { Parts = 3, Color = P.Bark },
		Nest = { Parts = 8, Color = P.Straw },
		Loft = { Parts = 20, Color = P.Bark, Roof = P.PostBlue },
		Dovecote = { Parts = 36, Color = P.Cream, Roof = P.PostBlue, Holes = P.Ink, Vane = P.Brass },
	},
}

-- World anchors (style.md "Layout"; +Z = south). The GDD's radii and speeds win; keep the shape.
Theme.World = {
	Size = Vector3.new(2800, 600, 2800),
	Scarecrow = Vector3.new(0, 0, 0),
	RoostRow = Vector3.new(320, 10, 1050),
	WindyHill = Vector3.new(-100, 50, 1350),
	HawkCrag = Vector3.new(400, 0, -300),
	SeaFromX = 1150,
	Ground = P.Meadow,
	Fields = { P.Meadow, rgb(176, 150, 230), P.Straw, P.Leaf },
	Road = P.Sand,
	Sea = P.Sea,
	SeaReflectance = 0.05,
	IntroRing = { Color = P.DashCyan, Material = Enum.Material.Neon, Diameter = 24, Segments = 12 },
	HeroShot = { Eye = Vector3.new(-90, 140, 1260), Target = Vector3.new(40, 60, 300) },
}

-- Mesh rules (style.md "Mesh-first look"): textures, shadows, reuse
Theme.Mesh = {
	RenderFidelity = Enum.RenderFidelity.Automatic,
	CollisionFidelity = Enum.CollisionFidelity.Box,
	Material = Enum.Material.SmoothPlastic, -- the baked texture carries the look
	PxPerStud = { Building = 8, Prop = 12, Person = 24, Face = 32, Ground = 4 },
	MaxTexture = 2048,
	MaxTris = 20000,
	TownTriBudget = 300000,
	CastShadowMinSize = 2, -- clutter smaller than this (and ground tiles) casts no shadow
	ScaleJitter = 0.08,
	MaxPointLightsPerTown = 8,
	-- Crumbsby door colours (house texture variants) and flower box flowers
	CrumbsbyDoors = { P.PostBlue, P.Leaf, P.Bark },
	Flowers = { P.Rose, P.Cheese, P.White },
}

Theme.Fx = {
	Coins = { Color = P.CoinGold, Count = 8, ArcTime = 0.6 },
	Confetti = { P.Toast, P.Lavender, P.SeaTeal, P.Rose, P.Cheese }, -- a town's cheer uses its own colour first
	Poof = { Colors = { P.White, P.PigeonSlate }, Burst = 24, Lifetime = 1.2 },
	Dash = { TrailStart = P.DashCyan, TrailEnd = P.White, TrailLifetime = 0.35, FovKick = 8, FeatherBurst = 6 },
	Smoke = { Color = P.Smoke, Transparency = 0.3 },
	Crumbs = { Color = rgb(232, 168, 92), Sparkle = P.White, Diameter = 0.6 },
	Stamps = {
		Delivered = { Text = "DELIVERED!", Color = P.SealRed, Stroke = P.White },
		Sold = { Text = "SOLD", Color = P.CoinGold, Stroke = P.Ink },
		Dodge = { Text = "DODGE!", Color = P.DashCyan, Stroke = P.Ink },
		Snatch = { Text = "SNATCH!", Color = P.CoinGold, Stroke = P.Ink },
		Caught = { Text = "CAUGHT!", Color = P.White, Stroke = P.Ink },
	},
}

-- UI (style.md "UI look"; phone first)
Theme.UI = {
	Font = Enum.Font.FredokaOne, -- titles, numbers, stamps, speech bubbles
	FontBody = Enum.Font.GothamBold, -- body and buttons
	FontLetter = Enum.Font.PatrickHand, -- the letter card only (>= 24 px)
	Radius = 16,
	StrokeThickness = 3,
	StrokeColor = P.Ink,
	TextStroke = P.Ink,
	TextStrokeThickness = 2,
	Padding = 12,
	PanelColor = P.Cream,
	PanelTransparency = 0.04,
	Shadow = { Color = P.Ink, Transparency = 0.75, Offset = Vector2.new(0, 4) },
	Text = P.Ink,
	TextDim = P.TextDim,
	TextOnWorld = P.White,
	Buy = P.PostBlue,
	BuyText = P.White,
	Sell = P.CoinGold,
	SellText = P.Ink,
	Danger = P.Ink,
	TextSizes = { Stamp = 96, Big = 44, Title = 32, Body = 22, Small = 18, Letter = 30 },
	MinTouch = 44,
	ButtonHeight = 56,
	FlapButton = { Size = 120, Color = P.White, Stroke = P.Ink, StrokeThickness = 4, Glyph = P.Ink },
	DashButton = { Size = 96, Color = P.White, Stroke = P.DashCyan, StrokeThickness = 5, Glyph = P.DashCyan, Cooldown = P.Ink, CooldownTransparency = 0.45 },
	HomeButton = { Size = 64, Color = P.White, Stroke = P.SproutGreen, StrokeThickness = 4, Glyph = P.SproutGreen, LockedSaturation = 0.2 },
	Trade = { PhoneHeightScale = 0.46, DesktopWidth = 420, RowHeight = 64, Price = P.CoinGold, TrendUp = P.SproutGreen, TrendDown = P.ToastDark },
	Hud = {
		Coins = P.CoinGold,
		CoinsSize = 32,
		Compass = { Size = Vector2.new(360, 56), SizePhone = Vector2.new(300, 52), Back = P.Cream, BackTransparency = 0.15 },
		Load = { Fill = P.Toast, Full = P.ToastDark, Back = P.Cream },
		Altimeter = { Width = 10, Line = P.White, Bird = P.PostBlue, Hawk = P.Ink },
		Chips = { Safe = P.SproutGreen, Fledgling = P.SproutGreen, Ruffled = P.SproutGreen, Text = P.Ink },
	},
	LetterCard = { Size = Vector2.new(340, 220), Paper = P.Cream, Seal = P.SealRed, Text = P.Ink, StripeHeight = 12 },
	SpeechBubble = { Back = P.Cream, Stroke = P.Ink, StrokeThickness = 3, Text = P.Ink, TextSize = 28, MaxLines = 2, MaxChars = 28, CharsPerSecond = 40 },
	Stamp = { Rotation = -6, PopFrom = 0.6, PopPeak = 1.15, PopTime = 0.25, Hold = 0.8 },
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
