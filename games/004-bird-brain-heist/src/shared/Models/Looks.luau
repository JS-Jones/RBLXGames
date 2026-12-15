--!strict
--[[
	Models/Looks: the look data of every cosmetic (owner: world-builder; design/cosmetics.md rev 1 is the truth).
	Keys = the shop item ids (Config.Shop / Content.Items). Pure data, no instances.

	Looks.Order[kind]: { string }    display order per kind ("bird" | "hat" | "trail" | "poof" | "turret" | "shell")
	Looks.Birds[key]  = { tex: "Classic" | "Plain", body, head, wings, tail: Color3, material: Enum.Material?,
	                      reflectance: number? }   (feature parts: Models/Birds)
	Looks.Turrets[key] = { tint: Color3, material: Enum.Material?, reflectance: number?, radar: Color3?,
	                       sparkle: Color3? }      (mesh texture variants: MeshIds.Turrets[key])
	Looks.Trails[key]  = { colors: { Color3 }, hard: boolean?, lifetime, width, light, transparency: number?,
	                       sparkle: Color3? }
	Looks.Poofs[key]   = { colors: { Color3 }, shape: "chip" | "ball" | "coin" | "duck" | "feather" | "spark",
	                       count: number }
	Looks.Shells[key]  = { color: Color3 }       (the splat colour; bodies: Models/Shells)
	Looks.rarityColor(rarity: string | number): Color3
]]

local Theme = require(script.Parent.Parent.Theme)

local rgb = Color3.fromRGB
local C = Theme.Colors
local WHITE = rgb(255, 255, 255)

local Looks = {}

Looks.Order = {
	bird = { "CityPigeon", "Dove", "Sparrow", "Seagull", "Duck", "Crow", "Parrot", "Owl", "Flamingo", "Toucan", "GoldenPigeon", "Phoenix", "RoboPigeon", "Peacock" },
	hat = { "MindHelmet", "PilotCap", "PartyHat", "ChefHat", "CowboyHat", "ArmyBeret", "TopHat", "VikingHelmet", "RoyalCrown", "VipBeret" },
	trail = { "FeatherStreak", "JetStream", "Bubbles", "CandyStripe", "Lightning", "Rainbow", "GoldenComet" },
	poof = { "FeatherPoof", "Confetti", "PopcornPoof", "Fireworks", "RubberDucks", "GoldCoins" },
	turret = { "Sentry", "DesertCamo", "JungleCamo", "ToySoldier", "RoboSentry", "DiscoDome", "GoldSentry", "ChromeSentry" },
	shell = { "PaintShell", "WaterBalloon", "Tomato", "PopcornBall", "Gumball", "CreamPie", "RubberChicken", "GlitterBomb" },
}

