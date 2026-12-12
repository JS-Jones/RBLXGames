--!strict
--[[
	Config: every tunable number for Knock Out the Vacuum (GDD v2 rev 5 §5-§11 mirrored 1:1; contract v2).
	Owner: gameplay-engineer. QA tunes here only. Areas, poses and hit boxes are pivot-local: the pivot is the floor
	point under the boss's body centre, facing -Z (style.md "Scale and frame").
]]
local Config = {}

Config.StoreName = "KnockOutVacuum_v2"
Config.TopStore = "KOV_TopDmg_v1"
Config.ReceiptStore = "KOV_Receipts_v1"
Config.M1 = true

-- One round = one Fight (GDD §2)
Config.Rounds = {
	lobby = 12, -- the break, includes the countdown
	countdown = 5,
	roundTime = 240, -- the 4:00 fight clock
	results = 8,
	minPlayers = 1,
	entry = "auto",
	earlyEnd = "none",
	lateJoin = true,
	lateJoinUntil = 240,
}
Config.Currency = { name = "Cash", perPoint = 0, minimum = 0, winBonus = 0, maxPerRound = 0 }
Config.WalkSpeed = 16

-- Boss HP (GDD §5 rev 2)
Config.HP = {
	Base = 520, -- tuned 4A (owner: HARD): solo Pop Pistol shooter bot KOs in ~160-196 s (mean ~181)
	Exponent = 0.75,
	Min = 2000,
	Crowd = { 0.7, 0.8, 0.8, 0.8, 0.95, 0.95, 1.0, 1.0 }, -- by fighting players 1..8 (3-4: 0.9 -> 0.8 in 4A: 4p KO ~3:10)
	FreezeBelow = 0.10, -- no rescale below 10 % HP
	OneMoreHit = 0.05,
	CountGrace = 15, -- s: a player counts for HP before leaving the Corner for this long after the start / their join
}

-- Boss brain (GDD §5.1, §9)
Config.Boss = {
	Crawl = 12, -- studs/s
	Turn = 90, -- deg/s while roaming
	TrackTurn = 60, -- deg/s while a tell tracks
	RoamMax = 3, -- s in ROAM before he picks an attack anyway
	Recover = 0.6,
	Combo = 3,
	Gassed = 3.5,
	OneShotGap = 2.0, -- s between one-shot impacts (fairness 4)
	AggroEvery = 0.5,
	AggroWindow = 8,
	AggroSwitch = 3,
	FrontZ = -15.5, -- the front point F (floor-head line)
	HalfLength = 13, -- RingBounds shrink
	IdleRadius = 6, -- he shadow-boxes within this of the centre
	FlexTime = 2.0,
	HistoryTime = 0.6, -- rewind buffer (s)
	PivotEvery = 0.05, -- Pivot / PivotT attributes at 20 Hz
	KoFlop = 0.4,
}

-- Attacks (GDD §5.2). tell = s; areas are pivot-local around TellCF.
Config.Attacks = {
	Haymaker = { tell = 1.3, track = 0.6, oneShot = true },
	Suction = { tell = 0.8, pull = 2.5, pullSpeed = 11, bagDist = 5, oneShot = false },
	Slam = { tell = 1.0, oneShot = true, ring = { r0 = 12, r1 = 60, speed = 30, thick = 3, height = 2 }, ragdoll = 2.0, knock = 25 },
}
Config.Areas = {
	Haymaker = { kind = "wedge", z = -15.5, deg = 90, r = 16 },
	Slam = { kind = "disc", z = -20.5, r = 12 },
	Suction = { kind = "trapezoid", z = -15.5, len = 40, w0 = 13, w1 = 30 },
}
Config.FloorHeadPoint = Vector3.new(0, 1, -15.5)
Config.Pick = {
	HaymakerRange = 16, -- target within 16 of F and inside the wedge angle
	SuctionRange = 40,
	SuctionAim = 20, -- deg off the facing to start Suction
	CrowdCount = 3,
	CrowdRange = 20,
	BehindDeg = 100,
	KiteRange = 40, -- target > 40 after RoamMax -> Canvas Slam (anti-kite, rev 5)
}

