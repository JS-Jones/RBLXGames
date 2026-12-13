--!strict
--[[
	Theme: every visual token for Bird Brain Heist (owner: art-director). Mirrors design/style.md.
	Kit format: pass this table to Kit.World.Util.theme(Theme) / Kit.World.Lobby.Build(..., Theme) /
	Kit.Shared.Theme.merge(Theme). Kit token names (Floor, Wall, Panel, Accent, Accent2, Glow, Good, Bad, ...) are
	aliases inside Theme.Colors / Theme.Materials.

	COLOUR JOBS (never break these; style.md "Palette"):
		BrainMagenta = the PIGEON TEAM (helmet bulbs, silo nest, pigeon half of the meter, pigeon UI).
		LaserRed     = THREAT only (laser, lock ring, pellet trails, locked eyes, ALARM, turret half of the meter).
		LoafGold     = the PRIZE (gold cards, Golden Loaf, lock lights, Breadcrumbs, rewards).
		KeyCyan      = PICK UP / DELIVER HERE (white card rims + pillars, the vault card slot, arrows).
		ArmyOlive / SteelSlate = hardware and heavy masses. Snow = the ground. PigeonSlate = feathers.

	Theme.Colors      { [token]: Color3 }  core 8, support, FX, kit World + UI aliases
	Theme.Materials   { [token]: Enum.Material }
	Theme.Lighting    { Base, LoafOut, Alarm, Results }: Base is a full preset { Lighting, Atmosphere,
	                  ColorCorrection, Bloom, SunRays }; the others are partial layers over Base (Tween = seconds)
	Theme.Snowfall    client particle settings (off in the turret view)
	Theme.Pigeon      skins (feather Color shown through the texture alpha), part colours, helmet, poses
	Theme.Snowcone    turret part colours, eye states, laser, pellets, jam/splat
	Theme.Vault, Theme.Card, Theme.Loaf, Theme.Silo, Theme.Pillar   pickups and landmarks
	Theme.Fx          poof, splat, stamps
	Theme.Bulbs       holiday bulb colours (never red)
	Theme.Rarity, Theme.Phase   kit tables
	Theme.UI          fonts, radius, strokes, padding, text sizes, button sizes, meter
	Theme.Font, Theme.FontBody, Theme.Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- Core palette (8)
	PigeonSlate = rgb(124, 138, 170),
	BrainMagenta = rgb(236, 64, 196),
	LaserRed = rgb(255, 44, 56),
	LoafGold = rgb(255, 198, 40),
	KeyCyan = rgb(70, 224, 255),
	ArmyOlive = rgb(104, 124, 72),
	SteelSlate = rgb(62, 74, 96),
	Snow = rgb(232, 240, 252),
	-- Support
	OliveDark = rgb(74, 90, 52),
	SnowShade = rgb(196, 212, 236),
	PineGreen = rgb(46, 98, 76),
	Bark = rgb(108, 76, 52),
	Straw = rgb(214, 178, 112),
	SiloSilver = rgb(196, 204, 214),
	Coal = rgb(34, 36, 44),
	Carrot = rgb(255, 132, 36),
	BeretMaroon = rgb(120, 40, 64),
	NeckTeal = rgb(40, 170, 150),
	NeckPurple = rgb(130, 80, 190),
	EyeOrange = rgb(255, 150, 40),
	BeakCream = rgb(236, 222, 196),
	FootPink = rgb(236, 140, 150),
	Chrome = rgb(214, 222, 232),
	Ink = rgb(22, 26, 48),
	SplatWhite = rgb(252, 252, 244),
	VaultMetal = rgb(150, 162, 182),
	Toasted = rgb(214, 140, 40),
	BulbGreen = rgb(90, 220, 130),
	White = rgb(255, 255, 255),
	PanelNavy = rgb(28, 36, 72),
	PanelNavyDark = rgb(16, 20, 44),
	TextDim = rgb(196, 208, 236),
	Good = rgb(96, 226, 128),
	Warn = rgb(255, 160, 50),
}

Theme.Colors = {
	PigeonSlate = P.PigeonSlate,
	BrainMagenta = P.BrainMagenta,
	LaserRed = P.LaserRed,
	LoafGold = P.LoafGold,
	KeyCyan = P.KeyCyan,
	ArmyOlive = P.ArmyOlive,
	SteelSlate = P.SteelSlate,
	Snow = P.Snow,
	OliveDark = P.OliveDark,
	SnowShade = P.SnowShade,
	PineGreen = P.PineGreen,
	Bark = P.Bark,
	Straw = P.Straw,
	SiloSilver = P.SiloSilver,
	Coal = P.Coal,
	Carrot = P.Carrot,
	BeretMaroon = P.BeretMaroon,
	NeckTeal = P.NeckTeal,
	NeckPurple = P.NeckPurple,
	EyeOrange = P.EyeOrange,
	BeakCream = P.BeakCream,
	FootPink = P.FootPink,
	Chrome = P.Chrome,
	Ink = P.Ink,
	SplatWhite = P.SplatWhite,
	VaultMetal = P.VaultMetal,
	Toasted = P.Toasted,
	BulbGreen = P.BulbGreen,
	-- Kit World aliases (Kit.World.Util tokens): the Lobby Barn loft
	Floor = P.Straw,
	FloorAlt = rgb(196, 160, 98),
	Trim = P.ArmyOlive,
	Wall = P.Bark,
	WallDark = rgb(84, 58, 40),
	Panel = P.PanelNavy,
	Accent = P.LoafGold,
	Glow = P.KeyCyan,
	Shop = P.BrainMagenta,
	Collection = P.KeyCyan,
	Play = P.BrainMagenta, -- the flock pad: pigeon team colour
	Gold = P.LoafGold,
	Silver = rgb(205, 214, 228),
	Bronze = rgb(205, 128, 72),
	Text = P.White,
	TextStroke = P.Ink,
	Plant = P.PineGreen,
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
	Snow = Enum.Material.Snow, -- big ground and roof slabs only
	Metal = Enum.Material.Metal, -- vault face/frame, silo, tower collar, fences
	Concrete = Enum.Material.Concrete, -- runway, pads, bunkers, vault walls
	Neon = Enum.Material.Neon, -- accents only (< 3% of world volume)
	Wood = Enum.Material.WoodPlanks, -- the Lobby Barn walls only
	-- No Glass anywhere (Roblox hides semi-transparent parts behind it).
	Glass = Enum.Material.SmoothPlastic,
	-- Kit World aliases
	Floor = Enum.Material.WoodPlanks, -- barn loft floor
	Trim = Enum.Material.SmoothPlastic,
	Wall = Enum.Material.WoodPlanks,
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
	Plant = Enum.Material.SmoothPlastic,
	Pot = Enum.Material.SmoothPlastic,
}

-- Lighting presets (style.md "Lighting"). Technology = Future is set in default.project.json.
Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 14.2,
			GeographicLatitude = 35,
			Brightness = 2.6,
			Ambient = rgb(112, 122, 150),
			OutdoorAmbient = rgb(150, 164, 198),
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.4,
			GlobalShadows = true,
			ShadowSoftness = 0.35,
			ExposureCompensation = -0.15,
			FogStart = 0,
			FogEnd = 100000,
			FogColor = rgb(206, 224, 248),
		},
		Atmosphere = {
			Density = 0.24,
			Offset = 0.1,
			Color = rgb(206, 224, 248),
			Decay = rgb(120, 150, 204),
			Glare = 0,
			Haze = 0.6,
		},
		ColorCorrection = { Brightness = 0, Contrast = 0.12, Saturation = 0.18, TintColor = rgb(248, 250, 255) },
		Bloom = { Intensity = 0.6, Size = 24, Threshold = 1.35 },
		SunRays = { Intensity = 0.05, Spread = 0.4 },
	},
	-- vault open / loaf climax: warm and exciting
	LoafOut = {
		Tween = 1.5,
		ColorCorrection = { Saturation = 0.26, TintColor = rgb(255, 244, 214) },
		Bloom = { Intensity = 0.9 },
	},
	-- ALARM MALFUNCTION: pulse between TintColor and TintPulse at PulseHz for Duration s, then LoafOut
	Alarm = {
		Tween = 0.25,
		Duration = 3,
		PulseHz = 0.5,
		ColorCorrection = { TintColor = rgb(255, 214, 214) },
		TintPulse = rgb(255, 240, 240),
	},
	Results = {
		Tween = 1,
		ColorCorrection = { Saturation = 0.1, Contrast = 0.08, TintColor = rgb(248, 250, 255) },
		Bloom = { Intensity = 0.6 },
	},
}

