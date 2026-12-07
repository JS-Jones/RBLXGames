--!strict
--[[
	Theme: every visual token for Be the Pinball: Ghost Rex (owner: art-director).
	The rules and the reasons behind these values are in design/style.md. If the two disagree, this file wins.
	Data only: no functions with side effects, safe to require on the server, the client and in headless tests.

	Theme.Palette        the 8 core colours (each has one job)
	Theme.Colors         every named colour: core, shades, reserved accents
	Theme.Materials      the 4 world materials + 1 effects material
	Theme.Lighting       Base (applied by World.Build) and Phases (tweened per client on CyclePhase; game-1 clients skip Rampage)
	Theme.Tiers          rarity looks keyed by id ("Fog" .. "Shadow"); Theme.TiersByIndex[1..7] is the same tables in Config.Rarity order
	                     (use TiersByIndex[tier] when you have the tier number)
	Theme.Rex, Theme.RexEcho, Theme.Lantern
	Theme.Footprint, Theme.Potions, Theme.Crown, Theme.Medals, Theme.Mannequin, Theme.Fx
	Theme.OrbSkins       keyed by shop item id (orb_classic, orb_ivory, ...). Display names live in Content.Shop.
	Theme.Trails         keyed by trail id (trail_none, trail_mist, ...)
	Theme.UI             fonts, colours, radii, strokes, sizes; Theme.UI.HudKit is ready for HudKit.SetTheme
]]

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Burst = {
	Count: number, -- particles for the full version (the lite/witness version emits half)
	Radius: number, -- studs
	Primary: Color3,
	Secondary: Color3,
	Ring: boolean, -- a flat Neon shock ring growing to Radius in 0.3 s
	Confetti: boolean,
	Ink: boolean, -- dark, non-glowing particles that burst inward then out (Shadow)
}

export type ScreenFx = {
	Kind: string, -- "None" | "EdgeGlow" | "Flash" | "InkVignette"
	Color: Color3,
	Transparency: number, -- start transparency (fades to 1)
	Duration: number,
}

export type TierLook = {
	Id: string,
	Index: number,
	Body: Color3,
	BodyTransparency: number,
	LimbExtraTransparency: number, -- the wisp rule: feet, legs and tail tips are this much more transparent
	Material: Enum.Material,
	Reflectance: number,
	Eye: Color3,
	HighlightFill: Color3,
	HighlightFillTransparency: number,
	HighlightOutline: Color3,
	HighlightOutlineTransparency: number,
	Particle: Color3,
	ParticleAlt: Color3,
	ParticleLightEmission: number,
	ParticleRate: number,
	Light: Color3?, -- nil = no PointLight
	LightRange: number,
	LightBrightness: number,
	Scale: number, -- visual only; the 2D catch radius never changes
	CompanionColor: Color3,
	CompanionMaterial: Enum.Material,
	CompanionTransparency: number,
	CompanionEye: Color3,
	Text: Color3, -- nameplate tier word, "+points" floats, Index card stroke
	TextStroke: Color3,
	PlateColor: Color3, -- nameplate panel
	Burst: Burst,
	Screen: ScreenFx,
	Nameplate: string, -- "Small" (world billboard) | "Medium" (top ribbon) | "Slam" (centre)
	NameplateTime: number,
	CenterCard: number, -- seconds; 0 = none
}

export type RexLook = {
	Body: Color3,
	BodyTransparency: number,
	LimbExtraTransparency: number,
	Material: Enum.Material,
	Eye: Color3,
	Teeth: Color3,
	HighlightFill: Color3,
	HighlightFillTransparency: number,
	HighlightOutline: Color3,
	HighlightOutlineTransparency: number,
	Particle: Color3,
	ParticleLightEmission: number,
	ParticleRate: number,
	Light: Color3,
	LightRange: number,
	LightBrightness: number,
	Scale: number,
	OutlineFlickerHz: number, -- 0 = none (the Echo flickers on fade-in)
	OutlineFlickerTime: number,
	StompDust: Color3,
	BonkStars: Color3,
}

export type OrbSkin = {
	Shell: Color3,
	ShellTransparency: number, -- always >= 0.35 so the avatar shows
	Reflectance: number,
	Sheen: Color3,
	SheenTransparency: number,
	Light: Color3,
	LightBrightness: number,
	LightRange: number, -- at radius 4; scale with radius / 4
	Accent: string, -- "None" | "Blobs" | "Bolt" | "Cracks" | "Crystals" | "Spots" | "Rim"
	AccentColor: Color3,
	ParticleKind: string, -- "None" | "Bubbles" | "Fireflies" | "Sparks" | "Flame" | "Snow" | "Aurora" | "Embers" | "Stars" | "Leaves" | "Wisps" | "Rainbow"
	Particles: { Color3 }, -- ColorSequence keypoints, evenly spaced; empty = no emitter
	ParticleRate: number,
	ParticleLightEmission: number,
	HueCycle: number, -- seconds per full hue cycle of Shell, Sheen and Light; 0 = off
	HueSaturation: number,
	LightPulse: number, -- seconds per brightness pulse; 0 = steady
}

export type TrailLook = {
	Colors: { Color3 }, -- ColorSequence keypoints, evenly spaced; empty = no trail
	Transparency0: number,
	Transparency1: number,
	Lifetime: number,
	Width0: number, -- x orb diameter
	Width1: number,
	LightEmission: number,
	FaceCamera: boolean,
	MinLength: number,
	Sparkles: { Color3 }, -- a ParticleEmitter on the orb; empty = none
	SparkleRate: number,
}

export type AtmosphereLook = {
	Density: number,
	Offset: number,
	Haze: number,
	Glare: number,
	Color: Color3,
	Decay: Color3,
}

export type PhaseLook = {
	Atmosphere: AtmosphereLook,
	ColorCorrection: { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 },
	Bloom: { Intensity: number, Size: number, Threshold: number },
	Lighting: { Brightness: number, Ambient: Color3 },
	Moon: Color3,
	TweenIn: number,
}

