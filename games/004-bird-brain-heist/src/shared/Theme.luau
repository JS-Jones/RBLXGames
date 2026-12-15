--!strict
--[[
	Theme: every visual token for Don't Shoot the Pigeons! (owner: art-director). Mirrors design/style.md (v3).
	Kit format: pass this table to Kit.World.Util.theme(Theme) / Kit.World.Lobby.Build(..., Theme) /
	Kit.Shared.Theme.merge(Theme). Kit token names (Floor, Wall, Panel, Accent, Accent2, Glow, Good, Bad, ...) are
	aliases inside Theme.Colors / Theme.Materials.

	COLOUR JOBS (never break these; style.md "Palette"):
		BrainMagenta = the PIGEON TEAM / safety (nest domes, gate, pigeon UI and tags, glide trails). No default helmet.
		LaserRed     = THREAT only (turret status light = shot ready, shot trails, crosshair, aim line, PIGEON SWEEP).
		LoafGold     = REWARD / win (Crumbs, the Goal arch + finish ring, results).
		KeyCyan      = pigeon MOVES (DASH streak, DASH/ability buttons, shields, chevrons to the Goal).
		ArmyOlive / SteelSlate = hardware and steel. Grass = the ground. PigeonSlate = feathers.
		Look (owner 2026-12-14): sunny cartoon military base, NO snow/holiday dressing.
		Rarity colours (Frost, SkyBlue, Violet, Ember) = card/upgrade frames ONLY.

	Colors      { [token]: Color3 }  core 8, support, rarity, kit World + UI aliases
	Materials   { [token]: Enum.Material }
	Lighting    { Base, Draft, Crossing, Sweep, Results }: Base is a full preset { Lighting, Atmosphere,
	            ColorCorrection, Bloom, SunRays }; the others are partial layers over Base (Tween = seconds; Blur.Size)
	Clouds      Terrain.Clouds settings
	Pigeon      skins, part colours, glide trail, poses (Dash included), M2 helmet cosmetic
	Turret      skins (Sentry = default), status light, shot, aim line, recoil, tower
	Nest, Field  Start/Goal domes, gate, goal arch, chevrons; field anchors
	Fx          poof, dash, shield, poop, window splat, stamps
	Lights      runway edge light colours (never red)
	Rarity, RarityFx   card frame colours and their glow/shine/gradient
	Phase       round phase colours
	UI          fonts, radius, strokes, padding, text sizes, buttons, draft cards, reveal banner, HUD
	Font, FontBody, Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- Core palette (8)
	PigeonSlate = rgb(104, 116, 150),
	BrainMagenta = rgb(236, 64, 196),
	LaserRed = rgb(255, 44, 56),
	LoafGold = rgb(255, 198, 40),
	KeyCyan = rgb(70, 224, 255),
	ArmyOlive = rgb(96, 112, 60),
	SteelSlate = rgb(70, 80, 96),
	Grass = rgb(118, 192, 78),
	-- Support
	OliveDark = rgb(66, 80, 40),
	Tarmac = rgb(196, 186, 160),
	Sand = rgb(226, 204, 150),
	LeafGreen = rgb(52, 128, 60),
	Bark = rgb(108, 76, 52),
	Straw = rgb(214, 178, 112),
	Coal = rgb(34, 36, 44),
	Stencil = rgb(240, 236, 220),
	NeckTeal = rgb(40, 170, 150),
	NeckPurple = rgb(130, 80, 190),
	EyeOrange = rgb(255, 150, 40),
	BeakCream = rgb(236, 222, 196),
	FootPink = rgb(236, 140, 150),
	Chrome = rgb(214, 222, 232), -- M2 helmet cosmetic only
	Ink = rgb(22, 26, 48),
	SplatWhite = rgb(252, 252, 244),
	Smoke = rgb(222, 226, 232),
	White = rgb(255, 255, 255),
	PanelNavy = rgb(28, 36, 72),
	PanelNavyDark = rgb(16, 20, 44),
	TextDim = rgb(196, 208, 236),
	Good = rgb(96, 226, 128),
	Warn = rgb(255, 160, 50),
	-- Rarity (card/upgrade frames only; chosen not to collide with the colour jobs)
	Frost = rgb(176, 190, 214),
	SkyBlue = rgb(52, 120, 255),
	Violet = rgb(146, 76, 255),
	Ember = rgb(255, 116, 20),
	EmberLight = rgb(255, 214, 96),
}

Theme.Colors = {
	PigeonSlate = P.PigeonSlate,
	BrainMagenta = P.BrainMagenta,
	LaserRed = P.LaserRed,
	LoafGold = P.LoafGold,
	KeyCyan = P.KeyCyan,
	ArmyOlive = P.ArmyOlive,
	SteelSlate = P.SteelSlate,
	Grass = P.Grass,
	OliveDark = P.OliveDark,
	Tarmac = P.Tarmac,
	Sand = P.Sand,
	LeafGreen = P.LeafGreen,
	Bark = P.Bark,
	Straw = P.Straw,
	Coal = P.Coal,
	Stencil = P.Stencil,
	NeckTeal = P.NeckTeal,
	NeckPurple = P.NeckPurple,
	EyeOrange = P.EyeOrange,
	BeakCream = P.BeakCream,
	FootPink = P.FootPink,
	Chrome = P.Chrome,
	Ink = P.Ink,
	SplatWhite = P.SplatWhite,
	Smoke = P.Smoke,
	Frost = P.Frost,
	SkyBlue = P.SkyBlue,
	Violet = P.Violet,
	Ember = P.Ember,
	EmberLight = P.EmberLight,
	-- Kit World aliases (Kit.World.Util tokens): the lobby = an olive barracks deck
	Floor = P.Tarmac,
	FloorAlt = P.Sand,
	Trim = P.OliveDark,
	Wall = P.ArmyOlive,
	WallDark = P.OliveDark,
	Panel = P.PanelNavy,
	Accent = P.LoafGold,
	Glow = P.BrainMagenta,
	Shop = P.BrainMagenta,
	Collection = P.KeyCyan,
	Play = P.BrainMagenta, -- pigeon team colour
	Gold = P.LoafGold,
	Silver = rgb(205, 214, 228),
	Bronze = rgb(205, 128, 72),
	Text = P.White,
	TextStroke = P.Ink,
	Plant = P.LeafGreen,
	Pot = P.ArmyOlive,
	Spawn = P.BrainMagenta,
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = P.KeyCyan,
	TextDim = P.TextDim,
	PanelDark = P.PanelNavyDark,
	Good = P.Good,
	Bad = P.LaserRed,
	Warn = P.Warn,
	Coin = P.LoafGold,
}

Theme.Materials = {
	Default = Enum.Material.SmoothPlastic,
	Grass = Enum.Material.Grass, -- big ground slabs only
	Concrete = Enum.Material.Concrete, -- runway, pads, paths, bunkers, tower base
	Metal = Enum.Material.Metal, -- turret barrels + mount, tower shaft, fences, water tower legs, radar dish
	ForceField = Enum.Material.ForceField, -- nest domes, the Start gate, shield bubbles only
	Neon = Enum.Material.Neon, -- accents only (< 3% of world volume)
	-- No Glass anywhere (Roblox hides semi-transparent parts behind it).
	Glass = Enum.Material.SmoothPlastic,
	-- Kit World aliases
	Floor = Enum.Material.Concrete,
	Trim = Enum.Material.SmoothPlastic,
	Wall = Enum.Material.SmoothPlastic,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.SmoothPlastic,
}

-- Lighting presets (style.md "Lighting"). Technology = Future is set in default.project.json.
Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 14.5,
			GeographicLatitude = 30,
			Brightness = 3,
			Ambient = rgb(120, 118, 112),
			OutdoorAmbient = rgb(150, 148, 140),
			EnvironmentDiffuseScale = 0.7,
			EnvironmentSpecularScale = 0.4,
			GlobalShadows = true,
			ShadowSoftness = 0.25,
			ExposureCompensation = 0,
			FogStart = 0,
			FogEnd = 100000,
			FogColor = rgb(199, 222, 255),
		},
		Atmosphere = {
			Density = 0.26,
			Offset = 0.15,
			Color = rgb(199, 222, 255),
			Decay = rgb(106, 140, 200),
			Glare = 0.2,
			Haze = 1.2,
		},
		ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.2, TintColor = rgb(255, 252, 244) },
		Bloom = { Intensity = 0.5, Size = 24, Threshold = 1.3 },
		SunRays = { Intensity = 0.08, Spread = 0.5 },
	},
	-- card draft + reveal: calm, world blurred behind the cards
	Draft = {
		Tween = 0.4,
		ColorCorrection = { Saturation = 0.08, Contrast = 0.06 },
		Blur = { Size = 10 },
	},
	-- the crossing: back to Base
	Crossing = {
		Tween = 0.4,
		ColorCorrection = { Saturation = 0.2, Contrast = 0.1, TintColor = rgb(255, 252, 244) },
		Blur = { Size = 0 },
	},
	-- PIGEON SWEEP (last 10 s): pulse between TintColor and TintPulse at PulseHz
	Sweep = {
		Tween = 0.25,
		PulseHz = 1,
		ColorCorrection = { TintColor = rgb(255, 222, 222) },
		TintPulse = rgb(250, 246, 250),
	},
	Results = {
		Tween = 1,
		ColorCorrection = { Saturation = 0.12, Contrast = 0.08, TintColor = rgb(255, 252, 244) },
		Bloom = { Intensity = 0.5 },
		Blur = { Size = 0 },
	},
}