-- Client snowfall (a part 40 studs above the camera); off in the turret view
Theme.Snowfall = {
	Height = 40,
	Area = Vector3.new(140, 1, 140),
	Rate = 35,
	SizeMin = 0.15,
	SizeMax = 0.35,
	SpeedMin = 6,
	SpeedMax = 10,
	Transparency = 0.2,
	Color = P.White,
	Lifetime = 6,
}

-- Light pillars over pickups (style.md rule 3)
Theme.Pillar = {
	Diameter = 0.6,
	Height = 40,
	Transparency = 0.35,
	BobStuds = 0.5,
	BobHz = 1,
	SpinDegPerSec = 90,
	DroppedPulseHz = 2,
}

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
	Helmet = {
		Cap = P.Chrome,
		CapMaterial = Enum.Material.Metal,
		Wire = rgb(150, 160, 176),
		Antenna = rgb(150, 160, 176),
		Bulb = P.BrainMagenta, -- Neon Ball, blinks 1 Hz
		BulbDiameter = 0.5,
		BlinkHz = 1,
	},
	GoldCarrierHighlight = { Color = P.LoafGold, FillTransparency = 0.8, OutlineTransparency = 0 },
	LoafCarrierHighlight = { Color = P.LoafGold, FillTransparency = 0.6, OutlineTransparency = 0 },
	-- code-driven poses, degrees (style.md "Poses")
	Poses = {
		Glide = { WingRoll = 8, TailSpread = 1 },
		Flap = { WingRollUp = 65, WingRollDown = -35, Hz = 4, BodyBob = 0.3, TailPitch = -10 },
		Dive = { WingYaw = 55, WingRoll = 20 },
		Idle = { WingRoll = -80, HeadBobHz = 2 },
		HeadLeadFactor = 0.5,
	},
}