local Theme = {}

---------------------------------------------------------------------------------------------------------------------
-- Palette: 8 core colours, one job each
---------------------------------------------------------------------------------------------------------------------
Theme.Palette = {
	Mist = rgb(84, 104, 128), -- night fog, sky, far silhouettes (round 1: cool blue so lime and bone pop)
	Moss = rgb(50, 64, 54), -- the playfield floor (ghost zone)
	Stone = rgb(68, 78, 98), -- cliffs, rocks, stone Rex skull, board frames, pedestals
	Bone = rgb(228, 221, 196), -- fossils you play on; UI text
	Bark = rgb(26, 28, 40), -- deep darks: trees, sockets, UI panels
	Glow = rgb(165, 255, 80), -- Neon lime: everything that scores; primary UI accent
	Moonlight = rgb(214, 230, 234), -- the moon, sheens, rim lights, LANTERN
	TarGlow = rgb(30, 200, 140), -- danger only: the Tar Pit glow and bubbles
}

local P = Theme.Palette

Theme.Colors = {
	-- core
	Mist = P.Mist,
	Moss = P.Moss,
	Stone = P.Stone,
	Bone = P.Bone,
	Bark = P.Bark,
	Glow = P.Glow,
	Moonlight = P.Moonlight,
	TarGlow = P.TarGlow,
	-- shades (same hues)
	MossLight = rgb(64, 82, 68), -- flipper zone and lane strip floor
	MossDeep = rgb(28, 36, 44), -- valley ground, table bed, green room
	StoneDark = rgb(48, 56, 74), -- lower cliff strata, lane floor, rail skirting
	StoneLight = rgb(96, 110, 134), -- cliff tops, the stone Rex skull
	BoneShade = rgb(182, 174, 148), -- rails, fences, guides, ridges
	BoneDark = rgb(130, 124, 104), -- brows, cracks, carved text
	Tar = rgb(16, 22, 18), -- Tar Pit surface, holes, tunnel mouths, unlit lane plates
	Fern = rgb(76, 106, 72), -- ferns and moss tufts (never the Moss tier green)
	FlipGlow = rgb(190, 255, 220), -- the flipper spine strip at rest
	-- reserved accents (only for the things that matter)
	FootPlain = rgb(175, 205, 185),
	FootWarm = rgb(255, 222, 140),
	Grow = rgb(255, 60, 80),
	GrowGlass = rgb(255, 160, 170),
	Shrink = rgb(40, 225, 255),
	ShrinkGlass = rgb(175, 240, 255),
	Crown = rgb(255, 205, 50),
	Pillar = rgb(255, 215, 80),
	JewelPink = rgb(255, 90, 160),
	JewelCyan = rgb(60, 230, 255),
	Bronze = rgb(200, 122, 72),
	Silver = rgb(205, 216, 230),
	Gold = rgb(255, 205, 50),
	RexBody = rgb(150, 255, 210),
	RexEye = rgb(255, 60, 60),
	EyeWhite = rgb(235, 255, 245),
	White = rgb(255, 255, 255),
}

local C = Theme.Colors

---------------------------------------------------------------------------------------------------------------------
-- Materials
---------------------------------------------------------------------------------------------------------------------
Theme.Materials = {
	Bone = Enum.Material.SmoothPlastic, -- fossils, table pieces, floor, ghosts, mannequin
	Stone = Enum.Material.Slate, -- cliffs, rocks, stone Rex skull, board frames, Nest walls
	Glow = Enum.Material.Neon, -- scorables, eyes, Tar glow, potion liquid, moon, companions
	Glass = Enum.Material.Glass, -- orb and flasks
	Fx = Enum.Material.ForceField, -- crown shield, Night-Glass rim only
}

local M = Theme.Materials

