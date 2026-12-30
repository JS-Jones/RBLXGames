--!strict
--[[
	Theme: every visual token for Fork Duel (owner: world-builder). The asset scripts (assets/*.py) parse the
	`Name = rgb(r, g, b)` lines below, so meshes and parts share one palette.

	COLOUR JOBS:
		CakePink    = THE GOAL only (the cake, its glow)
		Side1 (blueberry blue) / Side2 (strawberry red) = each side's fork accent, placemat zone, seat cushion and name colour
		Danger      = the table's deadly edge (a dark chocolate drop band, never a side colour) (|x| > HalfWidth or |z| > HalfLength = splat)
		Ink         = outlines and text;  Cream = paper, tablecloth, UI panels
	Colors      { [token]: Color3 } (kit aliases included: Accent, Panel, Text, Good, Bad, Gold)
	Side        { [1|2]: { Accent, Dark, Light, Name } }
	Fork        Steel, SteelDark, Accent (default), Skins { [name]: { Steel, Accent } }
	Cake        Kinds { [kind]: { Sponge, Frosting, Drip, Topping } }, Plate, Splat
	Lighting    the cafe preset { Lighting, Atmosphere, ColorCorrection, Bloom } (World applies it)
	UI          fonts and sizes (kit compatible: Font, FontBody, Radius)
]]

local rgb = Color3.fromRGB

local Theme = {}

local P = {
	CakePink = rgb(255, 92, 150),
	Side1 = rgb(48, 96, 232),
	Side1Dark = rgb(28, 50, 150),
	Side1Light = rgb(178, 200, 255),
	Side2 = rgb(228, 36, 64),
	Side2Dark = rgb(150, 18, 40),
	Side2Light = rgb(255, 190, 196),
	Danger = rgb(70, 44, 40),
	Ink = rgb(52, 36, 48),
	Cream = rgb(255, 246, 228),
	Butter = rgb(255, 222, 140),
	Mint = rgb(140, 222, 196),
	Peach = rgb(255, 196, 168),
	Wood = rgb(196, 128, 78),
	WoodDark = rgb(132, 80, 50),
	WoodLight = rgb(232, 178, 120),
	Wall = rgb(255, 226, 206),
	WallLow = rgb(150, 206, 190),
	Floor = rgb(238, 196, 150),
	FloorDark = rgb(204, 150, 104),
	Steel = rgb(214, 222, 234),
	SteelDark = rgb(110, 122, 146),
	Gold = rgb(255, 196, 60),
	Sky = rgb(150, 214, 255),
	White = rgb(255, 255, 255),
	-- cake
	Sponge = rgb(255, 222, 160),
	Frosting = rgb(255, 156, 196),
	Cream2 = rgb(255, 250, 242),
	Cherry = rgb(222, 30, 70),
	Choc = rgb(112, 66, 48),
	Lemon = rgb(255, 232, 110),
	Plate = rgb(250, 250, 255),
}

Theme.Colors = table.clone(P)
-- kit aliases
Theme.Colors.Accent = P.CakePink
Theme.Colors.Panel = P.Cream
Theme.Colors.Text = P.Ink
Theme.Colors.Good = rgb(90, 200, 110)
Theme.Colors.Bad = P.Danger

Theme.Side = {
	[1] = { Accent = P.Side1, Dark = P.Side1Dark, Light = P.Side1Light, Name = "Blueberry" },
	[2] = { Accent = P.Side2, Dark = P.Side2Dark, Light = P.Side2Light, Name = "Strawberry" },
}

Theme.Fork = {
	Steel = P.Steel,
	SteelDark = P.SteelDark,
	Accent = P.Side1,
	Reflectance = 0.25,
	Skins = {
		Blueberry = { Steel = P.Steel, Accent = P.Side1 },
		Strawberry = { Steel = P.Steel, Accent = P.Side2 },
	},
}

Theme.Cake = {
	Kinds = {
		Strawberry = { Sponge = P.Sponge, Frosting = P.Frosting, Drip = rgb(214, 40, 90), Topping = P.Cherry },
		Choc = { Sponge = P.Choc, Frosting = rgb(150, 92, 66), Drip = rgb(86, 48, 36), Topping = P.Cherry },
		Lemon = { Sponge = P.Sponge, Frosting = P.Lemon, Drip = rgb(255, 210, 60), Topping = P.Mint },
	},
	Plate = P.Plate,
	Glow = P.CakePink,
}

Theme.Materials = {
	Wood = Enum.Material.WoodPlanks,
	Cloth = Enum.Material.Fabric,
	Metal = Enum.Material.Metal,
	Smooth = Enum.Material.SmoothPlastic,
	Glass = Enum.Material.Glass,
	Neon = Enum.Material.Neon,
}

Theme.Lighting = {
	Lighting = {
		ClockTime = 14.5,
		Brightness = 2.4,
		Ambient = rgb(150, 128, 120),
		OutdoorAmbient = rgb(190, 170, 160),
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0.8,
		ShadowSoftness = 0.35,
		GeographicLatitude = 30,
	},
	Atmosphere = { Density = 0.25, Offset = 0.1, Haze = 0.6, Glare = 0.2, Color = rgb(255, 236, 214), Decay = rgb(255, 200, 170) },
	ColorCorrection = { Saturation = 0.14, Contrast = 0.06, Brightness = 0.02, TintColor = rgb(255, 246, 236) },
	Bloom = { Intensity = 0.45, Size = 26, Threshold = 1.6 },
}

Theme.UI = {
	Font = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	Radius = 12,
}
Theme.Font = Theme.UI.Font
Theme.FontBody = Theme.UI.FontBody
Theme.Radius = Theme.UI.Radius

Theme.Budget = { Parts = 6000 }

return Theme
