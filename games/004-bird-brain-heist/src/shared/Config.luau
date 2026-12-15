--!strict
--[[
	Config: every number in Don't Shoot the Pigeons! (owner: gameplay-engineer). GDD v3 §5-§9 and §17, 1:1.
	Text lives in Content.luau, looks in Theme.luau. QA tunes only the values here.
]]

local Config = {}

Config.StoreName = "DSP_Save_v1"

-- Kit round = 1 match (contract §1.1)
-- Between matches (gdd §14): Results 10 -> Lobby 30 (the last 5 = countdown); all queued ready -> straight to 5
Config.Rounds = {
	lobby = 30,
	countdown = 5,
	roundTime = 900, -- safety cap; Match.finish ends it
	results = 10,
	minPlayers = 2,
	entry = "auto",
	earlyEnd = "none",
	lateJoin = true,
	lateJoinUntil = 150, -- later joins: Game onJoin sends them to spectate (QA-02)
}

Config.Lobby = {
	ReadyMin = 2, -- at least this many queued players, all ready -> the lobby jumps to the countdown
	ReadyPadRate = 1, -- s between Ready Pad touches per player
}

Config.Score = { leaderstats = { "Coins", "Wins" }, labels = { Coins = "Crumbs" }, topStore = "DSP_TopScore_v1" }
Config.Currency = { name = "Crumbs", perPoint = 1, minimum = 0, winBonus = 0, maxPerRound = 1000 }

-- Match phases (GDD §7), seconds
Config.Match = {
	Rounds = 10,
	Draft = 10,
	DraftAllPickedGrace = 1,
	Reveal = 3,
	Countdown = 3,
	Crossing = 30,
	SweepWarn = 10, -- the Sweep alarm at this many seconds left
	Recap = 4,
	NestSafeAfterGate = 1,
	LateJoinMaxRound = 4,
	JoinDraftMin = 3, -- s of Draft left: a joiner still gets this round's offer (QA-09)
	TurretAfk = 15,
	MaxErrors = 3,
}

