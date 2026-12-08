--!strict
-- TableTuning: the table, ball, physics, camera and per-ball rule numbers (GDD sections 2, 4, 5, 7, 8, 9 and 24).
-- Owner: gameplay-engineer WP-Table. Read through `Config` (Config/init.luau), never require this file directly.
-- Contract renames from GDD 24: Nest.Rewards and Nest.EggPoints moved to Config.Eggs (MetaTuning, server-owned);
-- Table.Origin and the Net stream numbers are new (design/contract.md).

local T = {}

T.Table = {
	TiltDeg = 8,
	MinX = -90,
	MaxX = 106,
	MinY = 0,
	MaxY = 320,
	PlayHalfWidth = 90,
	-- World CFrame of table coordinate (0, 0) on the playfield surface, before the tilt. World.Build places the
	-- `TableOrigin` anchor here; everyone else uses Layout.tableCFrame(), which reads this value.
	Origin = CFrame.new(0, 30, 160),
}

T.Ball = {
	Radius = 4,
	GiantRadius = 7.2, -- GDD 26.8: GROW is 1.8x (was 12, 3x)
	MegaGiantRadius = 8.8, -- GDD 26.8: the egg's MegaGrow is 2.2x
	ShrinkRadius = 1.6,
	SizeTweenTime = 0.25,
	AvatarHeightFrac = 0.7,
	AvatarTurnTime = 0.15,
	OtherOrbFadeRange = 30,
	OtherOrbTransparency = 0.6,
	CompanionOrbitExtra = 3,
	CompanionOrbitPeriod = 2.5,
	CompanionScale = 0.25,
}

T.Physics = {
	Step = 1 / 240,
	MaxStepsPerFrame = 8,
	Gravity = 80,
	MaxSpeed = 300,
	Drag = 0.08,
	WallRestitution = 0.55,
	PostRestitution = 0.7,
	FlipperRestitution = 0.35,
	WallFriction = 0.04,
	FlipperMaxTipTravelPerCheck = 1.0,
	StuckSpeed = 6,
	StuckTime = 2.5,
	-- engineer addition (round-2 T1): a GIANT (r 7.2 / 8.8) is wider than the left orbit and wedges at its mouth
	-- (-80, 208) or by RampPostL (-84, 144) about every 11 s of bot play; the stuck kick frees it after this long
	StuckTimeGiant = 1.0,
	StuckKick = 90,
	StuckTarget = Vector2.new(0, 160),
	StuckSpreadDeg = 20,
}

T.Flipper = {
	-- GDD 26.6 asked for 24 with the outlane gates removed; that table gives a Competent meanLife of about 27 s against
	-- the Producer's table-only band of 55-70 s (T1 sweep, 600 balls per config). 26 with the gates kept and BumperC
	-- added gives 60.4 s (1200 balls). Reported as a DESIGN ISSUE; see OutlaneGate below.
	Length = 26,
	PivotRadius = 3.5,
	TipRadius = 2,
	RestDeg = -28,
	UpDeg = 32,
	UpTime = 0.045,
	DownTime = 0.08,
	ActiveWindow = 0.10,
	ImpulseMin = 150,
	ImpulseMax = 220,
	KeepTangent = 0.3,
	ShrinkMult = 0.9,
	PerfectWindow = 0.02, -- QA-03: with human-like press jitter (Bot, SD 50 ms) Competent lands ~0.29; hits come 0-45 ms after a press (the swing), so wider windows count nearly every hit
	PerfectWindowGame1 = 0.12,
	PerfectMult = 1.3,
	PerfectMinT = 0.35,
	PerfectMinApproach = 30,
	PerfectPoints = 250,
	-- engineer addition (M1 cradle): Coulomb friction coefficient on non-flip flipper contacts (dead rubber)
	ContactFriction = 0.3,
	-- engineer addition (M1 cradle): velocity damping (1/s) while touching a held, resting flipper within
	-- CradleZone x Length of its pivot, so a cradled ball settles in the V
	CradleDamping = 10,
	CradleZone = 0.35,
}

T.Nudge = { Accel = 24, MaxAssistSpeed = 70, Deadzone = 0.15 }

T.Bumper = { Kick = 170, KeepTangent = 0.9, Cooldown = 0.12, Points = 100, GiantMult = 2, SoftRestitution = 0.7 }
-- GDD 26.10: every Post circle scores. MinApproach (engineer addition) keeps a ball rolling along a post from
-- spamming PostHit; the server also caps hits at Validation.HitMaxPerSec.
T.Post = { Points = 25, Cooldown = 0.12, MinApproach = 25 }
T.NestSkull = { Points = 250 }
T.Sling = { Kick = 150, KeepTangent = 0.9, MinApproach = 25, Points = 50 }
T.ShrinkKickMult = 1.3

