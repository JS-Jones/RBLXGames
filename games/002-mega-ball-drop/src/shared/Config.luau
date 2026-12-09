--!strict
--[[
	Config: every tunable number in Mega Ball Drop (owner: gameplay-engineer). Pure data; every agent reads it.
	Sources: design/gdd.md §5-§12 and design/contract.md §6. Geometry (positions) lives in Shared/Layout.
	Nobody hard-codes a number that is here. QA tunes the Sim / Ring / Cup / Tutorial blocks.
]]

local Config = {}

Config.Ball = {
	Radius = 2.5, -- the Mega Ball is 5 studs across
	MaxCarry = 40,
}

-- Prize Bins, left -> right (index 1..11, centred at x = -50..50, each 10 wide). A ball lands when its centre is
-- below LandY.
Config.Bins = {
	Mult = { 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 },
	Width = 10,
	LandY = 6,
}

-- Decks (index 1 Low, 2 Mid, 3 Top). Y = deck top; SpawnY = ball spawn centre; Speed = Speed level that unlocks it.
Config.Decks = {
	{ Name = "Low", Y = 40, SpawnY = 42.5, Mult = 1, Speed = 1, Rows = 4 },
	{ Name = "Mid", Y = 71.5, SpawnY = 74, Mult = 2, Speed = 7, Rows = 8 },
	{ Name = "Top", Y = 115, SpawnY = 117.5, Mult = 4, Speed = 20, Rows = 13 },
}

Config.Rail = {
	Speed = 14, -- studs/s, ping-pong over XMin..XMax (a 7.1 s leg)
	XMin = -50,
	XMax = 50,
	LeaveDistance = 25, -- a real player's HRP this far from the rail pose for LeaveTime s drops off the rail
	LeaveTime = 1.5,
}

Config.Pour = {
	Rate = 8, -- balls per second while DROP is held
	PerPlayer = 40, -- live balls per player
	PerServer = 120, -- live balls per server (pours share free slots round robin)
	BusyAfter = 1, -- seconds blocked before the Busy flag shows
	AfkAfter = 20, -- seconds on the rail before auto-pour
}

Config.Sim = {
	Step = 1 / 240,
	Gravity = 110, -- tuned (QA sweep): Low/Mid/Top falls ~2.3 / 4.3 / 6.7 s
	Restitution = { Peg = 0.3, Kicker = 0.6, Wall = 0.35, Divider = 0.3, Floor = 0.2, Cup = 0.3 },
	PegKeep = 0.8, -- tangential speed kept on a peg bounce (peg friction)
	Split = { MinNy = 0.45, VxMin = 8, VxMax = 14, TipCentre = 0.6 }, -- the Plinko split (see Sim)
	PegJitter = 0.08, -- radians, random spin of the outgoing velocity on every peg bounce
	MaxSpeed = 88, -- clamped at contacts only (free flight stays an exact parabola)
	BounceMin = 4, -- approach speed (studs/s) that counts as a bounce event (below = rolling contact)
	HitCooldown = 0.2, -- s, one scoring hit per peg per ball per window
	SpawnJitter = 0.6, -- max |vx| at spawn (studs/s)
	KeyHz = 12, -- keyframes per second during sustained contact
	TipNormal = 0.97, -- a peg contact this close to straight up...
	TipSpeed = 1.5, -- ...with |vx| below this tips the ball sideways (no balancing on peg tops)
	SteerHz = 10, -- steering updates per second (tutorial only)
	StuckSpeed = 1.5,
	NudgeAt = 6, -- s below StuckSpeed -> a Nudge
	NoProgress = 2, -- s without a new low point (rocking between pegs) -> a Nudge
	KeySlowAfter = 40, -- events after which contact keys come at half rate
	NudgeSpeed = 12,
	SettleAt = 15, -- s alive -> Settle into the nearest bin
	MaxEvents = 80,
	FrameBudgetMs = 4, -- server sim budget per frame
	MaxJobsPerStep = 200, -- headless / safety cap per step
}