-- Field and anchors (contract §8; the world's anchors win when present)
Config.Field = {
	Min = Vector3.new(-130, 0, -290),
	Max = Vector3.new(130, 110, 290),
	-- free-fly (lobby / waiting) bounds also cover the barn balcony behind the Start nest
	FreeMin = Vector3.new(-130, 0, -290),
	FreeMax = Vector3.new(130, 110, 400),
	-- while a match runs, free (sitting-out) birds stay on the Hangar Deck side, never over the field (QA-02)
	LobbyMin = Vector3.new(-130, 0, 290),
	BoundsSlack = 25, -- outside the bounds + this = snap inside (always)
	FallY = -10,
	StartZ = 260,
	GoalZ = -260,
	NestRadius = 22,
	TowerPivot = Vector3.new(0, 40, 0),
	LobbyCenter = Vector3.new(0, 30, 350),
}

-- Flight (GDD §5, kept from v2)
Config.Flight = {
	MaxH = 42,
	AccelH = 80,
	TurnRate = 360, -- deg/s
	Drift = 10, -- forward drift with no stick
	Waddle = 16,
	Climb = 30,
	ClimbAccel = 90,
	Sink = 16,
	SinkAccel = 45,
	FlapImpulse = 18,
	GroundSink = 6, -- small downward push while waddling (keeps the bird on the ground)
	Ceiling = 110,
	EdgePush = 30,
	NestSlack = 2, -- sealed / goal soft wall starts this far inside the dome
	PushOut = 30,
	Hitbox = 2.2,
	RootSize = 2.6,
	LookDrop = 1.3, -- the Look's feet sit at the root's bottom face
	GroundProbe = 2.2, -- client raycast down from the root centre = grounded
	PitchMax = 25,
	BankMax = 30,
}

Config.Dash = {
	Mult = 2.5,
	Time = 0.3,
	EaseOut = 0.2, -- eases from dash speed back to max over this time
	Cooldown = 2.6, -- Balance v2 (was 3.0)
	Charges = 1,
	Tolerance = 0.15, -- server-side slack on the cooldown
	DoubleTap = 0.25,
	GuardTime = 0.35, -- a valid dash adds 105 x speedMult x this to the Guard budget
	FovKick = 8,
}

-- Guard (contract §4.4): a burst-tolerant distance budget (token bucket, 2 strikes)
Config.Guard = {
	Enforce = true, -- QA-06: snaps flagged movers back; flagged birds can't score a crossing
	SuspectSecs = 3, -- a Guard flag this recent voids a Goal entry
	Hz = 10,
	Slack = 1.5,
	CapSeconds = 2,
	Strikes = 2,
	TeleportNear = 10,
	TeleportGrace = 1.5,
}

-- The turret and its paint shell (GDD §6; base NEVER scales with server size)
Config.Turret = {
	Cooldown = 2.0,
	Barrel = 17, -- muzzle distance from World.Tower.Pivot (Models.Turret Muzzle)
	FireSlack = 0.05,
	AimHz = 15,
	AimQuant = 0.5, -- deg
	VolleySpread = 8, -- deg between shells in a V (Balance v2, was 6)
	StormEvery = 0.25,
	RadarFlash = 1.5,
	PitchMin = -60,
	PitchMax = 80,
	ZoomFov = 40,
	Fov = 70,
	CamUp = 6,
	CamBack = 10,
	WarnRadius = 10,
	AimSlowdown = 0.4,
}

Config.Shell = {
	Radius = 1.3, -- Balance v2 (was 1.5)
	Speed = 140, -- Balance v2 (was 150)
	Range = 300,
}

Config.Hit = {
	Tolerance = 0.35, -- Balance v2 (was 0.5)
	Assist = 0.75,
	MaxLag = 0.15, -- decide 0.15 vs 0.08 at the playtest from Ctx.stats.near (advisor gate #4)
	TurretAdvanceMax = 0.1, -- shells spawn advanced by the turret's one-way lag, up to this
	SweptMaxJump = 30, -- a pigeon moving more than this in one tick (teleport) is tested at its end position
	PingIsRTT = true,
	CloseCall = 6,
	CloseCallMax = 5,
	MultiWindow = 0.3,
	Knock = 8,
	Invuln = 0.5,
	SecondChanceBubble = 2,
}

Config.Poop = { Range = 120, Speed = 80, Splat = 1.5, TargetRadius = 7 }

-- Cards (GDD §8): base values + per-stack steps and caps; Cards.luau reads these
Config.Cards = {
	Odds = { 60, 28, 10, 2 },
	OddsShift = { -2, 1, 0.7, 0.3 }, -- per s
	Offer = 3,
	LoneOffer = 4, -- pigeon offer size while exactly 1 pigeon is alive (survivor catch-up)
	-- survivor catch-up (decisions.md 2026-12-15): free per-round shields by the ALIVE count at each Draft (5+ = 0)
	CatchUpShields = { [1] = 1, [2] = 1 }, -- Balance v3.1 (Producer): alive 1-2 get +1; 3+ = 0
	Pigeon = {
		SpeedStep = 0.12,
		ShieldStep = 1,
		PoopStep = 1,
		DashChargeMax = 3,
		DashCooldownStep = 0.5,
		DashCooldownMin = 1.5,
		ScaleStep = 0.8,
		ScaleMin = 0.5,
		InvisBase = 5,
		InvisStep = 2,
		SecondChanceStep = 1,
		ClimbStep = 0.15, -- Bigger Flap
		-- B2 (design/cards.md rev 4)
		LuckStep = 0.10, -- Lucky Feather: chance a hit bounces off
		HeadStartBase = 2, -- s of +40 % after the gate
		HeadStartStep = 1,
		HeadStartMult = 1.4,
		GlideSinkFirst = 11, -- Glide Master: sink 16 -> 11, then -2.5 a stack, floor 10
		GlideSinkStep = 2.5,
		GlideSinkMin = 10,
		AdrenalineBase = 1, -- s of Dash cooldown refunded per close call
		AdrenalineStep = 0.5,
		ShowOffBase = 3, -- Crumbs
		ShowOffStep = 2,
		ShowOffPose = 1, -- s dancing, then ShowOffWindow s without a hit pays
		ShowOffWindow = 2,
		BoingBase = 25, -- studs flung toward the Goal on a shield pop
		BoingStep = 10,
		NestEggStep = 1,
		QuietAlpha = { 0.5, 0.65 }, -- see-through to the turret while gliding, by stacks
		BodyguardBase = 10, -- studs
		BodyguardStep = 5,
		FlockUpBase = 20, -- studs
		FlockUpStep = 10,
		FlockUpMult = 1.1,
		BlinkDist = 25,
		BlinkWallGap = 3,
		MirrorSplat = 2, -- s the turret's view is splatted
		MindSwapBase = 3, -- s of aim wobble
		MindSwapStep = 1.5,
		MindSwapDeg = 6,
		DiscoBase = 4, -- s of confetti shots
		DiscoStep = 2,
	},
	Turret = {
		CooldownStep = 0.2,
		CooldownMin = 1.0, -- Balance v2 caps (were 0.8, 0.375, 3.0, 30, 270, 5, 9.5)
		RadiusStep = 0.3,
		RadiusMax = 2.5,
		SpeedStep = 25,
		SpeedMax = 240,
		SplashBase = 4,
		SplashStep = 1.5,
		SplashMax = 8.5,
		RadarBase = 6,
		RadarStep = 1.5,
		RadarMin = 3,
		ShotsMax = 4,
		StormBase = 3,
		StormStep = 1,
		StormMax = 5,
		-- B2 (design/cards.md rev 4)
		ZoomStep = 8, -- Scope: zoom FOV 40 -> 32 -> 24
		ZoomMin = 24,
		SlowMult = 0.7, -- Shield Breaker: a popped pigeon flies 30 % slower ...
		SlowBase = 1.5, -- ... for this long
		SlowStep = 0.5,
		SlowMax = 3,
		SalvoBase = 2, -- Opening Salvo: fast reloads after the gate
		SalvoMax = 4,
		SalvoMult = 0.5,
		BountyBase = 10, -- Crumbs for poofing the star
		BountyStep = 5,
		PaintRange = 8, -- Sticky Paint
		PaintBase = 4,
		PaintStep = 2,
		WarnStep = 3, -- Camo Barrel: crosshair warning radius 10 -> 7 -> 4
		WarnMin = 4,
		WindRange = 6, -- Wind Cannon: shots push pigeons they pass within this ...
		WindBase = 15, -- ... this many studs sideways
		WindStep = 5,
		HomingBase = 25, -- deg/s
		HomingStep = 10,
		HomingCone = 30, -- deg
		HomingResegment = 0.15, -- s between replicated course changes
		RicochetSpeed = 0.8,
		NetEvery = 3, -- every Nth volley is a net
		NetRadius = 4,
		NetBase = 1.5,
		NetStep = 0.5,
		NetDrop = 10, -- studs/s a netted pigeon sinks
		FlakAfter = 1.2, -- s of flight
		FlakBase = 8,
		FlakStep = 2,
		HotWindow = 4, -- s between poofs
		HotBase = 0.5,
		HotStep = 0.25,
		EmpBase = 60, -- studs from the tower
		EmpStep = 20,
		EmpSecs = 3,
		JammerBase = 40, -- studs (flat) from the tower
		JammerStep = 10,
		JammerMult = 0.7,
		MegaRadius = 6,
		MegaSpeed = 100,
		LockBase = 4, -- s the Goal gate is shut
		LockStep = 2,
	},
	MaxAbilities = 3, -- distinct ability cards per side; a 4th is not offered
	Milestone = 2, -- the build tag in the pool: 1 = M1, 2 = B2 (3 = Later, not offered)
}

-- Crumbs (GDD §9, score 1:1)
Config.Points = {
	poof = 10,
	pop = 2,
	multi = 5,
	wipe = 50,
	crossPerRound = 5,
	first = 5,
	closeCall = 1,
	splat = 3,
	fullFlight = 100,
	finish = 10,
	turretFled = 25,
}

-- Lobby shops (gdd §14): one equip slot per kind; looks lock at match start. Names = Content.Items[id].
-- rarity 1..4 = the card colours; pass = Robux-only (Config.Robux.passes key; Kit Shop K6)
Config.Shop = {
	kinds = { "bird", "hat", "trail", "poof", "turret", "shell" },
	starter = { "CityPigeon", "FeatherStreak", "FeatherPoof", "Sentry", "PaintShell" },
	items = {
		{ id = "CityPigeon", kind = "bird", price = 0, rarity = 1 },
		{ id = "Dove", kind = "bird", price = 150, rarity = 1 },
		{ id = "Sparrow", kind = "bird", price = 250, rarity = 1 },
		{ id = "Seagull", kind = "bird", price = 400, rarity = 1 },
		{ id = "Duck", kind = "bird", price = 700, rarity = 2 },
		{ id = "Crow", kind = "bird", price = 900, rarity = 2 },
		{ id = "Parrot", kind = "bird", price = 1200, rarity = 2 },
		{ id = "Owl", kind = "bird", price = 2500, rarity = 3 },
		{ id = "Flamingo", kind = "bird", price = 3500, rarity = 3 },
		{ id = "Toucan", kind = "bird", price = 4500, rarity = 3 },
		{ id = "GoldenPigeon", kind = "bird", price = 12000, rarity = 4 },
		{ id = "Phoenix", kind = "bird", price = 0, rarity = 4, pass = "ExoticFlock" },
		{ id = "RoboPigeon", kind = "bird", price = 0, rarity = 4, pass = "ExoticFlock" },
		{ id = "Peacock", kind = "bird", price = 0, rarity = 4, pass = "ExoticFlock" },
		{ id = "MindHelmet", kind = "hat", price = 150, rarity = 1 },
		{ id = "PilotCap", kind = "hat", price = 200, rarity = 1 },
		{ id = "PartyHat", kind = "hat", price = 300, rarity = 1 },
		{ id = "ChefHat", kind = "hat", price = 700, rarity = 2 },
		{ id = "CowboyHat", kind = "hat", price = 900, rarity = 2 },
		{ id = "ArmyBeret", kind = "hat", price = 1200, rarity = 2 },
		{ id = "TopHat", kind = "hat", price = 2500, rarity = 3 },
		{ id = "VikingHelmet", kind = "hat", price = 3500, rarity = 3 },
		{ id = "RoyalCrown", kind = "hat", price = 12000, rarity = 4 },
		{ id = "VipBeret", kind = "hat", price = 0, rarity = 4, pass = "VIP" },
		{ id = "FeatherStreak", kind = "trail", price = 0, rarity = 1 },
		{ id = "JetStream", kind = "trail", price = 300, rarity = 1 },
		{ id = "Bubbles", kind = "trail", price = 400, rarity = 1 },
		{ id = "CandyStripe", kind = "trail", price = 900, rarity = 2 },
		{ id = "Lightning", kind = "trail", price = 1400, rarity = 2 },
		{ id = "Rainbow", kind = "trail", price = 3000, rarity = 3 },
		{ id = "GoldenComet", kind = "trail", price = 10000, rarity = 4 },
		{ id = "FeatherPoof", kind = "poof", price = 0, rarity = 1 },
		{ id = "Confetti", kind = "poof", price = 300, rarity = 1 },
		{ id = "PopcornPoof", kind = "poof", price = 800, rarity = 2 },
		{ id = "Fireworks", kind = "poof", price = 1500, rarity = 2 },
		{ id = "RubberDucks", kind = "poof", price = 3500, rarity = 3 },
		{ id = "GoldCoins", kind = "poof", price = 10000, rarity = 4 },
		{ id = "Sentry", kind = "turret", price = 0, rarity = 1 },
		{ id = "DesertCamo", kind = "turret", price = 400, rarity = 1 },
		{ id = "JungleCamo", kind = "turret", price = 800, rarity = 2 },
		{ id = "ToySoldier", kind = "turret", price = 1500, rarity = 2 },
		{ id = "RoboSentry", kind = "turret", price = 3000, rarity = 3 },
		{ id = "DiscoDome", kind = "turret", price = 5000, rarity = 3 },
		{ id = "GoldSentry", kind = "turret", price = 15000, rarity = 4 },
		{ id = "ChromeSentry", kind = "turret", price = 0, rarity = 4, pass = "GoldArsenal" },
		{ id = "PaintShell", kind = "shell", price = 0, rarity = 1 },
		{ id = "WaterBalloon", kind = "shell", price = 300, rarity = 1 },
		{ id = "Tomato", kind = "shell", price = 400, rarity = 1 },
		{ id = "PopcornBall", kind = "shell", price = 900, rarity = 2 },
		{ id = "Gumball", kind = "shell", price = 1300, rarity = 2 },
		{ id = "CreamPie", kind = "shell", price = 3000, rarity = 3 },
		{ id = "RubberChicken", kind = "shell", price = 12000, rarity = 4 },
		{ id = "GlitterBomb", kind = "shell", price = 0, rarity = 4, pass = "GoldArsenal" },
	},
}

-- Robux (gdd §14; keys = store/products.json; ids stay 0 = "SOON" until scripts/create_products.py writes them).
-- Passes only multiply Crumbs or add looks: nothing touches cards, shields, speed, odds or the seat.
Config.Robux = {
	passes = {
		VIP = { id = 2121350089, robux = 149, name = "VIP Pigeon", mult = 1.25, items = { "VipBeret" } },
		DoubleCrumbs = { id = 2121242233, robux = 249, name = "2x Crumbs", mult = 2 },
		ExoticFlock = { id = 2125672335, robux = 299, name = "Exotic Flock", items = { "Phoenix", "RoboPigeon", "Peacock" } },
		GoldArsenal = { id = 2121956249, robux = 199, name = "Gold Arsenal", items = { "ChromeSentry", "GlitterBomb" } },
	},
	products = {
		CrumbsS = { id = 3746123658, robux = 25, name = "Crumb Bag", amount = 750 },
		CrumbsM = { id = 3746123674, robux = 99, name = "Crumb Sack", amount = 3500 },
		CrumbsL = { id = 3746123689, robux = 299, name = "Crumb Truck", amount = 12000 },
		BreadRain = { id = 3746123708, robux = 199, name = "Bread Rain" }, -- grant: a server FEVER (KitConfig)
		RookieFlock = { id = 3746123723, robux = 49, name = "Rookie Flock", amount = 2000, mult = false },
	},
	receiptStore = "DSP_Receipts_v1",
	ledger = 100,
	passRetry = 60,
	quoteTtl = 300,
}

Config.Offers = {
	starter = { product = "RookieFlock", window = 86400, boostSecs = 1800, boostMult = 2, items = { "Parrot", "PilotCap" } },
	deal = { order = { "CrumbsM", "CrumbsL" }, bonus = 0.5 },
	afford = { packs = { "CrumbsS", "CrumbsM", "CrumbsL" }, delay = 0.5, every = 60, declineCooldown = 300, firstSession = 120 },
}

-- Bread Rain: a paid server FEVER (Kit Events; no rotating events, no hype meter)
Config.Events = { feverMult = 2, breadRainSecs = 600 }

-- Camera (GDD §5)
Config.Cam = {
	Back = 14,
	Up = 5,
	Down = 12, -- deg
	Fov = 75,
	Lag = 0.25,
	Recenter = 1.5,
	OrbitSens = 0.3, -- deg per px
	PadOrbit = 180, -- deg/s at full right stick
}

-- Tuning bots (Balance v2): the human aimer is the balance target; the perfect intercept aimer only a ceiling
Config.Bots = {
	Human = { Reaction = 0.3, Retarget = 0.4, LeadMin = 0.7, LeadMax = 1.15, Noise = 2.5, TouchNoise = 4 },
	PerfectNoise = 1.5,
	DodgeRange = 25, -- an "even" bot dodges (50 %) a new shell whose line passes this close
}

Config.Buttons = { Flap = 128, Dash = 104, Fire = 128, Zoom = 72 }

return Config
