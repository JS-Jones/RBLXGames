--!strict
--[[
	Config: every number in Coo & Carry (owner: gameplay-engineer; contract §12). Names follow gdd.md §18; the GDD
	(and decisions.md / advice.md) win. Engineering-only numbers (slack, rates, LOD) are marked "eng".
	Town centres here are the GDD's; Shared/Layout (world-builder) holds the built anchors and wins for positions.
]]

local V = Vector3.new

local Config = {}

Config.Version = 1

---------------------------------------------------------------- flight (gdd 4)
Config.Flight = {
	MaxH = 55, -- Wings I, empty
	AccelH = 80,
	FillAccel = 0.2, -- eng: horizontal accel x (1 - FillAccel x fill): a full tower winds up a little slower
	FillFlap = 0.25, -- eng: flap impulse x (1 - FillFlap x fill)
	TurnRate = 300, -- deg/s
	Drift = 10,
	Waddle = 16,
	Climb = 30,
	ClimbAccel = 90,
	FlapImpulse = 18,
	Sink = 6, -- glide sink (open-world glides carry)
	SinkAccel = 30,
	GroundSink = 6,
	FillSlow = 0.35, -- speed x (1 - FillSlow x fill)
	Ceiling = 600,
	Bounds = 1450, -- soft EdgePush wall at |x|, |z| > Bounds
	GroundHalf = 1500,
	EdgePush = 30,
	OverDecel = 35, -- eng: studs/s^2 back down to max after a ribbon (a glide out of the wind)
	RootSize = 2.6,
	LookDrop = 1.3,
	GroundProbe = 2.2,
	PitchMax = 25,
	BankMax = 30,
	HoverBrake = 60, -- eng: near a perch pad with no stick the bird brakes to a hover (perching needs < Perch.Speed)
}

Config.Dash = {
	Mult = 2.5,
	Time = 0.3,
	EaseOut = 0.2,
	Cooldown = { 3.0, 2.7, 2.4, 2.1, 1.8 }, -- by Wings tier
	Tolerance = 0.15,
	DoubleTap = 0.25,
	GuardTime = 0.35,
	FovKick = 8,
}