---------------------------------------------------------------------------------------------------------------------
-- Lighting. Base is applied by World.Build (server, so renders read it). Lighting.Technology = Future is set in
-- default.project.json, not here (it can't be set from a script). Exactly one Atmosphere, named "Atmosphere".
---------------------------------------------------------------------------------------------------------------------
local calm: PhaseLook = {
	Atmosphere = {
		Density = 0.32,
		Offset = 0.25,
		Haze = 1.4,
		Glare = 0,
		Color = rgb(78, 100, 128),
		Decay = rgb(28, 36, 64),
	},
	ColorCorrection = { Brightness = 0.02, Contrast = 0.2, Saturation = -0.02, TintColor = rgb(228, 238, 255) },
	Bloom = { Intensity = 0.85, Size = 30, Threshold = 1.3 },
	Lighting = { Brightness = 2.6, Ambient = rgb(70, 80, 98) },
	Moon = P.Moonlight,
	TweenIn = 2.0,
}

local phases: { [string]: PhaseLook } = {
	Calm = calm,
	-- Ghost Surge: fog x1.6 (Config SurgeFogMult); glows bloom through it. Readability floor: cap Density at 0.45 if the
	-- flipper tips lose contrast on the touch camera.
	Surge = {
		Atmosphere = {
			Density = 0.51,
			Offset = 0.25,
			Haze = 2.6,
			Glare = 0,
			Color = rgb(70, 132, 118),
			Decay = rgb(24, 56, 58),
		},
		ColorCorrection = { Brightness = 0.03, Contrast = 0.20, Saturation = -0.05, TintColor = rgb(215, 255, 225) },
		Bloom = { Intensity = 1.1, Size = 34, Threshold = 1.2 },
		Lighting = { Brightness = 2.6, Ambient = rgb(62, 92, 88) },
		Moon = rgb(200, 255, 215),
		TweenIn = 1.0,
	},
	-- Rising: the green drains toward dust over a slow tween (dread without UI).
	Rising = {
		Atmosphere = {
			Density = 0.32,
			Offset = 0.25,
			Haze = 1.5,
			Glare = 0,
			Color = rgb(96, 100, 112),
			Decay = rgb(48, 44, 52),
		},
		ColorCorrection = { Brightness = 0.02, Contrast = 0.18, Saturation = -0.10, TintColor = rgb(242, 242, 230) },
		Bloom = { Intensity = 0.85, Size = 30, Threshold = 1.3 },
		Lighting = { Brightness = 2.6, Ambient = rgb(78, 78, 86) },
		Moon = rgb(235, 225, 205),
		TweenIn = 6.0,
	},
	-- REX RAMPAGE: thinner fog so everyone sees the chase; warm alarm tint. Game-1 clients never apply this.
	Rampage = {
		Atmosphere = {
			Density = 0.24,
			Offset = 0.3,
			Haze = 1.0,
			Glare = 0,
			Color = rgb(176, 150, 140),
			Decay = rgb(96, 50, 44),
		},
		ColorCorrection = { Brightness = 0.03, Contrast = 0.26, Saturation = 0.05, TintColor = rgb(255, 226, 214) },
		Bloom = { Intensity = 1.2, Size = 34, Threshold = 1.2 },
		Lighting = { Brightness = 2.8, Ambient = rgb(96, 82, 78) },
		Moon = rgb(255, 140, 120),
		TweenIn = 0.8,
	},
	Podium = {
		Atmosphere = calm.Atmosphere,
		ColorCorrection = { Brightness = 0.04, Contrast = 0.18, Saturation = -0.05, TintColor = rgb(240, 250, 236) },
		Bloom = { Intensity = 1.0, Size = 32, Threshold = 1.25 },
		Lighting = { Brightness = 2.6, Ambient = rgb(70, 80, 98) },
		Moon = P.Moonlight,
		TweenIn = 2.0,
	},
}

Theme.Lighting = {
	Base = {
		ClockTime = 0,
		GeographicLatitude = 25,
		Brightness = 2.6,
		Ambient = rgb(70, 80, 98),
		OutdoorAmbient = rgb(92, 106, 130),
		ColorShift_Top = rgb(176, 196, 230),
		ColorShift_Bottom = rgb(30, 40, 60),
		EnvironmentDiffuseScale = 0.35,
		EnvironmentSpecularScale = 0.25,
		ExposureCompensation = 0.35,
		GlobalShadows = true,
		ShadowSoftness = 0.4,
		FogStart = 0,
		FogEnd = 100000, -- ignored while the Atmosphere exists; all fog comes from it
		FogColor = P.Mist,
	},
	Sky = { StarCount = 1800, CelestialBodiesShown = false }, -- no textures set; our own Moon model is the landmark
	Atmosphere = calm.Atmosphere,
	ColorCorrection = calm.ColorCorrection,
	Bloom = calm.Bloom,
	Phases = phases,
	RampageMoonAt = 265, -- the moon starts turning red on RampageWarning
	TweenOut = 2.0,
}

---------------------------------------------------------------------------------------------------------------------
-- Rarity tiers. Reading order: grey, green, blue, purple, orange, gold, then Shadow. Bone (Rare) is BLUE, never gold.
---------------------------------------------------------------------------------------------------------------------
local NONE_SCREEN: ScreenFx = { Kind = "None", Color = C.White, Transparency = 1, Duration = 0 }
local DARK_STROKE = rgb(14, 18, 16)

local fog: TierLook = {
	Id = "Fog",
	Index = 1,
	Body = rgb(205, 220, 240),
	BodyTransparency = 0.45,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Reflectance = 0,
	Eye = C.EyeWhite,
	HighlightFill = rgb(190, 205, 228),
	HighlightFillTransparency = 0.72,
	HighlightOutline = rgb(240, 245, 242),
	HighlightOutlineTransparency = 0.2,
	Particle = rgb(220, 228, 224),
	ParticleAlt = P.Mist,
	ParticleLightEmission = 0.4,
	ParticleRate = 5,
	Light = nil,
	LightRange = 0,
	LightBrightness = 0,
	Scale = 1.0,
	CompanionColor = rgb(205, 220, 240),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.25,
	CompanionEye = C.White,
	Text = rgb(215, 222, 218),
	TextStroke = DARK_STROKE,
	PlateColor = rgb(26, 32, 30),
	Burst = { Count = 12, Radius = 6, Primary = rgb(220, 228, 224), Secondary = P.Mist, Ring = false, Confetti = false, Ink = false },
	Screen = NONE_SCREEN,
	Nameplate = "Small",
	NameplateTime = 1.0,
	CenterCard = 0,
}

local moss: TierLook = {
	Id = "Moss",
	Index = 2,
	Body = rgb(100, 230, 120),
	BodyTransparency = 0.40,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Reflectance = 0,
	Eye = C.EyeWhite,
	HighlightFill = rgb(70, 220, 100),
	HighlightFillTransparency = 0.66,
	HighlightOutline = rgb(190, 255, 195),
	HighlightOutlineTransparency = 0.1,
	Particle = rgb(130, 255, 150),
	ParticleAlt = rgb(220, 255, 220),
	ParticleLightEmission = 0.6,
	ParticleRate = 6,
	Light = nil,
	LightRange = 0,
	LightBrightness = 0,
	Scale = 1.0,
	CompanionColor = rgb(100, 230, 120),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.25,
	CompanionEye = C.White,
	Text = rgb(110, 240, 130),
	TextStroke = DARK_STROKE,
	PlateColor = rgb(18, 36, 24),
	Burst = { Count = 20, Radius = 8, Primary = rgb(130, 255, 150), Secondary = rgb(220, 255, 220), Ring = false, Confetti = false, Ink = false },
	Screen = NONE_SCREEN,
	Nameplate = "Small",
	NameplateTime = 1.0,
	CenterCard = 0,
}

local bone: TierLook = {
	Id = "Bone",
	Index = 3,
	Body = rgb(155, 200, 255),
	BodyTransparency = 0.35,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Reflectance = 0,
	Eye = C.EyeWhite,
	HighlightFill = rgb(80, 150, 255),
	HighlightFillTransparency = 0.60,
	HighlightOutline = rgb(215, 235, 255),
	HighlightOutlineTransparency = 0,
	Particle = rgb(120, 180, 255),
	ParticleAlt = rgb(230, 240, 255),
	ParticleLightEmission = 0.8,
	ParticleRate = 7,
	Light = nil,
	LightRange = 0,
	LightBrightness = 0,
	Scale = 1.0,
	CompanionColor = rgb(155, 200, 255),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.25,
	CompanionEye = C.White,
	Text = rgb(110, 170, 255),
	TextStroke = DARK_STROKE,
	PlateColor = rgb(16, 26, 48),
	Burst = { Count = 36, Radius = 12, Primary = rgb(120, 180, 255), Secondary = rgb(230, 240, 255), Ring = true, Confetti = false, Ink = false },
	Screen = NONE_SCREEN,
	Nameplate = "Medium",
	NameplateTime = 1.4,
	CenterCard = 0,
}

local moon: TierLook = {
	Id = "Moon",
	Index = 4,
	Body = rgb(170, 115, 255),
	BodyTransparency = 0.32,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Reflectance = 0,
	Eye = C.EyeWhite,
	HighlightFill = rgb(150, 90, 255),
	HighlightFillTransparency = 0.58,
	HighlightOutline = rgb(230, 200, 255),
	HighlightOutlineTransparency = 0,
	Particle = rgb(185, 140, 255),
	ParticleAlt = rgb(240, 220, 255),
	ParticleLightEmission = 0.9,
	ParticleRate = 8,
	Light = rgb(170, 115, 255),
	LightRange = 10,
	LightBrightness = 1,
	Scale = 1.05,
	CompanionColor = rgb(170, 115, 255),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.25,
	CompanionEye = C.White,
	Text = rgb(185, 125, 255),
	TextStroke = DARK_STROKE,
	PlateColor = rgb(32, 18, 52),
	Burst = { Count = 55, Radius = 16, Primary = rgb(185, 140, 255), Secondary = rgb(240, 220, 255), Ring = true, Confetti = false, Ink = false },
	Screen = NONE_SCREEN,
	Nameplate = "Slam",
	NameplateTime = 1.6,
	CenterCard = 0,
}

local ember: TierLook = {
	Id = "Ember",
	Index = 5,
	Body = rgb(255, 130, 45),
	BodyTransparency = 0.28,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Reflectance = 0,
	Eye = rgb(255, 250, 220),
	HighlightFill = rgb(255, 110, 30),
	HighlightFillTransparency = 0.55,
	HighlightOutline = rgb(255, 215, 150),
	HighlightOutlineTransparency = 0,
	Particle = rgb(255, 150, 60),
	ParticleAlt = rgb(255, 230, 170),
	ParticleLightEmission = 1,
	ParticleRate = 10,
	Light = rgb(255, 130, 45),
	LightRange = 12,
	LightBrightness = 1.5,
	Scale = 1.10,
	CompanionColor = rgb(255, 130, 45),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.25,
	CompanionEye = C.White,
	Text = rgb(255, 145, 50),
	TextStroke = DARK_STROKE,
	PlateColor = rgb(52, 24, 10),
	Burst = { Count = 75, Radius = 20, Primary = rgb(255, 150, 60), Secondary = rgb(255, 230, 170), Ring = true, Confetti = false, Ink = false },
	Screen = { Kind = "EdgeGlow", Color = rgb(255, 140, 40), Transparency = 0.4, Duration = 0.4 },
	Nameplate = "Slam",
	NameplateTime = 1.6,
	CenterCard = 0,
}

local golden: TierLook = {
	Id = "Golden",
	Index = 6,
	Body = rgb(255, 205, 60),
	BodyTransparency = 0.18,
	LimbExtraTransparency = 0.15,
	Material = M.Bone,
	Reflectance = 0.35,
	Eye = rgb(255, 255, 240),
	HighlightFill = rgb(255, 200, 40),
	HighlightFillTransparency = 0.50,
	HighlightOutline = rgb(255, 250, 210),
	HighlightOutlineTransparency = 0,
	Particle = rgb(255, 230, 120),
	ParticleAlt = rgb(255, 255, 230),
	ParticleLightEmission = 1,
	ParticleRate = 12,
	Light = rgb(255, 205, 60),
	LightRange = 16,
	LightBrightness = 2,
	Scale = 1.15,
	CompanionColor = rgb(255, 205, 60),
	CompanionMaterial = M.Glow,
	CompanionTransparency = 0.15,
	CompanionEye = C.White,
	Text = rgb(255, 210, 60),
	TextStroke = rgb(90, 50, 0),
	PlateColor = rgb(56, 40, 6),
	Burst = { Count = 110, Radius = 26, Primary = rgb(255, 215, 80), Secondary = rgb(255, 255, 230), Ring = true, Confetti = true, Ink = false },
	Screen = { Kind = "Flash", Color = rgb(255, 215, 90), Transparency = 0.35, Duration = 0.25 },
	Nameplate = "Slam",
	NameplateTime = 1.6,
	CenterCard = 1.2,
}

local shadow: TierLook = {
	Id = "Shadow",
	Index = 7,
	Body = rgb(45, 20, 70),
	BodyTransparency = 0.10,
	LimbExtraTransparency = 0.15,
	Material = M.Bone,
	Reflectance = 0,
	Eye = rgb(255, 120, 255),
	HighlightFill = rgb(20, 0, 35),
	HighlightFillTransparency = 0.35,
	HighlightOutline = rgb(235, 140, 255),
	HighlightOutlineTransparency = 0,
	Particle = rgb(30, 0, 50), -- ink: LightEmission 0
	ParticleAlt = rgb(235, 140, 255), -- rim sparks
	ParticleLightEmission = 0,
	ParticleRate = 12,
	Light = rgb(200, 90, 255),
	LightRange = 14,
	LightBrightness = 2,
	Scale = 1.20,
	CompanionColor = rgb(45, 20, 70),
	CompanionMaterial = M.Bone, -- the exception: a dark body with a Neon eye bar and crest
	CompanionTransparency = 0.10,
	CompanionEye = rgb(235, 140, 255),
	Text = rgb(235, 140, 255),
	TextStroke = C.White,
	PlateColor = rgb(20, 0, 35),
	Burst = { Count = 130, Radius = 30, Primary = rgb(20, 0, 35), Secondary = rgb(235, 140, 255), Ring = true, Confetti = false, Ink = true },
	Screen = { Kind = "InkVignette", Color = rgb(20, 0, 35), Transparency = 0.15, Duration = 0.35 },
	Nameplate = "Slam",
	NameplateTime = 1.6,
	CenterCard = 1.5,
}

Theme.TierOrder = { "Fog", "Moss", "Bone", "Moon", "Ember", "Golden", "Shadow" }

Theme.Tiers = {
	Fog = fog,
	Moss = moss,
	Bone = bone,
	Moon = moon,
	Ember = ember,
	Golden = golden,
	Shadow = shadow,
} :: { [string]: TierLook }

Theme.TiersByIndex = { fog, moss, bone, moon, ember, golden, shadow } :: { TierLook }

-- The tier burst plays after this generic anticipation shimmer (0.15 s, same for every tier).
Theme.RevealShimmer = { Color = P.Moonlight, RingColor = P.Mist, Count = 10 }

---------------------------------------------------------------------------------------------------------------------
-- The Ghost Rex, the tutorial Rex Echo (same look, more see-through, outline flicker), and the LANTERN x-ray look
---------------------------------------------------------------------------------------------------------------------
Theme.Rex = {
	Body = C.RexBody,
	BodyTransparency = 0.35,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Eye = C.RexEye,
	Teeth = P.Bone,
	HighlightFill = rgb(80, 255, 170),
	HighlightFillTransparency = 0.6,
	HighlightOutline = rgb(220, 255, 235),
	HighlightOutlineTransparency = 0,
	Particle = rgb(150, 255, 210),
	ParticleLightEmission = 0.8,
	ParticleRate = 10,
	Light = C.RexBody,
	LightRange = 18,
	LightBrightness = 1.5,
	Scale = 1.0,
	OutlineFlickerHz = 0,
	OutlineFlickerTime = 0,
	StompDust = P.Bone,
	BonkStars = C.EyeWhite,
} :: RexLook

Theme.RexEcho = {
	Body = C.RexBody,
	BodyTransparency = 0.45,
	LimbExtraTransparency = 0.2,
	Material = M.Bone,
	Eye = C.RexEye,
	Teeth = P.Bone,
	HighlightFill = rgb(80, 255, 170),
	HighlightFillTransparency = 0.65,
	HighlightOutline = rgb(220, 255, 235),
	HighlightOutlineTransparency = 0,
	Particle = rgb(190, 255, 230),
	ParticleLightEmission = 0.9,
	ParticleRate = 14, -- afterimage wisps
	Light = C.RexBody,
	LightRange = 18,
	LightBrightness = 1.5,
	Scale = 1.0,
	OutlineFlickerHz = 8,
	OutlineFlickerTime = 0.4,
	StompDust = P.Bone,
	BonkStars = C.EyeWhite,
} :: RexLook

-- LANTERN: a private 5 s x-ray (not a reveal). An overlay, not a look: apply the tier (or Rex) look first, then these.
-- The outline keeps the tier's HighlightOutline.
Theme.Lantern = { BodyTransparency = 0.8, HighlightFillTransparency = 1, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop }

---------------------------------------------------------------------------------------------------------------------
-- Footprints, potions, crown, medals, mannequin, misc effects
---------------------------------------------------------------------------------------------------------------------
Theme.Footprint = {
	Plain = C.FootPlain,
	Warm = C.FootWarm,
	Material = M.Glow,
	FarTransparency = 0.65, -- > 60 studs: same for every ghost
	MidTransparency = 0.25, -- 25-60 studs: tinted plain or warm
	FadeTime = 3,
	Length = 4.6,
	Width = 4.2,
	Height = 0.06, -- above the playfield surface
}

Theme.Potions = {
	Grow = { Liquid = C.Grow, Glass = C.GrowGlass, GlassTransparency = 0.4, Light = C.Grow, LightRange = 10 },
	Shrink = { Liquid = C.Shrink, Glass = C.ShrinkGlass, GlassTransparency = 0.4, Light = C.Shrink, LightRange = 10 },
	MegaSparkle = C.Crown, -- MEGA GROW = the Grow look plus gold sparkles
	PedestalEmpty = C.Tar, -- emptied pad ring: dark, never competes with footprints (round-1 F07)
	PedestalEmptyTransparency = 0.3, -- at-rest ring transparency, matches World/Table.luau (Flasks.luau only sets Color today)
	PedestalBase = P.Stone,
	FloatMin = 3,
	FloatMax = 11,
	BobAmplitude = 0.6,
	SpinDegPerSec = 45,
}

Theme.Crown = {
	Band = C.Crown,
	BandReflectance = 0.25,
	Jewels = { C.JewelPink, C.JewelCyan, C.White },
	Pillar = {
		Color = C.Pillar,
		Height = 180,
		Width0 = 4,
		Width1 = 7,
		Transparency0 = 0.15,
		Transparency1 = 0.85,
		LightEmission = 1,
		PulsePeriod = 1.2,
		PulseWidth = 0.1,
	},
	Shield = { Color = P.Moonlight, Material = M.Fx, ExtraDiameter = 3 },
}

Theme.Medals = { Bronze = C.Bronze, Silver = C.Silver, Gold = C.Gold }
Theme.MedalOrder = { C.Bronze, C.Silver, C.Gold } -- Mastery star rings and podium strips, 1..3

Theme.Mannequin = {
	Kid = {
		Skin = rgb(236, 188, 140),
		Shirt = rgb(255, 100, 120),
		Pants = rgb(44, 58, 112),
		Cap = rgb(245, 245, 250),
		Brim = rgb(255, 100, 120),
		Face = rgb(24, 24, 30),
	},
	Statue = {
		Skin = P.Bone,
		Shirt = P.Bone,
		Pants = P.Bone,
		Cap = P.Bone,
		Brim = P.Bone,
		Face = C.BoneDark,
	},
	-- alternative shirts for store-art podium poses (never the single rarity colours)
	StoreShirts = { rgb(255, 100, 120), rgb(60, 200, 220), rgb(255, 255, 255) },
	Height = 5.6,
}

Theme.Fx = {
	BallSaveHalo = { Color = P.Glow, Transparency = 0.6, ExtraDiameter = 4 },
	OwnRim = { Normal = C.White, Giant = C.Grow, Tiny = C.Shrink, BallSave = P.Glow },
	GiantAura = C.Grow,
	TinyAura = C.Shrink,
	PerfectFlip = { C.White, P.Glow },
	HitFlash = C.White, -- bumper rings, sling bands, flipper spine on PERFECT
	HitFlashTime = 0.08,
	FloatText = {
		Points = P.Bone,
		Surge = P.Glow,
		Jackpot = C.Crown,
		Perfect = P.Glow,
		Danger = rgb(255, 80, 80),
	},
	Confetti = { C.Gold, C.White, P.Glow, rgb(255, 120, 190) },
	TarBubbles = { Color = P.TarGlow, Rate = 8, Rise = 2 },
	CameraFadeTag = "CameraFade",
	CameraFadeTransparency = 0.65,
	OtherOrbNearTransparency = 0.6,
	AfkOrbTransparency = 0.5,
}

---------------------------------------------------------------------------------------------------------------------
-- Orb skins (keyed by shop item id). No skin's dominant colour is a single rarity colour.
---------------------------------------------------------------------------------------------------------------------
local function skin(t: OrbSkin): OrbSkin
	return t
end

Theme.OrbSkins = {
	orb_classic = skin({
		Shell = rgb(225, 242, 255), ShellTransparency = 0.55, Reflectance = 0.1,
		Sheen = C.White, SheenTransparency = 0.25,
		Light = rgb(255, 236, 200), LightBrightness = 1.2, LightRange = 12,
		Accent = "None", AccentColor = C.White,
		ParticleKind = "None", Particles = {}, ParticleRate = 0, ParticleLightEmission = 0,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_ivory = skin({ -- "Pearl Orb"
		Shell = rgb(250, 244, 228), ShellTransparency = 0.40, Reflectance = 0.3,
		Sheen = rgb(255, 170, 200), SheenTransparency = 0.2,
		Light = rgb(255, 225, 215), LightBrightness = 1.2, LightRange = 12,
		Accent = "None", AccentColor = rgb(255, 170, 200),
		ParticleKind = "None", Particles = {}, ParticleRate = 0, ParticleLightEmission = 0,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_swampglass = skin({
		Shell = rgb(40, 150, 140), ShellTransparency = 0.45, Reflectance = 0.1,
		Sheen = rgb(200, 255, 120), SheenTransparency = 0.25,
		Light = rgb(120, 255, 200), LightBrightness = 1.3, LightRange = 12,
		Accent = "None", AccentColor = rgb(200, 255, 120),
		ParticleKind = "Bubbles", Particles = { rgb(220, 255, 200), rgb(160, 255, 220) }, ParticleRate = 6, ParticleLightEmission = 0.6,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_lavalamp = skin({
		Shell = rgb(255, 80, 170), ShellTransparency = 0.40, Reflectance = 0.1,
		Sheen = rgb(255, 220, 240), SheenTransparency = 0.25,
		Light = rgb(255, 120, 200), LightBrightness = 1.4, LightRange = 12,
		Accent = "Blobs", AccentColor = rgb(60, 230, 255),
		ParticleKind = "None", Particles = {}, ParticleRate = 0, ParticleLightEmission = 0,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_firefly = skin({
		Shell = rgb(20, 46, 64), ShellTransparency = 0.38, Reflectance = 0.15,
		Sheen = rgb(180, 255, 220), SheenTransparency = 0.3,
		Light = rgb(220, 255, 140), LightBrightness = 1.4, LightRange = 12,
		Accent = "None", AccentColor = rgb(230, 255, 110),
		ParticleKind = "Fireflies", Particles = { rgb(230, 255, 110), rgb(255, 255, 200) }, ParticleRate = 10, ParticleLightEmission = 1,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_storm = skin({
		Shell = rgb(64, 74, 104), ShellTransparency = 0.40, Reflectance = 0.15,
		Sheen = rgb(180, 240, 255), SheenTransparency = 0.25,
		Light = rgb(170, 220, 255), LightBrightness = 1.3, LightRange = 12,
		Accent = "Bolt", AccentColor = rgb(190, 245, 255),
		ParticleKind = "Sparks", Particles = { rgb(255, 255, 255), rgb(150, 230, 255) }, ParticleRate = 8, ParticleLightEmission = 1,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_meteor = skin({
		Shell = rgb(70, 52, 48), ShellTransparency = 0.38, Reflectance = 0.05,
		Sheen = rgb(255, 200, 190), SheenTransparency = 0.3,
		Light = rgb(255, 90, 70), LightBrightness = 1.5, LightRange = 12,
		Accent = "Cracks", AccentColor = rgb(255, 50, 50),
		ParticleKind = "Flame", Particles = { rgb(255, 60, 40), rgb(255, 220, 180) }, ParticleRate = 12, ParticleLightEmission = 1,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_glacier = skin({ -- "Ice Age Orb"
		Shell = rgb(190, 250, 245), ShellTransparency = 0.40, Reflectance = 0.3,
		Sheen = C.White, SheenTransparency = 0.15,
		Light = rgb(200, 255, 250), LightBrightness = 1.3, LightRange = 12,
		Accent = "Crystals", AccentColor = rgb(225, 255, 255),
		ParticleKind = "Snow", Particles = { rgb(255, 255, 255) }, ParticleRate = 6, ParticleLightEmission = 0.5,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_aurora = skin({
		Shell = rgb(215, 240, 235), ShellTransparency = 0.50, Reflectance = 0.15,
		Sheen = rgb(255, 110, 200), SheenTransparency = 0.2,
		Light = rgb(80, 235, 255), LightBrightness = 1.4, LightRange = 12,
		Accent = "None", AccentColor = rgb(190, 255, 120),
		ParticleKind = "Aurora", Particles = { rgb(255, 110, 200), rgb(80, 235, 255), rgb(190, 255, 120) }, ParticleRate = 10, ParticleLightEmission = 1,
		HueCycle = 6, HueSaturation = 0.55, LightPulse = 0, -- sheens and light cycle; the shell stays pale
	}),
	orb_magmaheart = skin({ -- prestige
		Shell = rgb(30, 22, 24), ShellTransparency = 0.40, Reflectance = 0.2,
		Sheen = rgb(255, 120, 120), SheenTransparency = 0.2,
		Light = rgb(255, 60, 60), LightBrightness = 2, LightRange = 14,
		Accent = "Spots", AccentColor = rgb(255, 40, 60),
		ParticleKind = "Embers", Particles = { rgb(255, 80, 80), rgb(255, 240, 220) }, ParticleRate = 14, ParticleLightEmission = 1,
		HueCycle = 0, HueSaturation = 0, LightPulse = 1.4,
	}),
	orb_nightglass = skin({ -- prestige
		Shell = rgb(18, 24, 52), ShellTransparency = 0.40, Reflectance = 0.25,
		Sheen = rgb(160, 230, 255), SheenTransparency = 0.2,
		Light = rgb(150, 200, 255), LightBrightness = 1.4, LightRange = 12,
		Accent = "Rim", AccentColor = rgb(200, 240, 255), -- a ForceField-material rim Ball
		ParticleKind = "Stars", Particles = { rgb(255, 255, 255), rgb(120, 220, 255) }, ParticleRate = 14, ParticleLightEmission = 1,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_fern = skin({ -- Index 5
		Shell = rgb(44, 120, 96), ShellTransparency = 0.45, Reflectance = 0.1,
		Sheen = rgb(255, 150, 200), SheenTransparency = 0.2,
		Light = rgb(170, 255, 200), LightBrightness = 1.3, LightRange = 12,
		Accent = "None", AccentColor = rgb(150, 230, 110),
		ParticleKind = "Leaves", Particles = { rgb(150, 230, 110), rgb(255, 150, 200) }, ParticleRate = 6, ParticleLightEmission = 0.4,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_wisp = skin({ -- Index 10
		Shell = rgb(240, 248, 255), ShellTransparency = 0.55, Reflectance = 0.1,
		Sheen = rgb(200, 240, 255), SheenTransparency = 0.2,
		Light = rgb(210, 235, 255), LightBrightness = 1.3, LightRange = 12,
		Accent = "None", AccentColor = rgb(255, 190, 240),
		ParticleKind = "Wisps", Particles = { rgb(180, 240, 255), rgb(255, 190, 240) }, ParticleRate = 8, ParticleLightEmission = 0.9,
		HueCycle = 0, HueSaturation = 0, LightPulse = 0,
	}),
	orb_spectral = skin({ -- Index 14: the shell itself cycles the rainbow
		Shell = rgb(255, 140, 140), ShellTransparency = 0.45, Reflectance = 0.2,
		Sheen = C.White, SheenTransparency = 0.15,
		Light = rgb(255, 200, 200), LightBrightness = 1.5, LightRange = 12,
		Accent = "None", AccentColor = C.White,
		ParticleKind = "Rainbow",
		Particles = { rgb(255, 110, 110), rgb(255, 230, 110), rgb(110, 255, 160), rgb(110, 200, 255), rgb(220, 120, 255) },
		ParticleRate = 10, ParticleLightEmission = 1,
		HueCycle = 4, HueSaturation = 0.45, LightPulse = 0,
	}),
} :: { [string]: OrbSkin }

---------------------------------------------------------------------------------------------------------------------
-- Trails (keyed by trail id). Continuous ribbons at orb-centre height: never floor marks, never footprint-like.
---------------------------------------------------------------------------------------------------------------------
local function trail(t: TrailLook): TrailLook
	return t
end

Theme.Trails = {
	trail_none = trail({
		Colors = {}, Transparency0 = 1, Transparency1 = 1, Lifetime = 0, Width0 = 0, Width1 = 0,
		LightEmission = 0, FaceCamera = true, MinLength = 0.2, Sparkles = {}, SparkleRate = 0,
	}),
	trail_mist = trail({
		Colors = { rgb(235, 250, 255), rgb(170, 230, 240) }, Transparency0 = 0.35, Transparency1 = 1, Lifetime = 0.5,
		Width0 = 1.0, Width1 = 0.3, LightEmission = 0.2, FaceCamera = true, MinLength = 0.2, Sparkles = {}, SparkleRate = 0,
	}),
	trail_spark = trail({
		Colors = { C.White, rgb(255, 110, 200), rgb(80, 235, 255) }, Transparency0 = 0.1, Transparency1 = 1, Lifetime = 0.3,
		Width0 = 0.6, Width1 = 0.1, LightEmission = 1, FaceCamera = true, MinLength = 0.2,
		Sparkles = { rgb(255, 240, 250) }, SparkleRate = 25,
	}),
	trail_smoke = trail({ -- "Volcano Trail"
		Colors = { rgb(255, 70, 60), rgb(70, 60, 60), rgb(40, 36, 36) }, Transparency0 = 0.2, Transparency1 = 1, Lifetime = 0.9,
		Width0 = 0.8, Width1 = 1.4, LightEmission = 0.1, FaceCamera = true, MinLength = 0.2, Sparkles = {}, SparkleRate = 0,
	}),
	trail_starfall = trail({
		Colors = { C.White, rgb(120, 220, 255), rgb(255, 130, 210) }, Transparency0 = 0, Transparency1 = 1, Lifetime = 0.7,
		Width0 = 0.8, Width1 = 0.1, LightEmission = 1, FaceCamera = true, MinLength = 0.2,
		Sparkles = { C.White }, SparkleRate = 20,
	}),
	trail_comet = trail({ -- prestige "Great Comet Trail"
		Colors = { C.White, rgb(140, 240, 255), rgb(255, 80, 180) }, Transparency0 = 0, Transparency1 = 1, Lifetime = 1.4,
		Width0 = 1.3, Width1 = 0, LightEmission = 1, FaceCamera = true, MinLength = 0.2,
		Sparkles = { C.White, rgb(140, 240, 255) }, SparkleRate = 30,
	}),
} :: { [string]: TrailLook }

-- Trail attachments sit at +/- this fraction of the orb radius above and below the glass centre.
Theme.TrailAttachmentOffset = 0.6

---------------------------------------------------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------------------------------------------------
local uiColors = {
	Text = rgb(244, 240, 226),
	TextDim = rgb(170, 186, 176),
	Panel = rgb(20, 28, 24),
	PanelLight = rgb(36, 48, 42),
	PanelStroke = P.Bone,
	TextStroke = rgb(8, 12, 10),
	Accent = P.Glow,
	AccentText = rgb(16, 26, 12),
	Secondary = P.Bone,
	SecondaryText = rgb(24, 30, 26),
	Danger = rgb(255, 80, 80),
	Social = rgb(255, 120, 190),
	SocialText = rgb(255, 255, 255),
	Fossil = rgb(240, 228, 196),
	Lantern = rgb(200, 235, 255),
	Gold = C.Gold,
	Silver = C.Silver,
	Bronze = C.Bronze,
	Crown = C.Crown,
	Pip = P.Moonlight, -- balls-left pip, live
	PipSpent = rgb(36, 48, 42),
	StickBase = P.Moonlight,
	Ink = rgb(20, 0, 35),
}

Theme.UI = {
	Font = Enum.Font.FredokaOne, -- display, numbers, buttons
	FontBody = Enum.Font.GothamBold, -- small body text only
	Colors = uiColors,
	PanelTransparency = 0.12,
	PanelStrokeTransparency = 0.55,
	PhaseColors = {
		Calm = rgb(150, 200, 170),
		Surge = P.Glow,
		Rising = rgb(255, 140, 110),
		Rampage = rgb(255, 70, 70),
		Podium = C.Gold,
	},
	Radius = { Panel = 16, Card = 12, Button = 14 }, -- round buttons and pills use UICorner scale 0.5
	Stroke = { Button = 3, Panel = 2, Text = 2, TextBig = 3, Flip = 4 },
	Padding = { Panel = 12, Row = 8, Screen = 16 },
	TextSize = {
		Small = 14,
		Body = 18,
		Row = 24,
		Title = 32,
		Banner = 44,
		ServerBanner = 30,
		ScoreMin = 30,
		ScoreMax = 54,
		ScoreOfHeight = 0.09,
		NameplateSmall = 22,
		NameplateMedium = 40,
		NameplateSlam = 64,
		NameplateName = 36,
		HubScore = 64,
		NameTag = 20,
		FlaskTag = 20, -- the GROW/SHRINK BillboardGui label (drawn by Hunt/Flasks)
	},
	Sizes = {
		MinTouch = 48, -- every button
		FlipOfHeight = 0.36, -- FLIP diameter = 36% of screen height ...
		FlipMin = 140, -- ... clamped 140-200 px
		FlipMax = 200,
		FlipMargin = 20,
		Lantern = 84,
		StickBase = 120,
		StickKnob = 52,
		StickBaseTransparency = 0.7,
		StickKnobTransparency = 0.3,
		BallPip = 18,
		CycleBarHeight = 20,
		CycleBarWidthScale = 0.36,
		CycleBarMaxWidth = 420,
		SlideIn = Vector2.new(280, 56),
		SlideInBar = 6,
		SlideInTime = 3,
		Banner = 76,
		ServerBanner = 56,
		ServerBannerTime = 4,
		NameplateRibbon = Vector2.new(420, 70),
		CenterCard = Vector2.new(360, 300),
		HubWidthScale = 0.42,
		HubButton = 64,
		PlayAgain = 76,
		Invite = 56,
		NextGoalBar = 12,
		ChallengeBar = 10,
		IndexCardAspect = 1 / 1.25,
		MedalPip = 14,
		CrownArrow = 56,
	},
	Motion = {
		PressScale = 0.92,
		PopScale = 1.06,
		SlamFrom = 2.2,
		SlamTime = 0.12,
		SlamRotation = -6,
		SlamHold = 0.4, -- then it shrinks to the top centre (never covers the ball > 0.4 s)
		CountUpLine = 0.25,
		GlowPulse = 1.0, -- seconds per new-button stroke pulse (3 <-> 6 px)
	},
	HudKit = {
		font = Enum.Font.FredokaOne,
		text = uiColors.Text,
		panel = uiColors.Panel,
		accent = uiColors.Accent,
		radius = 16,
		stroke = uiColors.TextStroke,
		panelTransparency = 0.12,
	},
}

return Theme