-- Fairness (GDD §5.3)
Config.Fair = {
	Grace = 0.1, -- inside at impact AND at impact - 0.1
	Immune = 1.0, -- after getting up
	Protection = 3,
	GroundedLift = 2.0, -- shockwave: rootY - standY < 2.0 = grounded
	ShockBefore = 0.1, -- judge window [Tr - 0.1, Tr + 0.2]
	ShockAfter = 0.2,
}

-- Rookie window (GDD rev 5 §5.1, §13): first 60 s of a first session
Config.Grace = {
	mode = "rookie",
	secs = 60,
	startDelay = 5, -- he starts targeting a rookie ~5 s after they join
	tellMult = 1.3, -- tells aimed at a rookie target are +30 % longer
	oneShotRagdoll = 1.5, -- a one-shot on a rookie ragdolls 1.5 s instead of KO'ing
}

-- Players (GDD §6, §9)
Config.Respawn = { 4, 5, 5, 6 } -- by fighting players: 1, 2-3, 4+ (index min(n, 4); 2 and 3 share 5)
Config.Afk = { notFighting = 45, toCorner = 120, moveEps = 1.0 }
Config.HistoryTime = 0.8

-- Damage = Cash (GDD §7)
Config.Cash = { FlushEvery = 0.25, PoolFrac = 0.25, MvpBonus = 0.25, FinalBlowBonus = 0.5, KoMinShare = 0.01 }

-- Hit boxes (GDD §5, style.md "Nodes"): node = the BossRig node it rides on; cf = crawl-pose centre (pivot-local).
-- mult kinds: "body" | "tooth" | "vent" | "floorHead" | "glove"
Config.BoxNames = {
	"Head", "Torso", "Legs", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "VacBody", "Bin", "Wand",
	"Tooth", "Vent", "FloorHead", "GloveL", "GloveR",
}
Config.BossBoxes = {
	{ name = "Tooth", node = "Head", kind = "tooth", shape = "ball", pos = Vector3.new(-0.27, 13.42, -15.05), size = Vector3.new(1.4, 1.4, 1.4) },
	{ name = "Vent", node = "VacBody", kind = "vent", shape = "box", pos = Vector3.new(0, 12.4, 7.35), size = Vector3.new(5.4, 5.4, 1.0) },
	{ name = "FloorHead", node = "Wand", kind = "floorHead", shape = "box", pos = Vector3.new(0, 1.35, -13.4), size = Vector3.new(13, 2.5, 3.6) },
	{ name = "GloveL", node = "ForearmL", kind = "glove", shape = "box", pos = Vector3.new(-4.7, 2.6, -12.6), size = Vector3.new(3, 2.5, 3.5), gloves = true },
	{ name = "GloveR", node = "ForearmR", kind = "glove", shape = "box", pos = Vector3.new(4.7, 2.6, -12.6), size = Vector3.new(3, 2.5, 3.5), gloves = true },
	{ name = "Head", node = "Head", kind = "body", shape = "ball", pos = Vector3.new(0, 15, -12.5), size = Vector3.new(4.4, 5.2, 5.0) },
	{ name = "Torso", node = "Torso", kind = "body", shape = "box", pos = Vector3.new(0, 10.6, -8.5), size = Vector3.new(10, 7.2, 7) },
	{ name = "Legs", node = "Legs", kind = "body", shape = "box", pos = Vector3.new(0, 6.95, 5.75), size = Vector3.new(12.6, 10.9, 7.5) },
	{ name = "UpperArmL", node = "UpperArmL", kind = "body", shape = "box", pos = Vector3.new(-5.1, 9.6, -10), size = Vector3.new(3, 5.5, 3) },
	{ name = "UpperArmR", node = "UpperArmR", kind = "body", shape = "box", pos = Vector3.new(5.1, 9.6, -10), size = Vector3.new(3, 5.5, 3) },
	{ name = "ForearmL", node = "ForearmL", kind = "body", shape = "box", pos = Vector3.new(-4.8, 4.4, -11.5), size = Vector3.new(2.6, 6.4, 3) },
	{ name = "ForearmR", node = "ForearmR", kind = "body", shape = "box", pos = Vector3.new(4.8, 4.4, -11.5), size = Vector3.new(2.6, 6.4, 3) },
	{ name = "VacBody", node = "VacBody", kind = "body", shape = "box", pos = Vector3.new(0, 13.6, 0.4), size = Vector3.new(7.7, 7.6, 12.8) },
	{ name = "Bin", node = "Bin", kind = "body", shape = "box", pos = Vector3.new(0, 8.8, -3.65), size = Vector3.new(7.4, 7.0, 7.4) },
	{ name = "Wand", node = "Wand", kind = "body", shape = "box", pos = Vector3.new(0, 7.5, -13.2), size = Vector3.new(2, 9, 2) },
}
Config.Mult = {
	body = 1, bodyGassed = 1.5, weak = 2, weakGassed = 3, floorHead = 2, glove = 0.5, guard = 0.25,
}