-- the Dive (decision 38): hold DASH after the dash = tuck and dive; release = swoop out (no stamina, any cooldown)
Config.Dive = {
	Hold = 0.2, -- s of holding DASH before the tuck (a tap is only a dash); after a dash the tuck starts as it ends
	Sink = 70, -- studs/s down at full tuck, empty tower
	FillSink = 0.3, -- x (1 + FillSink x fill): a fuller tower drops faster
	Accel = 110, -- studs/s^2 into the dive
	Speed = 1.4, -- forward target x the current max speed (fill-slowed, never above a ribbon's)
	AccelH = 45, -- studs/s^2 of forward gain while diving
	Turn = 0.75, -- turn rate x in the dive ...
	FillTurn = 0.4, -- ... x (1 - FillTurn x fill): a fuller tower turns wider
	PullAccel = 150, -- studs/s^2: the automatic pull-out's braking curve over the ground, roofs and perch pads
	PullFloor = 7, -- studs above the floor where the pull-out finishes (vy 0)
	PadRange = 30, -- eng: perch pads within this flat distance count as the floor
	Probe = 160, -- eng: the client's down-ray for roofs
	Swoop = 1.0, -- s the extra forward speed is kept after letting go
	SwoopPull = 130, -- studs/s^2: vertical speed back to SwoopLift on release
	SwoopLift = 6, -- studs/s up at the end of the swoop
	GuardGrace = 1.5, -- s after Diving goes off the Guard still allows dive speeds
	Fov = 14, -- the camera widens ...
	CamPitch = 16, -- ... and tips down (degrees) at full tuck
}

Config.Stamina = {
	Max = { 120, 140, 160, 180, 200 }, -- by Wings tier
	Drain = 10, -- per s while climbing
	FillDrain = 0.5, -- drain x (1 + FillDrain x fill)
	Regen = 20,
	PuffedResume = 30,
	Smoke = 30, -- [4B]
}

---------------------------------------------------------------- sky (gdd 3)
Config.Sky = {
	CloudLineY = 180,
	RibbonMult = 2.0,
	RibbonY = { 200, 280 },
	RibbonCover = 0.75, -- the middle 75 % of each town-to-town line
	RibbonGap = 30, -- the two lanes (one each way) are 30 apart
	RibbonWidth = 10,
	RibbonPlateauClear = 260, -- eng: lanes end at least this far from a raised (plateau) town's centre (Cheese Mountain r 175)
	RibbonAlign = 0.6, -- eng: heading . lane dir >= this = "in its direction"
	RibbonPull = 6, -- eng: studs/s lateral pull toward the lane's centre line (the wind holds you in)
	ThermalLift = 25, -- decision 47: studs/s up inside a column, no stamina
	ThermalTop = 280,
	ThermalRadius = 20, -- columns 40 across
}

---------------------------------------------------------------- world (gdd 3; Layout wins for built positions)
Config.World = {
	Towns = {
		Crumbsby = { center = V(0, 0, 850), safe = 220 },
		Millwhistle = { center = V(-1000, 0, 250), safe = 220 },
		Gullhaven = { center = V(1000, 0, 250), safe = 220 },
		Saucerton = { center = V(600, 0, -850), safe = 220 },
		Rindleford = { center = V(-650, 230, -800), safe = 300 },
	},
	TownOrder = { "Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford" },
	Roost = { center = V(320, 10, 1050), safe = 200 },
	WindyHill = V(-100, 50, 1350),
	HawkCrag = V(480, 0, -300), -- Layout.Crag wins
	Scarecrow = V(0, 0, 0),
	SeaX = 1150,
	SeaLevel = -2, -- Layout.SeaY
	BoundsSlack = 60, -- eng: Guard snaps only this far past the soft wall
	CeilingSlack = 40,
	FallY = -40,
}

Config.Perch = { Radius = 6, Speed = 8, Slack = 2, BrakeRange = 10 }

---------------------------------------------------------------- crates (advice 7)
Config.Tower = { WeightPerCrate = 3, MaxCrates = 15, PopUp = 3, CrateHeight = 1.2, CameraPullPerStud = 0.6 }

---------------------------------------------------------------- trading (gdd 5)
Config.Goods = {
	-- V = the sell base at an adjacent buyer; a far buyer (> FarDistance from the maker) pays V x FarPremium
	-- (gdd 5 table: e.g. Crusts sell 9 in Millwhistle, 9 x 1.35 = 12.15 in Rindleford; economy.py want_v)
	Order = { "Crusts", "Seeds", "Fish", "Teacups", "Cheese" },
	Crusts = { town = "Crumbsby", B = 5, V = 9, weight = 1, pileMax = 120, bubbleMax = 90, code = "C", wants = { "Millwhistle", "Rindleford" } },
	Seeds = { town = "Millwhistle", B = 5, V = 9, weight = 1, pileMax = 120, bubbleMax = 90, code = "S", wants = { "Crumbsby", "Gullhaven" } },
	Fish = { town = "Gullhaven", B = 6, V = 10, weight = 1, pileMax = 110, bubbleMax = 80, code = "F", wants = { "Saucerton", "Millwhistle" } },
	Teacups = { town = "Saucerton", B = 7, V = 12, weight = 1, pileMax = 100, bubbleMax = 75, code = "T", wants = { "Gullhaven", "Rindleford" }, fragile = true },
	Cheese = { town = "Rindleford", B = 12, V = 20, weight = 2, pileMax = 60, bubbleMax = 45, code = "H", wants = { "Saucerton", "Crumbsby" } },
	FarPremium = 1.35,
	FarDistance = 1500,
	BuyMult = { 1.5, 0.7 },
	SellMult = { 0.5, 0.7 },
	PileRefill = 180,
	BubbleRefill = 150,
	ImpactCap = 30,
	ImpactWindow = 60,
	PersonalStick = 60, -- [4B]
	ChuteStep = 0.12,
	MinPrice = 1,
	MaxBuy = 64, -- eng: the Buy remote's n range (0 = FILL)
}

-- a brand-new profile's coins, so the intro's first FILL (6 Crusts, ~24) is affordable (DESIGN ISSUE raised: gdd has none)
Config.Start = { Coins = 30 }

-- FULL DELIVERY (decision 42): a letter + wanted goods sold in the same town visit = postage and tip x Mult
Config.Full = { Mult = 2, Window = 60, MinWeight = 3, Margin = 80 } -- Margin (eng): studs past the Safe Roof that still count as the town (outlying sills)

Config.Flash = { Gap = { 90, 120 }, Length = 60, Mult = 2, CapWeight = 20 }

---------------------------------------------------------------- upgrades (gdd 6)
Config.Satchel = {
	{ cap = 6, tubes = 1, cost = 0 },
	{ cap = 10, tubes = 1, cost = 300 },
	{ cap = 15, tubes = 2, cost = 1000 },
	{ cap = 22, tubes = 2, cost = 2800 },
	{ cap = 32, tubes = 3, cost = 7500 },
	{ cap = 45, tubes = 3, cost = 20000 },
}
Config.Wings = {
	{ speed = 1.00, cost = 0 },
	{ speed = 1.08, cost = 1200 },
	{ speed = 1.16, cost = 4000 },
	{ speed = 1.24, cost = 11000 },
	{ speed = 1.32, cost = 28000 },
}
Config.Roost = {
	{ name = "Twig", cost = 0 },
	{ name = "Nest", cost = 800 },
	{ name = "Loft", cost = 3500, letterPay = 0.15 },
	{ name = "Dovecote", cost = 12000, orderPay = 0.10 },
}
Config.RankStep = 0.25

---------------------------------------------------------------- mail (gdd 7)
Config.Letters = {
	ParcelSatchel = 2, -- decision 49: parcel letters only from Satchel II
	PostageBase = 2,
	PostagePer = 1 / 80,
	TipShare = 0.6,
	ParBase = 12,
	ParFill = 0.6,
	ParcelChance = 1 / 3,
	ParcelLocal = 0.8,
	ParcelShare = 0.5,
	ParcelMult = 1.5,
	OnWay = 0.75,
	MinDistance = 600,
	ReplyChance = 0.5,
	ArcTipMult = 2,
	ArcFinale = 100,
	SecondCopyDelay = 30,
	OfferRefill = 15,
	OfferLife = 120,
	ReturnLock = 60,
	SillRadius = 8,
	ReadSeconds = 4,
	ReadingRange = 200, -- eng
	OnWayAngle = 25,
	ArcSlots = 2, -- eng: story letters take board slots 1..2 at most (slot 3 is always a one-off)
}

---------------------------------------------------------------- loose items (gdd 8, advice 8)
Config.Loose = {
	CrateFall = 20,
	LetterFall = 6,
	CatchRadius = 5,
	CrateWindow = 4,
	LetterWindow = 8,
	HeadStart = 1,
	NpcSellMult = 0.7,
	PopSpeed = 25,
	PopDecay = 1.5, -- eng: horizontal speed decays at this rate (1/s)
	LagCap = 0.25, -- eng: covers a 250 ms one-way phone lag
	CullSpeed = 500, -- eng: a bird farther than this x (step + LagCap) + slack from a crate can't catch it (server cost)
	SlackPerSpeed = 0.03, -- eng
	SlackCap = 6, -- eng
	Max = 30, -- eng
	CatchHz = 30, -- eng
}

---------------------------------------------------------------- hawks (gdd 9, decision 17)
Config.Hawks = {
	Base = 2,
	PerHighBirds = 3,
	Max = 6,
	Gap = 30, -- G5 with the Dive (decision 38): 0.89 dives per loaded high trip on the trader's real routes (test 100; 18 gave 1.4)
	LoadRef = 30,
	MinGap = 12,
	Telegraph = 1.5,
	DodgeWindow = { -0.7, 0.1 },
	ReentryBack = V(0, 60, 140), -- appear this far behind (+z local) and above the target, off screen
	LagCap = 0.25, -- covers a 250 ms one-way phone lag (advice 2)
	FledgeSafe = 180,
	KnockDown = 20,
	PopsBig = 24,
	DodgeCoins = 5,
	CircleRadius = 90, -- eng: idle hawks circle the Crag
	CircleSpeed = 40, -- eng
	LeaveSeconds = 3, -- eng: after a dive the hawk flies off, then rests
}

---------------------------------------------------------------- the Snatch (gdd 10, decision 18)
Config.Snatch = {
	LockRange = 30,
	LockCone = 35,
	EyeRange = 40,
	PushRange = 100, -- EyeRange + 60 (advice 3)
	Lunge = 0.4,
	CounterWindow = 0.42, -- gdd 10 says 0.5, but gdd 2 wants 40-60 % success vs 0.25-0.6 s reactions while every <= 0.4 s
	-- reaction counters: 0.5 measured 25 %; 0.42 meets both (G4 design fix, logged in the report)
	CounterIgnoresCooldown = true,
	HitRange = 10,
	Dizzy = 2,
	DizzySpeed = 0.5,
	Ruffled = 45,
	PairCooldown = 300,
	MinCarry = 3,
	MissCooldownMult = 2,
	FledgeSeconds = 600,
	LagCap = 0.5, -- eng: 2 x lag up to 250 ms one-way (advice 2: the counter grace is the round trip)
	Interp = 0.1, -- eng: the client renders other birds this far behind
	ConeSlack = 10, -- eng
	RangeSlack = 6, -- eng
	SlackPerSpeed = 0.04, -- eng
	SlackCap = 6, -- eng
	LaneInner = 220, -- decision 47: during a Big Order the Snatch also works 220-450 studs from the bell town, any height
	LaneOuter = 450,
}

---------------------------------------------------------------- NPC Postbirds (gdd 11)
Config.Npc = {
	Count = { { maxPlayers = 6, n = 3 }, { maxPlayers = 10, n = 2 }, { maxPlayers = 12, n = 1 } },
	Satchel = 15,
	Pause = 10,
	HighShare = 0.5,
	BigOrderUnits = 2, -- decision 40 (was 4: solo orders filled 96 %)
	BigOrderArrive = { 60, 150 },
	LowY = 120, -- eng
	HighY = 240, -- eng (inside the ribbon band)
	React = { 0.25, 0.6 }, -- eng: seeded counter reaction (gdd 2)
	DodgeChance = 0.3, -- eng: a Postbird dodges a hawk this often
	Coins = 200, -- eng: a Postbird's starting purse (it buys from the real piles)
	Speed = 1.0, -- eng: Wings I
	Climb = 30, -- eng: studs/s up or down between cruise height and a pad
	ArriveRadius = 4, -- eng
}

---------------------------------------------------------------- Big Order (gdd 12)
Config.BigOrder = {
	Gap = 480,
	Length = 180,
	NeedBase = 12,
	NeedPer = 6,
	NeedCapPlayers = 8,
	Mult = 2,
	First = 1.5,
	Podium = { 0.25, 0.15, 0.10 },
	Fill = 0.2,
}

---------------------------------------------------------------- home, sea, respawn, intro (gdd 13, 15, 16)
-- crumb trails (gdd 3 low-sky course; decision 47): one per town pair on the low waypoint line, per player
Config.Crumbs = {
	PerTrail = 20,
	PerCoin = 5, -- +1 coin per 5 crumbs
	Radius = 6, -- eng: catch radius (swept)
	Respawn = 90, -- eng: s until a crumb you took comes back (for you)
	From = 0.3, -- eng: the trail runs over the middle 30-70 % of the route
	To = 0.7,
	MinClear = 25, -- eng: at least this above the ground
	FallbackY = 90, -- eng: no Layout waypoints: this high on the straight line
	Hz = 10, -- eng
}
Config.Home = { Channel = 3, Cooldown = 30, UnstuckCooldown = 60 } -- Unstuck: Roblox's Reset button (core gate)
Config.Sea = { Bounce = 40, Cooldown = 1.5 }
Config.Respawn = 3
Config.Intro = {
	HawkAt = 60,
	ScriptedGap = 60,
	RingRadius = 12, -- the ring's opening (Theme.World.IntroRing.Diameter 24)
	LeaveRadius = 12, -- eng: the intro letter's par clock starts when the bird leaves the basket
	Length = 150, -- eng: the intro's hint script stops after this (the scripted dive has happened by then)
	WatchHz = 2, -- eng: how often the just-in-time hint triggers are checked
	HintQuiet = 1, -- eng: no hint in the last second before a hawk hits (held back, sent after)
	StaminaClimb = 10, -- eng: the Stamina hint: climbing faster than this (studs/s) ...
	StaminaFor = 1.5, -- eng: ... for this long
	RibbonNear = 150, -- eng: the Ribbon hint: within this of a wind ribbon, at ribbon height (-60)
}

---------------------------------------------------------------- engineering
Config.Guard = {
	Enforce = true, -- G5: on (test 100: 0 flags for honest bot flight over 3 x 45 min + sky runs); advice should-fix
	SuspectSecs = 3,
	Hz = 10,
	Slack = 1.5,
	CapSeconds = 2,
	Strikes = 2,
	TeleportNear = 10,
	TeleportGrace = 1.5,
	LaneGrace = 1, -- eng: ribbon headroom this long after leaving a lane (core gate)
	CarryFade = 3.5, -- eng: then the lane's speed headroom fades at this (Flight.OverDecel x 0.1, the swoop's fade)
	BurstSeconds = 1.5, -- eng: one check may carry at most this much stalled travel on top of its own dt
}
Config.Actors = { RingSeconds = 1, PingIsRTT = true }
Config.Net = { PriceHz = 2, StreamHz = 10, ActorDrawRange = 900, PrefetchRange = 1100, PrefetchEvery = 20 }
Config.View = { TowerWobbleRange = 150, TowerStaticRange = 500 }
Config.Cam = {
	Back = 15,
	Up = 5,
	Down = 12,
	Fov = 75,
	FovFast = 8, -- eng: + FOV at ribbon speed (speed feel)
	Lag = 0.22,
	Recenter = 1.5,
	OutEase = 0.3, -- eng: after a wall hit the camera eases back out over about this (in is instant)
	OrbitSens = 0.3,
	PadOrbit = 180,
}
Config.Buttons = { Flap = 120, Dash = 96, Home = 64 }
Config.Birds = { Hz = 20, SpawnUp = 4 }
Config.Kit = { StoreName = "CooCarry_v1" }

return Config