Theme.Snowcone = {
	DomeDiameter = 12,
	Parts = {
		Dome = P.ArmyOlive,
		Ring = P.OliveDark,
		Face = P.Snow,
		Visor = P.SteelSlate,
		Coal = P.Coal,
		Nose = P.Carrot,
		Beret = P.BeretMaroon,
		Badge = P.LoafGold,
		Mount = P.OliveDark,
		Barrels = P.OliveDark,
		MuzzlePlate = P.SteelSlate,
		MuzzleRing = P.LaserRed, -- Neon
		Strap = P.OliveDark,
	},
	Eyes = { Idle = P.Coal, Locking = P.LaserRed, Jammed = P.SplatWhite, Diameter = 1.2 },
	Laser = {
		Color = P.LaserRed,
		Width = 0.35,
		LightEmission = 1,
		LockRingStart = 5,
		LockRingEnd = 2,
		LockTime = 0.5,
	},
	Pellet = { Color = P.White, Diameter = 0.8, Trail = P.LaserRed, TrailLifetime = 0.6 },
	Splat = { Color = P.SplatWhite, Hold = 1.5, Count = 4 },
	Jam = { Shell = P.SplatWhite, Drips = 6, Duration = 4 },
	Turn = { MaxYawDegPerSec = 120, PitchMin = -10, PitchMax = 70, BarrelSpinDegPerSec = 720 },
	Tower = { Shaft = P.SteelSlate, Buttress = P.ArmyOlive, Platform = P.OliveDark, SnowCap = P.SnowShade },
}

Theme.Vault = {
	Face = P.SteelSlate,
	Side = P.ArmyOlive,
	Door = P.VaultMetal,
	Inlay = P.LoafGold,
	LockOff = P.Coal,
	LockOn = P.LoafGold,
	LockLights = 12,
	SignText = P.LoafGold,
	Slot = P.KeyCyan,
	SlotFlash = P.White,
	SlotDiameter = 14,
	Beacon = P.LaserRed, -- alarm only
	InsideGlow = rgb(255, 214, 120),
	OpenAngle = 100,
	OpenTime = 1.2,
	WheelTurnPerCard = 120,
}

Theme.Card = {
	White = { Body = P.White, Rim = P.KeyCyan, Pillar = P.KeyCyan, Size = Vector3.new(3.2, 2.0, 0.3) },
	Gold = { Body = P.LoafGold, Rim = P.LoafGold, Pillar = P.LoafGold, Size = Vector3.new(4.16, 2.6, 0.39) },
	Chip = P.LoafGold,
	Stripe = P.SteelSlate,
	CarriedScale = 0.75,
	DroppedRing = P.White,
}

