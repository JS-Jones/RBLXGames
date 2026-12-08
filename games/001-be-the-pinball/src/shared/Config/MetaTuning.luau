--!strict
-- MetaTuning: ghosts, Rex, potions, eggs, cycle, crown, economy, collection, retention, onboarding, validation and
-- data numbers (GDD sections 10-19, 22 and 24). Owner: gameplay-engineer WP-Server.
-- Read through `Config` (Config/init.luau), never require this file directly.

local M = {}

M.Potion = {
	RespawnTime = 40, -- rev 4 (was 12)
	MaxOnTable = 2, -- rev 4: shared flasks out at once (the Rampage pedestals don't count)
	FirstSpawnDelay = 2,
	GrowWeight = 0.55,
	ShrinkWeight = 0.45,
	TouchRadius = 3,
	GrowTime = 10,
	ShrinkTime = 10,
	MegaGrowTime = 15,
	WarningTime = 2,
	P3MinPlayers = 6,
	ShoveSpeed = 120,
	ShoveCooldown = 1.0,
	ShoveMinDirY = -0.2,
}

-- Moved here from GDD 24 Config.Nest (the rewards are server-rolled).
M.Eggs = {
	Points = 2000,
	Rewards = {
		{ id = "Fossils", weight = 0.50, amount = 25 },
		{ id = "Lantern", weight = 0.15 },
		{ id = "MegaGrow", weight = 0.25 },
		{ id = "ExtraBall", weight = 0.10 },
	},
	OverflowFossils = 25,
}

-- Index = tier number 1..7.
M.Rarity = {
	{ id = "Fog", tier = "Common", odds = 0.50, points = 1000, fossils = 2, companionPct = 1, flee = 1.00, warm = false },
	{ id = "Moss", tier = "Uncommon", odds = 0.25, points = 1500, fossils = 3, companionPct = 2, flee = 1.10, warm = false },
	{ id = "Bone", tier = "Rare", odds = 0.14, points = 2500, fossils = 5, companionPct = 3, flee = 1.20, warm = true },
	{ id = "Moon", tier = "Epic", odds = 0.075, points = 5000, fossils = 10, companionPct = 5, flee = 1.35, warm = true },
	{ id = "Ember", tier = "Legendary", odds = 0.029, points = 10000, fossils = 25, companionPct = 7, flee = 1.50, warm = true },
	{ id = "Golden", tier = "Golden", odds = 0.005, points = 25000, fossils = 50, companionPct = 10, flee = 1.65, warm = true },
	{ id = "Shadow", tier = "Mythic", odds = 0.001, points = 50000, fossils = 150, companionPct = 15, flee = 1.80, warm = true },
}

M.Species = {
	Raptor = { weight = 0.65, pointsMult = 1.0, bodyRadius = 5, wanderSpeed = 16, fleeSpeed = 20 },
	Trike = { weight = 0.35, pointsMult = 1.5, bodyRadius = 7, wanderSpeed = 10, fleeSpeed = 13 },
}
M.SpeciesOrder = { "Raptor", "Trike" } -- species code 1, 2 on the wire

M.Ghost = {
	BaseCount = 4,
	PerTwoPlayers = 1,
	MaxCount = 10,
	SurgeExtra = 8,
	SpawnMinDist = 60,
	RespawnDelay = 3,
	PauseMin = 0.4,
	PauseMax = 1.2,
	RevealRange = 32, -- rev 4 (was 25)
	TintRange = 60,
	WitnessLiteRange = 60,
	RevealFreeze = 0.5,
	FadeAfterReveal = 16, -- rev 4 (was 8)
	FadeTime = 0.6,
	MinWaypointY = 88,
	WaypointLinkDist = 56,
	PrintInterval = 0.5,
	PrintCount = 6,
	PrintFade = 3,
	AssistRange = 32, -- rev 4: follows the reveal range
	TierAnyRangeMin = 3, -- rev 4: Rare+ prints show their tier at any range
	BeaconMinTier = 5, -- rev 4: unrevealed Legendary+ carry a beacon and get a spawn callout
	RevealAnticipation = 0.15,
	AiHz = 10,
	StreamHz = 10,
	InterpDelay = 0.15,
	RexFlagExtraRange = 25, -- the stream marks the Rex as the Rex only within rumble range + this (contract)
}

M.Rex = {
	BodyRadius = 10,
	WanderCalm = 18, -- rev 4 (always visible, stalks)
	WanderRising = 22,
	LungeSpeed = 28,
	LungeTime = 2.5,
	LungeTimeCalm = 2.0, -- rev 4 (Calm lunges bite)
	StalkRange = 70, -- rev 4: heads for the nearest non-GIANT, non-immune ball in Play within this
	LungeRange = 25, -- rev 4: lunges when the target's surface is this close
	LungeCooldown = 3, -- rev 4: stalks this long after a lunge before the next
	HideAfter = 3,
	RumbleCalm = 50,
	RumbleRising = 65,
	GulpHold = 1.5,
	SpitSpeed = 160,
	SpitTargetX = 18,
	SpitTargetY = 40,
	GulpImmunity = 10, -- T1 step 3 (was 6)
	BonkSlack = 2,
	BonkFossils = 15,
	RespawnTime = 20,
	RespawnTimeRampage = 6,
	RespawnMinDist = 70,
	RampageSpeed = 30,
	RampageRetarget = 2,
	Area = { MinX = -70, MaxX = 70, MinY = 60, MaxY = 260 },
	-- GDD 10.7: outside Rampage the Rex never goes below this y (the ghost floor, Ghost.MinWaypointY): flipper-zone safety.
	CalmMinY = 70, -- rev 4 (was 88)
	-- GDD 24.3 T1 step 1: outside Rampage the Rex wanders and respawns only at waypoints with y >= this.
	MinWaypointY = 90, -- rev 4 (was 120)
	-- T1 step 2: no gulp for this long after a reveal (Calm/Rising; the RexReveal roar is the warning).
	GulpArmDelay = 0, -- rev 4: the visible Rex is its own warning
	JackpotBase = 25000,
	JackpotPerSec = 150,
	JackpotMax = 250000,
	RampageJackpotMult = 2,
	EchoPoints = 25000,
}

-- Reveal juice by tier (client: ui-engineer and Hunt). Index = tier.
M.Reveal = {
	{ particles = 12, radius = 6, punch = 0, punchTime = 0, shake = 0, pitch = 0.84, slowScale = 1, slowTime = 0, full = false },
	{ particles = 20, radius = 8, punch = 0, punchTime = 0, shake = 0.05, pitch = 0.94, slowScale = 1, slowTime = 0, full = false },
	{ particles = 36, radius = 12, punch = 3, punchTime = 0.15, shake = 0.15, pitch = 1.00, slowScale = 1, slowTime = 0, full = false },
	{ particles = 55, radius = 16, punch = 5, punchTime = 0.20, shake = 0.25, pitch = 1.12, slowScale = 0.35, slowTime = 0.20, full = false },
	{ particles = 75, radius = 20, punch = 6, punchTime = 0.22, shake = 0.35, pitch = 1.26, slowScale = 0.35, slowTime = 0.25, full = false },
	{ particles = 110, radius = 26, punch = 8, punchTime = 0.25, shake = 0.50, pitch = 1.50, slowScale = 0.30, slowTime = 0.35, full = true },
	{ particles = 130, radius = 30, punch = 10, punchTime = 0.30, shake = 0.60, pitch = 0.67, slowScale = 0.25, slowTime = 0.45, full = true },
}

M.Cycle = {
	-- rev 4 (gdd 26.1): the cycle IS the round. Intermission 20 -> round 300 -> results 12. The phase times below
	-- are ROUND time (0..300).
	Intermission = 20,
	RoundLength = 300,
	ResultsTime = 12,
	Length = 332,
	SurgeStart = 120,
	SurgeEnd = 140,
	RampageWarning = 265,
	RampageStart = 270,
	SnapshotAt = 300,
	PodiumEnd = 312, -- legacy (pre-rev-4 HUD): SnapshotAt + ResultsTime
	SurgePointsMult = 2,
	SurgeFogMult = 1.6,
	Medals = {
		{ id = "Bronze", points = 15000, fossils = 20 },
		{ id = "Silver", points = 40000, fossils = 40 },
		{ id = "Gold", points = 80000, fossils = 80 },
	},
	PodiumMinPlayers = 2,
	PodiumMinPoints = 1000,
	PodiumFossils = { 50, 30, 15 },
}

-- rev 4 (gdd 26.1-26.2): round entry and lives.
M.Round = {
	Balls = 3,
	MaxBalls = 4,
	LateJoinMinRemaining = 90,
	IdleStayInLobby = 60,
	LateClaimSlack = 0.3, -- Drain and score claims with t > round end + this are refused ("Late")
	MaxBallOverflowFossils = 25,
}

M.Crown = {
	MinPlayers = 2,
	MinPoints = 2000,
	MinGamesPlayed = 0,
	EvalInterval = 0.5,
	MinHold = 3,
	StealPct = 0.10,
	StealMin = 500,
	StealBonusPoints = 2500,
	Shield = 5,
	SameThiefCooldown = 10,
	PushApart = 140,
	TouchSlack = 2,
}

M.Social = { FriendBoostPer = 0.10, FriendBoostMaxFriends = 3 }

M.Economy = {
	ScorePerFossil = 200,
	ScoreFossilCap = 1500,
	MinGameFossils = 20,
	MinFlipsForMinimum = 15,
	FirstGameMin = 160,
	FirstGameMax = 180,
	CheapestItemGuarantee = 200,
	DefaultAvgFossils = 150,
	DefaultCatchesPerGame = 5,
}

M.Index = {
	StarThresholds = { 1, 10, 50 },
	StarFossils = { 10, 50, 200 },
	StarCompanionPct = 1,
	MaxCompanions = 3,
	UnlockSkins = { [5] = "orb_fern", [10] = "orb_wisp", [14] = "orb_spectral" },
	ReactSpeciesFossils = 1,
	ReactExactFossils = 10, -- a tier match pays the tier number
}

M.Pity = {
	EpicAt = 12,
	EpicMinTier = 4,
	LegendaryAt = 150,
	LegendaryMinTier = 5,
	RareLureMinTier = 3,
	LureMinDist = 40,
	LureMaxDist = 80,
	LureRelocate = 6,
	RareLureDelay = 15,
}

M.Shop = {
	Items = {
		{ id = "orb_ivory", kind = "orb", price = 200 },
		{ id = "orb_swampglass", kind = "orb", price = 450 },
		{ id = "trail_mist", kind = "trail", price = 600 },
		{ id = "orb_lavalamp", kind = "orb", price = 800 },
		{ id = "orb_firefly", kind = "orb", price = 1200 },
		{ id = "trail_spark", kind = "trail", price = 1500 },
		{ id = "orb_storm", kind = "orb", price = 1800 },
		{ id = "orb_meteor", kind = "orb", price = 2600 },
		{ id = "trail_smoke", kind = "trail", price = 3000 },
		{ id = "orb_glacier", kind = "orb", price = 3600 },
		{ id = "orb_aurora", kind = "orb", price = 5000 },
		{ id = "trail_starfall", kind = "trail", price = 8000 },
		{ id = "trail_comet", kind = "trail", price = 12000, prestige = true },
		{ id = "orb_magmaheart", kind = "orb", price = 20000, prestige = true },
		{ id = "orb_nightglass", kind = "orb", price = 30000, prestige = true },
	},
	IndexItems = { "orb_fern", "orb_wisp", "orb_spectral" },
	-- rev 4 (gdd 26.4): bought once, one equipped, locked in at round entry, never a score multiplier
	Abilities = {
		{ id = "ab_ghostsense", price = 1500 },
		{ id = "ab_ironshell", price = 2000 },
		{ id = "ab_longsave", price = 2500 },
	},
	DefaultOrb = "orb_classic",
	DefaultTrail = "trail_none",
}

M.Streak = {
	Rewards = {
		{ fossils = 50 },
		{ fossils = 75 },
		{ fossils = 100 },
		{ fossils = 100, lanterns = 1 },
		{ fossils = 150 },
		{ fossils = 200 },
		{ fossils = 300, rareLure = true },
	},
}

M.Challenges = {
	ResetHourUtc = 0,
	Rewards = { Easy = 50, Medium = 75, Hard = 100 },
	AllDoneFossils = 100,
	AllDoneLanterns = 1,
	Pool = {
		{ id = "CATCH_5", target = 5, diff = "Easy" },
		{ id = "SKILL_SHOT", target = 1, diff = "Easy" },
		{ id = "POTIONS_4", target = 4, diff = "Easy" },
		{ id = "OTHERS_GAME", target = 1, diff = "Easy" },
		{ id = "CATCH_RARE", target = 1, diff = "Medium" },
		{ id = "PERFECT_3", target = 3, diff = "Medium" },
		{ id = "GIANT_BUMPERS_15", target = 15, diff = "Medium" },
		{ id = "MEDAL_SILVER", target = 1, diff = "Medium" },
		{ id = "REX_BONK", target = 1, diff = "Hard" },
		{ id = "ROAR_2", target = 2, diff = "Hard" },
		{ id = "EGGS_2", target = 2, diff = "Hard" },
		{ id = "RAMP_1", target = 1, diff = "Hard" }, -- F05 (was RAMP_3, Easy)
	},
}

-- rev 4 (gdd 26.4 + Producer ruling): ability effects.
M.Abilities = {
	GhostSenseTintRange = 85,
	GhostSenseRevealRange = 40,
	IronShellKnockMult = 0.7,
	LongSaveBallSave = 12,
}

-- rev 4 (gdd 26.5): rival collisions and KNOCKOUT.
M.Pvp = {
	Restitution = 0.9,
	MinSepSpeed = 40,
	MassExponent = 2,
	BumpMaxPerSecPair = 4,
	KnockoutWindow = 3,
	KnockoutLaunchGrace = 3,
	LaunchGrace = 2.0, -- QA round 5 (WP-Table sim): your ball ignores rivals this long after its launch, and rivals in the launch lane
	KnockoutPoints = 5000,
	ViewTimeMaxLag = 0.5, -- a Bump's vt (the rival's view time) must lie in [t - this, t]
	BoardHz = 2,
}

