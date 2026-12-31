--!strict
--[[
	Config: every tunable number in Mega Ball Drop, rev 4 (owner: gameplay-engineer). Pure data; every agent reads it.
	Sources: design/gdd.md rev 4 and design/contract.md rev 4 (§1, §6). Geometry (positions) lives in Shared/Layout.
	Nobody hard-codes a number that is here. QA tunes the Sim / Rings / Cup / Jackpot / Training blocks.
]]

local Config = {}

Config.Ball = {
	Radius = 2.5, -- the Mega Ball is 5 studs across
}

-- Prize Bins, left -> right (index 1..11, centred at x = -50..50, each 10 wide). A ball lands below LandY.
Config.Bins = {
	Mult = { 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 },
	Width = 10,
	LandY = 6,
}

-- The 10 floors (gdd rev 10 §4, §14: fast to the middle of the tower). Y = deck top; SpawnY = ball spawn centre (mid-gap); Mult = floor multiplier;
-- Cost = Tickets to buy it (in order, kept forever; rev 8: floors are BOUGHT, not unlocked by Speed);
-- Gem = the ring hanging just below it.
Config.Floors = {
	{ Name = "Tippy Toes", Y = 40, Mult = 1, Cost = 0, Gem = "Golden" },
	{ Name = "Treetops", Y = 71.5, Mult = 2, Cost = 3e3, Gem = "Emerald" },
	{ Name = "Rooftop Rush", Y = 95, Mult = 3, Cost = 150e3, Gem = "Ruby" },
	{ Name = "Cloud Hopper", Y = 119, Mult = 5, Cost = 1.5e6, Gem = "Obsidian" },
	{ Name = "Cloud Nine", Y = 143, Mult = 8, Cost = 15e6, Gem = "Diamond" },
	{ Name = "Jet Stream", Y = 167, Mult = 12, Cost = 300e6, Gem = "Sapphire" },
	{ Name = "Thin Air", Y = 191, Mult = 18, Cost = 10e9, Gem = "Amethyst" },
	{ Name = "Edge of the Sky", Y = 215, Mult = 27, Cost = 250e9, Gem = "Moonstone" },
	{ Name = "Moonwalk", Y = 239, Mult = 40, Cost = 5e12, Gem = "Stardust" },
	{ Name = "Star Summit", Y = 263, Mult = 60, Cost = 100e12, Gem = "Rainbow" },
}
-- rev 4-7: the Speed level that unlocked floor k. Used ONLY by the rev 5 save migration (floorsOwned) and mirrored as
-- Floors[k].Speed (DEPRECATED: read by older client/world code until they move to Cost; nothing on the server).
Config.LegacyFloorSpeed = { 1, 6, 9, 12, 17, 25, 35, 44, 54, 65 }
-- rev 8 (dense shafts): the ball spawns 5 above the deck top (overhead release) so it clears the rows at Y + 1 and
-- Y + 9; floor 1 keeps 2.5 (between the bottom board rows 38 and 46).
for k, f in Config.Floors :: { any } do
	f.SpawnY = f.Y + (if k == 1 then 2.5 else 5)
	f.Speed = Config.LegacyFloorSpeed[k]
end
Config.FloorCount = #Config.Floors
Config.FirstVisit = { Share = 0.25 } -- the first drop from floor k pays Share x its Cost (rev 8)
-- Older modules (world-builder Anchors) read Config.Decks: the same table.
Config.Decks = Config.Floors

