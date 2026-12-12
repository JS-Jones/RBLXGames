--!strict
--[[
	Config: every tunable number for Escape the Vacuum Champ (GDD §15, mirrored 1:1; contract §1).
	Owner: gameplay-engineer. QA tunes here only. M1 values are marked; M2 flips them (Gloves.Active, KnockdownsToWin,
	ShrinkBells, Moves).
]]
local Config = {}

Config.StoreName = "VacuumChamp_v1"
Config.TopStore = "VacuumChamp_Top_v1"
Config.ReceiptStore = "VacuumChamp_Receipts_v1"
Config.M1 = true

Config.Rounds = {
	lobby = 20,
	countdown = 5,
	roundTime = 180,
	results = 12,
	minPlayers = 1,
	entry = "auto",
	earlyEnd = "allOut",
	lateJoin = true,
	lateJoinUntil = 120,
}

Config.Lives = { perRound = 2, loseOnDeath = false }

Config.Currency = { name = "Popcorn", perPoint = 0.5, minimum = 0, winBonus = 0, maxPerRound = 400 }

Config.Payout = {
	Minimum = 15, -- topped up only when the round score >= MinScore (anti-AFK)
	MinScore = 10,
	VipAdd = 0.5, -- additive multipliers (GDD 12.1): VIP x1.5, Double x2, both x2.5
	DoubleAdd = 1.0,
	StarterBoost = 2, -- Offers starter boost (x2 while it runs)
}

-- Bells and sizes (GDD 10)
Config.Bells = { Length = 60, Count = 3 }
Config.ShrinkBells = { [2] = true } -- M1: Bell 2 only. M2: { [2] = true, [3] = true }
Config.SizeOrder = { "Normal", "Small", "Tiny" }
Config.SizeScale = { Normal = 1.0, Small = 0.6, Tiny = 0.35 }
Config.Heights = { Normal = 5, Small = 3, Tiny = 1.75, Bin = 1.5 } -- target body heights (studs)
Config.JumpBySize = { Normal = 50, Small = 38, Tiny = 28 }
Config.ShrinkTime = 1.0
Config.ShrinkSteps = 10
Config.WalkSpeed = 16

-- K.O. Nozzle (GDD 5)
Config.Nozzle = {
	Scale = 0.5, -- Theme.Nozzle.BuildScale
	Patrol = { 11, 12, 13 }, -- per bell
	Hunt = { 15, 17, 19 },
	TurnRate = 240, -- deg/s
	WindupTurn = 90,
	SightRange = 60,
	RepickEvery = 8,
	RepickCloser = 10,
	LostAfter = 6,
	Combo = { 2, 3, 3 },
	Gassed = { 3.0, 3.0, 2.5 },
	HuntAfterGassed = 2,
	BellFlex = 3,
	Knockdown = 5,
	RageMult = 1.1,
	RageTime = 8,
	BinSlowPer = 0.05,
	BinFullAt = 4,
	BinFullMult = 0.75,
	SteerPer = 20, -- deg/s per binned player
	SteerCap = 40,
	TurnToBack = 10, -- he turns to face anyone this close behind him (unless GASSED/WINDUP/ATTACK)
	PileEat = 6,
	-- stuck rules (adv. 4)
	StuckDist = 2,
	StuckTime = 3,
	StuckMinGoal = 4,
	HopTime = 1.0,
	HopHeight = 6,
	HopsMax = 3,
	HopsWindow = 15,
	ProwlMax = 6,
	-- steering casts (adv. 5)
	CastRadius = 4.5,
	CastHeight = 4.6,
	CastForward = 1.25,
	LookAhead = 4,
	ReachNode = 14, -- a target is reachable if a node within this has a clear cast to it
	NodeArrive = 4,
	-- state failsafes
	MaxWindup = 1.2,
	MaxAttack = 2.5,
	MaxSniff = 4,
	MaxHop = 1.2,
	-- moves per bell (M1: the Bell 1 set all round)
	Moves = { { "Jab", "Haymaker", "Suction" }, { "Jab", "Haymaker", "Suction" }, { "Jab", "Haymaker", "Suction" } },
	PunchTime = 0.4, -- the ATTACK state after a punch lands or whiffs
}

