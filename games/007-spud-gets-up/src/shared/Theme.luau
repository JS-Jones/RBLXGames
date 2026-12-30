--!strict
--[[
	Theme: every visual token for Spud Gets Up (owner: art-director). Mirrors design/style.md (Phase 2).
	Kit format: pass to Kit.Shared.Theme.merge(Theme) / Kit UI builders. Kit token names (Accent, Panel, Text, Good,
	Bad, ...) are aliases inside Theme.Colors.

	COLOUR JOBS (never break these; style.md "Palette"):
		CakePink   = THE GOAL only (cakes, cherry, tonight's cake glow, the cake on the height bar)
		CrumbGold  = CURRENCY only (Golden Crumbs, prices, gold rims)
		GripHoney  = GRIP lips;  SlipIce = SLIP shine streaks;  SpringMint = SPRING;  RotGrey = THE ROT and sleepers
		NoteCream  = lore and UI paper;  Ink = outlines, text, pupils, play-surface edge line
		Materials are never told apart by colour alone: Theme.Surfaces gives shape, pattern, motion and feedback.

	Colors      { [token]: Color3 }  core 8, support, zone backdrops, skins, kit aliases
	Materials   { [token]: Enum.Material }
	Zones       { [1..6]: { Name, Wall, Shadow, Accent, Lighting = preset key } }; ZonePrologue, ZoneGarden the same
	Lighting    { Base, Kitchen, Pantry, Laundry, Stairwell, Attic, Roof, Garden }: full presets
	            { Lighting, Atmosphere, ColorCorrection, Bloom }; Turn = partial layer; Decay[n] = rebirth layers;
	            BlendBand / Tween = the camera-height blend
	PlayPlane   depth layers of the side-on world (z values)
	Surfaces    per material class: lip, pattern, motion, hit feedback, fallback material
	Spud        size, skins, face nodes and expressions (Faces), squash, sleeper and Mum looks
	Chair, Fork, Cake, Note, Camera, Fall, Budget
	UI          fonts, radius, strokes, padding, text sizes, buttons, HUD, note card
	Font, FontBody, Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- Core (8, one job each)
	CakePink = rgb(255, 64, 140),
	CrumbGold = rgb(255, 198, 52),
	GripHoney = rgb(222, 150, 80),
	SlipIce = rgb(190, 232, 255),
	SpringMint = rgb(96, 226, 176),
	RotGrey = rgb(152, 160, 142),
	NoteCream = rgb(252, 244, 226),
	Ink = rgb(48, 34, 62),
	-- Support
	SpudSkin = rgb(222, 178, 112),
	RootBrown = rgb(118, 80, 50),
	MoonWhite = rgb(236, 242, 255),
	ForkSteel = rgb(206, 214, 226),
	LeafGreen = rgb(96, 176, 84),
	MumLilac = rgb(196, 160, 240),
	FlowerYolk = rgb(255, 214, 80),
	Plum = rgb(140, 84, 120),
	Parchment = rgb(238, 222, 186),
	White = rgb(255, 255, 255),
	TextDim = rgb(120, 104, 128),
	-- Zone backdrops
	BlushPink = rgb(255, 206, 222),
	FridgeGlow = rgb(255, 244, 214),
	Apricot = rgb(246, 196, 140),
	Toffee = rgb(150, 96, 60),
	JarAmber = rgb(255, 180, 70),
	Lilac = rgb(206, 196, 240),
	Periwinkle = rgb(120, 118, 180),
	SoapBlue = rgb(200, 230, 255),
	Dusk = rgb(120, 128, 160),
	Slate = rgb(68, 72, 100),
	NightLamp = rgb(255, 200, 140),
	Damp = rgb(128, 138, 124),
	Moss = rgb(78, 90, 80),
	Bulb = rgb(255, 226, 160),
	NightBlue = rgb(44, 60, 112),
	Deep = rgb(26, 34, 70),
	RoseGold = rgb(255, 196, 170),
	FlowerGlow = rgb(255, 220, 180),
	-- Skins (fallback tints when the skin texture isn't approved yet)
	Russet = rgb(164, 104, 64),
	Sweet = rgb(236, 132, 92),
	Purple = rgb(132, 82, 160),
	Golden = rgb(238, 196, 96),
	HashBrown = rgb(214, 160, 70),
}

Theme.Colors = {
	CakePink = P.CakePink,
	CrumbGold = P.CrumbGold,
	GripHoney = P.GripHoney,
	SlipIce = P.SlipIce,
	SpringMint = P.SpringMint,
	RotGrey = P.RotGrey,
	NoteCream = P.NoteCream,
	Ink = P.Ink,
	SpudSkin = P.SpudSkin,
	RootBrown = P.RootBrown,
	MoonWhite = P.MoonWhite,
	ForkSteel = P.ForkSteel,
	LeafGreen = P.LeafGreen,
	MumLilac = P.MumLilac,
	FlowerYolk = P.FlowerYolk,
	Plum = P.Plum,
	Parchment = P.Parchment,
	White = P.White,
	BlushPink = P.BlushPink,
	FridgeGlow = P.FridgeGlow,
	Apricot = P.Apricot,
	Toffee = P.Toffee,
	JarAmber = P.JarAmber,
	Lilac = P.Lilac,
	Periwinkle = P.Periwinkle,
	SoapBlue = P.SoapBlue,
	Dusk = P.Dusk,
	Slate = P.Slate,
	NightLamp = P.NightLamp,
	Damp = P.Damp,
	Moss = P.Moss,
	Bulb = P.Bulb,
	NightBlue = P.NightBlue,
	Deep = P.Deep,
	RoseGold = P.RoseGold,
	FlowerGlow = P.FlowerGlow,
	Russet = P.Russet,
	Sweet = P.Sweet,
	Purple = P.Purple,
	Golden = P.Golden,
	HashBrown = P.HashBrown,
	-- Kit aliases
	Accent = P.CakePink,
	Accent2 = P.MumLilac,
	Text = P.Ink,
	TextDim = P.TextDim,
	TextStroke = P.White,
	Panel = P.NoteCream,
	PanelDark = P.Parchment,
	Good = P.SpringMint,
	Bad = P.Plum, -- never red: nothing in this game is a "fail"
	Warn = P.GripHoney,
	Gold = P.CrumbGold,
	Silver = rgb(205, 214, 228),
	Bronze = rgb(205, 128, 72),
	Coin = P.CrumbGold,
	Glow = P.CakePink,
}

Theme.Materials = {
	Default = Enum.Material.SmoothPlastic, -- Spud, cakes, props, notes, every MeshPart (texture carries the look)
	Wood = Enum.Material.WoodPlanks, -- grip fallback (wood)
	Fabric = Enum.Material.Fabric, -- grip fallback (fabric), spring
	Soil = Enum.Material.Ground, -- grip fallback (soil), the garden bed
	Glass = Enum.Material.Glass, -- slip fallback (glass); never a gameplay part behind it
	Metal = Enum.Material.Metal, -- slip fallback (metal), the fork in fallback
	Neon = Enum.Material.Neon, -- accents only, under 2 % of the screen
	-- Kit aliases
	Panel = Enum.Material.SmoothPlastic,
	Glow = Enum.Material.Neon,
}

-- Side-on world depth layers (style.md "The play plane"). Camera at -Z looking +Z.
Theme.PlayPlane = {
	Z = 0,
	SurfaceFront = -3, -- every play polygon is extruded from z -3 to +3
	SurfaceBack = 3,
	NearWall = { 5, 9 }, -- notes, lore props, landmarks (no collision)
	Backdrop = { 12, 40 },
	Impostor = 80, -- the house silhouette, Persistent
	LipThickness = 0.6,
	EdgeLine = { Width = 0.25, Color = P.Ink },
	BackdropDesaturate = 0.4, -- backdrops pushed 40 % toward grey and the zone Shadow colour
	MinValueContrast = 0.3,
	BackdropMinValue = 0.25,
}

-- Material classes: shape + pattern + motion + feedback (never colour alone)
Theme.Surfaces = {
	grip = {
		Lip = P.GripHoney,
		Teeth = { Height = 0.3, Spacing = 0.8 },
		Pattern = { wood = "grain", soil = "crumbs", fabric = "stitch" },
		Fallback = { wood = Enum.Material.WoodPlanks, soil = Enum.Material.Ground, fabric = Enum.Material.Fabric },
		Body = { wood = rgb(196, 132, 84), soil = rgb(138, 96, 64), fabric = rgb(236, 170, 190) },
		Hit = { Particle = "chips", Color = P.GripHoney, Count = 3, Sink = 0.3, Sound = "thunk" },
	},
	slip = {
		Lip = P.SlipIce,
		Streaks = { Color = P.SlipIce, Spacing = 4, Angle = 35, Width = 0.25 },
		Drips = { wet = 3 },
		Fallback = { glass = Enum.Material.Glass, metal = Enum.Material.Metal, wet = Enum.Material.Glass },
		Reflectance = { glass = 0.15, metal = 0.2, wet = 0.15 },
		Body = { glass = rgb(214, 236, 246), metal = rgb(186, 196, 210), wet = rgb(170, 206, 226) },
		Hit = { Particle = "sparkle", Color = P.White, Count = 5, Sound = "squeak" },
	},
	spring = {
		Lip = P.SpringMint,
		Bulge = 0.6,
		Coils = true,
		Bob = { Amplitude = 0.1, Period = 2 },
		Wobble = { Time = 0.4, Amplitude = 0.25 },
		Fallback = Enum.Material.Fabric,
		Body = P.SpringMint,
		Hit = { Particle = "ring", Color = P.SpringMint, Count = 1, Sound = "boing" },
	},
	root = {
		Lip = P.RootBrown,
		Knot = { Radius = 0.8, Color = rgb(92, 62, 40) },
		Sway = { Degrees = 3, Period = 5 },
		Buds = P.LeafGreen,
		Fallback = Enum.Material.Wood,
		Body = P.RootBrown,
		Hit = { Particle = "flecks", Color = P.RootBrown, Count = 3, Sound = "creak" },
	},
	rot = {
		Lip = P.RotGrey,
		Droop = 0.4,
		Spots = rgb(110, 118, 104),
		Motes = { Color = rgb(210, 214, 204), Rate = 3, Speed = 0.6 },
		ShakeAt = { 0.5, 1.0, 1.4 }, -- seconds of grip (the GDD's 1.5 s drop wins)
		Fallback = Enum.Material.Fabric,
		Body = P.RotGrey,
		Hit = { Particle = "puff", Color = P.RotGrey, Count = 4, Sound = "squish" },
	},
}

-- Lighting presets (style.md "Lighting"). Technology ShadowMap is set in default.project.json. ClockTime 0 always.
local function preset(
	brightness: number,
	ambient: Color3,
	outdoor: Color3,
	density: number,
	haze: number,
	atmo: Color3,
	sat: number,
	contrast: number,
	tint: Color3,
	bloomInt: number,
	bloomSize: number,
	bloomThr: number
)
	return {
		Lighting = {
			ClockTime = 0,
			GeographicLatitude = 30,
			Brightness = brightness,
			Ambient = ambient,
			OutdoorAmbient = outdoor,
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 0.3,
			GlobalShadows = true,
			ShadowSoftness = 0.3,
			ExposureCompensation = 0,
			FogStart = 0,
			FogEnd = 100000,
		},
		Atmosphere = { Density = density, Offset = 0, Color = atmo, Decay = atmo, Glare = 0, Haze = haze },
		ColorCorrection = { Brightness = 0, Contrast = contrast, Saturation = sat, TintColor = tint },
		Bloom = { Intensity = bloomInt, Size = bloomSize, Threshold = bloomThr },
	}
end

Theme.Lighting = {
	Kitchen = preset(2.2, rgb(150, 120, 140), rgb(170, 140, 160), 0.25, 1.0, rgb(255, 214, 230), 0.3, 0.1, rgb(255, 246, 250), 0.7, 24, 1.6),
	Pantry = preset(2.0, rgb(150, 120, 96), rgb(160, 130, 104), 0.28, 1.2, rgb(246, 210, 160), 0.18, 0.1, rgb(255, 240, 220), 0.7, 24, 1.6),
	Laundry = preset(2.0, rgb(136, 132, 170), rgb(150, 150, 190), 0.28, 1.0, rgb(214, 210, 245), 0.1, 0.08, rgb(245, 245, 255), 0.6, 24, 1.6),
	Stairwell = preset(1.4, rgb(96, 100, 132), rgb(104, 108, 140), 0.35, 1.4, rgb(120, 128, 160), -0.05, 0.12, rgb(225, 232, 255), 0.8, 28, 1.5),
	Attic = preset(1.2, rgb(100, 108, 98), rgb(104, 112, 104), 0.48, 2.2, rgb(140, 150, 136), -0.25, 0.1, rgb(232, 240, 226), 0.8, 28, 1.5),
	Roof = preset(1.8, rgb(90, 100, 150), rgb(110, 124, 180), 0.22, 0.6, rgb(90, 110, 170), -0.1, 0.14, rgb(220, 232, 255), 0.9, 32, 1.4),
	Garden = preset(2.4, rgb(170, 140, 140), rgb(190, 160, 160), 0.2, 0.8, rgb(255, 210, 196), 0.25, 0.1, rgb(255, 236, 226), 1.0, 32, 1.4),
	-- the turn: a partial layer over Kitchen, then back to Kitchen over Tween
	Turn = {
		Start = 1, -- seconds into the 11 s turn (GDD 6)
		Tween = 4,
		Hold = 2,
		Lighting = { Brightness = 1.8 },
		ColorCorrection = { Saturation = -0.35, TintColor = rgb(236, 240, 232) },
	},
	-- rebirth decay of the prologue kitchen (partial layers over Kitchen; index = rebirth count, capped at 5)
	Decay = {
		{ ColorCorrection = { Saturation = 0.22 } },
		{ ColorCorrection = { Saturation = 0.14 } },
		{ ColorCorrection = { Saturation = 0.06 } },
		{ ColorCorrection = { Saturation = -0.02 } },
		{ ColorCorrection = { Saturation = -0.1 } },
	},
	BlendBand = 30, -- studs either side of a zone line where adjacent presets blend by camera height
	Tween = 1.2,
	MaxPointLights = 6,
	BulbPulsePeriod = 3, -- slowest allowed light change (seconds per cycle); never a strobe
}
Theme.Lighting.Base = Theme.Lighting.Kitchen

-- Zones (style.md "Zone backdrops"). Lines from GDD 7 / appendix; looks only.
Theme.ZoneLines = { 0, 170, 310, 470, 620, 770, 900 } -- zone n spans ZoneLines[n]..ZoneLines[n + 1]; garden 900-930
Theme.GardenTop = 930
Theme.TurnLength = 11 -- seconds (GDD 6)
Theme.ZonePrologue = { Name = "Kitchen", Wall = P.BlushPink, Shadow = P.Plum, Accent = P.FridgeGlow, Lighting = "Kitchen" }
Theme.ZoneGarden = { Name = "Mum's Garden", Wall = P.RoseGold, Shadow = P.Dusk, Accent = P.FlowerGlow, Lighting = "Garden" }
Theme.Zones = {
	{ Name = "Kitchen Heights", Wall = P.BlushPink, Shadow = P.Plum, Accent = P.FridgeGlow, Lighting = "Kitchen" },
	{ Name = "Pantry", Wall = P.Apricot, Shadow = P.Toffee, Accent = P.JarAmber, Lighting = "Pantry" },
	{ Name = "Laundry Chute", Wall = P.Lilac, Shadow = P.Periwinkle, Accent = P.SoapBlue, Lighting = "Laundry" },
	{ Name = "Stairwell of Chairs", Wall = P.Dusk, Shadow = P.Slate, Accent = P.NightLamp, Lighting = "Stairwell" },
	{ Name = "Damp Attic", Wall = P.Damp, Shadow = P.Moss, Accent = P.Bulb, Lighting = "Attic" },
	{ Name = "Moonlit Roof", Wall = P.NightBlue, Shadow = P.Deep, Accent = P.MoonWhite, Lighting = "Roof" },
}

-- Spud (style.md "Characters")
Theme.Spud = {
	Size = Vector3.new(3, 3.6, 2.6),
	SkinOrder = { "Classic", "Russet", "Sweet", "Purple", "Golden", "HashBrown" },
	Skins = {
		Classic = { Color = P.SpudSkin, Image = "SkinClassic" },
		Russet = { Color = P.Russet, Image = "SkinRusset" },
		Sweet = { Color = P.Sweet, Image = "SkinSweet" },
		Purple = { Color = P.Purple, Image = "SkinPurple" },
		Golden = { Color = P.Golden, Image = "SkinGolden" },
		HashBrown = { Color = P.HashBrown, Image = "SkinHashBrown" },
	},
	RepeatRim = P.CrumbGold, -- rebirth 6+: gold rim on the chair
	Eye = P.White,
	Pupil = P.Ink,
	Cheeks = rgb(255, 150, 170),
	Sweat = P.SoapBlue,
	Roots = P.RootBrown,
	Sprout = P.LeafGreen,
	Mouths = { "Smile", "Grin", "O", "Strain", "Wail", "Flat", "Chomp", "Pout" },
	-- Faces: lids 0 open .. 1 closed; pupil scale; brow degrees (+ = raised outer); one mouth; cheeks/sweat on
	Faces = {
		Bored = { Lids = 0.5, Pupil = 1, Brows = 0, Mouth = "Flat" },
		Determined = { Lids = 0.15, Pupil = 1, Brows = -14, Mouth = "Smile" },
		Straining = { Lids = 0.8, Pupil = 1, Brows = -20, Mouth = "Strain", Cheeks = true, Shake = 0.05 },
		Slipping = { Lids = 0, Pupil = 0.6, Brows = 18, Mouth = "O", Sweat = true },
		Falling = { Lids = 0, Pupil = 0.5, Brows = 26, Mouth = "Wail" },
		Deadpan = { Lids = 0.5, Pupil = 0.9, Brows = 0, Mouth = "Flat", LookAtCamera = true },
		Landing = { Lids = 1, Pupil = 1, Brows = -10, Mouth = "Pout" },
		Cake = { Lids = 0, Pupil = 1.3, Brows = 10, Mouth = "Grin", Cheeks = true, Glint = true },
		Eating = { Lids = 1, HappyLids = true, Pupil = 1, Brows = 8, Mouth = "Chomp", Cheeks = true },
		Reading = { Lids = 0.1, Pupil = 1.1, Brows = 12, Mouth = "Smile" },
		Worried = { Lids = 0, Pupil = 0.9, Brows = 16, Mouth = "O" },
		Mum = { Lids = 1, HappyLids = true, Pupil = 1, Brows = 10, Mouth = "Grin", Cheeks = true, Tear = true },
		Sleeping = { Lids = 1, Pupil = 1, Brows = 0, Mouth = "Smile" },
	},
	FaceTween = 0.08,
	FallingDeadpanAfter = 2, -- seconds of fall before the deadpan joke
	CakeSeeRange = 15,
	Squash = { Scale = Vector3.new(1.15, 0.85, 1.15), Time = 0.12, MinFall = 10 },
	Stars = { MinFall = 40, Count = 3, Time = 1.5 },
	PoutTime = 1.2,
	Sleeper = { Body = P.RotGrey, Blanket = rgb(200, 170, 200), Nightcap = rgb(160, 176, 210), Lamp = P.NightLamp, Breath = 4 },
	Mum = { Scale = 1.2, Petals = P.MumLilac, Centres = P.FlowerYolk, Leaves = P.LeafGreen, Vine = P.RootBrown, Sway = 6 },
}

Theme.Chair = {
	Size = Vector3.new(4.5, 6, 3.5),
	Seat = P.Plum,
	Base = P.ForkSteel,
	Casters = P.Ink,
	Flower = P.MumLilac,
	GoldRim = P.CrumbGold,
}

Theme.Fork = {
	Reach = 9,
	HeadWidth = 1.6,
	Steel = P.ForkSteel,
	Handle = P.Plum,
	TipFlash = { Color = P.White, Time = 0.1 },
}

Theme.Cake = {
	Frosting = P.CakePink,
	Cherry = P.CakePink,
	Sponge = rgb(255, 228, 170),
	Choc = rgb(110, 66, 50),
	Roll = rgb(255, 236, 214),
	GlowRing = { Color = P.CakePink, Transparency = 0.4 },
	Mouldy = { Fuzz = P.RotGrey, Cherry = rgb(130, 136, 124) },
	Candle = { Wax = P.NoteCream, Flame = P.FlowerYolk },
	Kinds = { "Sponge", "Choc", "Roll", "Cupcake", "Mouldy", "Tonight" },
}

Theme.Note = {
	Size = Vector3.new(2.4, 1.6, 0.1),
	Paper = P.NoteCream,
	OldPaper = P.Parchment,
	Pin = P.MumLilac, -- Neon; CakePink is the goal so pins are lilac
	Ink = P.Ink,
	Tilt = 6,
	Hands = {
		Mum = Enum.Font.PatrickHand,
		MumShout = Enum.Font.PermanentMarker,
		Shout = Enum.Font.PermanentMarker, -- Content.luau "Shout" lines (the fridge note)
		Kin = Enum.Font.IndieFlower, -- ancestors, on OldPaper
		Previous = Enum.Font.PatrickHand, -- + potato doodle, signed with the variety
	},
	HandPaper = { Mum = "Paper", Kin = "OldPaper", Previous = "Paper" }, -- keys match Content.luau Hand values
	Flutter = { Period = 1.4, Sway = 1.5, LandOffset = 4, MinFall = 40 },
}

-- Camera look (the UI engineer owns the code; advisor: at least 25 studs above the chair)
Theme.Camera = {
	FieldOfView = 30,
	RestHeight = 50,
	HangHeight = 70,
	FallHeight = 90,
	ZoomTime = 0.6,
	ChairScreenY = 0.4,
	ChairScreenYPhone = 0.36,
	MinAbove = 25,
	TipBias = 0.3,
	DeadZone = 3,
	FallLag = 0.15,
	LandShake = { MinFall = 40, Time = 0.2, Amplitude = 0.3 },
}

Theme.Fall = {
	SpeedLines = { After = 1, Color = P.White, Transparency = 0.6 },
	Trail = { Color = P.NoteCream, Lifetime = 0.3 },
	LostTag = { Time = 3, Color = P.Ink, Paper = P.NoteCream },
}

Theme.Budget = {
	Parts = 6000,
	Prologue = 500,
	Zone = 650,
	Garden = 300,
	SpudSet = 70,
	VisibleTris = 250000,
	MeshTrisHero = 10000,
	MeshTrisProp = 3000,
	MeshTrisMax = 20000,
	TextureMax = 2048,
	LoadedZones = 1, -- zones either side of the camera's zone kept in workspace
	Hysteresis = 40,
	MaxEmitters = 4,
}

-- UI (style.md "UI look"; phone first, minimal)
Theme.UI = {
	Font = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	FontNote = Enum.Font.PatrickHand,
	Radius = 14,
	StrokeThickness = 3,
	StrokeColor = P.Ink,
	TextStroke = P.Ink,
	TextStrokeThickness = 2,
	Padding = 12,
	PanelColor = P.NoteCream,
	PanelTransparency = 0.04,
	Shadow = { Color = P.Ink, Transparency = 0.75, Offset = Vector2.new(0, 4) },
	Text = P.Ink,
	TextDim = P.TextDim,
	TextOnWorld = P.White,
	Primary = P.CakePink, -- eat / rebirth moments only
	Buy = P.CrumbGold,
	BuyText = P.Ink,
	TextSizes = { Big = 44, Title = 32, Number = 28, Body = 22, Small = 18, Note = 28, NotePhone = 22 },
	MinTouch = 44,
	ButtonHeight = 56,
	HoldButton = { Size = 128, Color = P.NoteCream, Stroke = P.Ink, StrokeThickness = 4, Pressed = P.GripHoney, PressedScale = 0.94, Glyph = P.Ink },
	AimPad = { WidthScale = 0.55, Ring = 72, RingColor = P.White, RingTransparency = 0.7 },
	MenuButton = { Size = 56, Color = P.NoteCream, Stroke = P.Ink },
	Hud = {
		HeightBar = { Width = 14, HeightScale = 0.6, Tick = P.Ink, Goal = P.CakePink, Best = P.NoteCream, BestTransparency = 0.4 },
		HeightNumberSize = 28,
		Crumbs = { Color = P.CrumbGold, Size = 26 },
	},
	NoteCard = {
		Size = Vector2.new(420, 150),
		SizePhone = Vector2.new(340, 130),
		Rotation = -2,
		Paper = P.NoteCream,
		OldPaper = P.Parchment,
		Lines = P.Periwinkle,
		LinesTransparency = 0.85,
		Text = P.Ink,
	},
}

-- Kit-compatible shortcuts
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

return Theme
