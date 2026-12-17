--!strict
--[[
	Config: every tunable number in Rock Tycoon (owner: gameplay-engineer; design/gdd.md rev 2, design/contract.md).
	Prices, rock values and bin values are DATA: the game-designer's economy.py derives them; update them here.

	Config.Pads         { Pad } GDD §7 order. Pad = { id (Content.Pads key, APPEND-ONLY), stage, chain, price, needs = { id },
	                    needsDrop? (pad 1: after the first drop), area? (the stage's gate: after every other pad of its stage),
	                    effect = { pickaxe | tank | furnace (smelt s) | gate (slot) | pack | rows | pegRate | smelt | bins |
	                    type (element) | walk | boost | platform | area | mold | autobelt | producer } }
	Config.PadById      { [id]: Pad }   Config.Stages: number (highest stage)
	Config.Rocks        { [tier]: { n (tier number), value, hits } }   Config.RockOrder
	Config.Areas        { [area]: { open?, veins = { { tier, rocks } } (order = Anchors.Veins[area]) } }
	Config.BallKinds    Wire kind index -> ball kind id     Config.Elementals { [id]: { every, value } }
	Config.Pickaxes, Config.Gates, Config.Base (the no-pad defaults), Config.Belt, Config.Platform, Config.Carry,
	Config.Mine, Config.Pad, Config.Pour, Config.Slam, Config.SafetyNet, Config.Save, Config.State, Config.Net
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
		[15] = { 1, 2, 3, 4, 5, 8, 20, 20, 20, 8, 5, 4, 3, 2, 1 }, -- rev 2: + the drifting x100 cup (M2)
	} :: { [number]: { number } },
	Counts = { 3, 5, 7, 9, 11, 13, 15 },
	Jackpot = 100,
}

-- Best lane (contract §2.6): 14 lanes of 8 studs over x -56..56
Config.Lanes = { Count = 14, Width = 8, From = -56, PerLane = 120 }


-- Economy (GDD rev 2) ------------------------------------------------------------------------------------------------
Config.RockOrder = { "stone", "iron", "gold", "crystal", "magma", "diamond" }
Config.Rocks = {
	stone = { n = 1, value = 5, hits = 3 },
	iron = { n = 2, value = 25, hits = 4 },
	gold = { n = 3, value = 500, hits = 5 },
	crystal = { n = 4, value = 3500, hits = 6 },
	magma = { n = 5, value = 7000, hits = 7 },
	diamond = { n = 6, value = 60000, hits = 8 },
}
Config.Starter = { Count = 3, Value = 10 }
Config.BallKinds = { "starter", "stone", "iron", "gold", "crystal", "magma", "diamond", "water", "fire", "lightning", "void" }
Config.Elementals = {
	water = { every = 2, value = 200e3 },
	fire = { every = 2, value = 1e6 },
	lightning = { every = 2, value = 5e6 },
	void = { every = 2, value = 25e6 },
}
Config.Pickaxes = { -- level -> swing seconds (level n mines tiers <= n)
	{ name = "Wooden", swing = 0.45 },
	{ name = "Stone", swing = 0.42 },
	{ name = "Iron", swing = 0.40 },
	{ name = "Gold", swing = 0.38 },
	{ name = "Crystal", swing = 0.35 },
	{ name = "Diamond", swing = 0.32 },
}
Config.Gates = { 1.5, 1.5, 1.5, 1.5, 2, 2, 2, 2.5 }
-- what you have with no pads at all (the opening)
Config.Base = { pack = 3, walk = 16, tank = 0, platform = 20, pegRate = 0.1, rows = 3, bins = 3, binBoost = 1, mold = 1 }

-- Areas: veins in Anchors.Veins order (ids are append-only there). Stage gates open them (pads area1..area5).
local function veins(spec: { { any } }): { { tier: string, rocks: number } }
	local out = {}
	for _, s in spec do
		for _ = 1, s[1] do
			table.insert(out, { tier = s[2], rocks = s[3] })
		end
	end
	return out
end
Config.Areas = {
	edge = { open = true, veins = veins({ { 15, "stone", 3 } }) },
	quarry = { veins = veins({ { 8, "stone", 4 }, { 32, "iron", 24 } }) },
	cave = { veins = veins({ { 14, "gold", 32 }, { 14, "crystal", 32 } }) },
	magma = { veins = veins({ { 26, "magma", 48 } }) },
	diamond = { veins = veins({ { 24, "diamond", 52 } }) },
	elemental = { veins = {} },
}

Config.Pads = {
	{ id = "pick1", stage = 0, chain = "Gear", price = 5, needs = {}, needsDrop = true, effect = { pickaxe = 1 } },
	{ id = "tank", stage = 0, chain = "Factory", price = 8, needs = { "pick1" }, effect = { tank = 10 } },
	{ id = "furnace", stage = 0, chain = "Factory", price = 12, needs = { "tank" }, effect = { furnace = 3 } },
	{ id = "gate1", stage = 1, chain = "Belt", price = 12, needs = { "furnace" }, effect = { gate = 1 } },
	{ id = "pack5", stage = 1, chain = "Gear", price = 14, needs = { "furnace" }, effect = { pack = 5 } },
	{ id = "row4", stage = 1, chain = "Board", price = 16, needs = { "furnace" }, effect = { rows = 4 } },
	{ id = "pegv1", stage = 1, chain = "Board", price = 18, needs = { "row4" }, effect = { pegRate = 0.2 } },
	{ id = "smelt2", stage = 1, chain = "Factory", price = 20, needs = { "furnace" }, effect = { smelt = 2 } },
	{ id = "split5", stage = 1, chain = "Bins", price = 22, needs = { "furnace" }, effect = { bins = 5 } },
	{ id = "row5", stage = 1, chain = "Board", price = 25, needs = { "pegv1" }, effect = { rows = 5 } },
	{ id = "gate2", stage = 1, chain = "Belt", price = 28, needs = { "gate1" }, effect = { gate = 2 } },
	{ id = "pick2", stage = 1, chain = "Gear", price = 32, needs = { "pack5" }, effect = { pickaxe = 2 } },
	{ id = "area1", stage = 1, chain = "Area", price = 40, needs = {}, area = true, effect = { area = "quarry" } },
	{ id = "pack8", stage = 2, chain = "Gear", price = 850, needs = { "area1" }, effect = { pack = 8 } },
	{ id = "row6", stage = 2, chain = "Board", price = 1100, needs = { "area1" }, effect = { rows = 6 } },
	{ id = "tank25", stage = 2, chain = "Factory", price = 1400, needs = { "area1" }, effect = { tank = 25 } },
	{ id = "bumpers", stage = 2, chain = "Board", price = 1900, needs = { "row6" }, effect = { type = "Bumper" } },
	{ id = "boots1", stage = 2, chain = "Gear", price = 2400, needs = { "pack8" }, effect = { walk = 19 } },
	{ id = "gate3", stage = 2, chain = "Belt", price = 3100, needs = { "area1" }, effect = { gate = 3 } },
	{ id = "row7", stage = 2, chain = "Board", price = 4100, needs = { "bumpers" }, effect = { rows = 7 } },
	{ id = "smelt3", stage = 2, chain = "Factory", price = 5300, needs = { "tank25" }, effect = { smelt = 1.5 } },
	{ id = "split7", stage = 2, chain = "Bins", price = 6900, needs = { "area1" }, effect = { bins = 7 } },
	{ id = "boost1", stage = 2, chain = "Bins", price = 9000, needs = { "split7" }, effect = { boost = 1.25 } },
	{ id = "pack12", stage = 2, chain = "Gear", price = 12000, needs = { "boots1" }, effect = { pack = 12 } },
	{ id = "row8", stage = 2, chain = "Board", price = 15000, needs = { "row7" }, effect = { rows = 8 } },
	{ id = "platform2", stage = 2, chain = "Factory", price = 20000, needs = { "smelt3" }, effect = { platform = 50 } },
	{ id = "pick3", stage = 2, chain = "Gear", price = 26000, needs = { "pack12" }, effect = { pickaxe = 3 } },
	{ id = "area2", stage = 2, chain = "Area", price = 33000, needs = {}, area = true, effect = { area = "cave" } },
	{ id = "row9", stage = 3, chain = "Board", price = 310e3, needs = { "area2" }, effect = { rows = 9 } },
	{ id = "tank60", stage = 3, chain = "Factory", price = 410e3, needs = { "area2" }, effect = { tank = 60 } },
	{ id = "pack18", stage = 3, chain = "Gear", price = 530e3, needs = { "area2" }, effect = { pack = 18 } },
	{ id = "goldpegs", stage = 3, chain = "Board", price = 690e3, needs = { "row9" }, effect = { type = "GoldPeg" } },
	{ id = "pick4", stage = 3, chain = "Gear", price = 900e3, needs = { "pack18" }, effect = { pickaxe = 4 } },
	{ id = "split9", stage = 3, chain = "Bins", price = 1.2e6, needs = { "area2" }, effect = { bins = 9 } },
	{ id = "boost2", stage = 3, chain = "Bins", price = 1.5e6, needs = { "split9" }, effect = { boost = 1.5 } },
	{ id = "boots2", stage = 3, chain = "Gear", price = 2e6, needs = { "pick4" }, effect = { walk = 22 } },
	{ id = "row10", stage = 3, chain = "Board", price = 2.6e6, needs = { "goldpegs" }, effect = { rows = 10 } },
	{ id = "smelt4", stage = 3, chain = "Factory", price = 3.3e6, needs = { "tank60" }, effect = { smelt = 1 } },
	{ id = "pack25", stage = 3, chain = "Gear", price = 4.3e6, needs = { "boots2" }, effect = { pack = 25 } },
	{ id = "mold2", stage = 3, chain = "Factory", price = 5.6e6, needs = { "smelt4" }, effect = { mold = 2 } },
	{ id = "row11", stage = 3, chain = "Board", price = 7.3e6, needs = { "row10" }, effect = { rows = 11 } },
	{ id = "pick5", stage = 3, chain = "Gear", price = 9.5e6, needs = { "pack25" }, effect = { pickaxe = 5 } },
	{ id = "area3", stage = 3, chain = "Area", price = 12e6, needs = {}, area = true, effect = { area = "magma" } },
	{ id = "row12", stage = 4, chain = "Board", price = 6.1e6, needs = { "area3" }, effect = { rows = 12 } },
	{ id = "tank150", stage = 4, chain = "Factory", price = 7.9e6, needs = { "area3" }, effect = { tank = 150 } },
	{ id = "pack35", stage = 4, chain = "Gear", price = 10e6, needs = { "area3" }, effect = { pack = 35 } },
	{ id = "spinners", stage = 4, chain = "Board", price = 13e6, needs = { "row12" }, effect = { type = "Spinner" } },
	{ id = "gate4", stage = 4, chain = "Belt", price = 17e6, needs = { "area3" }, effect = { gate = 4 } },
	{ id = "boots3", stage = 4, chain = "Gear", price = 23e6, needs = { "pack35" }, effect = { walk = 25 } },
	{ id = "row13", stage = 4, chain = "Board", price = 29e6, needs = { "spinners" }, effect = { rows = 13 } },
	{ id = "smelt5", stage = 4, chain = "Factory", price = 38e6, needs = { "tank150" }, effect = { smelt = 0.6 } },
	{ id = "split11", stage = 4, chain = "Bins", price = 49e6, needs = { "area3" }, effect = { bins = 11 } },
	{ id = "boost3", stage = 4, chain = "Bins", price = 64e6, needs = { "split11" }, effect = { boost = 1.75 } },
	{ id = "platform3", stage = 4, chain = "Factory", price = 84e6, needs = { "smelt5" }, effect = { platform = 200 } },
	{ id = "bounce", stage = 4, chain = "Board", price = 110e6, needs = { "row13" }, effect = { type = "BouncePad" } },
	{ id = "autobelt", stage = 4, chain = "Factory", price = 140e6, needs = { "platform3" }, effect = { autobelt = true } },
	{ id = "pack50", stage = 4, chain = "Gear", price = 180e6, needs = { "boots3" }, effect = { pack = 50 } },
	{ id = "row14", stage = 4, chain = "Board", price = 240e6, needs = { "bounce" }, effect = { rows = 14 } },
	{ id = "pick6", stage = 4, chain = "Gear", price = 310e6, needs = { "pack50" }, effect = { pickaxe = 6 } },
	{ id = "area4", stage = 4, chain = "Area", price = 400e6, needs = {}, area = true, effect = { area = "diamond" } },
	{ id = "row15", stage = 5, chain = "Board", price = 1e9, needs = { "area4" }, effect = { rows = 15 } },
	{ id = "pack70", stage = 5, chain = "Gear", price = 1.3e9, needs = { "area4" }, effect = { pack = 70 } },
	{ id = "splitters", stage = 5, chain = "Board", price = 1.7e9, needs = { "row15" }, effect = { type = "Splitter" } },
	{ id = "boots4", stage = 5, chain = "Gear", price = 2.2e9, needs = { "pack70" }, effect = { walk = 28 } },
	{ id = "gate5", stage = 5, chain = "Belt", price = 2.9e9, needs = { "area4" }, effect = { gate = 5 } },
	{ id = "row16", stage = 5, chain = "Board", price = 3.8e9, needs = { "splitters" }, effect = { rows = 16 } },
	{ id = "split13", stage = 5, chain = "Bins", price = 4.9e9, needs = { "area4" }, effect = { bins = 13 } },
	{ id = "boost4", stage = 5, chain = "Bins", price = 6.4e9, needs = { "split13" }, effect = { boost = 2 } },
	{ id = "water", stage = 5, chain = "Elemental", price = 8.3e9, needs = { "area4" }, effect = { producer = "water" } },
	{ id = "area5", stage = 5, chain = "Area", price = 11e9, needs = {}, area = true, effect = { area = "elemental" } },
	{ id = "portals", stage = 6, chain = "Board", price = 45e9, needs = { "area5" }, effect = { type = "Portal" } },
	{ id = "fire", stage = 6, chain = "Elemental", price = 63e9, needs = { "area5" }, effect = { producer = "fire" } },
	{ id = "gate6", stage = 6, chain = "Belt", price = 98e9, needs = { "area5" }, effect = { gate = 6 } },
	{ id = "split15", stage = 6, chain = "Bins", price = 160e9, needs = { "area5" }, effect = { bins = 15 } },
	{ id = "lightning", stage = 6, chain = "Elemental", price = 710e9, needs = { "fire" }, effect = { producer = "lightning" } },
	{ id = "comets", stage = 6, chain = "Board", price = 220e9, needs = { "portals" }, effect = { type = "CometPeg" } },
	{ id = "gate7", stage = 6, chain = "Belt", price = 300e9, needs = { "gate6" }, effect = { gate = 7 } },
	{ id = "void", stage = 6, chain = "Elemental", price = 430e9, needs = { "lightning" }, effect = { producer = "void" } },
	{ id = "boost5", stage = 6, chain = "Bins", price = 590e9, needs = { "split15" }, effect = { boost = 3 } },
	{ id = "vortex", stage = 6, chain = "Board", price = 820e9, needs = { "comets" }, effect = { type = "Vortex" } },
	{ id = "gate8", stage = 6, chain = "Belt", price = 1.2e12, needs = { "gate7" }, effect = { gate = 8 } },
}
Config.PadById = {} :: { [string]: any }
Config.Stages = 0
for i, p in Config.Pads do
	p.index = i
	Config.PadById[p.id] = p
	Config.Stages = math.max(Config.Stages, p.stage)
end

-- Factory, belt, platform, carry --------------------------------------------------------------------------------------
Config.Belt = { Speed = 8 }
Config.Smelt = { Gap = 0.4 } -- s between the balls of one smelt (Twin Mold, Double Smelt)
Config.Platform = { Reach = 9, MaxY = 8 } -- pick-up: HRP within Reach (xz) of the dais centre, at most MaxY above it
Config.Carry = { Max = 2000 }
Config.Tank = { Reach = 4.5, MaxY = 6 }
Config.Mine = { Reach = 10, SmallRadius = 3, BigRadius = 4.5, HitDrop = 0.15, MinHits = 0.4, Hold = 1.0 }
Config.Pad = { Radius = 4, Height = 5, Reach = 12, PerSec = 2 }
Config.Pour = { Reps = 16, Gap = 0.2, ChildCap = 16, LiveMax = 60, FirstSearch = 16 }
Config.Slam = { Grace = 3, MaxWait = 40 }
Config.SafetyNet = { Every = 5, Cooldown = 60 }
Config.AutoDrop = { ChuteSpeed = 6, Every = 4 }
Config.Save = { Every = 7, Auto = 60 }
Config.State = { MaxPerSec = 4 }
Config.Net = { RenderDelay = 0.12, Batch = 0.1 }
Config.Teleport = { Slack = 8, Pause = 2 }
Config.World = { FallY = 150 }
Config.Pay = { BalanceCap = 1e300 }

return Config
