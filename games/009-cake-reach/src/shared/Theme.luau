--!strict
--[[
	Theme: every visual token for Walrus Wants Cake (owner: art-director). Asset scripts may parse the
	`Name = rgb(r, g, b)` lines below, so meshes and parts share one palette. Design: design/style.md.

	COLOUR JOBS:
		CakePink / CakeCream / Cherry = THE GOAL only (brightest, only pink on screen)
		Hide*      = the walrus;  TileTeal / Plaster = room shell (cool, recedes);  Terracotta = floor
		Navy / Brass = furniture and tools;  GlassGreen / GlassAmber = breakables;  Ink / Paper = lettering, UI
	Colors     { [token]: Color3 } (kit aliases included: Accent, Panel, Text, Good, Bad, Gold)
	Materials  fallback Enum.Material per surface (used when meshes are not yet approved)
	Rough      roughness per surface for the mesh MR maps
	Lighting   the dusk preset { Lighting, Atmosphere, ColorCorrection, Bloom, Lights } (World applies it)
	Rig        the shared chubby body plan: every character uses these numbers exactly
	Walrus     Mortimer's look and Expressions (lid closure 0..1, brow degrees, moustache puff 0..1)
	Roster     unlockable characters (same rig, different look)
	UI         fonts and sizes (kit compatible: Font, FontBody, Radius)
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	-- the goal
	CakePink = rgb(255, 104, 140),
	CakeCream = rgb(255, 246, 232),
	Cherry = rgb(230, 30, 64),
	Sponge = rgb(250, 214, 170),
	-- the walrus
	Hide = rgb(168, 110, 98),
	HideLight = rgb(214, 170, 150),
	HideDark = rgb(104, 62, 58),
	Ivory = rgb(238, 226, 196),
	EyeBlack = rgb(20, 16, 18),
	Knit = rgb(232, 150, 40),
	-- the room
	TileTeal = rgb(34, 86, 90),
	TileTealLight = rgb(64, 124, 124),
	Plaster = rgb(126, 132, 122),
	Terracotta = rgb(142, 78, 56),
	TerracottaDark = rgb(104, 54, 40),
	Water = rgb(96, 150, 150),
	SeaDusk = rgb(90, 120, 160),
	-- furniture, tools
	Navy = rgb(40, 52, 78),
	NavyLight = rgb(70, 86, 120),
	Brass = rgb(190, 140, 64),
	Rope = rgb(176, 148, 104),
	Cork = rgb(196, 150, 100),
	Wicker = rgb(160, 118, 70),
	-- breakables
	GlassGreen = rgb(70, 150, 110),
	GlassAmber = rgb(214, 130, 40),
	Milk = rgb(236, 236, 226),
	Cup = rgb(220, 226, 230),
	Duck = rgb(240, 196, 60),
	-- light and lettering
	Lamp = rgb(255, 190, 120),
	Ink = rgb(28, 26, 32),
	Paper = rgb(244, 234, 212),
}

Theme.Colors = table.clone(P)
Theme.Colors.Accent = P.CakePink
Theme.Colors.Panel = P.Paper
Theme.Colors.Text = P.Ink
Theme.Colors.Good = P.TileTealLight
Theme.Colors.Bad = P.Cherry
Theme.Colors.Gold = P.Brass

Theme.Materials = {
	Clay = Enum.Material.SmoothPlastic,
	Felt = Enum.Material.Fabric,
	Tile = Enum.Material.Slate,
	Plaster = Enum.Material.Concrete,
	Floor = Enum.Material.Slate,
	Metal = Enum.Material.Metal,
	Glass = Enum.Material.Glass,
	Rope = Enum.Material.Fabric,
	Neon = Enum.Material.Neon, -- porthole sea glow and lantern flame only
}

Theme.Rough = { Clay = 0.75, Felt = 0.95, Glaze = 0.35, Brass = 0.4, Glass = 0.1, Wood = 0.7 }

Theme.Textures = { Hero = 1024, HeroDetail = 512, Furniture = 512, Prop = 256, Tiling = 512, BudgetMB = 16 }

Theme.Lighting = {
	Lighting = {
		ClockTime = 17.4,
		GeographicLatitude = 35,
		Brightness = 2.2,
		Ambient = rgb(52, 62, 78),
		OutdoorAmbient = rgb(86, 98, 120),
		EnvironmentDiffuseScale = 0.35,
		EnvironmentSpecularScale = 0.6,
		ShadowSoftness = 0.25,
		GlobalShadows = true,
		FogColor = rgb(40, 52, 70),
		FogStart = 120,
		FogEnd = 400,
	},
	Atmosphere = { Density = 0.18, Offset = 0, Haze = 0.8, Glare = 0.1, Color = rgb(255, 200, 150), Decay = rgb(70, 90, 120) },
	ColorCorrection = { Saturation = 0.05, Contrast = 0.12, Brightness = -0.02, TintColor = rgb(255, 242, 228) },
	Bloom = { Intensity = 0.35, Size = 20, Threshold = 1.4 },
	Lights = {
		Lantern = { Color = P.Lamp, Range = 14, Brightness = 1.6, Shadows = false },
		CakeGlow = { Color = rgb(255, 214, 196), Range = 7, Brightness = 1.2, Shadows = false },
		Porthole = { Color = P.SeaDusk, Range = 12, Brightness = 0.8, Shadows = false },
	},
}

-- Shared body plan (studs, relative to the seat centre on the floor). Never vary per character.
Theme.Rig = {
	SeatHeight = 3.0,
	SeatFootprint = Vector2.new(8, 5),
	Hip = Vector3.new(0, 3.2, 0),
	Shoulder = Vector3.new(1.6, 6.4, 0), -- mirror X for the left arm
	UpperArm = 2.2,
	Forearm = 2.0,
	Hand = 0.9,
	HeadPivotHeight = 7.4,
	Capsule = Vector2.new(6.4, 8), -- width, height
	LeanForward = 55,
	LeanSide = 40,
	BellyToShoulderMin = 1.4,
	GripAttachment = "GripAttachment",
	FlipperCurl = 75, -- degrees the hand tip closes on grab
}

type Face = { Lids: number, Brow: number, Moustache: number, Note: string }

local Expressions: { [string]: Face } = {
	Idle = { Lids = 0.6, Brow = 0, Moustache = 0, Note = "slow blink, taps a nail on the rim" },
	Bored = { Lids = 0.7, Brow = -5, Moustache = 0.6, Note = "sigh puffs the moustache, looks at the camera" },
	Strain = { Lids = 1.0, Brow = -15, Moustache = 0.8, Note = "cheeks puffed, tusks forward, hat slips" },
	Bend = { Lids = 0.5, Brow = -8, Moustache = 0.3, Note = "belly on the rim, tongue tip, one eye open" },
	Grab = { Lids = 0.4, Brow = 8, Moustache = 0.1, Note = "smug" },
	NearMiss = { Lids = 0.0, Brow = 18, Moustache = 0, Note = "eyes wide for 0.3 s, then lids sink, stare" },
	Smash = { Lids = 1.0, Brow = -12, Moustache = -0.4, Note = "flinch, then glare at the shards" },
	Tipped = { Lids = 0.8, Brow = -10, Moustache = -0.2, Note = "flipper over face, peeks" },
	Floor = { Lids = 0.75, Brow = -6, Moustache = -0.3, Note = "long look down, nose up, turns away" },
	Sulk = { Lids = 0.9, Brow = -14, Moustache = -0.2, Note = "flippers folded, slaps the water" },
	Win = { Lids = 1.0, Brow = 10, Moustache = 1.0, Note = "bliss, one gulp, small burp, bobble bounces" },
}

Theme.Walrus = {
	Name = "Mortimer",
	Hide = P.Hide,
	Muzzle = P.HideLight,
	Palm = P.HideLight,
	Crease = P.HideDark,
	Tusk = P.Ivory,
	Eye = P.EyeBlack,
	Hat = P.Knit,
	HatStripe = P.Navy,
	Height = 9,
	HeadWidth = 3.2,
	BodyWidth = 6.4,
	Expressions = Expressions,
}

Theme.Roster = {
	{ Id = "Walrus", Name = "Mortimer", Seat = "Bathtub", Unlock = { Kind = "Starter" } },
	{ Id = "Hedgehog", Name = "Prudence", Seat = "TeacupChair", Unlock = { Kind = "Wins", Count = 3 } },
	{ Id = "Penguin", Name = "Pip", Seat = "EggCup", Unlock = { Kind = "Breaks", Count = 50 } },
	{ Id = "Toad", Name = "Bartleby", Seat = "MushroomPouffe", Unlock = { Kind = "Secret", Item = "BottleCap" } },
	{ Id = "Capybara", Name = "Yuzu", Seat = "HotWaterBottle", Unlock = { Kind = "Drops", Count = 25 } },
	{ Id = "Hippo", Name = "Dolores", Seat = "OperaBox", Unlock = { Kind = "Feat", Feat = "CatchThrownCake" } },
}

Theme.UI = {
	Font = Enum.Font.PermanentMarker, -- titles
	FontBody = Enum.Font.PatrickHand, -- subtitles, body
	FontLabel = Enum.Font.SpecialElite, -- logbook, speaker tag
	Radius = 10,
	Stroke = 2,
	StrokeColor = P.Ink,
	Padding = 12,
	ButtonMin = 44,
	ResetButton = 64,
	GrabButton = 96,
	TextSizes = { Title = 64, Heading = 36, Subtitle = 30, Body = 22, Label = 18 },
	SubtitleTilt = -1.5,
	SubtitleSeconds = 3,
}
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

Theme.Budget = { Parts = 6000, Hero = 40, Prop = 15, Shell = 30 }

return Theme