-- Attacks (GDD 5.2, 15). Reach is measured from the gloves (Rules.nozzleGeometry().gloves); suction from the floor head.
Config.Attacks = {
	Jab = { tell = 0.5, reach = 9, cone = 60, ragdoll = 1.0, knock = 20 },
	Haymaker = { tell = 0.9, reach = 12, cone = 90, ragdoll = 1.5, knock = 40 },
	Suction = { tell = 0.6, cone = 50, duration = 2.0 },
}
Config.SuctionRange = { Normal = 14, Small = 20, Tiny = 26 }
Config.PullSpeed = { Normal = 10, Small = 13, Tiny = 16 }
Config.KnockBySize = { Normal = 1.0, Small = 1.3, Tiny = 1.6 }
Config.RagdollPullMult = 1.5
Config.CaptureDist = 3
Config.HitGrace = 0.1
Config.SlipWindow = 0.3
Config.HistoryTime = 0.6

-- Player-count scaling (GDD 5.4)
Config.Scaling = {
	{ max = 1, hunt = 0.88, suction = 0.85, gassedAdd = 1.0, crank = 2.0, binTime = 8 },
	{ max = 3, hunt = 0.95, suction = 0.95, gassedAdd = 0.5, crank = 3.0, binTime = 15 },
	{ max = 5, hunt = 1.0, suction = 1.0, gassedAdd = 0, crank = 3.0, binTime = 15 },
	{ max = 99, hunt = 1.05, suction = 1.05, gassedAdd = -0.5, crank = 3.0, binTime = 15 },
}

-- The bin and rescue (GDD 6)
Config.Bin = { LatchReach = 7, LatchHold = 0.3, Clutch = 3, Slots = 6 }
Config.Protection = 3

-- Gloves (GDD 9)
Config.Gloves = {
	Active = { 1 }, -- M1: glove 1 only. M2: { 1, 2, 3 }
	CoopBonus = 0.5,
	MaxCrankers = 2,
	Decay = 0.10, -- per second, after DecayAfter s idle
	DecayAfter = 1,
	CrankReach = 6,
	ZoneSize = 12,
	ArmedShare = 0.25, -- a cranker must add this much to score "Glove armed"
}
Config.KnockdownsToWin = 1 -- M1: 1; M2: 3

-- Shove (GDD 7)
Config.Shove = { Range = 6, Cone = 70, Speed = 25, Time = 0.3, Cooldown = 12, OffFirst = 10, BigMult = 1.5 }

-- Anti-camp (GDD 10.3)
Config.Sniff = { Radius = 8, GapTime = 10, AnyTime = 15, WarnAt = 6, Duration = 2.5, GassedAfter = 1.5, MouthGap = 5 }

-- Popcorn (GDD 10.4)
Config.Popcorn = { Live = 4, Kernels = 5, Respawn = 12, PickRange = 4 }

-- Score (GDD 12.1)
Config.Score = {
	Kernel = 1,
	Slip = 5,
	SlipCap = 20,
	BellFree = 25,
	FinalBell = 50,
	Rescue = 15,
	Clutch = 10,
	Armed = 20,
	Knockdown = 30,
	Lured = 20,
	Door = 10,
	NewChampion = 100,
}

-- Robux (ids 0 until scripts/create_products.py runs with the owner's go-ahead; contract 1.5)
Config.Robux = {
	passes = {
		Vip = { id = 0, robux = 199, name = "VIP" },
		ExtraLife = { id = 0, robux = 249, name = "Extra Life" },
		DoublePopcorn = { id = 0, robux = 349, name = "Double Popcorn" },
		ChampPack = { id = 0, robux = 299, name = "Champ Pack" },
	},
	products = {
		PopcornHandful = { id = 0, robux = 29, name = "Handful of Popcorn", amount = 600 },
		PopcornBucket = { id = 0, robux = 99, name = "Bucket of Popcorn", amount = 2500 },
		PopcornTub = { id = 0, robux = 249, name = "Tub of Popcorn", amount = 7000 },
		PopcornVault = { id = 0, robux = 599, name = "Popcorn Vault", amount = 20000 },
		SelfEject = { id = 0, robux = 25, name = "Self-Eject" },
		PopcornParty = { id = 0, robux = 49, name = "Popcorn Party Vote" },
		StarterBundle = { id = 0, robux = 79, name = "Rookie Starter Bundle", amount = 3000, mult = false },
	},
	ledger = 100,
	passRetry = 60,
	quoteTtl = 300,
}

-- Remote rate limits (contract 4)
Config.Remotes = {
	Action = { perSec = 10, burst = 15 },
	Shove = { perSec = 2, burst = 3 },
	Steer = { perSec = 10, burst = 20 },
	EjectUse = { perSec = 1, burst = 2 },
}

return Config