T.Plunger = {
	RestPos = Vector2.new(98, 14),
	ChargeTime = 1.0,
	ChargeTimeGame1 = 1.6,
	MinCharge = 0.15,
	SpeedMin = 140,
	SpeedMax = 300,
	-- M1 calibration (Checks.calibrateSkill): R1 is unreachable from the plunger (one 0.25-wide sliver at 257.5), R2 is
	-- reachable. Reported to the game-designer as a DESIGN ISSUE; the lanes below are applied meanwhile.
	SkillLanes = { 2, 3, 4 },
	SkillWindow = { [1] = { 0.76, 0.84 }, [2] = { 0.62, 0.70 }, [3] = { 0.48, 0.56 }, [4] = { 0.34, 0.42 } },
	SkillWindowGame1 = { 0.45, 0.85 },
	SkillLaneGame1 = 2,
	SkillSpeed = { [1] = 0, [2] = 275.75, [3] = 262.5, [4] = 245.5 }, -- Checks.calibrateSkill(): centre of the widest run; 0 = unreachable
	SkillShotTime = 4.0,
	SkillShotPoints = 5000,
	IdlePromptTime = 8,
	AutoLaunchTime = 20,
	AutoLaunchCharge = 0.6,
	AutoLaunchRecentInput = 90,
}

T.Game = {
	BallsPerGame = 3,
	MaxExtraBalls = 1,
	BallSave = 8,
	BallSaveFirstBall = 15, -- GDD 26.11: the account's first ball ever (replaces BallSaveGame1 = 20)
	BallSaveRelaunchAt = 0.5,
	BallSaveAutoLaunchAt = 0.8,
	BallSaveCharge = 0.75,
	DrainY = 6,
	DrainAnimTime = 0.6,
	BallReadyAt = 0.9,
	RelaunchReady = 1.0,
	GameOverDelay = 0.6,
	GameOverCardTime = 1.5,
	KickbackSpeed = 240,
	-- engineer addition (QA-08): inward aim of each kickback shot in degrees from straight up-table (L: +x, R: -x)
	KickbackAimDeg = { L = 0, R = 2 }, -- R: 1-4 deg return to the playfield (sweep, round 1); 0 and >= 7 loop or drain at once
	VerdictTimeout = 3, -- client: no BallSave/BallReady/GameOver this long after a Drain -> Play("Resync")
}

-- GDD 24.3 T2: one-way outlane gates; TipX is the distance from the centre line (the right side mirrors).
-- GDD 26.6 removes them; T1 sweep (Competent, 3 seeds x 200, BumperC in): len 26 no gates 40.9 s; len 24 no gates
-- about 27 s; len 24 gates 38.9 s; len 25 gates 45.1 s; len 25.5 gates 53.3 s (1200 balls); len 26 gates 60.4 s
-- (1200 balls, outlanes 63% of drains). Kept until the designer rules (DESIGN ISSUE, round-2 T1).
T.OutlaneGate = { TopY = 130, TipX = 87, TipY = 124 }

T.Roar = { LanePoints = 500, RelitPoints = 100, CompletePoints = 2000, MaxMultiplier = 5, LaneChange = false }

T.Ramp = {
	-- round-1 F03 (GDD 24.3 T4 replaced): with the side mouth (Layout RAMP_SIDE_Y 155) the left-cradle window is
	-- 8 steps at 172-180 and 3 at 184; 180 is the highest that keeps >= 6. Must stay below 194 (RAMP_PATH[2].Y).
	MakeY = 180,
	RideTime = 1.1,
	ExitPos = Vector2.new(-52, 256),
	ExitVel = Vector2.new(95, -20),
	Points = 2500,
	ComboPoints = 5000,
	ComboWindow = 8,
}

T.Nest = {
	MaxRadiusToEnter = 2.0,
	EyeAnglesDeg = { 232, 308 },
	EyeHalfWidthDeg = 13,
	TunnelTime = 0.5,
	EggTimes = { 0.9, 1.7, 2.5 },
	EggMinGap = 0.3,
	ExitAfterLastEgg = 0.8,
	ExitPos = Vector2.new(0, 210),
	ExitVelX = { -45, 45 },
	ExitVelY = -100,
	Cooldown = 8,
}

T.Camera = {
	FovDesktop = 60,
	FovTouch = 70,
	BlendY0 = 100,
	BlendY1 = 140,
	DistMin = 45,
	DistMax = 160,
	Low = { FocusY = 58, FocusYTouch = 54, FocusXFactor = 0.25, PitchDeg = 54, HalfWidth = 82, HalfWidthTouch = 76 },
	Up = {
		FocusXFactor = 0.5,
		PitchDeg = 42,
		HalfWidth = 72,
		HalfWidthTouch = 68,
		LeadBase = 10,
		LeadPerSpeed = 0.08,
		LeadMin = -20,
		LeadMax = 15,
	},
	SpringHzX = 5,
	SpringHzY = 4,
	CatchUpHz = 12,
	SafeBox = 0.8,
	FocusXClamp = 40,
	FocusYMax = 270,
	PlungerFocusX = 30,
	RampFollowBack = 30,
	RampFollowUp = 12,
	RampBlendBack = 0.4,
	FramingMargin = 0.05, -- M1 criterion 6
}

T.Net = {
	BallReportHz = 15,
	OrbStreamHz = 15,
	InterpDelay = 0.1,
	ExtrapolateMax = 0.1,
	SnapDistance = 40,
	RemotesTimeout = 30,
}

return T
