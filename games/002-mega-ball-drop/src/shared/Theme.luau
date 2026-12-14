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
	Theme.SkyKeys, Theme.Environment   the immersive climb (client, by camera Y)
	Theme.Elements, Theme.Skins, Theme.Trails, Theme.FloorGate, Theme.HeightMap, Theme.Goals, Theme.Tooltip   (rev 8)
	Theme.UI             fonts, radius, stroke, padding, text sizes, button sizes
	Theme.Font, Theme.FontBody, Theme.Radius   kit-compatible shortcuts
]]

local rgb = Color3.fromRGB

local Theme = {}

Theme.Colors = {
	-- Core palette (style.md "Palette")
	Cabinet = rgb(58, 40, 130),
	Backboard = rgb(22, 20, 54),
	Peg = rgb(110, 215, 235),
	Pink = rgb(232, 62, 150),
	Gold = rgb(255, 200, 40),
	Stairs = rgb(255, 150, 50),
	Plaza = rgb(248, 234, 206),
	PlazaAlt = rgb(236, 214, 180),
	MegaBall = rgb(250, 250, 255),
	-- Support (scenery only)
	Grass = rgb(105, 185, 115),
	GrassDark = rgb(75, 150, 95),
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
	Trim = rgb(232, 62, 150),
	Wall = rgb(58, 40, 130),
	WallDark = rgb(22, 20, 54),
	Panel = rgb(22, 20, 54),
	Accent = rgb(255, 200, 40),
	Glow = rgb(110, 215, 235),
	Shop = rgb(232, 62, 150),
	Collection = rgb(170, 90, 255),
	Play = rgb(255, 150, 50),
	Silver = rgb(205, 218, 235),
	Bronze = rgb(222, 140, 80),
	Text = rgb(255, 255, 255),
	TextStroke = rgb(22, 20, 54),
	Plant = rgb(105, 185, 115),
	Pot = rgb(255, 150, 50),
	Spawn = rgb(255, 150, 50),
	-- Kit UI aliases (Kit.Shared.Theme tokens)
	Accent2 = rgb(232, 62, 150),
	TextDim = rgb(200, 205, 235),
	PanelDark = rgb(14, 12, 36),
	Good = rgb(90, 220, 120),
	Bad = rgb(255, 80, 100),
	Warn = rgb(255, 150, 50),
	Coin = rgb(255, 200, 40),
}