Config.Ring = {
	Y = 34,
	Width = 9,
	-- Lanes sit in the GAPS of the row above the ring (x = -45..45): the row-38 pegs are at multiples of 10, so a
	-- lane over a peg was unreachable (QA sweep: 0% ring hits). Lane x = X0 + Step * (lane - 1).
	X0 = -45,
	Step = 10,
	Lanes = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, -- the lane pool
	MoveEvery = 60,
	Blink = 3, -- s of blinking before a move (client)
	SlideTime = 1.5, -- s the ring slides between lanes (no pass counts in this window)
	DecideLead = 16, -- s before a move that the next lane is chosen (longer than a ball's life)
}

Config.Cup = {
	Y = 9, -- centre
	Opening = 7,
	Outer = 9,
	WallBottom = 7,
	WallTop = 11,
	WallRadius = 0.5,
	JackpotY = 10.5, -- a gold ball's centre inside the opening and below this = JACKPOT
	XMin = -48,
	XMax = 48,
	Speed = 6, -- rev 3
	Park = 8, -- s parked under the ring each time it reaches the lane (= LINED UP)
	ParkGolden = 12, -- Golden Hour park (M2)
	ParkOffset = 5, -- the cup parks this far short of the ring lane (approach side): over a bin centre, where balls
	-- that thread the ring land (a lane is a peg column of row 30, so a ball never ends exactly under the ring)
	GoldGrace = 0.25,
	TimedReact = 1.5, -- QA odds model: a timer pours within this many s of LINED UP appearing -- s after a window during which released balls can still turn gold
	LinedUp = 6, -- |cupX - ringX| <= this = "LINED UP!"
	-- gdd §8.1 rev 2: a gold ball in the cup opens it with this chance per deck (Low, Mid, Top); a failed roll kicks it
	-- out. Tuned by QA odds (tests/30): timed 1/15-25, untimed <= 1/150 on every deck.
	OpenChance = { 0.22, 0.52, 1.0 },
	GoldenHourMult = 1.5, -- Golden Hour multiplies the chance (cap 1)
	KickUp = 25,
	KickSide = 8,
}

Config.Pay = {
	Gold = 3,
	Jackpot = 1000,
	StackBonus = 0.15, -- jackpot x (1 + 0.15 * (balls in the drop - 1)) (rev 3)
	BinPowerStep = 0.2,
	Supersize = 0.5, -- +50% per Supersize level (M2)
}

-- Upgrade costs: Base * Growth^(L - 1) to go from L to L + 1; Max = max level. Off = rejected (M2).
Config.Upgrades = {
	Order = { "ballValue", "pegBonus", "binPower", "goldRing" },
	ballValue = { Base = 75, Growth = 2.0, Max = 60 },
	pegBonus = { Base = 200, Growth = 2.1, Max = 60 },
	binPower = { Base = 500, Growth = 2.2, Max = 60 },
	goldRing = { Base = 2000, Growth = 3.0, Max = 11, Off = true, Step = 0.5 },
}

Config.Training = {
	XpBase = 20, -- rev 3
	XpExp = 1.15,
	StrengthMax = 40,
	SpeedMax = 41,
	WalkBase = 20, -- rev 3
	WalkPer = 0.5,
	WalkMax = 40,
	StrengthPerBall = 0.05, -- Strength XP per stud = 1 + this * (balls - 1)
	SampleEvery = 0.1, -- s between HRP climb samples
	SampleCapBase = 1, -- per-sample gain cap = SampleEvery * WalkSpeed + SampleCapBase
	DeckSlack = 2, -- deck entry needs this trip's climb >= deck height - DeckSlack
	PushEvery = 0.25, -- s between private State pushes while XP changes
}

Config.Slam = {
	Frac = 0.9, -- slam 1.2 s after 90% of a drop's balls landed
	Grace = 1.2,
	MegaMult = 10, -- MEGA DROP = total >= 10x the last-10 average
	MegaMin = 3, -- needs at least this many earlier drops
	Last = 10,
}

Config.Slide = {
	Time = { 3.5, 5, 5 }, -- s per deck
}

Config.Pile = {
	Reach = 10, -- horizontal distance from Layout.Pile.Center that picks up
	MaxY = 14, -- HRP height below which the pick-up counts
}

Config.Tutorial = {
	Done = 4,
	GateLane = 5, -- railX within this of the ring lane opens the gate
	Reach = 12, -- trips 2-4: cupX(arrival) within this of the ring lane
	Arrive = { 1.95, 4.0, 7.1 }, -- s from pour to the cup's height (y 10.5), per deck (measured)
	WaitCap = 10, -- trips 2-3: after this, NOW! at the ring anyway
	Trip4Cap = 24, -- trip 4: after this the gate opens over the lane alone and the steer gets full reach
	FullGains = { 40, 60, 90, 130 }, -- full-reach steering accelerations
	Trip1Cap = 10, -- trip 1: safety cap (one rail pass is <= 8 s)
	Grace = 2.5, -- s the gate stays open after it opened
	Trip1MinPay = 75,
	Trip1Bins = { 5, 7 }, -- the x6 bins
	MaxSearch = 32,
	Gains = { 14, 24, 36, 50 }, -- steering accelerations tried (studs/s^2)
}

Config.Net = {
	RenderDelay = 0.12,
	BatchEvery = 0.1,
	JoinChunk = 40, -- balls per packet when catching up a joiner
}

Config.Best = {
	WriteEvery = 30,
}

Config.Fx = {
	LiveBallsEvery = 0.25, -- s between workspace LiveBalls updates
}

return Config
