--!strict
--[[
	Theme: every visual token for Knock Out the Vacuum (owner: art-director). Mirrors design/style.md (v2).
	v2 tables: Theme.NozzleMesh (high-poly boss), Theme.Guns / Theme.GunMaterials (10 guns), Theme.Fx (damage
	numbers, KO coins, Hot Gun case, floor telegraphs), Theme.UI.Shooter (crosshair, fire button, damage board).
	Kit format: pass this table to Kit.World.Util.theme(Theme) / Kit.World.Lobby / Kit.Shared.Theme.merge(Theme).
	The kit token names (Floor, Wall, Panel, Accent, Glow, Shop, Text, Accent2, Good, Bad, ...) are in Theme.Colors.

	COLOUR JOBS (never break these; style.md "Palette"):
		FightRed    = a PUNCH is coming (gloves, haymaker glow, charge lane). Threat only.
		SuctionBlue = SUCTION is coming (LED strip, suction cone, sweep arc). Threat only.
		ChampGold   = GOOD for players: strike zones, cranks, the latch button, popcorn butter, rewards.
		Brass/Copper/Skin = the champ himself. DenTeal/RugNavy = the cool backdrop he pops against.

	Theme.Colors        { [token]: Color3 }   core palette, support (scenery), FX, kit World + UI aliases
	Theme.Materials     { [token]: Enum.Material }
	Theme.Lighting      { Base, Bell2, Bell3, LightsOut, Knockdown, Shrink, DustStorm }: Base is a full preset
	                    { Lighting, Atmosphere, ColorCorrection, Bloom, SunRays, Sky }; the others are partial
	                    layers over Base (Tween = seconds). Lighting.Technology = Future is set in default.project.json.
	Theme.Lights        interior light instances { Color, Brightness, Range, Angle?, Shadows? } by role
	Theme.Nozzle        the villain: BuildScale, part colours/materials by role, state FX (tells, LEDs, gauge, steam)
	Theme.Zone          strike zone looks by state (Unarmed, Armed, Dented, Fired)
	Theme.Crank, Theme.Latch, Theme.Gate, Theme.Popcorn, Theme.DustBunny, Theme.Den
	Theme.Sizes         HUD badge colours per player size (Normal, Small, Tiny)
	Theme.Rarity, Theme.Phase   kit tables (Champ Card tiers use the GDD names)
	Theme.UI            fonts, radius, strokes, padding, text sizes, button sizes, ring-card + stamp styles
	Theme.Font, Theme.FontBody, Theme.Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- Core palette (8; style.md "Palette")
	ChampSkin = rgb(140, 84, 54),
	Brass = rgb(214, 160, 70),
	Copper = rgb(190, 104, 56),
	FightRed = rgb(220, 36, 40),
	ChampGold = rgb(255, 196, 56),
	SuctionBlue = rgb(70, 150, 255),
	DenTeal = rgb(46, 84, 78),
	RugNavy = rgb(38, 52, 92),
	-- Support: the champ
	SkinShadow = rgb(106, 62, 40),
	Chrome = rgb(205, 210, 218),
	Charcoal = rgb(52, 48, 50),
	Trunks = rgb(26, 22, 24),
	BinClear = rgb(220, 240, 245),
	EyeWhite = rgb(245, 239, 230),
	Ink = rgb(32, 24, 24),
	LedIdle = rgb(255, 245, 225),
	-- Support: the den (scenery only)
	HoneyOak = rgb(196, 140, 84),
	HoneyOakAlt = rgb(182, 126, 74),
	Walnut = rgb(92, 56, 36),
	DenTealDark = rgb(32, 62, 58),
	Oxblood = rgb(110, 48, 34),
	OxbloodDark = rgb(84, 36, 28),
	Mustard = rgb(196, 146, 58),
	RugBurgundy = rgb(128, 36, 44),
	Cream = rgb(246, 232, 200),
	HearthStone = rgb(158, 112, 88),
	SunPane = rgb(255, 170, 90),
	Ember = rgb(255, 120, 40),
	TvGlow = rgb(120, 170, 255),
	Ceiling = rgb(222, 196, 160),
	Plant = rgb(82, 128, 84),
	-- FX
	JabFlash = rgb(255, 255, 255),
	UppercutOrange = rgb(255, 140, 30),
	Steam = rgb(240, 240, 236),
	DustStorm = rgb(150, 120, 96),
	Dented = rgb(120, 104, 96),
}

Theme.Colors = {
	-- core + support (style.md)
	ChampSkin = P.ChampSkin,
	Brass = P.Brass,
	Copper = P.Copper,
	FightRed = P.FightRed,
	ChampGold = P.ChampGold,
	SuctionBlue = P.SuctionBlue,
	DenTeal = P.DenTeal,
	RugNavy = P.RugNavy,
	SkinShadow = P.SkinShadow,
	Chrome = P.Chrome,
	Charcoal = P.Charcoal,
	Trunks = P.Trunks,
	BinClear = P.BinClear,
	EyeWhite = P.EyeWhite,
	Ink = P.Ink,
	LedIdle = P.LedIdle,
	HoneyOak = P.HoneyOak,
	HoneyOakAlt = P.HoneyOakAlt,
	Walnut = P.Walnut,
	DenTealDark = P.DenTealDark,
	Oxblood = P.Oxblood,
	OxbloodDark = P.OxbloodDark,
	Mustard = P.Mustard,
	RugBurgundy = P.RugBurgundy,
	Cream = P.Cream,
	HearthStone = P.HearthStone,
	SunPane = P.SunPane,
	Ember = P.Ember,
	TvGlow = P.TvGlow,
	Ceiling = P.Ceiling,
	JabFlash = P.JabFlash,
	UppercutOrange = P.UppercutOrange,
	Steam = P.Steam,
	DustStorm = P.DustStorm,
	Dented = P.Dented,
	-- Kit World aliases (Kit.World.Util tokens): the Locker Room lobby
	Floor = P.RugNavy,
	FloorAlt = rgb(52, 68, 112),
	Trim = P.ChampGold,
	Wall = P.DenTeal,
	WallDark = P.DenTealDark,
	Panel = rgb(28, 22, 24),
	Accent = P.ChampGold,
	Glow = P.ChampGold,
	Shop = P.Copper,
	Collection = P.Brass,
	Play = P.ChampGold,
	Gold = P.ChampGold,
	Silver = rgb(205, 214, 228),
	Bronze = rgb(205, 128, 72),
	Text = rgb(255, 244, 222),
	TextStroke = P.Ink,
	Plant = P.Plant,
	Pot = P.Copper,
	Spawn = P.ChampGold,
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = P.FightRed,
	TextDim = rgb(214, 196, 170),
	PanelDark = rgb(18, 14, 16),
	Good = rgb(96, 214, 120),
	Bad = P.FightRed,
	Warn = rgb(255, 150, 50),
	Coin = P.ChampGold,
}

Theme.Materials = {
	-- core four + Neon (style.md "Materials")
	Default = Enum.Material.SmoothPlastic,
	Wood = Enum.Material.WoodPlanks,
	Fabric = Enum.Material.Fabric,
	Metal = Enum.Material.Metal,
	Neon = Enum.Material.Neon,
	-- single-use exceptions
	Leather = Enum.Material.Leather, -- armchairs, sofa, ottoman only
	Brick = Enum.Material.Brick, -- fireplace surround only
	-- No Glass material anywhere: Roblox hides semi-transparent parts behind Glass (the clear bin, window panes).
	Glass = Enum.Material.SmoothPlastic,
	-- Kit World aliases
	Floor = Enum.Material.Fabric, -- the Locker Room rubber mat
	Trim = Enum.Material.Metal,
	Wall = Enum.Material.SmoothPlastic,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.Metal,
}

-- Lighting presets (style.md "Lighting"). v2 Base matches the owner photo: a low warm sunset key through the
-- windows, warm rim light, glossy chrome and sweat (EnvironmentSpecularScale 1). Bell2/Bell3/LightsOut are v1 only.
Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 17.6,
			GeographicLatitude = 23,
			Brightness = 3.2,
			Ambient = rgb(84, 60, 50),
			OutdoorAmbient = rgb(156, 108, 82),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 1,
			GlobalShadows = true,
			ShadowSoftness = 0.25,
			ExposureCompensation = 0.1,
			FogStart = 0,
			FogEnd = 100000,
			FogColor = rgb(255, 196, 146),
		},
		Atmosphere = {
			Density = 0.26,
			Offset = 0,
			Color = rgb(255, 198, 146),
			Decay = rgb(176, 96, 72),
			Glare = 0.5,
			Haze = 1.8,
		},
		ColorCorrection = { Brightness = 0.0, Contrast = 0.16, Saturation = 0.1, TintColor = rgb(255, 226, 196) },
		Bloom = { Intensity = 0.7, Size = 30, Threshold = 1.15 },
		SunRays = { Intensity = 0.16, Spread = 0.6 },
		Sky = { SunAngularSize = 18, MoonAngularSize = 11, StarCount = 0, CelestialBodiesShown = true },
	},
	Bell2 = {
		Lighting = { ClockTime = 17.85 },
		Atmosphere = { Color = rgb(255, 176, 128) },
		ColorCorrection = { TintColor = rgb(255, 222, 196), Saturation = 0.15 },
		Tween = 3,
	},
	-- Championship Round: deep red sunset + the champ's red outline (Theme.Nozzle.Bell3Highlight)
	Bell3 = {
		Lighting = { ClockTime = 18.15, Brightness = 2.0, Ambient = rgb(96, 60, 58) },
		Atmosphere = { Color = rgb(255, 150, 120), Decay = rgb(150, 60, 60) },
		ColorCorrection = { TintColor = rgb(255, 206, 190), Saturation = 0.2, Contrast = 0.18 },
		Bloom = { Intensity = 0.75 },
		Tween = 3,
	},
	-- Modifier: only his LEDs, the tells, the gold zones, popcorn glints and name tags glow
	LightsOut = {
		Lighting = {
			ClockTime = 19.6,
			Brightness = 0.4,
			Ambient = rgb(34, 36, 58),
			OutdoorAmbient = rgb(44, 46, 78),
			ExposureCompensation = 0,
		},
		Atmosphere = { Density = 0.38, Color = rgb(70, 80, 130), Decay = rgb(30, 30, 60), Glare = 0, Haze = 1 },
		ColorCorrection = { TintColor = rgb(205, 215, 255), Saturation = -0.1, Contrast = 0.15 },
		Bloom = { Intensity = 0.9, Threshold = 0.9 },
		InteriorLights = false, -- lamp, fireplace and window SurfaceLights off; TV stays on
		PlayerGlow = { Color = rgb(255, 230, 190), Brightness = 0.8, Range = 10 }, -- a PointLight on each player
		Tween = 2,
	},
	-- Short client pulses
	Knockdown = { ColorCorrection = { Brightness = 0.25, Saturation = 0.3 }, Hold = 0.12, Tween = 0.4 },
	Shrink = { FovAdd = 10, FovTime = 1.5, Vignette = P.Ink, VignetteT = 0.6 },
	DustStorm = { Vignette = P.DustStorm, VignetteT = 0.35, Time = 4 },
}