M.Lantern = { Radius = 60, Duration = 5, MaxCharges = 3, Cooldown = 10, OverflowFossils = 25 }

M.Onboarding = {
	-- rev 4 (gdd 26.11): game 1 is reduced to one-time prompts on the account's first round; the tutorial ghost, the
	-- GROW flask, the Rex Echo, the saved drains and the hub stages are cut. Stage keys stay at 0 (everything open).
	IntroTime = 4.0,
	IntroSkipAfter = 3.0,
	ReturnSwoopTime = 2.0,
	FlipPromptY = 95,
	FlipPromptDist = 30,
	FirstLureDelay = 5, -- the first round's Rare Lure spawns this long after the first launch (S2)
	PromptTime = 6, -- a one-time prompt stays up until its beat or this long
	ShopStage = 0,
	StreakStage = 0,
	InviteStage = 0,
	ChallengesStage = 0,
	LanternStage = 0,
	CycleBarGame = 0,
	AutoReplayStage = 99, -- no PLAY AGAIN: rounds drop the player in automatically
	AutoReplayTime = 15,
}

M.Afk = { AfterSeconds = 90, EndGameAfter = 180, OrbTransparency = 0.5 }

M.Validation = {
	-- Anti-loop backstop: after this many seconds of play with no scored event, the kickbacks go unlit (the client is
	-- told via KickbackArmed) until the ball scores again or relaunches. Lives here, not in Game (TableTuning).
	NoScoreDrainAfter = 60,
	PosSlack = 8,
	SpeedTolerance = 1.15,
	MoveSlack = 6,
	MoveTolerance = 1.3,
	StrikesToReset = 3,
	StrikeWindow = 10,
	BumperMaxPerSec = 12,
	HitMaxPerSec = 15, -- rev 4: every scoring hit (bumper, post, sling) per player, arrival time
	HitMinSpeed = 25, -- rev 4: a scoring hit needs the server track speed >= this near its t
	BumperCooldownSlack = 0.03, -- QA-16: the per-bumper cooldown (claim t) allows this much frame/jitter slack
	TablePointsPerSecMax = 6000,
	TrackWindow = 1.5, -- seconds of ball reports kept per player
	EventTimeFuture = 0.25, -- an event's t may be at most this far ahead of the server clock
	EventTimePast = 2.0, -- ...and at most this far behind it
	ElementSlack = 2, -- event position vs the Layout element (the event carries the sim position)
	HeldGrace = 0.5, -- reports may still say Play this long after a server Hold (latency)
	JumpGrace = 0.5, -- position jumps allowed this long after a server-sent impulse or teleport
	ReportMaxPerSec = 20,
	PlayMaxPerSec = 60,
	HubMaxPerSec = 5,
	FlipMaxPerSec = 20,
}

M.Data = { Store = "BeThePinball_v1", BestStore = "BeThePinball_Best_v1", Version = 1, LoadTimeout = 15, BestWriteInterval = 60, GlobalRefresh = 120 }

return M