-- Ring shafts above Mid: floor k (3..10) has a lower row at Y - Lower, an upper row at Y - Upper, and its ring at Y - Ring.
-- rev 8: dense shafts. Peg rows every 8 studs like the bottom board: 80 and 88 (floor 3's shaft), then Y_j + Rows
-- for j = 3..9 (floor j + 1's shaft); alternate rows 10 pegs (x -45..45) / 9 pegs (x -40..40). Ring k >= 3 at Y_k - Ring
-- (= Y_(k-1) + 13, 4 studs from the rows on each side, like Golden on the bottom board).
Config.Shaft = { Ring = 11, Rows = { 1, 9, 17 }, Low = { 80, 88 } }

Config.Rail = {
	Speed = 10, -- rev 8: studs/s, ping-pong over XMin..XMax (a 10 s leg); NEVER stops, also while pouring
	XMin = -50,
	XMax = 50,
	LeaveDistance = 25,
	LeaveTime = 1.5,
}

Config.Pour = {
	Rate = 5, -- rev 8b (owner note): one ball every Gap = 0.2 s while DROP is held (16 reps = 3.2 s, a 32-stud sweep)
	Gap = 0.2,
	PauseRail = false, -- rev 8 (owner): the rail keeps moving while you pour
	-- owner patch 3: one REAL ball per ball up to Reps = 75 per pour (above: M = 75 weighted reps). Gap 0.2 s for the
	-- first GapFirst balls, then compressed so the last ball leaves by MaxPourTime s (never below GapMin).
	Reps = 75,
	RepsMin = 16, -- the dynamic cap never goes below this (the rev 8 weighted pour)
	GapFirst = 16,
	MaxPourTime = 6,
	GapMin = 0.05,
	PerPlayer = 80, -- live parent balls per player (Splitter children have their own allowance: Split.ChildCap)
	PerServer = 700, -- live balls per server (round robin; children included)
	-- the dynamic cap: a new drop gets the largest M (RepsMin..Reps) whose ball rate fits the room left under
	-- PerServer, the sim budget (SimMsPerFrame x 60 per s at the measured ms/ball) and BytesPerClient (every client
	-- receives every ball), shared among the drops pouring now
	SimMsPerFrame = 8,
	BytesPerClient = 25000,
	BusyAfter = 1,
	AfkAfter = 20,
}

Config.Sim = {
	Step = 1 / 240,
	Gravity = 110,
	Restitution = { Peg = 0.3, Kicker = 0.6, Wall = 0.35, Divider = 0.3, Floor = 0.2, Cup = 0.3 },
	PegKeep = 0.8,
	Split = { MinNy = 0.45, VxMin = 8, VxMax = 14, TipCentre = 0.6, ShaftAbove = 74, ShaftKeep = 0.8, ShaftVxMin = 10, ShaftVxMax = 30 },
	PegJitter = 0.08,
	MaxSpeed = 60, -- clamped at contacts
	MaxFall = 60, -- terminal speed in free flight (a Cruise event, kind 12)
	BounceMin = 4,
	HitCooldown = 0.2,
	SpawnJitter = 0.6,
	KeyHz = 12,
	TipNormal = 0.97,
	TipSpeed = 1.5,
	SteerHz = 10,
	StuckSpeed = 1.5,
	NudgeAt = 4,
	NoProgress = 2,
	KeySlowAfter = 60,
	NudgeSpeed = 12,
	SettleAt = 25, -- rev 8: dense floors fall longer (Wire time limit 32.7 s)
	MaxEvents = 240, -- rev 8 (u8 nEvents <= 255)
	FrameBudgetMs = 4,
	BusyBudgetMs = 8, -- the sim budget while more than BusyQueue jobs are queued (advisor #6)
	BusyQueue = 20,
	MaxJobsPerStep = 200,
}

-- Gem rings (gdd §7). Ring k ping-pongs over XMin..XMax at Speed (studs/s of machine time) from X0 heading Dir at tau 0.
Config.Rings = {
	Radius = 4.5, -- pass radius (O 9)
	XMin = -45,
	XMax = 45,
	GoldenScale = 1.5, -- Golden Hour
	ReachStep = 0.4, -- Ring Reach: +0.4 studs per level above 1
	List = {} :: { { Name: string, Speed: number, X0: number, Dir: number } },
}
for k = 1, 10 do
	table.insert(Config.Rings.List, {
		Name = Config.Floors[k].Gem,
		Speed = 3.0 + 1.2 * (k - 1), -- rev 8: ten distinct speeds 3.0 .. 13.8
		X0 = -45 + (k * 37) % 90,
		Dir = if k % 2 == 0 then -1 else 1,
	})
end

-- The server-wide slow time warp (Ring Slow).
Config.Warp = { Lead = 1.5, Factor = 0.4, Duration = 20 }

Config.Cup = {
	Y = 9,
	Opening = 7,
	Outer = 9,
	WallBottom = 7,
	WallTop = 11,
	WallRadius = 0.5,
	JackpotY = 10.5,
	XMin = -48,
	XMax = 48,
	Speed = 2.4, -- base drift, machine time
	DashSpeed = 60, -- the dash runs in WALL time
	DashDelay = 0.3, -- CupDashT0 >= now + this
	DashLead = 1.2, -- the cup must arrive this long before the ball crosses the rim ...
	DashLeadFrac = 0.5, -- ... or, on short falls (Low ~2 s), this share of the time left before the rim ...
	DashLeadMin = 0.6, -- ... but never less than this (DESIGN ISSUE: 1.2 s can't fit a 2 s Low fall)
	DashHold = 0.5, -- s after the ball lands
	DashBack = 1.5, -- s of the timed blend back to the base path
	NearMiss = 6, -- a gold ball landing this close to the cup = "SO CLOSE!"
}

Config.Jackpot = {
	Per = 0.005, -- rev 9 (QA-26): p = min(Cap, Per * S), S = the running SUM of rings over the drop's balls (home = HomeRing.Count)
	Cap = 0.06,
	CapBoosted = 0.12, -- with Golden Hour and/or Lucky Cup
	Golden = 2,
	Lucky = 2,
	SteerGains = { 14, 24, 36, 48, 60 },
	SteerRows = 3, -- steering only in the bottom rows (below row SteerRows' y + 4)
	MaxSearch = 8,
	SearchLead = 0.12, -- the dash is planned this long ahead of DashDelay, so the search (spread over frames) fits
	PendingMax = 3, -- held jackpots per player (not saved)
	LuckyDrops = 3, -- Lucky Cup: this many drops at x Lucky
}

Config.Pay = {
	Jackpot = 1000,
	BinPowerStep = 0.25,
	Supersize = 0.5,
	Fever = 2,
	SplitMax = 6, -- Mega Split: at most 6 doublings (x64)
	SinkMax = 2 ^ 53, -- int64 sinks (IntValues, ODS) clamp here; the balance never does
}

-- Upgrade costs: Base * Growth^(L - 1) to go from L to L + 1; Max = max level.
-- patch 4 (owner: "raise all the prices significantly"): Base x5-10 and a steeper Growth, so level 10 costs ~x15-40
-- and level 30+ costs x100s of the patch-3 price (was 50/2.0, 200/2.1, 500/2.2, 5000/3.0).
Config.Upgrades = {
	Order = { "ballValue", "pegBonus", "binPower", "ringReach" },
	ballValue = { Base = 250, Growth = 2.25, Max = 100 },
	pegBonus = { Base = 1000, Growth = 2.35, Max = 100 },
	binPower = { Base = 3000, Growth = 2.45, Max = 100 },
	ringReach = { Base = 50e3, Growth = 3.5, Max = 11 },
}

Config.Training = {
	XpBase = 20,
	XpExp = 1.15,
	XpEarly = { [3] = 25, [4] = 30 }, -- owner 2026-12-13/14: fast levels 4 and 5 for the tutorial (XP 3->4, 4->5; was 70, 98, then 45, 60)
	WalkBase = 16, -- rev 8: WalkSpeed = 16 + 1.0 (L - 1) up to WalkKnee, then + 0.5 per level, cap 56
	WalkPer = 1.0,
	WalkKnee = 11,
	WalkPer2 = 0.5,
	WalkMax = 56,
	StrengthPerBall = 0.01, -- Strength XP per stud = 1 + this * (N - 1), at most StrengthXpMax
	StrengthXpMax = 3,
	BallsDiv = 40, -- balls(L) = L + floor(L^2 / BallsDiv)
	SampleEvery = 0.1,
	SampleCapBase = 1,
	DeckSlack = 2,
	PushEvery = 0.25,
}

Config.Stations = {
	XpMin = 2,
	XpDiv = 40, -- XP/s = max(XpMin, topFloorY / XpDiv) * Supersize bonus
	Reach = 3,
}

Config.Abilities = { BurstMult = 2 }

-- Golden Hour = a Kit round (KitConfig.rounds uses these): every Lobby + Round seconds, Round long.
Config.Golden = { Lobby = 240, Countdown = 5, Round = 60, Results = 5 }

-- Daily (kit): the 7-day streak and the challenge pool (gdd §10). { id, stat, target, reward }
Config.Daily = {
	Streak = { 1e3, 5e3, 25e3, 100e3, 500e3, 2e6, 10e6 },
	PerDay = 3,
	Pool = {
		{ id = "drops", stat = "drops", target = 20, reward = 2e3 },
		{ id = "pegs", stat = "pegs", target = 1000, reward = 2e3 },
		{ id = "rings", stat = "rings", target = 15, reward = 5e3 },
		{ id = "deep", stat = "deep", target = 3, reward = 10e3 },
		{ id = "fever", stat = "fever", target = 1, reward = 5e3 },
		{ id = "afk", stat = "afk", target = 120, reward = 2e3 },
		{ id = "topfloor", stat = "topfloor", target = 5, reward = 10e3 },
	},
}

Config.Social = { PerFriend = 10, Cap = 30 }

-- rev 7 (gdd §16): the rotating server events ride on the Golden kit rounds (one event per round, in this order).
Config.Events = { Order = { "GoldenHour", "BallRain", "RingRush" }, RainBalls = 2, RushSpeed = 0.5, RushScale = 1.25 }

-- rev 7 (gdd §17, contract-monetization §2): Robux. id 0 = not created yet (inert; the store shows "Soon").
-- tools/create_products.py writes the real ids here. Pack grants = max(base, avg x the last-10 average drop), raw.
-- owner 2026-12-31: every pass and product price cut in half (set on Roblox too, scripts/set_prices.py)
Config.Monetization = {
	Products = {
		TicketHandful = { id = 3742745171, robux = 9, base = 2e3, avg = 10 },
		TicketBucket = { id = 3742745199, robux = 39, base = 10e3, avg = 50 },
		TicketCrate = { id = 3742745224, robux = 124, base = 50e3, avg = 200 },
		TicketVault = { id = 3742745250, robux = 349, base = 250e3, avg = 700 },
		ServerFever = { id = 3742745272, robux = 24 },
		-- rev 10 §18.2: once per account, offered only in the first Offers.EarlyBird s after firstJoin (id 0 = not created)
		StarterBundle = { id = 3743199659, robux = 39, base = 100e3, avg = 100 },
	},
	Passes = {
		DoubleTickets = { id = 2116717516, robux = 199 },
		DoubleBalls = { id = 2117719383, robux = 174 },
		SpeedCoil = { id = 2117521352, robux = 49 },
		JumpCoil = { id = 2118409449, robux = 49 },
		FlyingCarpet = { id = 2117053412, robux = 149 },
		Vip = { id = 2118265419, robux = 99 },
		AllFloors = { id = 2116640319, robux = 499 }, -- owner 2026-12-11: owns all 10 floors at once (no first-visit windfall)
	},
	QuoteTtl = 300,
	PassRetry = 60,
	Ledger = 100,
	ReceiptStore = "MBD_Receipts_v1",
	VipBonus = 0.10,
	CarryMax = 8, -- carry multiplier cap (Ball Rain x Ball Burst x x2 Balls)
}

-- rev 10 offers (gdd §18.2-18.4): Starter Bundle early-bird window, its x2 boost and skin, the Daily Deal, can't-afford
Config.Offers = {
	EarlyBird = 86400, -- s after data.game.firstJoin (saved server time)
	BoostSecs = 1800, -- the Starter Bundle's x2 Tickets: counts down only while in game (saved)
	BoostMult = 2,
	Skin = "skin_sunburst", -- exclusive (never sold for Tickets)
	Deal = { Order = { "TicketBucket", "TicketCrate", "TicketVault" }, Bonus = 0.5 }, -- one pack per UTC day, +50%
	Packs = { "TicketHandful", "TicketBucket", "TicketCrate", "TicketVault" }, -- smallest first
	-- patch 4 (owner override): the pack prompts on EVERY can't-afford click; no time throttles (only "not mid-fall" and
	-- the CantAfford remote's rate limit). Delay = s between the click and the prompt.
	Afford = { Delay = 0.5 },
}

-- rev 7: pass tools (Speed Coil, Jump Coil, Flying Carpet)
Config.Tools = {
	SpeedMult = 1.25,
	SpeedCap = 62,
	JumpMult = 1.5,
	BaseJumpHeight = 7.2,
	CarpetTime = 3,
	CarpetCooldown = 8,
	CarpetArc = 12,
}

-- rev 7 (gdd §18): invite rewards
Config.Invite = {
	Base = 25e3,
	AvgMult = 10, -- rev 9 (QA-33): reward = min(max(Base, AvgMult x avg), RewardCap)
	RewardCap = 1e6,
	MinDrops = 10, -- the invitee must also make this many drops (and stay Stay s)
	Gift = 5e3,
	PerFriend = 5,
	Cap = 25, -- the % Tickets bonus cap (not the reward cap)
	Stay = 600,
	Window = 86400,
	DailyCap = 10,
	Store = "MBD_Invites_v5",
	Topic = "MBD_Invite",
	Names = 5,
}

-- Extra all-time boards (Game/Boards; Best Drop is the kit's Score top)
-- owner 2026-12-12: the Highest Floor board is replaced by a Tickets board (current balance, int64-clamped)
Config.Boards = { Size = 10, Refresh = 60, WriteEvery = 60, Tickets = "MBD_Tickets_v5", Supersize = "MBD_Supersize_v5" }

Config.Hype = { PerDrop = 1, PerReps = 6, MaxPerDrop = 5, PerPlayer = 12, Fever = 30, Spark = 0.25 }

-- UNLIMITED tiers (review round 1): cost Base x Growth^S in doubles (never clamped; only the int64 sinks clamp), bonus
-- 1 + Bonus x S. A tier whose cost passes Pay.BalanceCap (or overflows) is unreachable: MAX. MaxTier only caps BallTier.
-- patch 4 owner override (2026-12-13): the first Supersize in 5-10 min for a new player who follows the guide chain
-- (training Strength to 5 included), on the patch-4 upgrade prices. Pacing bot (tests/29, o.guide, 13 sim min):
-- Base 1e6 -> 6.0, 2e6 -> 7.6 / 6.3 / 8.2 (seeds 21 / 9 / 5), 3e6 -> 9.1 / 6.8 / 8.2, 5e6 -> 9.1 (seed 21). Later tiers x5.
Config.Supersize = { Base = 200e3, Growth = 5, Bonus = 0.5, MaxTier = 5 }

-- Mean seconds from release to each ring's y, per floor, TOP ring first (Fall.Arrive[floor][floor - k + 1]); measured by tests/12_ge_arrive
-- (Sim.measureArrive). The client's drop line predicts rings with these.
Config.Fall = {
	-- solid pegs (owner bug, no shaft ghosting; tests/12_ge_arrive on v68, 200 drops per floor)
	Arrive = {
		{ 0.58 },
		{ 1.18, 2.76 },
		{ 1.33, 2.52, 4.05 },
		{ 1.16, 2.47, 3.65, 5.21 },
		{ 1.16, 2.88, 4.19, 5.33, 6.91 },
		{ 0.85, 1.97, 3.64, 4.96, 6.13, 7.7 },
		{ 0.79, 1.85, 2.99, 4.75, 6, 7.2, 8.74 },
		{ 0.83, 1.61, 2.54, 3.65, 5.33, 6.64, 7.8, 9.35 },
		{ 0.89, 1.8, 2.6, 3.58, 4.62, 6.26, 7.58, 8.75, 10.32 },
		{ 0.65, 1.62, 2.42, 3.22, 4.21, 5.25, 6.92, 8.14, 9.28, 10.84 },
	} :: { { number } },
}

-- rev 8 floor elements (gdd §8; contract §1.1). Static colliders with scripted responses (deterministic, no clock).
-- pts = element points (x PegValue). New = the floor whose shaft introduces it (25% of its slots); Mix = 15% of slots
-- in higher shafts draw from earlier elements (not Portal / Vortex).
Config.Elements = {
	Peg = { pts = 1 },
	Bumper = { pts = 3, New = 3, r = 1.3, Speed = 30 },
	Spinner = { pts = 2, New = 4, Half = 2, r = 2, Kick = 22, Up = 4 }, -- r = Half: the round collider covers the spinning bar
	BouncePad = { pts = 2, New = 5, Half = 1.5, Tilt = 0.5, r = 0.4, Vx = 8, Vy = 20 },
	GoldPeg = { pts = 5, New = 6, r = 0.8 },
	Splitter = { pts = 0, New = 7, r = 1.0 },
	Portal = { pts = 4, New = 8, r = 1.6 }, -- a trigger (no collision); exit one row lower, another column
	CometPeg = { pts = 3, New = 9, r = 0.9, Mult = 1.5 },
	Vortex = { pts = 10, New = 10, r = 2.5, Hold = 0.8, Release = 15 }, -- a trigger; one per shaft
	Share = 0.25,
	ShareAt = { [3] = 1 } :: { [number]: number }, -- rev 9 (QA-28): Rooftop Rush's short shaft (19 slots) takes every free slot
	MixShare = 0.15,
	MaxKicks = 3, -- a scripted element (Bumper / Spinner / BouncePad) kicks one ball at most this often; then it's a peg
}
-- HOME RING (rev 9, QA-22): threading the ring right under your deck pays that ball x Mult, the home ring catches
-- Catch studs wider than the others, and it counts as Count rings in the jackpot sum S.
Config.HomeRing = { Mult = 4, Catch = 2.5, Count = 3 } -- the one solid-peg retune: x4, +2.5 studs (v69 aim fell to 1.23)
Config.Split = { Enabled = true, ChildCap = 16 } -- Splitter children: own allowance per player (16 live), the server cap 200

-- rev 8 GOALS board (gdd §13.1). avg = max(AvgMin, the last-10 average drop). Levels: every Every-th level, Mult x avg.
-- Count tracks: Steps (lifetime totals from data.game.stats) and Mults x avg. Floors / Supersize are info rows.
Config.Goals = {
	AvgMin = 1000,
	-- rev 9 (QA-25 gap fillers): stat milestones every 3 levels, denser drop / ring steps, a Best Drop x10 track
	Strength = { Every = 3, Mult = 3 },
	Speed = { Every = 3, Mult = 3 },
	Drops = {
		Steps = { 10, 25, 50, 100, 150, 200, 300, 400, 500, 750, 1000, 1500, 2000, 3000, 5000 },
		Mults = { 5, 5, 10, 15, 15, 20, 20, 25, 30, 40, 50, 60, 75, 100, 150 },
	},
	Rings = {
		Steps = { 10, 50, 100, 250, 500, 1000, 2000, 5000, 10000, 50000 },
		Mults = { 5, 10, 15, 20, 30, 40, 60, 80, 100, 200 },
	},
	Jackpots = { Steps = { 1, 5, 25, 100 }, Mults = { 20, 50, 100, 200 } },
	Bestdrop = { Steps = {} :: { number }, Mults = {} :: { number } }, -- 1K, 10K, ... 1e18 (each x10), 5 x avg
	Order = { "strength", "speed", "floors", "bestdrop", "drops", "rings", "jackpots", "supersize" },
	-- daily quest top-ups (the kit pays the fixed reward at once; the game adds up to k x avg)
	Quest = { drops = 10, pegs = 10, rings = 15, deep = 25, fever = 15, afk = 10, topfloor = 25 },
	Streak = { 5, 8, 12, 16, 20, 30, 50 }, -- day d of the streak pays max(fixed_d, Streak[d] x avg) (gdd §13.4)
}

-- rev 8: ball skins and trails as Wire indices (append-only; 0 = default / none). BallMsg.skin / .trail.
Config.Cosmetics = {
	Skins = { "skin_classic", "skin_sky", "skin_bubblegum", "skin_lime", "skin_lava", "skin_galaxy", "skin_chrome", "skin_prism",
		"skin_beachball", "skin_watermelon", "skin_disco", "skin_moonrock", "skin_blackhole", "skin_vipgold", "skin_sunburst" },
	Trails = { "trail_sparkle", "trail_comet", "trail_rainbow", "trail_lightning", "trail_starfall", "trail_cloudpuff",
		"trail_rocketflame", "trail_golddust" },
	-- owner 2026-12-13: shapes (shop "Shapes" tab). Visual only: the fall is still simulated as a ball, so a shape can
	-- never wedge between pegs. Wire u8 `shape` (1-based here; 0 = the plain Mega Ball).
	Shapes = { "shape_ball", "shape_cube", "shape_oval", "shape_octagon", "shape_smiley", "shape_star", "shape_diamond" },
}

-- owner 2026-12-13: equipped skin x trail x shape multiply every Ticket you win (folded into Robux.boost).
-- Skins and trails 1.1x .. 5x by price ("nothing too crazy"); shapes 1.25x .. 6x. Missing = x1.
Config.CosmeticMult = {
	skin_classic = 1, skin_sky = 1.1, skin_beachball = 1.2, skin_bubblegum = 1.2, skin_lime = 1.3,
	skin_watermelon = 1.5, skin_lava = 1.75, skin_disco = 2, skin_galaxy = 2.5, skin_chrome = 3, skin_prism = 3.5,
	skin_moonrock = 4, skin_blackhole = 5, skin_vipgold = 1.5, skin_sunburst = 1.5,
	trail_sparkle = 1.1, trail_cloudpuff = 1.25, trail_comet = 1.5, trail_rainbow = 2, trail_lightning = 2.5,
	trail_starfall = 3.5, trail_rocketflame = 5, trail_golddust = 1.5,
	shape_ball = 1, shape_cube = 1.25, shape_oval = 1.5, shape_octagon = 2, shape_smiley = 3, shape_star = 4,
	shape_diamond = 6,
}

Config.Slam = {
	Frac = 0.9,
	Grace = 1.2,
	MegaMult = 10,
	MegaMin = 3,
	Last = 10,
}

Config.Trip = { HomeMax = 8 } -- rev 8: sent down at the slam or HomeMax s after the pour ends, whichever first

-- The slide (owner note: back as the default way down; SKIP = the Home teleport). Rider speed along Layout.slide(deck).
Config.Slide = { Speed = 48, MinTime = 2, SkipPerSec = 2, StrengthXp = 0.75, SpeedXp = 0.5, XpEvery = 0.1 } -- XP x deck Y on a full ride (SKIP: none)

-- Every Nth level of any stat pays a milestone bonus: Mult x the last-10 average drop (at least Min)
Config.Milestone = { Every = 3, Mult = 3, Min = 100 } -- rev 9: every 3 levels (= Goals.Strength / Speed)
-- The rev 8 steps, used ONLY by the rev 5 save migration (Players.migrate5) so migrated blobs keep their claimed steps
Config.Milestone.Legacy = {
	Every = 5,
	Drops = { 10, 50, 100, 250, 500, 1000, 2500, 5000 },
	Rings = { 10, 100, 500, 2000, 10000, 50000 },
	Jackpots = { 1, 5, 25, 100 },
}
for e = 3, 18 do
	table.insert(Config.Goals.Bestdrop.Steps, 10 ^ e)
	table.insert(Config.Goals.Bestdrop.Mults, 5)
end

-- patch 4 (owner 2026-12-13: "the tasks and rewards / quests give too much money"): EVERY quest, task, daily, GOALS and
-- milestone payout x RewardCut, applied once here so every reader (server, client, kit Daily) sees the paid value:
-- the Daily streak and challenge rewards, the Goals level / count / best-drop multipliers, the quest and streak top-ups,
-- Milestone.Mult / Min. NOT cut: invites, first-visit floor rewards, Robux packs and receipts.
Config.RewardCut = 0.25
do
	local cut = Config.RewardCut
	local function scale(list: { number }, whole: boolean)
		for i, v in list do
			list[i] = if whole then math.floor(v * cut + 0.5) else v * cut
		end
	end
	scale(Config.Daily.Streak, true)
	for _, c in Config.Daily.Pool do
		c.reward = math.floor(c.reward * cut + 0.5)
	end
	local G = Config.Goals
	G.Strength.Mult *= cut
	G.Speed.Mult *= cut
	for _, k in { "Drops", "Rings", "Jackpots", "Bestdrop" } do
		scale((G :: any)[k].Mults, false)
	end
	for k, v in G.Quest do
		G.Quest[k] = v * cut
	end
	scale(G.Streak, false)
	Config.Milestone.Mult *= cut
	Config.Milestone.Min = math.floor(Config.Milestone.Min * cut + 0.5)
end

-- owner 2026-12-13: "boost the daily rewards dramatically. Like a 100x each reward. Don't change the first day": the
-- 7-day streak's days 2-7 pay x DailyBoost (both the fixed amount and the x avg top-up multiplier); day 1 unchanged.
Config.DailyBoost = 100
for d = 2, #Config.Daily.Streak do
	Config.Daily.Streak[d] *= Config.DailyBoost
	Config.Goals.Streak[d] *= Config.DailyBoost
end

-- Game-side guard for kit credits (QA-21): the balance stays finite and <= Cap
Config.Pay.BalanceCap = 1e300

Config.Pile = {
	Reach = 10,
	MaxY = 14,
}

Config.Tutorial = {
	Done = 2,
	GateLane = 6, -- trips 1-2: the first ball waits until railX is this close to ringX(1) at arrival
	GateCap = 10, -- then releases anyway
	Trip1Pay = 60,
	Trip1Bins = { 5, 7 }, -- the x6 bins
	MaxSearch = 64, -- rev 8: slower Golden (3.0 studs/s) needs a wider search for the x6 thread
	Gains = { 14, 24, 36, 50, 70, 90 },
	RimEst = 1.6, -- s from a Low release to the rim, conservative (the pre-dash keeps >= DashLeadMin before it)
	PreHold = 5, -- s a pre-dashed cup waits past the predicted release
	CupReach = 36, -- trip 2's gate also waits until the cup is within this of Golden (a Low fall leaves ~50 studs of dash)
	Trip2Tries = 3, -- trip-2 jackpot not delivered (busy cup): the trip-2 flow repeats, at most this many trips
	-- owner 2026-12-17: after Strength 5, ONE free carpet ride to the top floor for one drop ("a taste of the top").
	-- That drop has no jackpot roll, no first-visit bonus and no climb XP, and pays at most TasteCap.
	TasteFloor = 10,
	TasteCap = 150e3,
	GuideStrength = 5, -- patch 4 (Game/Guide): after drop 1 the arrows lead to Strength training until this level
}

Config.Net = {
	RenderDelay = 0.12,
	BatchEvery = 0.1,
	JoinChunk = 40,
}

Config.Best = {
	WriteEvery = 30,
}

Config.Fx = {
	LiveBallsEvery = 0.25,
}

return Config
