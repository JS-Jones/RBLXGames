--!strict
--[[
	Config: every tunable number in Rock Tycoon (owner: gameplay-engineer; design/gdd.md, design/contract.md).
	4A step 1 holds the drop: the sim, the board, the bins and the elements. The economy tables (pads, areas, rocks,
	gates, factory) follow in step 2 from GDD §5-§7.
]]

local Config = {}

-- The drop sim (game 002's numbers; contract §1.2 Sim fork)
Config.Sim = {
	Step = 1 / 240,
	Gravity = 110,
	Restitution = { Peg = 0.3, Kicker = 0.6, Wall = 0.35, Divider = 0.3, Floor = 0.2 },
	PegKeep = 0.8,
	-- ShaftAbove: 002's glancing "shaft" kick only above this height; the cliff board uses the classic split everywhere
	Split = { MinNy = 0.45, VxMin = 8, VxMax = 14, TipCentre = 0.6, ShaftAbove = math.huge, ShaftKeep = 0.8, ShaftVxMin = 10, ShaftVxMax = 30 },
	PegJitter = 0.08,
	MaxSpeed = 60,
	MaxFall = 60,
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
	SettleAt = 25, -- Wire time limit 32.7 s
	MaxEvents = 240, -- u8 nEvents <= 255
	-- 005 (4A step 1 measurements): the 244-stud free fall below the pegs turned any last-peg vx into ~40 studs of drift
	-- (a centre drop paid 0.6x a random one). Air drag below the lowest row + lateral caps make the landing follow the
	-- drop x, so the best lane pays more (tests/12). Elements keep their stronger kicks (ElCap).
	AirDrag = { Below = 6, Every = 0.15, Keep = 0.4, Stop = 0.5 },
	VxCap = 10,
	ElCap = 16,
	FrameBudgetMs = 4,
	LaneBudgetMs = 3,
}

Config.Ball = { Radius = 2.5 }

-- Where balls enter the board: the ledge lip (contract §2.3)
Config.Drop = { SpawnY = 252, XMin = -56, XMax = 56 }

-- The cliff board (contract §2.3): 16 row slots, row k at y = TopY - RowGap (k - 1)
Config.Board = {
	Rows = 16,
	StartRows = 3,
	TopY = 236,
	RowGap = 13,
	PegGap = 10,
	PegRadius = 0.8,
	ElementFrom = 4, -- elements only take slots from this row down
	Kicker = { Out = 60, Tip = 52, Rise = 3, Drop = 1, R = 0.6 }, -- even rows: (+-60, y + 3) -> (+-52, y - 1)
}

-- Board elements (game 002's physics; GDD §5.8 points and shares of the rows-4..16 slots)
Config.Elements = {
	Peg = { pts = 1 },
	Bumper = { pts = 3, r = 1.3, Speed = 30, Share = 0.12 },
	GoldPeg = { pts = 5, r = 0.8, Share = 0.10 },
	Spinner = { pts = 2, Half = 2, r = 2, Kick = 22, Up = 4, Share = 0.08 },
	BouncePad = { pts = 2, Half = 1.5, Tilt = 0.5, r = 0.4, Vx = 8, Vy = 20, Share = 0.06 },
	Splitter = { pts = 0, r = 1.0, Share = 0.05 },
	CometPeg = { pts = 3, r = 0.9, Mult = 1.5, Share = 0.05 },
	Portal = { pts = 4, r = 1.6, Entry = 604, Exit = 1008 }, -- slot ids: row 6 col 4 -> row 10 col 8
	Vortex = { pts = 10, r = 2.5, Hold = 0.8, Release = 15, Slot = 1306 }, -- row 13, the centre
	-- the order the shared slot list is dealt in (purchase order; a later type never moves an earlier one)
	Order = { "Bumper", "GoldPeg", "Spinner", "BouncePad", "Splitter", "CometPeg" },
	MaxKicks = 3,
}
Config.Split = { Enabled = true, ChildCap = 16 }

-- Bins: always at the bottom (GDD §5.9). Values left -> right by bin count; the 15-bin centre is the x100 JACKPOT.
Config.Bins = {
	LandY = 6,
	DividerHeight = 6,
	Values = {
		[3] = { 1, 2, 1 },
		[5] = { 1, 2, 4, 2, 1 },
		[7] = { 1, 2, 3, 8, 3, 2, 1 },
		[9] = { 1, 2, 3, 5, 15, 5, 3, 2, 1 },
		[11] = { 1, 2, 3, 4, 8, 25, 8, 4, 3, 2, 1 },
		[13] = { 1, 2, 3, 4, 6, 12, 50, 12, 6, 4, 3, 2, 1 },
		[15] = { 1, 2, 3, 4, 5, 8, 20, 100, 20, 8, 5, 4, 3, 2, 1 },
	} :: { [number]: { number } },
	Counts = { 3, 5, 7, 9, 11, 13, 15 },
	Jackpot = 100,
}

-- Best lane (contract §2.6): 14 lanes of 8 studs over x -56..56
Config.Lanes = { Count = 14, Width = 8, From = -56, PerLane = 120 }

return Config