-- Prize Bin tier colours, edge (1) to centre (6)
local BinTier = {
	rgb(85, 140, 235), -- 1 blue
	rgb(70, 190, 215), -- 2 teal
	rgb(95, 205, 120), -- 3 green
	rgb(240, 210, 75), -- 4 yellow
	rgb(240, 140, 55), -- 5 orange
	rgb(235, 60, 95), -- 6 hot red (centre)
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
	-- No Glass material (owner playtest #2): Roblox hides semi-transparent parts behind Glass. Panes are invisible colliders.
	Glass = Enum.Material.SmoothPlastic,
	Slate = Enum.Material.Slate,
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
Theme.Slide = { Floor = rgb(232, 62, 150), Lip = rgb(232, 62, 150), CatchPad = rgb(255, 150, 50), RunOutMaxHeight = 1.5 }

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
	{ Name = "Moonstone", Color = rgb(200, 210, 255), Material = Enum.Material.Neon, ColorPulse = { to = rgb(150, 160, 230), period = 2 } },
	{ Name = "Stardust", Color = rgb(25, 20, 50), Material = Enum.Material.SmoothPlastic, Inner = rgb(150, 240, 255), Sparkles = true, SparkleColors = { rgb(255, 255, 255), rgb(150, 240, 255) } },
	{ Name = "Rainbow", Color = rgb(255, 80, 80), Material = Enum.Material.Neon, Cycle = { hue = true, period = 3, segmentOffset = true } },
}
-- The tag/accent colour for a gem (Obsidian and Stardust use their Neon inner rim so it reads on dark backgrounds).
function Theme.GemAccent(k: number): Color3
	local g = Theme.Gems[math.clamp(math.floor(k), 1, #Theme.Gems)]
	return g.Inner or g.Color
end
Theme.RingRestTransparency = 0 -- rings are ALWAYS solid (the "transparent rings" bug)
Theme.DropLine = { Width = 0.3, Above = rgb(255, 255, 255), Below = rgb(255, 200, 40), LitLight = 1.5, LitRange = 10 }

-- Floors: Theme.Floors[k] = { Name, Band }. Content owns shown names; these mirror GDD rev 8.
-- PREFERRED: Theme.SkyKeys (continuous by camera Y). Theme.Bands is the older per-floor stepped version, kept for compatibility.
Theme.Floors = {
	{ Name = "TIPPY TOES", Band = "Sky" },
	{ Name = "TREETOPS", Band = "Sky" },
	{ Name = "ROOFTOP RUSH", Band = "Sky" },
	{ Name = "CLOUD HOPPER", Band = "Clouds" },
	{ Name = "CLOUD NINE", Band = "Clouds" },
	{ Name = "JET STREAM", Band = "High" },
	{ Name = "THIN AIR", Band = "High" },
	{ Name = "EDGE OF THE SKY", Band = "Moon" },
	{ Name = "MOONWALK", Band = "Space" },
	{ Name = "STAR SUMMIT", Band = "Top" },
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
		ColorCorrection = { Saturation = 0.12 },
	},
	Moon = {
		Lighting = { ClockTime = 18.6, Brightness = 1.4 },
		Atmosphere = { Density = 0.03, Color = rgb(140, 120, 220) },
		ColorCorrection = { TintColor = rgb(230, 220, 255) },
	},
	Space = {
		Lighting = { ClockTime = 0.5, Brightness = 0.7, Ambient = rgb(90, 90, 140), OutdoorAmbient = rgb(110, 110, 160) },
		Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
		Sky = { StarCount = 5000 },
	},
	Top = {
		Lighting = { ClockTime = 0.5, Brightness = 0.7, Ambient = rgb(110, 100, 140), OutdoorAmbient = rgb(120, 115, 160) },
		Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
		Sky = { StarCount = 5000 },
		Bloom = { Intensity = 0.65 },
		ColorCorrection = { TintColor = rgb(255, 240, 220) },
	},
}

-- The immersive climb (style.md): Lighting keyframes by CAMERA Y, interpolated linearly, followed with a 1.5 s smoothing.
-- ClockTime only increases with Y. Events add tint/saturation on top. Fields: Y, Clock, Bright, Amb, Out, Dens, Haze,
-- AtmColor, Decay, Tint, Sat, Stars (Sky.StarCount), Bloom.
Theme.SkyFollow = 1.5
Theme.SkyKeys = {
	-- owner 2026-12-14: "bring everything down": the space look that was floor 10 now arrives by floor 8 (Y 215); floor 9
	-- (Moonwalk, Y 239) is DEEP SPACE (violet nebula night) and floor 10 (Star Summit, Y 263) is a golden HEAVEN.
	{ Y = 0, Clock = 14, Bright = 2.2, Amb = rgb(110, 110, 135), Out = rgb(150, 150, 175), Dens = 0.22, Haze = 0.8, AtmColor = rgb(200, 225, 255), Decay = rgb(110, 150, 215), Tint = rgb(255, 255, 255), Sat = 0, Stars = 0, Bloom = 0.35 },
	{ Y = 95, Clock = 14, Bright = 2.2, Amb = rgb(110, 110, 135), Out = rgb(150, 150, 175), Dens = 0.2, Haze = 0.8, AtmColor = rgb(195, 222, 255), Decay = rgb(110, 150, 215), Tint = rgb(255, 255, 255), Sat = 0, Stars = 0, Bloom = 0.35 },
	{ Y = 125, Clock = 14, Bright = 2.38, Amb = rgb(130, 130, 150), Out = rgb(175, 175, 195), Dens = 0.32, Haze = 2, AtmColor = rgb(230, 238, 255), Decay = rgb(160, 190, 235), Tint = rgb(250, 252, 255), Sat = -0.07, Stars = 0, Bloom = 0.35 },
	{ Y = 150, Clock = 14.5, Bright = 2.38, Amb = rgb(120, 120, 145), Out = rgb(165, 165, 190), Dens = 0.12, Haze = 0.6, AtmColor = rgb(175, 210, 255), Decay = rgb(100, 150, 230), Tint = rgb(255, 255, 255), Sat = 0.06, Stars = 0, Bloom = 0.35 },
	{ Y = 165, Clock = 15.5, Bright = 2.2, Amb = rgb(110, 115, 145), Out = rgb(150, 160, 190), Dens = 0.08, Haze = 0.4, AtmColor = rgb(150, 190, 255), Decay = rgb(90, 140, 230), Tint = rgb(245, 250, 255), Sat = 0.06, Stars = 0, Bloom = 0.4 },
	{ Y = 180, Clock = 16.8, Bright = 1.87, Amb = rgb(95, 100, 140), Out = rgb(125, 135, 180), Dens = 0.05, Haze = 0.2, AtmColor = rgb(110, 140, 230), Decay = rgb(60, 80, 180), Tint = rgb(220, 230, 255), Sat = -0.02, Stars = 500, Bloom = 0.45 },
	{ Y = 196, Clock = 18.3, Bright = 1.27, Amb = rgb(90, 90, 150), Out = rgb(105, 105, 170), Dens = 0.02, Haze = 0, AtmColor = rgb(70, 70, 160), Decay = rgb(40, 40, 110), Tint = rgb(215, 215, 255), Sat = -0.02, Stars = 2500, Bloom = 0.55 },
	{ Y = 212, Clock = 23.5, Bright = 0.85, Amb = rgb(115, 115, 165), Out = rgb(130, 130, 190), Dens = 0, Haze = 0, AtmColor = rgb(40, 40, 90), Decay = rgb(20, 20, 60), Tint = rgb(225, 225, 255), Sat = 0.03, Stars = 5000, Bloom = 0.65 },
	{ Y = 236, Clock = 24, Bright = 0.7, Amb = rgb(125, 95, 175), Out = rgb(150, 110, 205), Dens = 0, Haze = 0, AtmColor = rgb(50, 20, 90), Decay = rgb(30, 10, 60), Tint = rgb(235, 215, 255), Sat = 0.22, Stars = 5000, Bloom = 0.85 },
	{ Y = 246, Clock = 24, Bright = 0.7, Amb = rgb(125, 95, 175), Out = rgb(150, 110, 205), Dens = 0, Haze = 0, AtmColor = rgb(50, 20, 90), Decay = rgb(30, 10, 60), Tint = rgb(235, 215, 255), Sat = 0.22, Stars = 5000, Bloom = 0.85 },
	-- the clock jumps from midnight (24) to noon (36 = 12) in ONE step here, so Roblox's sun and moon never sweep across
	-- the sky while you climb (owner 2026-12-14: "the moon seems to be jumping around ... between floors 8 and 9")
	{ Y = 251.9, Clock = 24, Bright = 1.4, Amb = rgb(190, 160, 180), Out = rgb(200, 165, 190), Dens = 0.1, Haze = 0.6, AtmColor = rgb(150, 120, 150), Decay = rgb(140, 100, 100), Tint = rgb(245, 228, 235), Sat = 0.17, Stars = 2500, Bloom = 0.92 },
	{ Y = 252, Clock = 36, Bright = 1.4, Amb = rgb(190, 160, 180), Out = rgb(200, 165, 190), Dens = 0.1, Haze = 0.6, AtmColor = rgb(150, 120, 150), Decay = rgb(140, 100, 100), Tint = rgb(245, 228, 235), Sat = 0.17, Stars = 2500, Bloom = 0.92 },
	{ Y = 260, Clock = 36, Bright = 3, Amb = rgb(255, 230, 185), Out = rgb(255, 225, 180), Dens = 0.25, Haze = 1.6, AtmColor = rgb(255, 238, 205), Decay = rgb(255, 200, 140), Tint = rgb(255, 242, 215), Sat = 0.12, Stars = 0, Bloom = 1 },
}

-- Client environment beats (ui-engineer, Client/Environment). ShowFrom/HideAbove are camera Y.
Theme.Environment = {
	Clouds = { Count = 24, YMin = 110, YMax = 140, Speed = 4, Color = rgb(255, 255, 255), KeepOutX = 60 },
	Birds = { Count = 3, Color = rgb(60, 50, 90), Orbit = 8, HideAbove = 120 },
	Balloons = { Count = 4, Colors = { rgb(255, 50, 90), rgb(250, 220, 60), rgb(60, 200, 230), rgb(90, 220, 120) }, ShowFrom = 60, HideAbove = 160 },
	Wind = { Color = rgb(255, 255, 255), Every = 2, ShowFrom = 150, HideAbove = 200 },
	Jet = { Body = rgb(250, 250, 255), Stripe = rgb(232, 62, 150), Every = 40, ShowFrom = 140 },
	Horizon = { Color = rgb(130, 175, 215), ShowFrom = 165 },
	-- owner 2026-12-14: space arrives by floor 8 and gives way to heaven at floor 10 (HideAbove)
	Stars = { Count = 80, Colors = { rgb(255, 255, 255), rgb(120, 235, 255), rgb(255, 240, 190) }, FadeFrom = 175, FadeTo = 205, HideAbove = 252 },
	Moon = { Color = rgb(225, 225, 240), Shade = rgb(180, 180, 205), Diameter = 70, ShowFrom = 185, HideAbove = 252 },
	-- floor 9 DEEP SPACE: glowing nebula clouds, a close ringed giant and tumbling asteroids drifting past the tower
	Deep = { ShowFrom = 226, HideAbove = 252, Nebula = { rgb(170, 70, 255), rgb(255, 70, 190), rgb(60, 220, 230) },
		Asteroid = rgb(120, 110, 130), Giant = rgb(80, 200, 220), AsteroidCount = 16 },
	-- floor 10 HEAVEN: a golden sun with slow rotating light rays, a cloud floor below, rising golden halos and gold
	-- sparkles drifting around YOU
	Heaven = { ShowFrom = 250, Sun = rgb(255, 235, 170), Ray = rgb(255, 225, 140), Cloud = rgb(255, 250, 240),
		Halo = rgb(255, 210, 80), CloudCount = 26, HaloCount = 8 },
	ShootingStarEvery = 12,
	Beacon = rgb(255, 200, 40),
}

-- Plaza purchase signs and booths (GDD rev 10 §18.5; style.md "Plaza purchase signs"). Reuses existing colours only.
Theme.Offers = {
	Robux = rgb(90, 220, 120), -- price pill (same green as the STORE panel's Robux pill)
	SignFace = rgb(22, 20, 54),
	SignFrameNeon = rgb(255, 200, 40),
	PassAccent = { DoubleTickets = rgb(255, 200, 40), DoubleBalls = rgb(110, 215, 235), SpeedCoil = rgb(255, 150, 50), JumpCoil = rgb(90, 230, 170), FlyingCarpet = rgb(232, 62, 150), Vip = rgb(255, 200, 40) },
	Booth = { Counter = rgb(58, 40, 130), Awning = { rgb(255, 200, 40), rgb(250, 245, 235) }, Trim = rgb(255, 200, 40) },
	DealRibbon = rgb(232, 62, 150), DealPulse = 1.2,
	Starter = { Body = rgb(255, 165, 35), Rays = rgb(255, 215, 60), Timer = rgb(255, 255, 255) },
	VipRope = { Post = rgb(255, 200, 40), Rope = rgb(170, 30, 60) },
	PromptHold = 0, -- prompts are instant taps; purchases only ever open from a prompt, never by proximity
}

-- Plaza surround (owner 2026-12-11: fuller but simple; style.md "Plaza surround"). Muted pastels; Neon only on shop signs.
Theme.Surround = {
	Walls = { rgb(240, 228, 205), rgb(240, 200, 175), rgb(190, 225, 205), rgb(205, 195, 235), rgb(185, 215, 240) },
	Roofs = { rgb(120, 90, 150), rgb(185, 95, 95), rgb(90, 120, 160) },
	Trim = rgb(250, 245, 235),
	Window = rgb(22, 20, 54),
	WindowFrame = rgb(250, 245, 235),
	Door = rgb(58, 40, 130),
	Awnings = { { rgb(232, 62, 150), rgb(250, 245, 235) }, { rgb(255, 150, 50), rgb(250, 245, 235) }, { rgb(110, 215, 235), rgb(250, 245, 235) } },
	SignNeon = { rgb(232, 62, 150), rgb(255, 200, 40), rgb(110, 215, 235) },
	Path = rgb(225, 205, 170),
	Curb = rgb(200, 185, 160),
	Hedge = rgb(75, 150, 95),
	Bush = { rgb(75, 150, 95), rgb(105, 185, 115) },
	Pine = rgb(60, 130, 90),
	Trunk = rgb(150, 100, 70),
	Bench = rgb(150, 100, 70),
	BenchFrame = rgb(58, 40, 130),
	Flowers = { rgb(232, 62, 150), rgb(255, 200, 40), rgb(250, 250, 255), rgb(170, 90, 255) },
	Soil = rgb(120, 85, 60),
	FountainStone = rgb(220, 215, 225),
	FountainWater = rgb(110, 190, 225),
	City = { rgb(120, 150, 190), rgb(105, 130, 175), rgb(140, 165, 200) },
	CityWindows = rgb(70, 85, 130),
	Hill = rgb(130, 175, 215),
}

-- Board elements (style.md "Board elements"). All solid.
Theme.Elements = {
	Bumper = { Body = rgb(240, 50, 60), Ring = rgb(255, 255, 255), Pop = 1.15 },
	Spinner = { Bar = rgb(250, 220, 60), Tips = rgb(255, 255, 255), Pin = rgb(22, 20, 54), DegPerSec = 180 },
	BouncePad = { Body = rgb(90, 230, 120), Strip = rgb(180, 255, 190), Spring = rgb(190, 200, 220), Squash = 0.7 },
	GoldPeg = { Body = rgb(255, 200, 40), Diameter = 2 },
	Splitter = { Body = rgb(60, 160, 255), Glyph = rgb(255, 255, 255) },
	Portal = { Entry = rgb(255, 140, 40), Exit = rgb(60, 160, 255), Disc = rgb(22, 20, 54) },
	CometPeg = { Body = rgb(255, 255, 235), Tail = rgb(120, 235, 255) },
	Vortex = { Disc = rgb(70, 20, 120), Arms = rgb(170, 70, 255), Core = rgb(255, 255, 255), DegPerSec = 270 },
}
Theme.ShaftStripe = 0.6 -- Neon gem-colour stripe height at each shaft's top edge

-- Ball skins (GDD §11). Extra = up to 2 solid welded parts; Emit = particle settings; Cycle = client colour tween.
Theme.Skins = {
	ClassicRed = { Color = rgb(230, 40, 50), Material = Enum.Material.SmoothPlastic, Reflectance = 0.1 },
	SkyBlue = { Color = rgb(130, 200, 255), Material = Enum.Material.SmoothPlastic },
	BeachBall = { Color = rgb(250, 250, 255), Material = Enum.Material.SmoothPlastic, Extra = { { kind = "BandH", color = rgb(230, 40, 50) }, { kind = "BandV", color = rgb(40, 110, 255) } } },
	LimeGlow = { Color = rgb(120, 255, 80), Material = Enum.Material.Neon },
	Watermelon = { Color = rgb(60, 170, 70), Material = Enum.Material.SmoothPlastic, Extra = { { kind = "BandH", color = rgb(255, 90, 120), neon = true } } },
	Lava = { Color = rgb(255, 110, 30), Material = Enum.Material.Neon, Extra = { { kind = "BandD1", color = rgb(60, 20, 10) }, { kind = "BandD2", color = rgb(60, 20, 10) } }, Emit = { color = rgb(255, 140, 40), rate = 6, life = 0.4, rise = 4 } },
	Disco = { Color = rgb(210, 210, 230), Material = Enum.Material.SmoothPlastic, Reflectance = 0.5, Emit = { color = rgb(255, 255, 255), rate = 8, life = 0.3 } },
	Galaxy = { Color = rgb(90, 30, 160), Material = Enum.Material.Neon, Emit = { color = rgb(255, 255, 255), rate = 8, life = 0.5, locked = true } },
	Chrome = { Color = rgb(200, 205, 215), Material = Enum.Material.SmoothPlastic, Reflectance = 0.7 },
	NeonPrism = { Color = rgb(90, 230, 255), Material = Enum.Material.Neon, Cycle = { a = rgb(90, 230, 255), b = rgb(255, 60, 200), period = 2 } },
	MoonRock = { Color = rgb(150, 150, 160), Material = Enum.Material.Slate, Extra = { { kind = "Crater", color = rgb(110, 110, 120) }, { kind = "Crater", color = rgb(110, 110, 120) } } },
	BlackHole = { Color = rgb(10, 8, 15), Material = Enum.Material.SmoothPlastic, Extra = { { kind = "BandH", color = rgb(170, 70, 255), neon = true } }, Light = { color = rgb(170, 70, 255), range = 6 } },
	-- rev 10: Starter Bundle exclusive. Orange-yellow Neon sun with a pale-gold equator band, a slow warm pulse and sun-ray sparks.
	Sunburst = {
		Color = rgb(255, 165, 35),
		Material = Enum.Material.Neon,
		Extra = { { kind = "BandH", color = rgb(255, 225, 110), neon = true } },
		Cycle = { a = rgb(255, 150, 30), b = rgb(255, 200, 60), period = 2.5 },
		Emit = { color = rgb(255, 215, 60), rate = 10, life = 0.3, size = 0.8 },
		Light = { color = rgb(255, 170, 60), range = 6 },
	},
}
Theme.SkinLodDistance = 150

-- Trails (GDD §11). Trail = ColorSequence stops; Emit = particle trail. Others' trails at OthersOpacity.
Theme.TrailDefaults = { Lifetime = 0.35, Width0 = 1.5, Width1 = 0, LightEmission = 0.6, Attach = 1.2, OthersOpacity = 0.5 }
Theme.Trails = {
	Sparkle = { Emit = { color = rgb(255, 255, 255), rate = 20, life = 0.35, size = 0.6 } },
	CloudPuff = { Emit = { color = rgb(255, 255, 255), rate = 12, life = 0.5, size = 1.2, sizeEnd = 2.2, speed = 0 } },
	Comet = { Trail = { rgb(90, 170, 255), rgb(255, 255, 255) } },
	Rainbow = { Trail = { rgb(255, 60, 60), rgb(255, 150, 40), rgb(250, 220, 60), rgb(90, 220, 120), rgb(60, 200, 230), rgb(60, 110, 255), rgb(170, 80, 255) } },
	Lightning = { Trail = { rgb(255, 230, 60), rgb(255, 250, 180) }, LightEmission = 1, Jitter = 0.6, JitterEvery = 0.05 },
	Starfall = { Emit = { color = rgb(255, 255, 255), color2 = rgb(255, 240, 190), rate = 25, life = 0.5, accel = -10, spin = true } },
	RocketFlame = { Trail = { rgb(255, 140, 30), rgb(60, 120, 255) }, Width0 = 2, LightEmission = 1, Emit = { color = rgb(255, 160, 60), rate = 8, life = 0.3 } },
}

-- Floor gate (locked deck entry)
Theme.FloorGate = { Bars = rgb(255, 200, 40), Sign = rgb(22, 20, 54), Name = rgb(255, 255, 255), Price = rgb(255, 200, 40), BurstCubes = 12 }

-- Height map HUD (right edge)
Theme.HeightMap = {
	HeightScale = 0.6, HeightScaleDesktop = 0.52, Width = 72,
	Sky = { { 0, rgb(120, 190, 255) }, { 0.7, rgb(110, 140, 230) }, { 0.92, rgb(20, 18, 50) }, { 1, rgb(8, 6, 20) } },
	Locked = rgb(90, 90, 120), YouSize = 24, OtherSize = 12, MaxOthers = 24, TickHit = 44, Ease = 0.2,
}

-- Goals board (Quests and Milestones) and tooltip cards
Theme.Goals = {
	Button = rgb(255, 200, 40), Badge = rgb(232, 62, 150), Border = rgb(255, 200, 40),
	TabOn = rgb(232, 62, 150), TabOff = rgb(58, 40, 130), Row = rgb(58, 40, 130), RowTransparency = 0.2, RowHeight = 72,
	Claim = rgb(90, 230, 170), StreakDone = rgb(90, 230, 170), StreakToday = rgb(255, 200, 40), StreakFuture = rgb(58, 40, 130),
	Categories = {
		drops = rgb(120, 235, 255), pegs = rgb(60, 200, 230), rings = rgb(255, 200, 40), jackpots = rgb(232, 62, 150),
		strength = rgb(232, 62, 150), speed = rgb(255, 150, 50), supersize = rgb(170, 90, 255), afk = rgb(255, 150, 50),
		fever = rgb(232, 62, 150), topfloor = rgb(255, 200, 40),
	},
}
Theme.Tooltip = { Panel = rgb(22, 20, 54), Transparency = 0.04, BarHeight = 6, MaxWidth = 360, Close = 44 }

-- Backdrop (world-builder): cloud deck, moon, planets, stars, crown halo.
Theme.Backdrop = {
	CloudDeckY = 140,
	CloudDeckRadius = { 150, 400 },
	Moon = { Color = rgb(225, 225, 240), Shade = rgb(180, 180, 205), Diameter = 60 },
	Planets = { rgb(170, 90, 255), rgb(232, 62, 150) },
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
	Strength = rgb(232, 62, 150),
	Speed = rgb(255, 150, 50),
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
	Carpet = { Body = rgb(232, 62, 150), Inner = rgb(170, 90, 255), Centre = rgb(255, 200, 40), Trim = rgb(255, 200, 40), BobAmp = 0.3, BobPeriod = 1.5 },
}
Theme.PassStand = { Counter = rgb(58, 40, 130), Trim = rgb(255, 200, 40), Awning = { rgb(232, 62, 150), rgb(255, 200, 40) } }
Theme.Products = { PriceTag = rgb(90, 220, 120), Owned = rgb(90, 230, 170), Header = rgb(255, 200, 40) }
Theme.BinLabel = { Pop = 1.4, FlashColor = rgb(255, 200, 40), FlashTime = 0.4 }

Theme.GlassFront = { Transparency = 1, Color = rgb(120, 235, 255) } -- invisible collider; the Pink trim frame shows the edge

Theme.Lighting = {
	Base = {
		Lighting = {
			ClockTime = 14,
			Brightness = 2.2, -- owner 2026-12-11: less vibrant (was 2.6)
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
		ColorCorrection = { Saturation = 0, Contrast = 0.06, Brightness = 0, TintColor = rgb(255, 255, 255) },
		Bloom = { Intensity = 0.35, Size = 24, Threshold = 1.6 },
		SunRays = { Intensity = 0.03, Spread = 0.6 },
	},
	GoldenHour = {
		Lighting = { ClockTime = 17.4, Brightness = 1.9, OutdoorAmbient = rgb(190, 150, 120) },
		Atmosphere = { Color = rgb(255, 210, 160) },
		ColorCorrection = { TintColor = rgb(255, 235, 200), Saturation = 0.08 },
		Bloom = { Intensity = 0.45 },
		Tween = 3,
	},
	Fever = {
		ColorCorrection = { Saturation = 0.22, TintColor = rgb(255, 230, 245) },
		Bloom = { Intensity = 0.6 },
		PegRest = rgb(232, 62, 150),
		Tween = 1,
	},
}

-- Fall feedback (client). Vignette = 4 edge Frames with UIGradient; transparency is the edge's strongest value.
Theme.Fall = {
	Pour = { Vignette = rgb(120, 235, 255), VignetteT = 0.85, Fov = 78, Shake = 0 },
	Fall = { Vignette = rgb(120, 235, 255), VignetteT = 0.8, Shake = 0.05, Sparks = 4 },
	Hot = { Vignette = rgb(232, 62, 150), VignetteT = 0.7, Shake = 0.15, Sparks = 4, Bloom = 0.6, TintFlash = true },
	Blazing = { Vignette = rgb(255, 200, 40), VignetteT = 0.6, Shake = 0.3, Sparks = 6, Saturation = 0.22, TintFlash = true },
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
	{ at = 25, color = rgb(232, 62, 150) },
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
	Primary = rgb(232, 62, 150),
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