-- Shots (contract §5.4, advisor #2)
Config.Shots = {
	ViewDelay = 0.1, -- clients render the boss at serverNow - 0.1 and send that time
	Past = 0.4, -- t window [now - 0.4, now + 0.05]
	Future = 0.05,
	OriginMax = 8, -- flat studs from the actor's buffered pos
	OriginUp = 12,
	Range = 160,
	AngleMax = 6, -- deg between dir and (pos - origin)
	Inflate = 1.0,
	ToothInflate = 0.5,
	RateSlack = 1.15,
	CapSlack = 1.1,
	CapMult = 3,
	FlurrySpin = 0.65,
	Assist = 5, -- client aim assist (deg), weak spots first
	AssistWeak = 1.5,
}

-- The gun ladder (GDD §8). key = Content.Guns key and the Tool / asset name.
Config.Guns = {
	{ key = "PopPistol", damage = 10, rate = 2.5, spread = 1.0, price = 0 },
	{ key = "JabRevolver", damage = 30, rate = 1.5, spread = 0.5, price = 2000 },
	{ key = "ComboSmg", damage = 8, rate = 10, spread = 3.0, price = 7500 },
	{ key = "KnockdownPump", damage = 8, rate = 0.9, spread = 7, price = 22500, pellets = 20, falloff = { full = 30, half = 60 } },
	{ key = "SouthpawRifle", damage = 37, rate = 7, spread = 1.5, price = 65000 },
	{ key = "StraightRight", damage = 470, rate = 1, spread = 0, price = 165000, crit = 2.5 },
	{ key = "BellRinger", damage = 85, rate = 10, spread = 6, price = 450000, arcEvery = 5 },
	{ key = "UppercutLauncher", damage = 1000, rate = 1.5, spread = 0, price = 1100000, projectile = 120, splash = 6 },
	{ key = "Flurry", damage = 135, rate = 20, spread = 4, price = 2700000, spinUp = 0.8, walkMult = 0.8 },
	{ key = "TitleBeltCannon", damage = 500, rate = 10, spread = 0, price = 7500000 },
}
Config.M1Guns = 3 -- tiers buyable in M1
Config.GunGrip = CFrame.new(0, -0.15, 0.2)
Config.EarnPerDpsMinute = 40 -- E = 40 x bestDPS per minute

-- Remotes (contract §4)
Config.Remotes = {
	Shot = { perSec = 24, burst = 30 },
	FireState = { perSec = 6, burst = 10 },
	GunBuy = { perSec = 2, burst = 4 },
	GunEquip = { perSec = 2, burst = 4 },
	RingUse = { perSec = 1, burst = 2 },
}

-- Robux (M2; ids 0 until scripts/create_products.py runs with the owner's go-ahead)
Config.Robux = {
	products = {
		PocketCash = { id = 0, robux = 29, name = "Pocket of Cash", minutes = 8, min = 1500 },
		BagCash = { id = 0, robux = 99, name = "Bag of Cash", minutes = 30, min = 6000 },
		BinCash = { id = 0, robux = 249, name = "Bin of Cash", minutes = 90, min = 18000 },
		CashVault = { id = 0, robux = 599, name = "Cash Vault", minutes = 200, min = 50000 },
		RingBell = { id = 0, robux = 99, name = "Ring the Bell" },
		BackInRing = { id = 0, robux = 19, name = "Back in the Ring" },
		RookieBundle = { id = 0, robux = 79, name = "Rookie Bundle", amount = 15000, mult = false },
	},
	passes = {
		Vip = { id = 0, robux = 199, name = "VIP", mult = 1.5, items = { "skin_gold_plated" } },
		DoubleCash = { id = 0, robux = 349, name = "2x Cash", mult = 2 },
	},
	ledger = 100,
	passRetry = 60,
	quoteTtl = 300,
}

return Config