-- Interior lights (style.md "Lighting"). Range in studs. Shadows only where named.
Theme.Lights = {
	FloorLamp = { Color = rgb(255, 190, 120), Brightness = 2.2, Range = 40, Shadows = true },
	WindowSun = { Color = rgb(255, 170, 100), Brightness = 2.5, Range = 50, Angle = 70 }, -- SurfaceLight, inward face
	Fireplace = { Color = rgb(255, 130, 60), Brightness = 2.5, Range = 30, Flicker = 0.4 },
	Tv = { Color = rgb(120, 170, 255), Brightness = 1.5, Range = 26, Angle = 80 }, -- SurfaceLight on the screen
	TrophySpot = { Color = rgb(255, 225, 170), Brightness = 3, Range = 30, Angle = 50 }, -- SpotLight, down
	ZoneArmed = { Color = P.ChampGold, Brightness = 2, Range = 16 },
	GloveTell = { Color = P.FightRed, Brightness = 3, Range = 12 },
	SuctionTell = { Color = P.SuctionBlue, Brightness = 2.5, Range = 14 },
}

-- K.O. Nozzle (style.md "The villain"). Built at the design numbers, then Model:ScaleTo(BuildScale).
Theme.Nozzle = {
	BuildScale = 0.5, -- ~16 L x 9 W x 8.4 H on all fours, ~15 tall reared (GDD 5)
	HeavyweightScale = 0.7, -- 0.5 x 1.4 (Fight Night modifier)
	StatueScale = 1.0, -- the Locker Room statue
	PartBudget = 40, -- + Root (invisible) + Latch (3)
	Colors = {
		Skin = P.ChampSkin,
		SkinShadow = P.SkinShadow,
		Canister = P.Brass,
		Band = P.Copper,
		Belt = P.ChampGold,
		Trunks = P.Trunks,
		Bin = P.BinClear,
		Hatch = P.Copper,
		Handle = P.Charcoal,
		Trigger = P.FightRed,
		Wand = P.Chrome,
		FloorHead = P.Charcoal,
		Glove = P.FightRed,
		Tyre = P.Charcoal,
		Hub = P.Brass,
		EyeWhite = P.EyeWhite,
		Ink = P.Ink,
		Tooth = P.ChampGold,
		FaceMark = P.Ink,
	},
	Materials = {
		Skin = Enum.Material.SmoothPlastic,
		Metal = Enum.Material.Metal, -- canister, bands, belt, plates, hatch, wand, hubs
		Rubber = Enum.Material.SmoothPlastic, -- handle, floor head, tyres
		Tooth = Enum.Material.Neon,
	},
	SkinReflectance = 0.08, -- the bald-head sheen (Skull only)
	BinTransparency = 0.55,
	BinnedDisplayScale = 0.3, -- binned avatars shown at this scale inside the bin (style.md; tech's call how)
	-- Tells (GDD 5.2). The glove/LED switches Material to Neon in the tell colour + a light (Theme.Lights).
	Tell = {
		Jab = { Color = P.JabFlash, Part = "Glove", Time = 0.5 },
		Haymaker = { Color = P.FightRed, Part = "Glove", Time = 0.9 },
		Uppercut = { Color = P.UppercutOrange, Part = "Glove", Time = 0.7 },
		Suction = { Color = P.SuctionBlue, Part = "LED", Time = 0.6, ConeTransparency = 0.7 },
		Sweep = { Color = P.SuctionBlue, Part = "LED", Time = 0.8, ArcTransparency = 0.6 },
		Charge = { Color = P.FightRed, LaneTransparency = 0.45, LaneWidth = 6 },
		DustStorm = { Color = P.DustStorm, Part = "Hatch", Time = 1.0 },
	},
	Led = { Idle = P.LedIdle, Suction = P.SuctionBlue, GassedTransparency = 0.6 },
	Gauge = { Lit = P.ChampGold, Empty = P.Ink, Blink = P.FightRed, Segments = 3 }, -- SurfaceGui on the handle
	Steam = { Color = P.Steam, Rate = 14, Speed = 6, Lifetime = 1.2, Size = 1.2 },
	Bell3Highlight = { OutlineColor = P.FightRed, FillColor = P.FightRed, FillTransparency = 0.85, OutlineTransparency = 0 },
	KnockdownStars = { Color = P.ChampGold, Count = 3, Radius = 2.2, Period = 0.9 },
	DustPuff = { Color = rgb(196, 170, 140), Rate = 10 },
}

-- v2: the high-poly K.O. Nozzle (style.md "v2 boss"). Mesh authored at final size (MeshScale 1 = these studs):
-- crawl ~18 W x 16.7 H (handle top; shoulders ~12.8) x 27 L; reared ~26 tall (5x a 5-stud player).
-- With TextureID set, MeshPart.Color is NOT shown, so colour lives in the baked textures; these are materials,
-- fallback colours (if LoadAsset fails, Models.Nozzle Parts at FallbackScale) and the code-made FX parts.
Theme.NozzleMesh = {
	MeshScale = 1,
	FallbackScale = 0.85, -- v1 Part model at 0.85 ~ the mesh's 25-stud length
	-- node name = { Material, Transparency?, Reflectance? }. Skin/vacuum nodes get a SurfaceAppearance when the
	-- PBR route works (style.md "Realism"); otherwise TextureID only (MeshPart.Color is ignored with a texture).
	Nodes = {
		Head = { Material = Enum.Material.SmoothPlastic },
		Torso = { Material = Enum.Material.SmoothPlastic },
		Legs = { Material = Enum.Material.SmoothPlastic },
		UpperArmL = { Material = Enum.Material.SmoothPlastic },
		UpperArmR = { Material = Enum.Material.SmoothPlastic },
		ForearmL = { Material = Enum.Material.SmoothPlastic },
		ForearmR = { Material = Enum.Material.SmoothPlastic },
		GloveL = { Material = Enum.Material.SmoothPlastic, Transparency = 1 }, -- shown only in punch poses
		GloveR = { Material = Enum.Material.SmoothPlastic, Transparency = 1 },
		VacBody = { Material = Enum.Material.Metal },
		Bin = { Material = Enum.Material.SmoothPlastic, Transparency = 0.5 },
		Dust = { Material = Enum.Material.Fabric },
		Wand = { Material = Enum.Material.Metal },
		Wheels = { Material = Enum.Material.SmoothPlastic },
	},
	Fallback = { Skin = P.ChampSkin, Glove = P.FightRed, Gunmetal = rgb(74, 76, 84), Bin = P.BinClear, Wand = P.Chrome, Accent = P.Copper },
	-- Code-made glow parts welded onto the mesh (Neon). Positions are in style.md.
	ToothGlow = { Color = P.ChampGold, Size = 0.4, LightRange = 6, LightBrightness = 2, Pulse = 1.2 },
	VentGlow = { Color = P.ChampGold, IdleTransparency = 0.6, GassedTransparency = 0.15, Pulse = 2.5 },
	Leds = { Idle = rgb(255, 250, 235), Suction = P.SuctionBlue, Size = Vector3.new(0.76, 0.32, 0.16) },
	-- Tells tint the glove node with a Highlight (texture keeps its look underneath)
	GloveTell = { FillColor = P.FightRed, FillTransparency = 0.35, OutlineColor = rgb(255, 230, 200), OutlineTransparency = 0.2 },
	Flinch = { YawDeg = 3, HeadSnapDeg = 8, Time = 0.12, TierBonus = 0.12 }, -- x (1 + TierBonus * (tier - 1))
}

-- v2 guns (style.md "The 10 guns"; names/tiers = GDD §8, index = tier). Tracer/Muzzle colours avoid FightRed and SuctionBlue (threat-only).
-- Width/Light grow with tier; Shake only for tiers 7-10.
local function gun(name, tracer, muzzle, width, light, shake)
	return { Name = name, Tracer = tracer, Muzzle = muzzle, TracerWidth = width, MuzzleLight = light, Shake = shake }
end
Theme.Guns = {
	gun("Pop Pistol", rgb(255, 236, 170), rgb(255, 214, 140), 0.08, 1.0, 0),
	gun("Jab Revolver", rgb(205, 180, 255), rgb(236, 222, 255), 0.10, 1.3, 0),
	gun("Combo SMG", rgb(170, 255, 120), rgb(214, 255, 170), 0.10, 1.3, 0),
	gun("Knockdown Pump", rgb(255, 150, 60), rgb(255, 200, 120), 0.14, 1.8, 0),
	gun("Southpaw Rifle", rgb(170, 255, 235), rgb(225, 255, 250), 0.14, 1.8, 0),
	gun("Straight Right", rgb(255, 90, 200), rgb(255, 210, 240), 0.22, 2.4, 0),
	gun("Bell Ringer", rgb(180, 120, 255), rgb(255, 214, 90), 0.26, 2.8, 0.15),
	gun("Uppercut Launcher", rgb(255, 170, 50), rgb(255, 230, 150), 0.34, 3.2, 0.3),
	gun("Flurry", rgb(255, 210, 80), rgb(255, 240, 180), 0.18, 3.0, 0.25),
	gun("Title Belt Cannon", P.ChampGold, rgb(255, 255, 230), 0.6, 4.5, 0.6),
}
Theme.GunMaterials = {
	Body = Enum.Material.SmoothPlastic, -- textured polymer, paint, leather
	Metal = Enum.Material.Metal, -- textured steel, chrome, brass, gold
	Glow = Enum.Material.Neon, -- the untextured Glow node, coloured with Guns[i].Muzzle
}

-- v2 effects (style.md "Effects")
Theme.Fx = {
	Damage = {
		Font = Enum.Font.Bangers,
		Normal = { Color = P.Cream, Stroke = P.Ink, Size = 30 },
		WeakSpot = { Color = P.ChampGold, Stroke = P.Ink, Size = 40 },
		Crit = { Color = rgb(255, 150, 40), Stroke = P.Ink, Size = 48, Prefix = "CRIT " },
		FinalBlow = { Color = P.ChampGold, Stroke = P.Ink, Size = 72 },
		Rise = 3.5, Life = 0.85, Jitter = 1.5, MaxPerPlayer = 12,
	},
	Coin = { Color = P.ChampGold, Material = Enum.Material.Metal, Size = Vector3.new(0.9, 0.16, 0.9), Count = 60, Magnet = 0.6 },
	KoFlash = { ColorCorrection = { Brightness = 0.3, Saturation = 0.25 }, Hold = 0.1, Tween = 0.5 },
	HotGun = { Case = P.Chrome, Trim = P.ChampGold, TrimMaterial = Enum.Material.Neon, Beam = P.ChampGold, BeamHeight = 60, Flame = rgb(255, 120, 40) },
	Telegraph = {
		Punch = { Color = P.FightRed, Start = 0.75, End = 0.25, Outline = rgb(255, 230, 200) },
		Slam = { Color = P.FightRed, Start = 0.75, End = 0.2, Outline = rgb(255, 230, 200), OuterRing = P.Cream, RingWidth = 0.6, Shockwave = P.Cream, ShockwaveSize = 36 },
		Suction = { Color = P.SuctionBlue, Start = 0.8, End = 0.45, Outline = rgb(220, 240, 255) },
		Material = Enum.Material.Neon,
		Height = 0.12,
	},
}

-- Strike zones: 12 x 12 rope ring on the floor (GDD 9). Gold = good for players.
Theme.Zone = {
	Size = 12,
	Unarmed = { Pad = P.ChampGold, PadMaterial = Enum.Material.SmoothPlastic, PadTransparency = 0.8, Rope = P.Cream },
	Armed = { Pad = P.ChampGold, PadMaterial = Enum.Material.Neon, PadTransparency = 0.35, Rope = P.ChampGold, Pulse = 0.8 },
	Dented = { Pad = P.Dented, PadMaterial = Enum.Material.SmoothPlastic, PadTransparency = 0.85, Rope = P.Dented },
	Fired = { Flash = rgb(255, 255, 255), FlashTime = 0.15 },
	Posts = P.Brass,
	Glove = P.ChampGold, -- the champ's old trophy gloves are GOLD (his live gloves are red)
	GloveDented = P.Dented,
	Spring = P.Chrome,
	Base = P.Walnut,
}

Theme.Crank = { Body = P.Brass, Handle = P.FightRed, Ring = P.ChampGold, RingIdleTransparency = 0.6, RingMaterial = Enum.Material.Neon }
Theme.Latch = { Button = P.ChampGold, ButtonMaterial = Enum.Material.Neon, Ring = P.ChampGold, Arrow = P.Ink, IdleTransparency = 0.5 }

-- Size gates (GDD 10.1): the arch trim glows gold when YOU fit, stays dull when you don't (client-side).
Theme.Gate = { Fits = P.ChampGold, FitsMaterial = Enum.Material.Neon, TooBig = rgb(120, 92, 80), TooBigMaterial = Enum.Material.SmoothPlastic }

Theme.Sizes = {
	Normal = rgb(255, 244, 222),
	Small = rgb(255, 214, 110),
	Tiny = P.ChampGold,
}

Theme.Popcorn = {
	Kernel = rgb(255, 242, 210),
	Butter = rgb(255, 206, 80),
	KernelSize = { 1.2, 1.0, 0.9 }, -- studs; a pile mixes these
	Golden = P.ChampGold,
	GoldenMaterial = Enum.Material.Neon,
	GoldenBeam = { Color = P.ChampGold, Width = 1.5, Height = 60 },
	BucketStripeA = P.Cream,
	BucketStripeB = P.ChampGold,
}

Theme.DustBunny = { Body = rgb(214, 204, 196), BodyTransparency = 0.15, Eyes = P.Ink, Ping = P.ChampGold }

-- The den's scenery colours by role (style.md "Model list")
Theme.Den = {
	Floor = P.HoneyOak,
	FloorAlt = P.HoneyOakAlt,
	Wall = P.DenTeal,
	Wainscot = P.Walnut,
	Baseboard = P.Walnut,
	Ceiling = P.Ceiling,
	WindowPane = P.SunPane, -- Neon, CastShadow false, Transparency 0.35
	WindowPaneTransparency = 0.35,
	WindowFrame = P.Cream,
	Curtain = P.Mustard,
	RugField = P.RugNavy,
	RugBorder = P.Cream,
	RugMedallion = P.RugBurgundy,
	RugAccent = P.ChampGold,
	Leather = P.Oxblood,
	LeatherDark = P.OxbloodDark,
	Hearth = P.HearthStone,
	Ember = P.Ember,
	Mantel = P.Walnut,
	FrameWood = P.Ink,
	PosterMat = P.Cream,
	Trophy = P.ChampGold,
	TrophyBase = P.Walnut,
	TvBody = P.Ink,
	TvScreen = P.TvGlow,
	LampShade = P.Cream,
	LampPole = P.Brass,
	HallWall = P.DenTealDark,
	MouseHoleDark = P.Ink,
}

-- Champ Card tiers (GDD 12.4: Common, Rare, Epic, Legendary)
Theme.Rarity = {
	Common = rgb(214, 196, 170),
	Rare = rgb(90, 160, 255),
	Epic = rgb(190, 90, 255),
	Legendary = P.ChampGold,
}

Theme.Phase = {
	Lobby = P.ChampGold,
	Countdown = P.FightRed,
	Playing = rgb(255, 244, 222),
	Results = P.ChampGold,
}

-- UI: fight-night poster / ring card (style.md "UI look")
Theme.UI = {
	Font = Enum.Font.Bangers, -- impact: stamps, titles, big numbers
	FontLabel = Enum.Font.Oswald, -- ring-card labels and timers (UPPERCASE)
	FontBody = Enum.Font.GothamBold,
	Radius = 6,
	CardRadius = 4,
	StrokeThickness = 3,
	StrokeColor = P.ChampGold,
	TextStroke = P.Ink,
	TextStrokeThickness = 3,
	Padding = 12,
	PanelColor = rgb(28, 22, 24),
	PanelTransparency = 0.05,
	PanelHeader = P.FightRed, -- the red ribbon bar on top of every panel
	Card = P.Cream, -- ring cards: timer, round card, modifier card
	CardText = P.Ink,
	CardRibbon = P.FightRed,
	CardRibbonText = P.Cream,
	Primary = P.FightRed, -- PLAY, EAT
	PrimaryText = P.Cream,
	Buy = P.ChampGold,
	BuyText = P.Ink,
	Team = P.ChampGold, -- CRANK / RESCUE action
	TeamText = P.Ink,
	Secondary = P.Copper,
	SecondaryText = P.Cream,
	Danger = P.FightRed,
	Suction = P.SuctionBlue,
	ButtonStroke = P.Ink,
	ButtonStrokeThickness = 3,
	TextSizes = { Stamp = 120, Slam = 96, Big = 44, Ring = 36, Body = 24, Small = 18 },
	ButtonHeight = 56,
	MinTouch = 44,
	ActionButton = 112, -- mobile ACTION (CRANK / RESCUE / EAT), round
	ShoveButton = 84,
	SteerButton = 96, -- the < > buttons while binned
	PopScale = 1.3,
	StampRotation = -6, -- degrees; every stamp slab is tilted
	StampSlab = P.FightRed,
	StampText = P.Cream,
	StampGoodSlab = P.ChampGold, -- KNOCKDOWN!, NEW CHAMPION!, CLUTCH RESCUE!
	StampGoodText = P.Ink,
	Vignette = { Hunted = P.FightRed, HuntedT = 0.8, Binned = P.SuctionBlue, BinnedT = 0.75 },
	-- v2 shooter HUD (style.md "UI look")
	Shooter = {
		Crosshair = P.Cream, CrosshairStroke = P.Ink, CrosshairSize = 28, CrosshairHit = P.ChampGold,
		FireButton = 120, FireColor = P.FightRed, FireText = P.Cream, -- mobile hold-to-fire, bottom right
		AimAssistRing = P.ChampGold,
		BossBar = { Fill = P.FightRed, Back = rgb(28, 22, 24), Stroke = P.ChampGold, Height = 34, Width = 0.5 },
		CashColor = P.ChampGold,
		BoardRow = 30, BoardMe = P.ChampGold,
		TierFrame = { -- gun card frame per tier band (shop / rack)
			Early = rgb(140, 132, 124), -- tiers 1-3: steel
			Mid = P.Copper, -- tiers 4-6
			Late = rgb(190, 150, 255), -- tiers 7-9: sci-fi violet
			Title = P.ChampGold, -- tier 10
		},
	},
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
