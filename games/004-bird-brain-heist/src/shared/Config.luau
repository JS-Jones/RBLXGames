--!strict
--[[
	Config: every number in Don't Shoot the Pigeons! (owner: gameplay-engineer). GDD v3 §5-§9 and §17, 1:1.
	Text lives in Content.luau, looks in Theme.luau. QA tunes only the values here.
]]

local Config = {}

Config.StoreName = "DSP_Save_v1"

-- Kit round = 1 match (contract §1.1)
Config.Rounds = {
	lobby = 20,
	countdown = 5,
	roundTime = 900, -- safety cap; Match.finish ends it
	results = 10,
	minPlayers = 2,
	entry = "auto",
	earlyEnd = "none",
	lateJoin = true,
	lateJoinUntil = 150,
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
	Cooldown = 3.0,
	Charges = 1,
	Tolerance = 0.15, -- server-side slack on the cooldown
	DoubleTap = 0.25,
	GuardTime = 0.35, -- a valid dash adds 105 x speedMult x this to the Guard budget
	FovKick = 8,
}

-- Guard (contract §4.4): a burst-tolerant distance budget, log-only in M1
Config.Guard = {
	Enforce = false,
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
	VolleySpread = 6, -- deg between shells in a V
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
	Radius = 1.5,
	Speed = 150,
	Range = 300,
}

Config.Hit = {
	Tolerance = 0.5,
	Assist = 0.75,
	MaxLag = 0.15,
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
	LoneOffer = 4,
	StartShields = { [1] = 2, [2] = 1 },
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
		ClimbStep = 0.15, -- M2 Bigger Flap
	},
	Turret = {
		CooldownStep = 0.2,
		CooldownMin = 0.8,
		RadiusStep = 0.375,
		RadiusMax = 3.0,
		SpeedStep = 30,
		SpeedMax = 270,
		SplashBase = 5,
		SplashStep = 1.5,
		SplashMax = 9.5,
		RadarBase = 6,
		RadarStep = 1.5,
		RadarMin = 3,
		ShotsMax = 4,
		StormBase = 3,
		StormStep = 1,
		StormMax = 5,
	},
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

Config.Buttons = { Flap = 128, Dash = 104, Fire = 128, Zoom = 72 }

return Config