Theme.Loaf = {
	Size = Vector3.new(3.0, 2.8, 5.0), -- W x H x L
	CarriedScale = 0.8,
	Crust = P.LoafGold,
	Toasted = P.Toasted,
	Shine = rgb(255, 240, 180),
	Pillar = P.LoafGold,
	PillarDiameter = 1.2,
	PillarHeight = 120,
	PillarTransparency = 0.3,
	Light = { Color = rgb(255, 210, 120), Range = 16, Brightness = 2 },
	Pedestal = P.SteelSlate,
	PedestalRing = P.LoafGold,
}

Theme.Silo = {
	Body = P.SiloSilver,
	Bands = P.BrainMagenta,
	Nest = P.Straw,
	Eggs = P.SplatWhite,
	LaunchRing = P.BrainMagenta,
	Beacon = P.BrainMagenta, -- on while the loaf is out
	BeaconHeight = 120,
}

Theme.Bulbs = { P.KeyCyan, P.LoafGold, P.BrainMagenta, P.BulbGreen } -- never red

Theme.Fx = {
	Poof = {
		Colors = { P.PigeonSlate, P.White },
		Burst = 24,
		Lifetime = 1.2,
		PuffColor = P.White,
		PuffSize = 4,
		PuffTime = 0.3,
	},
	PoopDrop = { Color = P.SplatWhite, Diameter = 0.8 },
	Stamps = {
		Poof = { Text = "POOF!", Color = P.White, Stroke = P.Ink },
		Splat = { Text = "SPLAT!", Color = P.SplatWhite, Stroke = P.BrainMagenta },
		Beep = { Color = P.KeyCyan, Stroke = P.Ink },
		VaultOpen = { Text = "VAULT OPEN!", Color = P.LoafGold, Stroke = P.Ink },
		Alarm = { Text = "ALARM MALFUNCTION!", Color = P.LaserRed, Stroke = P.White },
		Jammed = { Text = "TURRET JAMMED!", Color = P.SplatWhite, Stroke = P.BrainMagenta },
	},
	HitMarker = P.White,
	HitMarkerPoof = P.LoafGold,
}

Theme.Rarity = {
	Common = rgb(196, 208, 236),
	Uncommon = P.BulbGreen,
	Rare = P.KeyCyan,
	Epic = P.BrainMagenta,
	Legendary = P.LoafGold,
	Mythic = rgb(255, 120, 220),
}

Theme.Phase = {
	Lobby = P.KeyCyan,
	Countdown = P.LoafGold,
	Playing = P.BrainMagenta,
	Results = P.LoafGold,
}

-- UI (style.md "UI look")
Theme.UI = {
	Font = Enum.Font.FredokaOne, -- titles and stamps
	FontCallout = Enum.Font.Bangers, -- ALARM MALFUNCTION!, TURRET JAMMED!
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
	Primary = P.BrainMagenta, -- PLAY / pigeon actions
	PrimaryText = P.White,
	Buy = P.LoafGold,
	BuyText = P.Ink,
	Danger = P.LaserRed,
	TextSizes = { Stamp = 110, Callout = 84, Big = 44, Body = 24, Small = 18 },
	MinTouch = 44,
	ButtonHeight = 56,
	FlapButton = { Size = 128, Color = P.White, Stroke = P.BrainMagenta, Text = P.Ink },
	PoopButton = { Size = 96, Color = P.SplatWhite, Stroke = P.BrainMagenta, Text = rgb(120, 86, 50), Cooldown = P.Ink },
	FireButton = { Size = 128, Color = P.LaserRed, Stroke = P.Ink, Text = P.White },
	Meter = {
		Width = 420,
		Height = 34,
		WidthMobile = 300,
		HeightMobile = 28,
		Pigeons = P.BrainMagenta,
		Turret = P.LaserRed,
		Back = P.PanelNavyDark,
		Lock = P.LoafGold,
	},
	CarryChip = { Size = 64, White = P.KeyCyan, Gold = P.LoafGold },
	Crosshair = { Color = P.White, Stroke = P.Ink, Size = 28, Hit = P.LoafGold, AssistRing = P.LaserRed, LeadDot = P.LaserRed },
	Stamp = { Rotation = -6, PopFrom = 0.6, PopPeak = 1.15, PopTime = 0.25, Hold = 0.8 },
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