-- Terrain.Clouds (puffy summer clouds; no weather particles)
Theme.Clouds = { Cover = 0.5, Density = 0.6, Color = P.White }

Theme.Pigeon = {
	Size = Vector3.new(2.6, 3.0, 4.4), -- body W x H x L
	Wingspan = 7.2,
	-- feather skins: MeshPart.Color shows through the texture's transparent areas (M2 adds more)
	Skins = {
		Classic = P.PigeonSlate,
	},
	DefaultSkin = "Classic",
	Parts = {
		Body = P.PigeonSlate,
		Chest = rgb(146, 158, 188),
		WingBar = rgb(64, 72, 98),
		TailTip = rgb(64, 72, 98),
		NeckTeal = P.NeckTeal,
		NeckPurple = P.NeckPurple,
		Eye = P.White,
		EyeRim = P.EyeOrange,
		Pupil = P.Coal,
		Beak = rgb(70, 66, 74),
		Cere = P.BeakCream,
		Feet = P.FootPink,
	},
	-- the default pigeon has NO helmet (owner 2026-12-14); this is the M2 cosmetic's look
	HelmetCosmetic = {
		Cap = P.Chrome,
		CapMaterial = Enum.Material.Metal,
		Wire = rgb(150, 160, 176),
		Bulb = P.BrainMagenta, -- Neon Ball, blinks 1 Hz
		BulbDiameter = 0.5,
		BlinkHz = 1,
	},
	-- wing-tip glide trail (team read from the turret's view)
	GlideTrail = { Color = P.BrainMagenta, Transparency = 0.6, Lifetime = 0.3, Width = 0.5 },
	NameTag = P.BrainMagenta,
	-- code-driven poses, degrees (style.md "Poses")
	Poses = {
		Glide = { WingRoll = 8, TailSpread = 1 },
		Flap = { WingRollUp = 55, WingRollDown = -35, Hz = 4, BodyBob = 0.3, TailPitch = -10 },
		Dash = { WingYaw = 70, WingRoll = -20, HeadPitch = -10, Time = 0.3, BlendBack = 0.15 },
		Dive = { WingYaw = 55, WingRoll = 20 },
		Idle = { WingRoll = -30, WingYaw = 80, HeadBobHz = 2 },
		HeadLeadFactor = 0.5,
	},
	Ghost = { Color = P.White, Transparency = 0.6 }, -- M2
	InvisibleTransparency = 0.85, -- M2 Invisibility card
}

-- The turret (a player mans it): a military sentry/AA unit. "Sentry" is the default skin (M2 adds shop skins; the old
-- snowman mesh MeshIds.Snowcone becomes one of them).
Theme.Turret = {
	DefaultSkin = "Sentry",
	Skins = {
		Sentry = {
			Housing = P.ArmyOlive,
			Trim = P.OliveDark,
			Base = P.SteelSlate,
			Mount = P.SteelSlate,
			Barrels = P.SteelSlate,
			SightHood = P.SteelSlate,
			Stencil = P.Stencil,
		},
	},
	-- the shot-ready tell: LaserRed Neon light on the housing (+ one under the tower platform)
	StatusLight = {
		Ready = P.LaserRed,
		Reloading = P.Coal,
		Fire = P.White,
		FireFlash = 0.15,
		Diameter = 1.2,
		Material = Enum.Material.Neon,
	},
	Shot = {
		Color = P.SplatWhite,
		Core = P.White, -- Neon core ball, half size
		Trail = P.LaserRed,
		TrailEnd = P.White,
		TrailLifetime = 0.4,
		TrailWidth = 1.2,
		MissPuff = P.Tarmac,
		HitPuff = 5,
		HitPuffTime = 0.2,
	},
	AimLine = { Color = P.LaserRed, Width = 0.15, Transparency = 0.5, Length = 120 }, -- turret player only
	Recoil = { KickStuds = 0.4, KickOut = 0.08, KickBack = 0.2 },
	Turn = { MaxYawDegPerSec = 180, PitchMin = -10, PitchMax = 70 },
	Tower = {
		Base = P.Tarmac,
		BaseMaterial = Enum.Material.Concrete,
		Shaft = P.SteelSlate,
		ShaftMaterial = Enum.Material.Metal,
		Buttress = P.ArmyOlive,
		Platform = P.OliveDark,
		Stripe = P.Stencil,
		Height = 34,
		SightY = 40,
	},
	Position = Vector3.new(0, 0, 0),
}

-- Start / Goal nests (style.md model list + layout)
Theme.Nest = {
	Dome = P.BrainMagenta,
	DomeMaterial = Enum.Material.ForceField,
	DomeTransparency = 0.35,
	DomeSize = Vector3.new(44, 36, 44), -- squashed Ball centred at y 0 (r 22, GDD v3)
	Rim = P.BrainMagenta, -- Neon
	Bowl = P.Straw,
	Pad = P.Tarmac,
	Twigs = P.Bark,
	Eggs = P.SplatWhite,
	Gate = {
		Color = P.BrainMagenta,
		Material = Enum.Material.ForceField,
		Transparency = 0.3,
		TopBar = P.BrainMagenta,
		DropTime = 0.4,
	},
	StartSign = { Text = "START", Color = P.White, Stroke = P.Ink },
	GoalArch = { Color = P.LoafGold, Text = "GOAL", TextColor = P.Ink },
	FinishRing = P.LoafGold, -- Neon
	Chevron = { Color = P.KeyCyan, Spacing = 60 }, -- Neon ground chevrons pointing to the Goal
	StartPos = Vector3.new(0, 0, 260),
	GoalPos = Vector3.new(0, 0, -260),
	Radius = 22,
}

Theme.Field = {
	Size = Vector3.new(260, 110, 580), -- X, ceiling Y, Z (GDD v3)
	CoverMaxHeight = 26,
	CoverGapMin = 18,
	TowerClearRadius = 40, -- open zone, no cover (a Tarmac disc on the grass)
	CoverSpacingMin = 60, -- per lane
	CoverSpacingMax = 100,
	LaneX = { -80, 0, 80 },
	LobbyPos = Vector3.new(0, 30, 350),
}

Theme.Lights = { P.KeyCyan, P.LoafGold } -- runway edge lights; never red

Theme.Fx = {
	Poof = {
		Colors = { P.PigeonSlate, P.White },
		Burst = 24,
		Lifetime = 1.2,
		PuffColor = P.White,
		PuffSize = 4,
		PuffTime = 0.3,
	},
	Dash = {
		TrailStart = P.KeyCyan,
		TrailEnd = P.White,
		TrailLifetime = 0.35,
		TrailLightEmission = 0.6,
		TrailExtra = 0.15, -- the streak stays on 0.15 s after the 0.3 s dash
		FeatherBurst = 6,
		FeatherColors = { P.White, P.PigeonSlate },
		SpeedLines = {
			Count = 14,
			Color = P.White,
			Thickness = 2,
			LengthMin = 80,
			LengthMax = 200,
			Transparency = 0.3,
			Time = 0.25,
		},
		FovKick = 8,
		FovIn = 0.08,
		FovOut = 0.3,
		CameraKick = 0.4,
		ReadyPulse = P.KeyCyan,
	},
	Shield = { Color = P.KeyCyan, Material = Enum.Material.ForceField, Transparency = 0.5, Diameter = 6, PopFeathers = 8 },
	PoopDrop = { Color = P.SplatWhite, Diameter = 0.8 },
	WindowSplat = { Color = P.SplatWhite, Blobs = 4, Hold = 1.5 }, -- the turret player's ScreenGui
	Smoke = { Color = P.Smoke, Transparency = 0.2 }, -- M2 (radius from the GDD)
	RadarPing = P.LaserRed, -- M2 Highlight
	Stamps = {
		Poof = { Text = "POOF!", Color = P.White, Stroke = P.Ink },
		Splat = { Text = "SPLAT!", Color = P.SplatWhite, Stroke = P.BrainMagenta },
		Crossed = { Text = "SAFE!", Color = P.LoafGold, Stroke = P.Ink },
		Sweep = { Text = "PIGEON SWEEP!", Color = P.LaserRed, Stroke = P.White },
		Wipe = { Text = "FLOCK WIPED!", Color = P.LaserRed, Stroke = P.White },
		Survived = { Text = "THE FLOCK SURVIVES!", Color = P.LoafGold, Stroke = P.Ink },
	},
	HitMarker = P.White,
	HitMarkerPoof = P.LoafGold,
}

-- Card / upgrade rarity frames (style.md "Rarity colours"). Never used for any other job.
Theme.Rarity = {
	Common = P.Frost,
	Rare = P.SkyBlue,
	Epic = P.Violet,
	Legendary = P.Ember,
}
Theme.RarityFx = {
	Common = { Glow = false, Shine = false },
	Rare = { Glow = true, Shine = false },
	Epic = { Glow = true, Shine = true },
	Legendary = { Glow = true, Shine = true, Gradient = { P.Ember, P.EmberLight }, Sparkles = 8, Rays = 2 },
}

Theme.Phase = {
	Lobby = P.White,
	Draft = P.BrainMagenta,
	Reveal = P.LaserRed,
	Countdown = P.LoafGold,
	Crossing = P.BrainMagenta,
	Recap = P.LoafGold,
	Results = P.LoafGold,
}

-- UI (style.md "UI look")
Theme.UI = {
	Font = Enum.Font.FredokaOne, -- titles, stamps, card names
	FontCallout = Enum.Font.Bangers, -- TURRET GOT: ..., PIGEON SWEEP!
	FontBody = Enum.Font.GothamBold,
	Radius = 14,
	StrokeThickness = 3,
	StrokeColor = P.Ink,
	TextStroke = P.Ink,
	TextStrokeThickness = 2,
	Padding = 12,
	PanelColor = P.PanelNavy,
	PanelTransparency = 0.1,
	Text = P.White,
	TextDim = P.TextDim,
	Primary = P.BrainMagenta, -- PLAY / pigeon side
	PrimaryText = P.White,
	TurretSide = P.LaserRed,
	Buy = P.LoafGold,
	BuyText = P.Ink,
	Danger = P.LaserRed,
	TextSizes = { Stamp = 110, Callout = 84, Big = 44, Body = 24, Small = 18 },
	MinTouch = 44,
	ButtonHeight = 56,
	FlapButton = { Size = 128, Color = P.White, Stroke = P.BrainMagenta, Text = P.Ink },
	DashButton = {
		Size = 104,
		Color = P.White,
		Stroke = P.KeyCyan,
		StrokeThickness = 4,
		Icon = P.KeyCyan,
		Cooldown = P.Ink,
		CooldownTransparency = 0.45,
		ChargePip = P.KeyCyan,
	},
	AbilityButton = { Size = 80, Color = P.White, Stroke = P.KeyCyan, Cooldown = P.Ink, Badge = P.BrainMagenta, Max = 3 },
	PassiveChip = { Size = 36 },
	FireButton = { Size = 128, Color = P.LaserRed, Stroke = P.Ink, Text = P.White },
	Crosshair = { Color = P.White, Stroke = P.Ink, Size = 28, CooldownRing = P.LaserRed, Hit = P.LoafGold },
	-- card-draft screen (style.md "Card-draft screen")
	Draft = {
		CardSize = Vector2.new(220, 300),
		CardSizeMobile = Vector2.new(150, 210),
		Gap = 24,
		Face = P.PanelNavy,
		FrameThickness = 6,
		PigeonHeader = P.BrainMagenta,
		TurretHeader = P.LaserRed,
		IconDisc = 96,
		NameSize = 26,
		EffectSize = 18,
		TimerBar = P.White,
		TimerWarn = P.LaserRed,
		TimerWarnAt = 3,
		DealStagger = 0.08,
		FlipTime = 0.3,
		LegendaryPause = 0.3,
		HoverLift = 8,
		HoverScale = 1.05,
		OwnedChip = 36,
	},
	-- reveal banner (3 s)
	Reveal = {
		Back = P.LaserRed,
		Text = P.White,
		Stroke = P.Ink,
		TextSize = 56,
		TipSize = 22,
		SlideTime = 0.25,
		Hold = 2.5,
		HeightScale = 0.2,
	},
	Hud = {
		Timer = P.White,
		TimerWarn = P.LaserRed,
		TimerWarnAt = 10,
		FlockIcon = P.BrainMagenta,
		Crumbs = P.LoafGold,
	},
	Stamp = { Rotation = -6, PopFrom = 0.6, PopPeak = 1.15, PopTime = 0.25, Hold = 0.8 },
}

-- Cosmetics (design/cosmetics.md): shop looks only. Birds = Plain/Classic texture set + a Color per node.
local function bird(tex: string, body: Color3, head: Color3, wings: Color3, tail: Color3)
	return { Texture = tex, Body = body, Head = head, Wings = wings, Tail = tail }
end
Theme.Cosmetics = {
	Birds = {
		CityPigeon = bird("Classic", P.PigeonSlate, P.PigeonSlate, P.PigeonSlate, P.PigeonSlate),
		Dove = bird("Plain", rgb(246, 246, 240), rgb(246, 246, 240), rgb(246, 246, 240), rgb(246, 246, 240)),
		Sparrow = bird("Plain", rgb(158, 110, 70), rgb(116, 82, 56), rgb(132, 92, 60), rgb(116, 82, 56)),
		Seagull = bird("Plain", rgb(244, 246, 248), rgb(244, 246, 248), rgb(172, 182, 196), rgb(244, 246, 248)),
		Duck = bird("Plain", rgb(176, 160, 144), rgb(40, 128, 76), rgb(140, 120, 100), rgb(50, 52, 60)),
		Crow = bird("Plain", rgb(44, 46, 64), rgb(44, 46, 64), rgb(64, 62, 96), rgb(44, 46, 64)),
		Parrot = bird("Plain", rgb(34, 168, 96), rgb(255, 220, 70), rgb(50, 110, 230), rgb(50, 110, 230)),
		Owl = bird("Plain", rgb(150, 110, 70), rgb(176, 132, 86), rgb(128, 92, 58), rgb(128, 92, 58)),
		Flamingo = bird("Plain", rgb(255, 140, 180), rgb(255, 140, 180), rgb(255, 140, 180), rgb(255, 140, 180)),
		Toucan = bird("Plain", rgb(40, 42, 52), rgb(40, 42, 52), rgb(40, 42, 52), rgb(40, 42, 52)),
		GoldenPigeon = bird("Classic", P.LoafGold, P.LoafGold, P.LoafGold, P.LoafGold),
		Phoenix = bird("Plain", rgb(255, 128, 30), rgb(255, 196, 60), rgb(255, 150, 40), rgb(230, 80, 40)),
		RoboPigeon = bird("Plain", P.Chrome, rgb(150, 160, 176), P.Chrome, rgb(150, 160, 176)),
		Peacock = bird("Plain", rgb(30, 96, 210), rgb(30, 96, 210), rgb(40, 140, 120), rgb(60, 150, 90)),
	},
	Feature = {
		BeakCream = P.BeakCream,
		Coal = P.Coal,
		GullBill = rgb(255, 206, 60),
		DuckBill = rgb(255, 170, 40),
		OwlFace = rgb(236, 214, 170),
		ToucanOrange = rgb(255, 150, 30),
		ToucanStripe = rgb(255, 214, 60),
		PhoenixFlame = rgb(255, 220, 90),
		RoboMint = rgb(120, 255, 170),
		Bronze = rgb(200, 150, 60),
		Leather = rgb(122, 82, 52),
		GoggleAmber = rgb(255, 190, 90),
		PartyPink = rgb(255, 96, 170),
		PartyYellow = rgb(255, 220, 80),
		CowboyTan = rgb(196, 140, 80),
		BeretGreen = rgb(70, 96, 50),
		TopBand = rgb(110, 60, 160),
		HornCream = rgb(240, 230, 200),
		Jewels = { rgb(150, 90, 255), rgb(50, 200, 120), rgb(70, 140, 255) },
	},
	-- attachments in pigeon model space (studs)
	Attach = {
		Hat = { Node = "Head", Pos = Vector3.new(0, 4.38, -1.47), TiltBack = 23 },
		Beak = { Node = "Head", Pos = Vector3.new(0, 3.2, -2.7) },
		CheekL = { Node = "Head", Pos = Vector3.new(-0.78, 3.35, -2.0) },
		CheekR = { Node = "Head", Pos = Vector3.new(0.78, 3.35, -2.0) },
		Crest = { Node = "Head", Pos = Vector3.new(0, 4.3, -1.3) },
		TipL = { Node = "WingL", Pos = Vector3.new(-3.55, 2.32, 0.75) },
		TipR = { Node = "WingR", Pos = Vector3.new(3.55, 2.32, 0.75) },
		Tail = { Node = "Tail", Pos = Vector3.new(0, 2.0, 3.2) },
		Neck = { Node = "Body", Pos = Vector3.new(0, 2.75, -1.15) },
	},
	-- dash trails: Color keys, Lifetime, Width, LightEmission
	Trails = {
		FeatherStreak = { Colors = { P.KeyCyan, P.White }, Lifetime = 0.35, Width = 0.8, Light = 0.6 },
		JetStream = { Colors = { P.White, P.Smoke }, Lifetime = 0.6, Width = 1.0, Light = 0 },
		Bubbles = { Colors = { rgb(160, 230, 255), P.White }, Lifetime = 0.35, Width = 0.6, Light = 0.3 },
		CandyStripe = { Colors = { rgb(255, 120, 180), P.White, rgb(255, 120, 180), P.White }, Hard = true, Lifetime = 0.45, Width = 0.9, Light = 0.3 },
		Lightning = { Colors = { rgb(255, 250, 160), rgb(140, 200, 255) }, Lifetime = 0.25, Width = 0.6, Light = 1 },
		Rainbow = {
			Colors = { rgb(255, 96, 96), rgb(255, 170, 60), rgb(255, 230, 80), rgb(110, 220, 110), rgb(80, 170, 255), rgb(120, 110, 255), rgb(200, 110, 255) },
			Lifetime = 0.5,
			Width = 1.0,
			Light = 0.5,
		},
		GoldenComet = { Colors = { P.LoafGold, P.White }, Lifetime = 0.55, Width = 1.4, Light = 0.8, Sparkles = 40 },
	},
	PoofColors = {
		Confetti = { rgb(255, 96, 170), rgb(255, 220, 80), rgb(110, 220, 110), rgb(80, 170, 255), rgb(200, 110, 255), P.White },
		Popcorn = { rgb(255, 246, 220), rgb(255, 214, 90) },
		Fireworks = { rgb(255, 110, 200), rgb(120, 220, 255), rgb(255, 230, 120) },
		RubberDucks = { rgb(255, 220, 60), rgb(255, 170, 40) },
		GoldCoins = { P.LoafGold },
	},
	-- turret skins: fallback Tint on MeshPart.Color until the skin texture is approved
	TurretSkins = {
		Sentry = { Tint = P.ArmyOlive, Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
		DesertCamo = { Tint = rgb(214, 186, 132), Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
		JungleCamo = { Tint = rgb(52, 104, 56), Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
		ToySoldier = { Tint = rgb(84, 172, 70), Material = Enum.Material.SmoothPlastic, Reflectance = 0 },
		RoboSentry = { Tint = rgb(236, 240, 246), Material = Enum.Material.SmoothPlastic, Reflectance = 0, Accent = rgb(120, 255, 170) },
		DiscoDome = { Tint = rgb(200, 204, 224), Material = Enum.Material.Foil, Reflectance = 0.25, Sparkles = 4 },
		GoldSentry = { Tint = P.LoafGold, Material = Enum.Material.Metal, Reflectance = 0.1, Sparkles = 3 },
		ChromeSentry = { Tint = P.Chrome, Material = Enum.Material.Metal, Reflectance = 0.35 },
	},
	Shells = {
		PaintShell = { Body = P.SplatWhite, Splat = P.SplatWhite },
		WaterBalloon = { Body = rgb(120, 190, 255), Splat = rgb(120, 190, 255) },
		Tomato = { Body = rgb(235, 70, 50), Stem = rgb(60, 150, 60), Splat = rgb(235, 70, 50) },
		PopcornBall = { Body = rgb(255, 246, 220), Bumps = rgb(255, 214, 90), Splat = rgb(255, 246, 220) },
		Gumball = { Pastels = { rgb(255, 120, 180), rgb(100, 170, 255), rgb(120, 220, 120), rgb(255, 220, 80), rgb(170, 120, 255) } },
		CreamPie = { Crust = rgb(214, 160, 96), Cream = P.White, Cherry = rgb(200, 40, 70), Splat = P.White },
		RubberChicken = { Body = rgb(255, 224, 80), Comb = rgb(255, 90, 90), Beak = rgb(255, 160, 40), Splat = rgb(255, 224, 80) },
		GlitterBomb = { Body = P.Chrome, Splat = rgb(255, 140, 200) },
	},
	Booths = {
		BirdCoop = { Color = P.BrainMagenta, Color2 = P.Stencil },
		HatRack = { Color = P.Straw, Color2 = P.Stencil },
		TrailPoof = { Color = P.KeyCyan, Color2 = P.Stencil },
		Armory = { Color = P.OliveDark, Color2 = P.Sand },
		SupplyDrop = { Color = P.LoafGold, Color2 = P.Stencil },
		PlinthSpin = 30, -- deg/s
		PlinthCycle = 6, -- s
	},
	Tile = { Size = Vector2.new(140, 170), SizeMobile = Vector2.new(110, 136), Frame = 4, Equipped = P.BrainMagenta, Price = P.LoafGold },
}

-- Card icon categories (style.md "Card art"): glyph colour per category; disc colour
Theme.CardArt = {
	Disc = rgb(44, 56, 104),
	DiscStroke = P.Ink,
	Pigeon = {
		Movement = P.KeyCyan,
		Defence = P.White,
		Stealth = rgb(170, 200, 230),
		Tricks = rgb(255, 120, 180),
		Flock = P.BrainMagenta,
	},
	Turret = {
		FireRate = P.LaserRed,
		Shells = P.White,
		Vision = rgb(255, 176, 60),
		Control = P.Stencil,
		ControlStripes = { P.Sand, P.Coal },
		Air = P.ArmyOlive,
		AirDisc = P.Tarmac,
	},
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
