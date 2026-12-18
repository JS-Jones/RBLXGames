--!strict
--[[
	Content: every player-facing string in Rock Tycoon (owner: game-designer). Rules: design/gdd.md, design/sheet.md.
	Kit keys (Content.Kit) are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit); kit templates
	use {name} style. Game templates use string.format:
	  %s  a number ALREADY formatted with UI.Format ("$1.2K" without the "$" unless the string adds it), or a name
	  %d  a small whole number (counts, levels, seconds, percent)
	  %%  a literal percent sign
	Limits: banners/toasts <= 40 chars, buttons <= 12, signs <= 3 short lines, pad names <= 18 chars.
	Ids (pads, areas, rocks, producers, shop items, events, tracks) match src/shared/Config.luau.
]]

local Content = {}

Content.GameName = "Rock Tycoon"

-- Intro card on first join (3 lines, ~0.6 s apart, <= 6 s total).
Content.Intro = {
	Title = "ROCK TYCOON",
	Lines = {
		"Mine rocks. Smelt them into balls.",
		"Drop them down YOUR cliff for cash!",
		"Build it up and reach $1 TRILLION!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, %s!", -- %s = display name
}

-- Input labels, picked from the last input type.
Content.Input = {
	Drop = { Touch = "HOLD", Keyboard = "HOLD E", Gamepad = "HOLD R2" },
	Mine = { Touch = "HOLD", Keyboard = "HOLD CLICK", Gamepad = "HOLD R2" },
	Ability = { Touch = "TAP", Keyboard = "Q", Gamepad = "Y" },
}

Content.Buttons = {
	Drop = "DROP",
	Mine = "MINE",
	SkipCam = "SKIP CAM",
	Goals = "GOALS",
	Shop = "SHOP",
	Store = "STORE",
	Buy = "BUY",
	Close = "Close",
	AutoOn = "AUTO ON",
	AutoOff = "AUTO OFF",
	Rebirth = "REBIRTH",
	Confirm = "Do it!",
	Cancel = "Not yet",
	Ability = "ABILITY", -- shows the equipped ability's name when one is equipped
}

-- World signs (<= 3 lines each).
Content.Signs = {
	RowTag = "ROW %d  %s", -- ghost socket tag on the next unbought peg row: %d = row number, %s = price (UI.Format, e.g. "$1.1K")
	Spawn = "THE EDGE\nRocks in. Balls out.\nCash down there.",
	Platform = "BALL PLATFORM\nWalk in to grab!",
	PlatformCount = "BALLS\n%d / %d", -- %d = balls on it, %d = capacity
	Ledge = "DROP HERE",
	Tank = "ROCK TANK\nWalk on to load",
	TankCount = "%d / %d", -- %d = rocks in the tank, %d = capacity
	Furnace = "FURNACE",
	ToolRack = "TOOL RACK",
	Board = "THE CLIFF",
	BestLane = "BEST LANE", -- small tag over the glowing stretch of the drop line
	Bin = "x%s", -- %s = bin value after Bin Boost ("3.75")
	Jackpot = "JACKPOT\nx%s", -- %s = jackpot cup value ("100"); the cup drifts (rev 2)
	Vein = "%s\n%d ROCKS", -- %s = rock name upper case, %d = rocks left
	VeinLocked = "%s\nNeeds %s", -- %s = rock name upper case, %s = pickaxe name
	Stump = "MINED OUT",
	Gate = "x%s", -- %s = gate multiplier ("1.5")
	RebirthAltar = "REBIRTH\n$1T: Cash x2 forever",
	RebirthCount = "$%s / $%s", -- %s = Cash now (short), %s = rebirth cost (short)
	GoalsBoard = "GOALS\nQuests and milestones",
	BoardWall = "TOP MINERS",
	BoardBest = "BEST DROP",
	BoardRichest = "RICHEST RUN",
	BoardRebirths = "REBIRTHS",
	Pebble = "OLD PEBBLE\nProspector",
	CliffBelt = "CLIFF BELT\nAuto drop",
}

-- ProximityPrompt texts (accessibility fallback; pads are bought by stepping on them).
Content.Prompts = {
	Buy = "Buy",
	Mine = "Mine",
	Load = "Load",
	Grab = "Grab balls",
	Rebirth = "Rebirth",
	Goals = "Open GOALS",
	Toggle = "Toggle",
}

-- Always-on HUD labels.
Content.Hud = {
	Money = "$%s", -- %s = Cash (short)
	Backpack = "%d/%d", -- %d = rocks carried, %d = capacity
	BackpackFull = "FULL",
	Carry = "x%d", -- %d = balls stacked on your head
	Tally = "+$%s", -- %s = this pour's tally so far
	Combo = "x%d HITS", -- %d = combo rung (10, 25, 50...)
	Slam = "+$%s", -- %s = pour total
	BallWorth = "$%s", -- %s = a platform ball's value
	RebirthBar = "$%s / $1T", -- %s = Cash now (short)
	RebirthReady = "REBIRTH READY!",
	NextGoalTap = "Tap to go!",
	RebirthBadge = "R%d", -- %d = rebirths (overhead chip and leaderstat)
	RebirthNone = "-",
	AbilityReady = "READY",
	AbilityCooldown = "%ds", -- %d = seconds left
	AutoDrop = "AUTO DROP",
	AreaRocks = "%s: %d rocks left", -- QA m-7: %s = area short name, %d = rocks left in that area (HUD / progress map)
}

-- Arrow guide (one step at a time; top line + world arrow). Ids match the tutorial step order (GDD §11).
Content.Guide = {
	GrabBalls = "Grab the 3 balls!",
	Drop = "Hold DROP on the ledge!",
	BuyPickaxe = "Step on the PICKAXE pad!",
	BuyTank = "Buy the ROCK TANK!",
	BuyFurnace = "Buy the FURNACE!",
	Mine = "Mine a rock at the edge!",
	Load = "Walk onto the tank to load!",
	Wait = "Mine more while it smelts!",
	Grab = "Grab your new balls!",
	DropAgain = "Drop them down the cliff!",
	BuyGate = "Buy the RINSE GATE!",
	FillPack = "Fill your backpack!",
	BuyBackpack = "Buy the BACKPACK!", -- QA M-1: the step that ends when pack5 is bought (targets Pad_pack5)
	BuyNext = "Buy the next glowing pad!", -- QA M-2: shown until the Rope Bridge pad appears (targets the cheapest visible pad)
	BuyBridge = "Buy the ROPE BRIDGE!",
	MineIron = "Mine IRON in the Quarry!",
	Done = "You're a real tycoon now!",
	Progress = "%d/%d  %s", -- %d = step, %d = steps, %s = the step line
	AimTip = "Drop from the glow for big bins!",
}

-- Mining, backpack, tank, furnace, belt, platform toasts (<= 40 chars).
Content.Mining = {
	RockPop = "+1 %s", -- %s = rock name upper case
	PackFull = "Backpack full! Go to the tank.",
	NeedPickaxe = "Needs the %s!", -- %s = pickaxe name
	NoPickaxe = "Buy a pickaxe first!",
	TooFar = "Get closer to mine!",
	MinedOut = "Mined out. Veins never grow back!",
	AreaEmpty = "%s is mined out!", -- %s = area name
	TankLoaded = "+%d rocks in the tank", -- %d = rocks loaded
	TankFull = "Tank full! %d kept in your pack", -- %d = rocks left in the backpack
	NoTank = "Buy the Rock Tank first!",
	Smelted = "+%d %s", -- %d = balls, %s = ball name ("Iron ball")
	PlatformFull = "Platform full! Drop your balls.",
	Grabbed = "Grabbed %d balls!", -- %d = balls
	NothingToGrab = "No balls yet. Feed the furnace!",
	GatePass = "x%s", -- %s = gate multiplier
}

-- Rocks and balls (ids match Config). Rock names are shown upper case on veins and pops.
Content.Rocks = {
	stone = "Stone",
	iron = "Iron",
	gold = "Gold",
	crystal = "Crystal",
	magma = "Magma",
	diamond = "Diamond",
}
Content.Balls = {
	starter = "Starter ball",
	stone = "Stone ball",
	iron = "Iron ball",
	gold = "Gold ball",
	crystal = "Crystal ball",
	magma = "Magma ball",
	diamond = "Diamond ball",
	water = "Water ball",
	fire = "Fire ball",
	lightning = "Lightning ball",
	void = "Void ball",
}

-- Areas (ids match Config). Banner = the full-width unlock ribbon.
Content.Areas = {
	edge = { Name = "The Edge", Short = "Edge", Tip = "Small Stone veins right by your plot." },
	quarry = { Name = "Quarry Ledge", Short = "Quarry", Tip = "Iron veins across the rope bridge. Bigger backpack, bigger haul." },
	cave = { Name = "Crystal Cave", Short = "Cave", Tip = "Gold and Crystal deep in the mountain." },
	magma = { Name = "Magma Vent", Short = "Magma", Tip = "Hot Magma veins past the basalt bridge." },
	diamond = { Name = "Diamond Core", Short = "Diamond", Tip = "The richest rock, far down the spiral." },
	elemental = { Name = "Elemental Altar", Short = "Elements", Tip = "Water, Fire, Lightning and Void make balls with no rocks!" },
	NewArea = "NEW AREA",
	Banner = "%s", -- %s = area name upper case
	Locked = "Locked: $%s", -- %s = gate price
	Owned = "Open",
	Distance = "%d studs from the tank", -- %d = walk distance
}

-- Tycoon pads (ids match Config.Pads). Name <= 18 chars (pad billboard); Desc = tooltip (<= 60 chars).
Content.Pads = {
	Price = "$%s", -- %s = price
	Bought = "%s built!", -- %s = pad name
	NotEnough = "Need $%s more", -- %s = shortfall
	Locked = "Buy the rest of this stage first!",
	-- stage 0 (the opening)
	pick1 = { Name = "Wooden Pickaxe", Desc = "Mine Stone. Your first tool!" },
	tank = { Name = "Rock Tank", Desc = "Holds 10 rocks and feeds the furnace one at a time." },
	furnace = { Name = "Furnace", Desc = "Smelts 1 rock into 1 ball every 3 s. Builds the belt." },
	-- stage 1: The Edge
	gate1 = { Name = "Rinse Gate", Desc = "Belt gate: every ball that passes is worth x1.5." },
	pack5 = { Name = "Backpack 5", Desc = "Carry 5 rocks per trip." },
	row4 = { Name = "Peg Row 4", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	pegv1 = { Name = "Peg Value 2", Desc = "Every peg point pays 20% of the ball's value (was 10%)." },
	smelt2 = { Name = "Furnace Fan", Desc = "Smelt a rock every 2 s." },
	split5 = { Name = "Bin Split 5", Desc = "Split the bins into 5, with a x4 in the middle." },
	row5 = { Name = "Peg Row 5", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	gate2 = { Name = "Polish Gate", Desc = "Belt gate: x1.5 more." },
	pick2 = { Name = "Stone Pickaxe", Desc = "Mines Iron. Swings a bit faster." },
	area1 = { Name = "Rope Bridge", Desc = "Opens the Quarry Ledge: Iron veins, 200 studs away." },
	-- stage 2: Quarry Ledge
	pack8 = { Name = "Backpack 8", Desc = "Carry 8 rocks per trip." },
	row6 = { Name = "Peg Row 6", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	tank25 = { Name = "Tank 25", Desc = "The tank holds 25 rocks." },
	bumpers = { Name = "Bumpers", Desc = "Red bumpers kick balls around. 3 points per hit!" },
	boots1 = { Name = "Trail Boots", Desc = "Walk faster: speed 19." },
	gate3 = { Name = "Heat Gate", Desc = "Belt gate: x1.5 more." },
	row7 = { Name = "Peg Row 7", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	smelt3 = { Name = "Bellows", Desc = "Smelt a rock every 1.5 s." },
	split7 = { Name = "Bin Split 7", Desc = "Split the bins into 7, with a x8 in the middle." },
	boost1 = { Name = "Bin Boost 1", Desc = "Every bin pays x1.25." },
	pack12 = { Name = "Backpack 12", Desc = "Carry 12 rocks per trip." },
	row8 = { Name = "Peg Row 8", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	platform2 = { Name = "Platform 50", Desc = "The Ball Platform holds 50 balls." },
	pick3 = { Name = "Iron Pickaxe", Desc = "Mines Gold. Swings faster." },
	area2 = { Name = "Cave Door", Desc = "Opens the Crystal Cave: Gold and Crystal, 290 studs away." },
	-- stage 3: Crystal Cave
	row9 = { Name = "Peg Row 9", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	tank60 = { Name = "Tank 60", Desc = "The tank holds 60 rocks." },
	pack18 = { Name = "Backpack 18", Desc = "Carry 18 rocks per trip." },
	goldpegs = { Name = "Gold Pegs", Desc = "Shiny gold pegs: 5 points per hit!" },
	pick4 = { Name = "Gold Pickaxe", Desc = "Mines Crystal. Swings faster." },
	split9 = { Name = "Bin Split 9", Desc = "Split the bins into 9, with a x15 in the middle." },
	boost2 = { Name = "Bin Boost 2", Desc = "Every bin pays x1.5." },
	boots2 = { Name = "Cave Boots", Desc = "Walk faster: speed 22." },
	row10 = { Name = "Peg Row 10", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	smelt4 = { Name = "Blast Furnace", Desc = "Smelt a rock every second." },
	pack25 = { Name = "Backpack 25", Desc = "Carry 25 rocks per trip." },
	mold2 = { Name = "Twin Mold", Desc = "Every rock smelts into TWO balls!" },
	row11 = { Name = "Peg Row 11", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	pick5 = { Name = "Crystal Pickaxe", Desc = "Mines Magma. Swings faster." },
	area3 = { Name = "Basalt Bridge", Desc = "Opens the Magma Vent: Magma veins, 380 studs away." },
	-- stage 4: Magma Vent
	row12 = { Name = "Peg Row 12", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	tank150 = { Name = "Tank 150", Desc = "The tank holds 150 rocks." },
	pack35 = { Name = "Backpack 35", Desc = "Carry 35 rocks per trip." },
	spinners = { Name = "Spinners", Desc = "Spinners fling balls sideways. 2 points per hit!" },
	gate4 = { Name = "Lava Gate", Desc = "Belt gate: x1.5 more." },
	boots3 = { Name = "Lava Boots", Desc = "Walk faster: speed 25." },
	row13 = { Name = "Peg Row 13", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	smelt5 = { Name = "Magma Core", Desc = "Smelt a rock every 0.6 s." },
	split11 = { Name = "Bin Split 11", Desc = "Split the bins into 11, with a x25 in the middle." },
	boost3 = { Name = "Bin Boost 3", Desc = "Every bin pays x1.75." },
	platform3 = { Name = "Platform 200", Desc = "The Ball Platform holds 200 balls." },
	bounce = { Name = "Bounce Pads", Desc = "Pads launch balls back up for more hits!" },
	autobelt = { Name = "Cliff Belt", Desc = "Balls ride from the platform and drop by themselves." },
	pack50 = { Name = "Backpack 50", Desc = "Carry 50 rocks per trip." },
	row14 = { Name = "Peg Row 14", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	pick6 = { Name = "Diamond Pickaxe", Desc = "Mines Diamond. The fastest swing." },
	area4 = { Name = "Spiral Ramp", Desc = "Opens the Diamond Core: Diamonds, 480 studs away." },
	-- stage 5: Diamond Core
	row15 = { Name = "Peg Row 15", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	pack70 = { Name = "Backpack 70", Desc = "Carry 70 rocks per trip." },
	splitters = { Name = "Splitters", Desc = "Splitters turn one ball into TWO!" },
	boots4 = { Name = "Rocket Boots", Desc = "Walk faster: speed 28." },
	gate5 = { Name = "Diamond Gate", Desc = "Belt gate: x2!" },
	row16 = { Name = "Peg Row 16", Desc = "Row %d of 16: +%d pegs, more hits." }, -- %d = row number, %d = pegs added (Config)
	split13 = { Name = "Bin Split 13", Desc = "Split the bins into 13, with a x50 in the middle." },
	boost4 = { Name = "Bin Boost 4", Desc = "Every bin pays x2." },
	water = { Name = "Water Well", Desc = "Makes Water balls with no rocks: 1 every 2 s." },
	area5 = { Name = "Elemental Altar", Desc = "Opens the elemental row and the Rebirth Altar." },
	-- stage 6: Elemental
	portals = { Name = "Gold Portals", Desc = "Warped balls are worth x1.5 and land mid-board!" },
	fire = { Name = "Fire Brazier", Desc = "Makes Fire balls with no rocks: 1 every 2 s." },
	gate6 = { Name = "Ember Gate", Desc = "Belt gate: x2!" },
	split15 = { Name = "Bin Split 15", Desc = "15 bins and a drifting x100 JACKPOT cup!" },
	lightning = { Name = "Lightning Coil", Desc = "Makes Lightning balls: 1 every 2 s." },
	comets = { Name = "Comet Pegs", Desc = "A comet hit makes that ball worth x1.5!" },
	gate7 = { Name = "Storm Gate", Desc = "Belt gate: x2!" },
	void = { Name = "Void Rift", Desc = "Makes Void balls, the richest of all: 1 every 2 s." },
	boost5 = { Name = "Bin Boost 5", Desc = "Every bin pays x3." },
	vortex = { Name = "Vortex", Desc = "A held ball is worth x2, then drops to the centre!" },
	gate8 = { Name = "Prism Gate", Desc = "The last belt gate: x2.5!" },
}

-- Drop and payout feedback (banners <= 40 chars).
Content.Fall = {
	Peg = "+$%s", -- %s = the hit's pop
	Bin = "x%s", -- %s = bin value
	Slam = "+$%s", -- %s = pour total
	NewBest = "NEW BEST DROP!",
	MegaDrop = "MEGA DROP!",
	Jackpot = "JACKPOT x%s!", -- %s = jackpot value
	JackpotPay = "+$%s!", -- %s = jackpot ball payout
	CupComing = "THE CUP IS COMING!",
	Split = "SPLIT!",
	Warp = "WARP! x1.5",
	Vortex = "VORTEX x2!",
	Comet = "COMET x1.5!",
	FirstDrop = "Your first cash! Spend it!",
	Starter = "+$%s! Now buy a pickaxe!", -- %s = starter drop total
}

-- Peg types (ids match Config). Tip pops once when first bought, and in tooltips.
Content.Elements = {
	peg = { Name = "Pegs", Tip = "Every hit pays a slice of the ball's value." },
	bumper = { Name = "Bumpers", Tip = "BUMPERS kick balls away! 3 points." },
	gold = { Name = "Gold Pegs", Tip = "GOLD PEGS pay big! 5 points." },
	spinner = { Name = "Spinners", Tip = "SPINNERS fling balls sideways! 2 points." },
	pad = { Name = "Bounce Pads", Tip = "BOUNCE PADS launch balls up for more hits!" },
	splitter = { Name = "Splitters", Tip = "SPLITTERS turn one ball into TWO!" },
	portal = { Name = "Gold Portals", Tip = "GOLD PORTALS: x1.5 and a warp to the centre!" },
	comet = { Name = "Comet Pegs", Tip = "COMET PEGS: 3 points and x1.5 value!" },
	vortex = { Name = "Vortex", Tip = "The VORTEX doubles a ball, then drops it!" },
}

-- Elemental producers (ids match Config).
Content.Elementals = {
	water = { Name = "Water Well", Tip = "A Water ball every 2 s, no rocks needed." },
	fire = { Name = "Fire Brazier", Tip = "A Fire ball every 2 s, no rocks needed." },
	lightning = { Name = "Lightning Coil", Tip = "A Lightning ball every 2 s, no rocks needed." },
	void = { Name = "Void Rift", Tip = "A Void ball every 2 s. The richest balls!" },
	Running = "%s is running!", -- %s = producer name
}

-- Single-player server (QA m-1): a second player is sent away with this line.
Content.Solo = {
	Taken = "This mountain is taken! Rejoin for your own.",
}

-- Cliff Belt (late automation).
Content.AutoDrop = {
	On = "Auto drop ON",
	Off = "Auto drop OFF: carry and aim!",
	Tip = "Balls drop from a sliding chute. Carry them yourself and aim at the glow for more.",
}

-- The last-resort safety net (GDD §6.3).
Content.SafetyNet = {
	Toast = "The mountain spares you 3 balls.",
}

-- Rebirth (Kit Prestige).
Content.Rebirth = {
	Title = "REBIRTH",
	Need = "Need $%s", -- %s = cost
	Ready = "READY! Costs $%s", -- %s = cost (short)
	Multiplier = "x%s CASH FOREVER", -- %s = next multiplier ("4")
	Resets = "Resets: Cash, pads, areas, tank, belt",
	Refills = "Every vein refills!",
	Keeps = "Keeps: Rebirths, shop, goals, streak",
	Done = "REBIRTH %d! All Cash x%s forever!", -- %d = rebirths, %s = multiplier
	Next = "Next rebirth: $%s", -- %s = next cost
	LastRun = "Last run: %s", -- confirm card: %s = the last run's time (e.g. "1h 58m")
	Locked = "Open the Elemental Altar first!", -- the card when Rebirth.busy is "locked" (no area5 yet)
}

-- Shop items (ids match the Shop config). Cash-priced; owned items survive Rebirth.
Content.ShopItems = {
	trail_dust = "Dust Trail",
	trail_sparkle = "Sparkle Trail",
	trail_ember = "Ember Trail",
	trail_comet = "Comet Trail",
	trail_rainbow = "Rainbow Trail",
	trail_starfall = "Starfall Trail",
	trail_gold = "Gold Trail", -- VIP pass only
	pick_copper = "Copper Pickaxe",
	pick_jade = "Jade Pickaxe",
	pick_obsidian = "Obsidian Pickaxe",
	pick_prism = "Prism Pickaxe",
	pick_golden = "Golden Pickaxe", -- Golden Pickaxe pass only
	ability_magnet = "Rock Magnet",
	ability_sprint = "Sprint",
}
Content.ShopDesc = {
	trail_dust = "A puff of dust behind every ball you drop.",
	trail_sparkle = "White twinkles behind every ball.",
	trail_ember = "Glowing embers behind every ball.",
	trail_comet = "A blue comet tail behind every ball.",
	trail_rainbow = "A rainbow ribbon behind every ball.",
	trail_starfall = "Falling stars behind every ball.",
	trail_gold = "Golden sparkles behind every ball. VIP only!",
	pick_copper = "A shiny copper look. Looks only.",
	pick_jade = "A green jade look. Looks only.",
	pick_obsidian = "A black glass look. Looks only.",
	pick_prism = "A colour-shifting look. Looks only.",
	pick_golden = "Solid gold, swings 30% faster. Pass only!",
	ability_magnet = "20 s: rocks fly to you from 20 studs, mine 2 veins at once.",
	ability_sprint = "15 s: walk 30% faster.",
	PassOnly = "Get the pass to unlock",
}
Content.AbilityUsed = {
	ability_magnet = "ROCK MAGNET ON!",
	ability_sprint = "SPRINT!",
}

-- Solo events (Kit Events; ids match Config). Banners <= 40 chars; Tip stays in the (i).
Content.Events = {
	Next = "%s IN %s", -- %s = event name upper case, %s = "m:ss"
	Left = "%s %s", -- %s = event name upper case, %s = "m:ss" left
	Soon = "%s in 10 seconds!", -- %s = event name
	RichRocks = { Name = "Rich Rocks", Start = "RICH ROCKS! Rocks worth x2!", Result = "Rich rocks mined: %s",
		Tip = "For 2 min, every rock you mine is worth x2 as a ball. Veins still never grow back!" },
	DoubleSmelt = { Name = "Double Smelt", Start = "DOUBLE SMELT! +1 ball per rock!", Result = "Extra balls: %s",
		Tip = "For 2 min, every rock the furnace smelts makes one extra ball." },
	GoldHour = { Name = "Gold Hour", Start = "GOLD HOUR! All bins x2!", Result = "Gold Hour cash: $%s",
		Tip = "For 2 min, every bin pays double." },
	Fever = { Name = "FEVER", Start = "FEVER! All Cash x2!", End = "FEVER over. Fill it again!",
		Tip = "Every drop fills the hype bar. When it's full: 30 s of double Cash." },
}

-- Daily quests (ids match the Daily pool). {target} filled by the kit UI.
Content.Challenges = {
	rocks = "Mine {target} rocks",
	drops = "Drop {target} times",
	pads = "Buy {target} pads",
	centre = "Land {target} balls in the centre bin",
	smelt = "Smelt {target} balls",
	trek = "Bring rocks from your newest area {target} times",
}

-- GOALS board (Kit Milestones). Track lines use string.format.
Content.Goals = {
	Button = "GOALS",
	Title = "Goals",
	TabDaily = "Daily Quests",
	TabMilestones = "Milestones",
	Claim = "CLAIM",
	Claimed = "Done!",
	Reward = "Reward: $%s", -- %s = reward
	ClaimTip = "Open GOALS to claim!",
	Tracks = {
		pads = "Buy %s pads", -- %s = count
		rocks = "Mine %s rocks",
		drops = "Drop %s times",
		areas = "Open %s areas", -- %s = count (kit Goals fills a number; Producer glue fix)
		bestdrop = "Best drop of $%s", -- %s = threshold
		jackpots = "Hit %s jackpots",
		rebirths = "Rebirth %s times",
	},
}

-- Daily streak panel.
Content.DailyStrip = {
	Title = "Daily Streak",
	Day = "Day %d", -- %d = 1..7
	Claim = "CLAIM",
	Claimed = "Come back tomorrow!",
	BigChest = "BIG CHEST",
	Reset = "Miss a day and the streak restarts",
}

-- Progress map (right edge): the areas, locks and YOU.
Content.ProgressMap = {
	You = "YOU",
	Top = "$1T",
	Tip = "%s\n%s\n%s", -- %s = area name, %s = distance line, %s = "Open" or the lock line
}

-- Tooltips (stay until dismissed).
Content.Tooltip = {
	Info = "i",
	Close = "x",
	Cooldown = "Cooldown: %ds", -- %d = seconds
	Duration = "Lasts: %ds", -- %d = seconds
	Price = "Price: $%s", -- %s = price
	Effect = "%s -> %s", -- %s = now, %s = after buying
	Backpack = "Rocks you carry. Empty it at the tank.",
	Tank = "Feeds the furnace one rock at a time.",
	Platform = "Your balls wait here. Walk in to grab them all.",
	BestLane = "Balls dropped from the glow land in the best bins most often.",
	Veins = "Veins never grow back. Plan your trips!",
}

-- Game NextGoal lines (string.format; priority order in GDD §11).
Content.NextGoal = {
	BuyNow = "BUY %s!", -- %s = pad name upper case
	Save = "$%s more for %s", -- %s = shortfall, %s = pad name
	Area = "$%s opens %s", -- %s = gate price, %s = area name
	Mine = "Mine more rocks for %s", -- %s = pad name (when you can't afford anything yet)
	Rebirth = "REBIRTH: $%s / $%s", -- %s = Cash now, %s = cost
	Best = "Beat your best drop: $%s", -- %s = best
}

-- Robux store and offers (Kit Robux / Offers; ids match Config.Monetization; every id 0 shows SOON).
Content.Robux = {
	Button = "STORE",
	Title = "Store",
	TabPasses = "Passes",
	TabCash = "Cash",
	TabOffers = "Offers",
	Owned = "OWNED",
	Soon = "SOON",
	Buy = "%d R$", -- %d = Robux price
	Grants = "+$%s", -- %s = exact pack amount right now
	Thanks = "Thank you! Enjoy!",
	Granted = "+$%s added!", -- %s = amount
	Failed = "Purchase didn't go through. No Robux spent.",
	NoThanks = "No thanks",
	NotEnough = "Not enough Cash!",
	Covers = "%s covers it: +$%s", -- %s = pack name, %s = amount
	Products = {
		CashHandful = { Name = "Cash Handful", Desc = "A handful of Cash, sized to your drops" },
		CashBag = { Name = "Cash Bag", Desc = "A bag of Cash, sized to your drops" },
		CashCrate = { Name = "Cash Crate", Desc = "A crate of Cash, sized to your drops" },
		CashVault = { Name = "Cash Vault", Desc = "A whole vault of Cash, sized to your drops" },
		RichRocks = { Name = "Rich Rocks Boost", Desc = "Your rocks are worth x2 for 10 min of play" },
		StarterBundle = { Name = "Starter Bundle", Desc = "Cash, 30 min of x2 Cash and the Copper Pickaxe" },
	},
	Passes = {
		DoubleCash = { Name = "x2 Cash", Desc = "All Cash x2, forever" },
		BigBackpack = { Name = "Big Backpack", Desc = "Your backpack holds twice the rocks" },
		FastFurnace = { Name = "Fast Furnace", Desc = "The furnace smelts twice as fast" },
		GoldenPickaxe = { Name = "Golden Pickaxe", Desc = "Swing 30% faster, in solid gold" },
		AutoCarry = { Name = "Auto Carry", Desc = "Auto drop from the start: no carrying needed" },
		Vip = { Name = "VIP", Desc = "+10% Cash, VIP tag and a gold ball trail" },
	},
	Signs = {
		PassStand = "PASS STAND\nBoosts for your mine",
		CashBooth = "CASH BOOTH\nTop up your Cash",
		StarterKiosk = "STARTER BUNDLE\nNew miner deal",
	},
	Prompts = { Buy = "Buy", Look = "Look" },
	Starter = {
		Title = "STARTER BUNDLE",
		Line1 = "+$%s", -- %s = amount right now
		Line2 = "30 min of x2 Cash",
		Line3 = "Copper Pickaxe skin",
		EndsIn = "Ends in %s", -- %s = "h:mm:ss"
		Once = "One per player",
		Bought = "Starter Bundle unlocked! Enjoy!",
	},
	Boost = {
		Hud = "x2 CASH %s", -- %s = "m:ss" left (counts only while playing)
		RichHud = "RICH ROCKS %s", -- %s = "m:ss" left
		Tip = "Your boost runs while you play and pauses when you leave.",
	},
	Deal = {
		Title = "DAILY DEAL",
		Line = "%s: +50%% Cash today", -- %s = pack name
		EndsIn = "Ends in %s", -- %s = "h:mm:ss" to UTC midnight
		Badge = "+50%",
	},
}

-- Overrides merged into the kit's default Content.
Content.Kit = {
	Currency = "Cash",
	Kinds = { trail = "Trails", skin = "Pickaxes", ability = "Abilities" },
	Reasons = {
		funds = "Not enough Cash yet!",
		busy = "Finish your drop first!",
		locked = "Open the Elemental Altar first!", -- Rebirth before pad area5 (Rebirth.busy -> "locked")
	},
	Prestige = {
		Title = "Rebirth",
		Badge = "R{level}",
		Mult = "x{mult} CASH FOREVER",
		Cost = "Need ${cost}",
		Confirm = "Rebirth!",
		Cancel = "Not yet",
		Done = "REBIRTH {level}!",
	},
	Milestones = { Title = "Goals" },
	Feed = {
		Prestige = "You reached Rebirth {level}!",
		Fever = "FEVER! All Cash x2!",
		EventStart = "{event} has started!",
	},
	Events = {
		Names = { RichRocks = "Rich Rocks", DoubleSmelt = "Double Smelt", GoldHour = "Gold Hour" },
	},
	NextGoal = {
		BuyNow = "You can buy {name} now!",
		Save = "${left} more for {name}",
		Best = "Beat your best drop: ${target}",
		Play = "Drop again!",
	},
	Daily = { Title = "Daily rewards", Challenges = "Daily quests" },
}

-- Store page (Roblox description, <= 1,000 chars).
Content.Store = {
	Name = "Rock Tycoon",
	Description = "Build a money machine on the edge of a mountain! Mine rocks with your pickaxe, carry them home and "
		.. "feed your tank. The furnace smelts every rock into a ball that rides your conveyor through multiplier gates. "
		.. "Then grab the whole stack and DROP it down your own cliff: every peg, bumper and spinner pays, and the bins "
		.. "at the bottom multiply it all. Step on tycoon pads to add peg rows, split the bins (all the way to a x100 "
		.. "JACKPOT cup), upgrade your backpack, boots and pickaxe, and open new areas: the Quarry, the Crystal Cave, the "
		.. "Magma Vent and the Diamond Core. Rocks never grow back, and every area is a longer trek, so plan your trips! "
		.. "Late game, build Water, Fire, Lightning and Void producers. Reach $1 TRILLION and REBIRTH for double Cash "
		.. "forever. Can you top the global boards?",
}

return Content