-- the palette from cosmetics.md (named once here)
local K = {
	DoveWhite = rgb(246, 246, 240),
	SparrowBrown = rgb(158, 110, 70),
	SparrowCap = rgb(116, 82, 56),
	GullWhite = rgb(244, 246, 248),
	GullGrey = rgb(172, 182, 196),
	GullBill = rgb(255, 206, 60),
	DuckBrown = rgb(176, 160, 144),
	DuckGreen = rgb(40, 128, 76),
	DuckBill = rgb(255, 170, 40),
	CrowInk = rgb(44, 46, 64),
	CrowSheen = rgb(64, 62, 96),
	ParrotGreen = rgb(34, 168, 96),
	ParrotYellow = rgb(255, 220, 70),
	ParrotBlue = rgb(50, 110, 230),
	OwlBrown = rgb(150, 110, 70),
	OwlTan = rgb(176, 132, 86),
	OwlDark = rgb(128, 92, 58),
	OwlFace = rgb(236, 214, 170),
	FlamingoPink = rgb(255, 140, 180),
	ToucanInk = rgb(40, 42, 52),
	ToucanOrange = rgb(255, 150, 30),
	ToucanStripe = rgb(255, 214, 60),
	PhoenixOrange = rgb(255, 128, 30),
	PhoenixYellow = rgb(255, 196, 60),
	PhoenixWing = rgb(255, 150, 40),
	PhoenixRed = rgb(230, 80, 40),
	PhoenixFlame = rgb(255, 220, 90),
	RoboGrey = rgb(150, 160, 176),
	RoboMint = rgb(120, 255, 170),
	PeacockBlue = rgb(30, 96, 210),
	PeacockTeal = rgb(40, 140, 120),
	PeacockGreen = rgb(60, 150, 90),
	Bronze = rgb(200, 150, 60),
	Leather = rgb(122, 82, 52),
	GoggleAmber = rgb(255, 190, 90),
	PartyPink = rgb(255, 96, 170),
	PartyYellow = rgb(255, 220, 80),
	CowboyTan = rgb(196, 140, 80),
	BeretGreen = rgb(70, 96, 50),
	TopBand = rgb(110, 60, 160),
	HornCream = rgb(240, 230, 200),
	JewelPurple = rgb(150, 90, 255),
	JewelGreen = rgb(50, 200, 120),
	JewelBlue = rgb(70, 140, 255),
	BalloonBlue = rgb(120, 190, 255),
	TomatoRed = rgb(235, 70, 50),
	Stem = rgb(60, 150, 60),
	PopcornCream = rgb(255, 246, 220),
	Butter = rgb(255, 214, 90),
	PieCrust = rgb(214, 160, 96),
	Cherry = rgb(200, 40, 70),
	ChickenYellow = rgb(255, 224, 80),
	Comb = rgb(255, 90, 90),
	ChickBeak = rgb(255, 160, 40),
	DuckYellow = rgb(255, 220, 60),
	Pastels = { rgb(255, 120, 180), rgb(100, 170, 255), rgb(120, 220, 120), rgb(255, 220, 80), rgb(170, 120, 255) },
	Party = { rgb(255, 96, 170), rgb(255, 220, 80), rgb(110, 220, 110), rgb(80, 170, 255), rgb(200, 110, 255), rgb(255, 255, 255) },
}
Looks.Palette = K

local function bird(tex: string, body: Color3, head: Color3?, wings: Color3?, tail: Color3?, extra: { [string]: any }?)
	local t: { [string]: any } = { tex = tex, body = body, head = head or body, wings = wings or body, tail = tail or body }
	for k, v in extra or {} do
		t[k] = v
	end
	return t
end

Looks.Birds = {
	CityPigeon = bird("Classic", C.PigeonSlate),
	Dove = bird("Plain", K.DoveWhite),
	Sparrow = bird("Plain", K.SparrowBrown, K.SparrowCap, rgb(132, 92, 60), K.SparrowCap),
	Seagull = bird("Plain", K.GullWhite, K.GullWhite, K.GullGrey, K.GullWhite),
	Duck = bird("Plain", K.DuckBrown, K.DuckGreen, rgb(140, 120, 100), rgb(50, 52, 60)),
	Crow = bird("Plain", K.CrowInk, K.CrowInk, K.CrowSheen, K.CrowInk),
	Parrot = bird("Plain", K.ParrotGreen, K.ParrotYellow, K.ParrotBlue, K.ParrotBlue),
	Owl = bird("Plain", K.OwlBrown, K.OwlTan, K.OwlDark, K.OwlDark),
	Flamingo = bird("Plain", K.FlamingoPink),
	Toucan = bird("Plain", K.ToucanInk),
	GoldenPigeon = bird("Classic", C.LoafGold, nil, nil, nil, { material = Enum.Material.Metal, reflectance = 0.15, sparkle = C.LoafGold }),
	Phoenix = bird("Plain", K.PhoenixOrange, K.PhoenixYellow, K.PhoenixWing, K.PhoenixRed),
	RoboPigeon = bird("Plain", C.Chrome, K.RoboGrey, C.Chrome, K.RoboGrey, { material = Enum.Material.Metal, reflectance = 0.2 }),
	Peacock = bird("Plain", K.PeacockBlue, K.PeacockBlue, K.PeacockTeal, K.PeacockGreen),
}

