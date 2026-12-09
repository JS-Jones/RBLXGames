--!strict
--[[
	Content: every player-facing string in Mega Ball Drop (owner: game-designer). Rules: design/gdd.md.
	Kit keys (Currency, Phases, EndReasons, Reasons, NextGoal, Results, Daily) are merged over the kit defaults
	with Kit.Shared.Content.merge(Content.Kit). Kit templates use {name} style; game templates use string.format:
	  %s  a number ALREADY formatted with UI.Format ("1.2K"), or a name (player names truncated to 12 chars + "…")
	  %d  a small whole number (levels, counts, seconds)
	  %%  a literal percent sign
	Limits: banners/toasts <= 40 chars, buttons <= 12, signs <= 3 short lines.
]]

local Content = {}

Content.GameName = "Mega Ball Drop"

-- Intro card on first join (lines appear ~0.6 s apart, 6 s total).
Content.Intro = {
	Title = "MEGA BALL DROP",
	Lines = {
		"Carry GIANT balls up the machine!",
		"Pour them in. Every bounce pays!",
		"Gold balls can win x1,000!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, %s!", -- %s = display name
}

-- Input labels, picked from the last input type.
Content.Input = {
	Drop = { Touch = "HOLD", Keyboard = "HOLD E", Gamepad = "HOLD R2" },
}

Content.Buttons = {
	Drop = "DROP",
	Upgrades = "UPGRADES",
	Shop = "SHOP",
	Train = "TRAIN",
	Buy = "BUY",
	Max = "MAX",
	Close = "Close",
	Supersize = "SUPERSIZE",
	Confirm = "Do it!",
	Cancel = "Not yet",
}

-- World signs (<= 3 lines each).
Content.Signs = {
	Marquee = "MEGA BALL DROP",
	Pile = "BALL PILE\nWalk in to grab!",
	Booth = "UPGRADES",
	BoothSub = "Spend Tickets here!", -- Producer glue: requested by the world-builder
	Jackpot = "x1,000\nJACKPOT",
	DeckLow = "LOW DECK\nx1",
	DeckMid = "MID DECK\nx2",
	DeckTop = "TOP DECK\nx4",
	DeckLocked = "SPEED %d", -- %d = Speed level needed
	LiftBench = "LIFT BENCH\nTrain Strength",
	Treadmill = "TREADMILL\nTrain Speed",
	SupersizePad = "SUPERSIZE\nBigger ball, more Tickets",
	BoardTitle = "BIGGEST DROPS",
	Hype = "HYPE",
}

-- ProximityPrompt texts.
Content.Prompts = {
	Upgrades = "Upgrades",
	LiftBench = "Lift!",
	Treadmill = "Run!",
	Supersize = "Supersize",
	Action = "Hold",
}

-- HUD labels.
Content.Hud = {
	Tickets = "Tickets",
	Strength = "Strength %d", -- %d = level
	Speed = "Speed %d", -- %d = level
	Carry = "Carry %d", -- %d = balls you carry
	Pumped = "PUMPED x2 (%d trips)", -- %d = trips left
	Tally = "+%s", -- %s = drop tally so far
	Combo = "x%d HITS", -- %d = combo ladder rung (10, 25, 50...)
	LinedUp = "LINED UP!",
	LinedUpLeft = "LINED UP! %d", -- %d = whole seconds left in the window (rev 3)
	Busy = "Machine busy!",
	GoldenHourIn = "GOLDEN HOUR IN %s", -- %s = "m:ss"
	GoldenHourLeft = "GOLDEN HOUR %s", -- %s = "m:ss"
	FeverLeft = "FEVER %s", -- %s = "m:ss"
	Hype = "HYPE %d%%", -- %d = percent full
	SupersizeBadge = "S%d", -- %d = Supersize level
}

-- Onboarding prompts (one-time per account; top third of the screen).
Content.Onboarding = {
	GrabBall = "Grab a Mega Ball!",
	Climb = "Climb to the deck!",
	HoldDrop = "Hold DROP to pour!",
	GoldTip = "Gold balls can win x1,000!",
	BuyFirst = "Buy Ball Value!",
	SpendJackpot = "Spend your jackpot!",
	WaitLinedUp = "Pour while LINED UP to make gold!", -- rev 3
	Stations = "Train here: PUMPED = 2x XP!",
	Slide = "Wheee! Slide back down!",
	Wait = "WAIT...", -- the DROP button label until the tutorial window opens
	Now = "NOW!", -- the DROP button label when it opens
	NextTimeLinedUp = "Next time: wait for LINED UP!",
}

-- Fall and payout feedback (banners <= 40 chars).
Content.Fall = {
	Gold = "GOLD!",
	Jackpot = "JACKPOT x1,000!",
	JackpotPay = "+%s TICKETS!", -- %s = jackpot payout
	StackBonus = "STACK BONUS x%s", -- %s = 1 + 0.15 x (balls - 1), one decimal ("2.4")
	GoldShotMissed = "Gold shot missed the ring!", -- rev 4: the first LINED UP ball missed
	NoGold = "Pour while LINED UP for gold!", -- toast once per session when an untimed pour crosses the ring
	SoClose = "SO CLOSE!",
	KickedOut = "SO CLOSE! It bounced out!", -- gold ball failed the cup's open roll (GDD 8.1 rev 2)
	Bin = "x%s", -- %s = bin multiplier ("0.5", "25")
	Slam = "+%s", -- %s = drop total
	NewBest = "NEW BEST DROP!",
	MegaDrop = "MEGA DROP!",
	Peg = "+%s", -- %s = peg points
}

-- Server-wide announcements (everyone sees them).
Content.Announce = {
	Jackpot = "%s hit the JACKPOT!", -- %s = player name
	Supersized = "%s SUPERSIZED to S%d!", -- %s = name, %d = level
	FeverStart = "FEVER! All Tickets x2!",
	FeverYou = "You started FEVER!",
	FeverEnd = "FEVER over. Fill it again!",
	GoldenHourSoon = "Golden Hour in 10 seconds!",
	GoldenHourStart = "GOLDEN HOUR! Ring 2x wide!",
	GoldenHourEnd = "Server jackpots: %d", -- %d = jackpots this Golden Hour
	RingMoved = "The Gold Ring moved!",
}

-- Training level-ups and deck unlocks.
Content.Training = {
	StrengthUp = "STRENGTH %d!", -- %d = new level
	StrengthEffect = "Carry %d balls!", -- %d = balls
	SpeedUp = "SPEED %d!",
	SpeedEffect = "You climb faster!",
	StrengthMax = "Max Strength! 40 balls!",
	SpeedMax = "Max Speed!",
	Pumped = "PUMPED! 2x XP for 2 trips!",
	HoldToTrain = "Keep training...",
	DeckUnlocked = "%s UNLOCKED!", -- %s = deck name
	DeckLocked = "Reach Speed %d to unlock!", -- %d = level
}

Content.Decks = {
	Low = "Low Deck",
	Mid = "Mid Deck",
	Top = "Top Deck",
}

-- Upgrades (ids match Config). Desc uses %s for "now -> next" values, pre-formatted.
Content.Upgrades = {
	Title = "Upgrades",
	Level = "Lv %d",
	Cost = "%s Tickets",
	NotEnough = "Need %s more Tickets", -- %s = shortfall
	Bought = "%s upgraded!", -- %s = upgrade name
	BallValue = { Name = "Ball Value", Desc = "Each ball is worth more: %s -> %s" },
	PegBonus = { Name = "Peg Bonus", Desc = "Every peg pays more: %s -> %s" },
	BinPower = { Name = "Bin Power", Desc = "All Prize Bins: x%s -> x%s" },
	GoldRing = { Name = "Gold Ring", Desc = "Bigger Gold Ring: %s -> %s studs" },
}

-- Supersize (prestige).
Content.Supersize = {
	Title = "SUPERSIZE",
	Need = "Need %s Tickets", -- %s = cost
	Progress = "Supersize: %d%% there", -- %d = percent
	Gain = "+50% Tickets and +50% XP, forever",
	Resets = "Resets: Tickets, upgrades, Strength, Speed",
	Keeps = "Keeps: skins, trails, Best Drop",
	Done = "SUPERSIZED! S%d", -- %d = new level
	Tiers = { "Silver", "Gold", "Ruby", "Emerald", "Diamond", "Rainbow" },
}

-- Shop items (ids match the Shop config).
Content.ShopItems = {
	skin_classic = "Classic Red",
	skin_sky = "Sky Blue",
	skin_bubblegum = "Bubblegum",
	skin_lime = "Lime Glow",
	skin_lava = "Lava",
	skin_galaxy = "Galaxy",
	skin_chrome = "Chrome",
	trail_sparkle = "Sparkle Trail",
	trail_comet = "Comet Trail",
	trail_rainbow = "Rainbow Trail",
	trail_lightning = "Lightning Trail",
}

-- Daily challenges (ids match the Daily pool). {target} filled by the kit UI.
Content.Challenges = {
	drops = "Drop {target} times",
	pegs = "Hit {target} pegs",
	centre = "Land {target} balls in x25",
	gold = "Make {target} gold balls",
	fever = "Start or join {target} FEVER",
	topdeck = "Drop {target} times from the Top Deck",
}

-- Overrides merged into the kit's default Content.
Content.Kit = {
	Currency = "Tickets",
	Phases = {
		Lobby = "Golden Hour soon",
		Countdown = "Golden Hour starting!",
		Playing = "GOLDEN HOUR!",
		Results = "Golden Hour over!",
	},
	EndReasons = {
		timeout = "Golden Hour over!",
		allOut = "Golden Hour over!",
		lastStanding = "Golden Hour over!",
		empty = "Golden Hour over!",
		forced = "Golden Hour over!",
		error = "Golden Hour over!",
	},
	Reasons = {
		funds = "Not enough Tickets yet!",
	},
	NextGoal = {
		BuyNow = "You can buy {name} now!",
		Save = "{left} more Tickets for {name}",
		Play = "Drop again!",
		Best = "Beat your best drop: {target}",
	},
}

-- Game NextGoal sources (string.format).
Content.NextGoal = {
	Upgrade = "%s more Tickets for %s", -- %s = shortfall, %s = upgrade name + level
	Deck = "Speed %d unlocks the %s", -- %d = level, %s = deck name
	Supersize = "Supersize: %d%% there", -- %d = percent
}

-- Store page (Roblox description, <= 1,000 chars).
Content.Store = {
	Name = "Mega Ball Drop",
	Description = "Lift a GIANT ball over your head, climb the biggest ball-drop machine ever built, and pour your balls in! "
		.. "Every peg you hit pays Tickets, your combo climbs with every bounce, and the Prize Bins multiply it all. "
		.. "Ride the Drop Rail and time your drop through the Gold Ring: a gold ball can land in the drifting x1,000 JACKPOT BIN! "
		.. "Train Strength to stack more giant balls and Speed to climb higher, then take the slide back down. "
		.. "Fill the Hype Meter with everyone on the server for FEVER, catch Golden Hour every 5 minutes, upgrade your bins, "
		.. "and Supersize for permanent boosts and a bigger ball. How big can your drop get?",
}

return Content