Looks.Turrets = {
	Sentry = { tint = C.ArmyOlive },
	DesertCamo = { tint = rgb(214, 186, 132) },
	JungleCamo = { tint = rgb(52, 104, 56) },
	ToySoldier = { tint = rgb(84, 172, 70) },
	RoboSentry = { tint = rgb(236, 240, 246), radar = K.RoboMint },
	DiscoDome = { tint = rgb(200, 204, 224), material = Enum.Material.Foil, reflectance = 0.25, sparkle = rgb(255, 255, 255) },
	GoldSentry = { tint = C.LoafGold, material = Enum.Material.Metal, reflectance = 0.1, sparkle = C.LoafGold },
	ChromeSentry = { tint = C.Chrome, material = Enum.Material.Metal, reflectance = 0.35 },
}

Looks.Trails = {
	FeatherStreak = { colors = { C.KeyCyan, WHITE }, lifetime = 0.35, width = 0.8, light = 0.6 },
	JetStream = { colors = { WHITE, C.Smoke }, lifetime = 0.6, width = 1.0, light = 0, transparency = 0.1 },
	Bubbles = { colors = { rgb(160, 230, 255), WHITE }, lifetime = 0.35, width = 0.6, light = 0.3 },
	CandyStripe = { colors = { rgb(255, 120, 180), WHITE, rgb(255, 120, 180), WHITE }, hard = true, lifetime = 0.45, width = 0.9, light = 0.3 },
	Lightning = { colors = { rgb(255, 250, 160), rgb(140, 200, 255) }, lifetime = 0.25, width = 0.6, light = 1 },
	Rainbow = {
		colors = { rgb(255, 96, 96), rgb(255, 170, 60), rgb(255, 230, 80), rgb(110, 220, 110), rgb(80, 170, 255), rgb(120, 110, 255), rgb(200, 110, 255) },
		lifetime = 0.5,
		width = 1.0,
		light = 0.5,
	},
	GoldenComet = { colors = { C.LoafGold, WHITE }, lifetime = 0.55, width = 1.4, light = 0.8, sparkle = C.LoafGold },
}

Looks.Poofs = {
	FeatherPoof = { colors = { C.PigeonSlate, WHITE }, shape = "feather", count = 12 },
	Confetti = { colors = K.Party, shape = "chip", count = 16 },
	PopcornPoof = { colors = { K.PopcornCream, K.PopcornCream, K.PopcornCream, K.Butter }, shape = "ball", count = 14 },
	Fireworks = { colors = { rgb(255, 110, 200), rgb(120, 220, 255), rgb(255, 230, 120) }, shape = "spark", count = 12 },
	RubberDucks = { colors = { K.DuckYellow }, shape = "duck", count = 5 },
	GoldCoins = { colors = { C.LoafGold }, shape = "coin", count = 14 },
}

Looks.Shells = {
	PaintShell = { color = C.SplatWhite },
	WaterBalloon = { color = K.BalloonBlue },
	Tomato = { color = K.TomatoRed },
	PopcornBall = { color = K.PopcornCream },
	Gumball = { color = K.Pastels[1] },
	CreamPie = { color = WHITE },
	RubberChicken = { color = K.ChickenYellow },
	GlitterBomb = { color = rgb(255, 140, 200) },
}

local RARITY = { "Common", "Rare", "Epic", "Legendary" }
function Looks.rarityColor(r: string | number): Color3
	local name = if type(r) == "number" then RARITY[math.clamp(math.floor(r), 1, 4)] else r
	return (Theme.Rarity :: { [string]: Color3 })[name] or C.Frost
end

return Looks
