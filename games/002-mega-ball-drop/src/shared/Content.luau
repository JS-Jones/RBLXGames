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
		"Carry GIANT balls up the tower!",
		"Pour them through the moving rings!",
		"Buy floors and reach the TOP!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, %s!", -- %s = display name
}

-- Input labels, picked from the last input type.
Content.Input = {
	Drop = { Touch = "HOLD", Keyboard = "HOLD E", Gamepad = "HOLD R2" },
	Ability = { Touch = "TAP", Keyboard = "Q", Gamepad = "Y" }, -- rev 4
}

Content.Buttons = {
	Skip = "SKIP", -- Producer glue: slide skip button
	Drop = "DROP",
	Upgrades = "UPGRADES",
	Shop = "SHOP",
	Train = "TRAIN",
	Buy = "BUY",
	Max = "MAX",
	BuyMax = "BUY MAX", -- rev 4
	Ability = "ABILITY", -- rev 4 (shows the equipped ability's name when one is equipped)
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
	Abilities = "ABILITIES", -- Producer glue: Abilities stand sign
	BoothSub = "Spend Tickets here!", -- Producer glue: requested by the world-builder
	Jackpot = "x1,000\nJACKPOT",
	DeckLow = "LOW DECK\nx1",
	DeckMid = "MID DECK\nx2",
	DeckTop = "TOP DECK\nx4",
	DeckLocked = "LOCKED", -- Producer glue: deprecated
	LiftBench = "LIFT BENCH\nTrain Strength",
	Treadmill = "TREADMILL\nTrain Speed",
	SupersizePad = "SUPERSIZE\nBigger ball, more Tickets",
	BoardTitle = "BIGGEST DROPS",
	BoardFloor = "HIGHEST FLOOR", -- Producer glue (rating gap 4)
	BoardSupersize = "TOP SUPERSIZE", -- Producer glue (rating gap 4)
	-- rev 4: floors (name signs at both landings), stations, pads. Deck* / LiftBench above are deprecated.
	Floor = "%s\nx%s", -- %s = floor name (upper case), %s = floor multiplier ("60")
	FloorLocked = "%s\nLOCKED", -- Producer glue: floors are bought with Tickets (rev 8)
	Gym = "WEIGHT BENCH\nTrain Strength",
	TrainingYard = "TRAINING YARD\nTrain while you rest",
	Hype = "HYPE",
}

-- ProximityPrompt texts.
Content.Prompts = {
	Upgrades = "Upgrades",
	Train = "Train", -- rev 4 AFK stations
	StopTrain = "Stop",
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
	SweepBand = "YOUR POUR", -- rev 8b: label on the predicted 16-stud sweep band
	HomeMarker = "HOME x3", -- rev 8b: label on the home ring's lane marker
	Weight = "x%s", -- rev 4, %s = ball weight badge ("1.2K")
	RingMult = "x%d", -- rev 4, %d = 1 + rings threaded (gold ball badge)
	AbilityReady = "READY",
	AbilityCooldown = "%ds", -- %d = seconds left
	Training = "Training %s +%s XP/s", -- rev 4, %s = stat name, %s = rate
	NextGoalTap = "Tap to go!",
	SupersizeBadge = "S%d", -- %d = Supersize level (also the overhead badge and the leaderstat, rev 10)
	SupersizeNone = "-", -- rev 10: the Supersize leaderstat at S0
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
	Slide = "Wheee! Slide back down!", -- rev 5: the slide is back (default way down)
	NowIn = "NOW in %d...", -- rev 5: trip 1-2 gate countdown, %d = whole seconds left
	-- rev 4 onboarding (no waits)
	ClimbLow = "Climb to LOW!",
	PourOnRing = "Pour when your line glows on a ring!",
	SweepTip = "Start pouring so your sweep crosses the ring markers!", -- rev 8
	HomeRingTip = "Centre your pour on your HOME RING: x3!", -- rev 8b
	UnlockTreetops = "Unlock TREETOPS!", -- rev 8
	SpendJackpotMax = "Spend your jackpot! Try BUY MAX!",
	TrainYard = "Train here while you rest!",
	AbilityShop = "Abilities are in the SHOP!",
	Wait = "WAIT...", -- the DROP button label during the trip 1-2 gate (rev 4b, <= 10 s)
	Now = "NOW!", -- the DROP button label when it opens
	NextTimeLinedUp = "Next time: wait for LINED UP!",
}

-- Fall and payout feedback (banners <= 40 chars).
Content.Fall = {
	HomeBalls = "HOME ×3: %d balls", -- Producer glue (review F5)
	PerfectSweep = "PERFECT SWEEP!", -- Producer glue (review F5)
	Gold = "GOLD!",
	Jackpot = "JACKPOT x1,000!",
	JackpotPay = "+%s TICKETS!", -- %s = jackpot payout
	StackBonus = "STACK BONUS x%s", -- %s = 1 + 0.15 x (balls - 1), one decimal ("2.4")
	GoldShotMissed = "Gold shot missed the ring!", -- rev 4: the first LINED UP ball missed
	NoGold = "Pour while LINED UP for gold!", -- toast once per session when an untimed pour crosses the ring
	SoClose = "SO CLOSE!",
	HomeRing = "HOME RING x3!", -- rev 8b: a ball threads the ring under your deck
	CupComing = "THE CUP IS COMING!", -- rev 4b jackpot dash (everyone sees it)
	Ring = "%s! x%d", -- rev 4, %s = ring name upper case ("EMERALD"), %d = 1 + rings threaded
	Split = "SPLIT! x%s", -- rev 4 Mega Split, %s = new weight
	Teleport = "Back to the Pile!", -- rev 4
	KickedOut = "SO CLOSE! It bounced out!", -- gold ball failed the cup's open roll (GDD 8.1 rev 2)
	Bin = "x%s", -- %s = bin multiplier ("0.5", "25")
	Slam = "+%s", -- %s = drop total
	NewBest = "NEW BEST DROP!",
	MegaDrop = "MEGA DROP!",
	Peg = "+%s", -- %s = peg points
}

-- Server-wide announcements (everyone sees them).
Content.Announce = {
	JackpotChat = "💥 JACKPOT! %s just hit x1,000 for %s Tickets!", -- Producer glue (patch 3): %s = player, %s = amount
	Jackpot = "%s hit the JACKPOT!", -- %s = player name
	Supersized = "%s SUPERSIZED to S%d!", -- %s = name, %d = level
	FeverStart = "FEVER! All Tickets x2!",
	FeverYou = "You started FEVER!",
	FeverEnd = "FEVER over. Fill it again!",
	GoldenHourSoon = "Golden Hour in 10 seconds!",
	GoldenHourStart = "GOLDEN HOUR! Big rings, 2x jackpots!",
	GoldenHourEnd = "Server jackpots: %d", -- %d = jackpots this Golden Hour
	RingMoved = "The Gold Ring moved!", -- deprecated
	-- rev 4
	FloorReached = "%s reached %s!", -- %s = name, %s = floor name (upper case)
	RingSlow = "%s slowed all the rings!", -- <= 40 chars with a 12-char name
	RingSlowEnd = "Rings back to speed!",
	HypeSpark = "%s sparked the Hype!",
	GoldenHourRings = "GOLDEN HOUR! Big rings, 2x jackpots!",
}

-- Training level-ups and deck unlocks.
Content.Training = {
	StrengthUp = "STRENGTH %d!", -- %d = new level
	StrengthEffect = "Carry %d balls!", -- %d = balls
	SpeedUp = "SPEED %d!",
	SpeedEffect = "You climb faster!",
	SpeedWalk = "Walk speed %d -> %d!", -- rev 8, %d = old WalkSpeed, %d = new
	StrengthMax = "Max Strength!", -- deprecated (unlimited in rev 4)
	SpeedMax = "Max Speed!",
	Pumped = "PUMPED! 2x XP for 2 trips!",
	HoldToTrain = "Keep training...",
	DeckUnlocked = "%s UNLOCKED!", -- %s = deck name
	DeckLocked = "Reach Speed %d to unlock!", -- %d = level
	-- rev 4
	FloorUnlocked = "%s UNLOCKED!", -- %s = floor name (upper case)
	FloorReward = "First visit: +%s Tickets!", -- %s = reward
	SpeedFloor = "SPEED %d! %s unlocked!", -- deprecated (rev 8: floors are bought)
	FloorLocked = "That floor is locked!", -- rev 9 (F7)
	StationBusy = "Someone's on it. Try the next one!",
	-- rev 5
	Milestone = "MILESTONE! +%s Tickets", -- %s = bonus, every 5th level of any stat
	SlideXp = "+%s XP", -- %s = slide XP pop
	SkipTip = "SKIP = fast, slide = training!",
}

-- rev 4: the 10 floors (index = floor number) and their rings (same index). Upper-case them for banners.
Content.Floors = {
	-- rev 8 (owner: better names)
	"Tippy Toes", "Treetops", "Rooftop Rush", "Cloud Hopper", "Cloud Nine",
	"Jet Stream", "Thin Air", "Edge of the Sky", "Moonwalk", "Star Summit",
}
-- rev 8: short names for the height map ticks (<= 8 chars).
Content.FloorShort = {
	"Toes", "Trees", "Roofs", "Clouds", "Nine",
	"Jet", "Thin Air", "Edge", "Moon", "Summit",
}
Content.Rings = {
	"Golden", "Emerald", "Ruby", "Obsidian", "Diamond",
	"Sapphire", "Amethyst", "Moonstone", "Stardust", "Rainbow",
}

-- deprecated (rev 1-3 decks); use Content.Floors.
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
	GoldRing = { Name = "Gold Ring", Desc = "Bigger Gold Ring: %s -> %s studs" }, -- deprecated
	RingReach = { Name = "Ring Reach", Desc = "Your balls catch rings from farther: +%s -> +%s studs" }, -- rev 4
}

-- Supersize (prestige).
Content.Supersize = {
	Title = "SUPERSIZE",
	Need = "Need %s Tickets", -- %s = cost
	Progress = "Supersize: %d%% there", -- %d = percent
	Count = "%s / %s Tickets", -- patch 5: on the bar and over the pad; %s = Tickets now (short), %s = cost (short)
	More = "%s more Tickets to SUPERSIZE", -- patch 5: %s = the Tickets still needed (short)
	Ready = "READY! Costs %s Tickets", -- patch 5: %s = cost (short)
	Max = "MAX SUPERSIZE!", -- patch 5: the top tier
	Gain = "+50% Tickets and +50% XP, forever", -- plain text, never passed to string.format
	Multiplier = "x%s TICKETS FOREVER", -- rev 4, %s = 1 + 0.5 x next level ("2.5")
	Resets = "Resets: Tickets, upgrades, Strength", -- rev 4
	Keeps = "Keeps: Speed, floors, shop, abilities", -- rev 9 (QA-29: no Jump)
	Done = "SUPERSIZED! S%d", -- %d = new level
	Tiers = { "Silver", "Gold", "Ruby", "Emerald", "Diamond", "Rainbow" },
}

-- Shop items (ids match the Shop config).
Content.ShopItems = {
	-- owner 2026-12-13: shapes (the shop's Shapes tab)
	shape_ball = "Mega Ball",
	shape_cube = "Cube",
	shape_oval = "Egg",
	shape_octagon = "Octagon",
	shape_smiley = "Smiley",
	shape_star = "Star",
	shape_diamond = "Diamond",
	-- rev 8 skins and trails
	skin_beachball = "Beach Ball",
	skin_watermelon = "Watermelon",
	skin_disco = "Disco",
	skin_moonrock = "Moon Rock",
	skin_blackhole = "Black Hole",
	trail_cloudpuff = "Cloud Puff Trail",
	trail_rocketflame = "Rocket Flame Trail",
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
	-- rev 4
	skin_prism = "Neon Prism",
	trail_starfall = "Starfall Trail",
	ability_ringslow = "Ring Slow",
	ability_hypespark = "Hype Spark",
	ability_luckycup = "Lucky Cup",
	ability_ballburst = "Ball Burst",
	ability_megasplit = "Mega Split",
	-- rev 7: VIP pass items (granted by the VIP pass, never sold for Tickets)
	skin_vipgold = "VIP Gold",
	skin_sunburst = "Sunburst", -- rev 10: Starter Bundle only
	trail_golddust = "Gold Dust Trail",
}

-- rev 7: shop item descriptions (items without an entry show no description line).
Content.ShopDesc = {
	skin_vipgold = "A shining gold Mega Ball. VIP only!",
	skin_sunburst = "A blazing orange-yellow Mega Ball. Starter Bundle only!",
	trail_golddust = "Golden sparkles behind every ball. VIP only!",
	VipOnly = "Get the VIP pass to unlock", -- the shop row's button text for VIP items you don't own
}

-- rev 4: ability descriptions for the shop (ids match the Shop config).
Content.AbilityDesc = {
	ability_ringslow = "Slows ALL rings and the cup for everyone (20 s)",
	ability_hypespark = "Adds 25% to the server Hype Meter",
	ability_luckycup = "2x jackpot chance for your next 3 drops",
	ability_ballburst = "Your next pick-up carries 2x balls",
	ability_megasplit = "Every peg hit DOUBLES your balls (up to x64)",
}
Content.AbilityUsed = {
	ability_ringslow = "RINGS SLOWED!",
	ability_hypespark = "HYPE SPARKED!",
	ability_luckycup = "LUCKY CUP x3!",
	ability_ballburst = "BALL BURST! 2x balls!",
	ability_megasplit = "MEGA SPLIT READY!",
	Refused = "Rings already slowed!", -- Ring Slow while one is active
	RefusedFever = "FEVER is already on!", -- Hype Spark during FEVER
}

-- rev 6 (QA-20): one refusal toast per server reason, keyed by the reason string. Unknown reason -> Default.
Content.AbilityRefused = {
	active = "Rings already slowed!", -- Ring Slow while one is running or pending
	fever = "FEVER is already on!", -- Hype Spark during FEVER
	charged = "Lucky Cup is already charged!", -- Lucky Cup with drops still left
	pending = "Already armed for your next drop!", -- Ball Burst / Mega Split not used yet
	cooldown = "Ability recharging!",
	none = "Equip an ability first!",
	Default = "Can't use that right now.",
}

-- Daily challenges (ids match the Daily pool). {target} filled by the kit UI.
Content.Challenges = {
	drops = "Drop {target} times",
	pegs = "Hit {target} pegs",
	centre = "Land {target} balls in x25",
	gold = "Make {target} gold balls",
	fever = "Start or join {target} FEVER",
	topdeck = "Drop {target} times from the Top Deck", -- deprecated
	-- rev 4
	rings = "Thread {target} rings",
	deep = "Thread {target} rings with one ball",
	afk = "Train {target} seconds at a station",
	topfloor = "Drop {target} times from your highest floor",
}

-- rev 7: rotating server events (ids match Config). Countdown/banners <= 40 chars.
Content.Events = {
	Next = "%s IN %s", -- %s = event name upper case, %s = "m:ss"
	Left = "%s %s", -- %s = event name upper case, %s = "m:ss" left
	Soon = "%s in 10 seconds!", -- %s = event name
	GoldenHour = { Name = "Golden Hour", Start = "GOLDEN HOUR! Big rings, 2x jackpots!", Result = "Server jackpots: %s",
		Tip = "For 60 s every ring is 1.5x wider and jackpots are twice as likely. For everyone!" },
	BallRain = { Name = "Ball Rain", Start = "BALL RAIN! 2x balls per pick-up!", Result = "Balls dropped: %s",
		Tip = "For 60 s every pick-up carries twice the balls. Grab a stack and go!" },
	RingRush = { Name = "Ring Rush", Start = "RING RUSH! Slow, wide rings!", Result = "Rings threaded: %s",
		Tip = "For 60 s all rings and the cup move at half speed and are 25% wider." },
	Fever = { Name = "FEVER", Tip = "Every drop fills the Hype Meter. When it's full: 2x Tickets for everyone, 30 s." },
}

-- rev 7: Robux store (ids match Config.Monetization). Desc lines <= 60 chars.
Content.Robux = {
	Button = "STORE",
	Title = "Store",
	TabPasses = "Passes",
	TabTickets = "Tickets",
	TabOffers = "Offers", -- rev 10
	Owned = "OWNED",
	Buy = "%d R$", -- %d = Robux price (shown with the Robux icon)
	Grants = "+%s Tickets", -- %s = exact pack amount right now
	Thanks = "Thank you! Enjoy!",
	Granted = "+%s Tickets added!", -- %s = amount
	Failed = "Purchase didn't go through. No Robux spent.",
	NoThanks = "No thanks",
	StandSign = "PASS STAND\nBoosts and rides",
	Products = {
		TicketHandful = { Name = "Ticket Handful", Desc = "A handful of Tickets, sized to your drops" },
		TicketBucket = { Name = "Ticket Bucket", Desc = "A bucket of Tickets, sized to your drops" },
		TicketCrate = { Name = "Ticket Crate", Desc = "A crate of Tickets, sized to your drops" },
		TicketVault = { Name = "Ticket Vault", Desc = "A whole vault of Tickets, sized to your drops" },
		ServerFever = { Name = "Server FEVER", Desc = "Start FEVER for EVERYONE: 2x Tickets for 30 s" },
		StarterBundle = { Name = "Starter Bundle", Desc = "Tickets, 30 min of 2x Tickets and the Sunburst skin" }, -- rev 10
	},
	Passes = {
		DoubleTickets = { Name = "x2 Tickets", Desc = "Every drop pays double, forever" },
		DoubleBalls = { Name = "x2 Balls", Desc = "Carry twice the balls on every pick-up" },
		SpeedCoil = { Name = "Speed Coil", Desc = "Walk 25% faster (toggle on the HUD)" },
		JumpCoil = { Name = "Jump Coil", Desc = "Jump 1.5x higher" },
		FlyingCarpet = { Name = "Flying Carpet", Desc = "Fly to any floor you've unlocked" },
		Vip = { Name = "VIP", Desc = "+10% Tickets, VIP tag, gold skin and trail" },
		AllFloors = { Name = "All Floors", Desc = "Unlock all 10 floors instantly, up to Star Summit!",
			Card = "Skip the climb: every floor, right now" }, -- rev 10b (owner)
	},
	Toggle = { On = "ON", Off = "OFF" },
	Carpet = "CARPET",
	Soon = "SOON", -- F10: store rows whose id is 0
	CarpetRefused = { -- F10: Carpet remote reasons
		rail = "Hop off the rail first!", -- Producer glue (patch 3)
		slide = "Finish your slide first!",
		station = "Leave the station first!",
		air = "Land first, then fly!",
		pass = "You need the Flying Carpet pass.",
		bad = "Pick a floor first!",
		locked = "Unlock that floor first!",
		where = "Stand at the Pile or a landing to fly.",
		busy = "Already flying!",
		cooldown = "Carpet recharging!",
		empty = "Grab your balls first!",
	},
	CarpetPick = "Fly to which floor?",
	ServerFeverAnnounce = "%s started FEVER for everyone!", -- %s = name
	AllFloorsGranted = "ALL FLOORS UNLOCKED! Go to the top!", -- rev 10b
	-- rev 10: Starter Bundle (early bird: first 24 h after your first join, once). Timers are real (server time).
	Starter = {
		Title = "STARTER BUNDLE",
		Line1 = "+%s Tickets", -- %s = amount right now
		Line2 = "30 min of 2x Tickets",
		Line3 = "Sunburst skin (bundle only)",
		EndsIn = "Ends in %s", -- %s = "h:mm:ss" left in the 24 h window
		Once = "One per player",
		KioskSign = "STARTER BUNDLE\nNew player deal",
		Bought = "Starter Bundle unlocked! Enjoy!",
	},
	Boost = {
		Hud = "2x TICKETS %s", -- %s = "m:ss" boost time left (counts only while playing)
		Tip = "Your Starter boost: 2x Tickets while you play. Paused when you leave.",
	},
	-- rev 10: the Daily Deal (one pack +50%, ends at the next UTC midnight for everyone).
	Deal = {
		Title = "DAILY DEAL",
		Line = "%s: +50%% Tickets today", -- %s = pack name
		EndsIn = "Ends in %s", -- %s = "h:mm:ss" to UTC midnight
		Badge = "+50%",
	},
	-- rev 10: the can't-afford flow (toast, then after 0.5 s the smallest covering pack).
	NotEnough = "Not enough Tickets!",
	Covers = "%s covers it: +%s Tickets", -- %s = pack name, %s = amount
	-- rev 10: plaza signs and booths (prompts open the purchase).
	Signs = {
		TicketBooth = "TICKET BOOTH\nTop up your Tickets",
		CarpetSign = "SKIP THE STAIRS!\nFlying Carpet",
		VipRope = "VIP\n+10% Tickets and gold style",
		AllFloors = "ALL FLOORS\nUnlock the whole tower", -- rev 10b
	},
	Prompts = { Buy = "Buy", Look = "Look" },
	Upsell = {
		Carpet = "Tired of stairs? Flying Carpet!",
		DoubleBalls = "Bigger stacks? Try x2 Balls!",
	},
}

-- rev 7: invite friends.
Content.Invite = {
	Button = "INVITE",
	Tip = "Invite a friend: you both get Tickets!",
	Joined = "%s joined from your invite! +%s", -- %s = friend name, %s = reward
	Welcome = "Welcome! Your friend's gift: +%s", -- %s = gift
	Bonus = "Invite bonus: +%d%% Tickets", -- %d = percent (5 per friend, max 25)
	Pending = "Invite rewards waiting: +%s", -- %s = total paid on join
	Rule = "Your friend plays 10 min and drops 10 times: you both get Tickets!", -- rev 9 (QA-33)
}

-- rev 7: daily streak panel.
Content.DailyStrip = {
	Title = "Daily Streak",
	Day = "Day %d", -- %d = 1..7
	Claim = "CLAIM",
	Claimed = "Come back tomorrow!",
	BigChest = "BIG CHEST",
	Reset = "Miss a day and the streak restarts",
}

-- rev 8: floor gates and unlocks (bought with Tickets, in order).
Content.FloorGate = {
	Sign = "%s\n%s Tickets", -- %s = floor name upper case, %s = cost
	Prompt = "Unlock",
	Button = "UNLOCK",
	NeedPrev = "Unlock %s first!", -- %s = previous floor name
	NotEnough = "Need %s more Tickets", -- %s = shortfall
	Unlocked = "%s UNLOCKED!", -- %s = floor name upper case
	Owned = "Owned",
	FirstVisit = "First drop here: +%s!", -- %s = first-visit bonus
	Top = "YOU REACHED THE TOP!",
	TopAnnounce = "%s reached STAR SUMMIT!", -- %s = name
}

-- rev 8: height map HUD (right edge).
Content.HeightMap = {
	You = "YOU",
	Top = "TOP",
	Tip = "%s  x%s\n%s", -- %s = floor name, %s = floor multiplier, %s = "Owned" or the cost line
	Cost = "Unlock: %s Tickets", -- %s = cost
	Element = "New here: %s", -- %s = element name
}

-- rev 8: floor elements (ids match Config). Tip shows once on first unlock and in tooltips.
Content.Elements = {
	peg = { Name = "Pegs", Tip = "Every hit pays Peg Value." },
	bumper = { Name = "Bumpers", Tip = "BUMPERS kick balls away! +3 per hit." },
	spinner = { Name = "Spinners", Tip = "SPINNERS whirl balls off sideways! +2 per hit." },
	pad = { Name = "Bounce Pads", Tip = "BOUNCE PADS launch balls up for more hits! +2." },
	gold = { Name = "Gold Pegs", Tip = "GOLD PEGS pay big! +5 per hit." },
	splitter = { Name = "Splitters", Tip = "SPLITTERS turn one ball into TWO!" },
	portal = { Name = "Portals", Tip = "Orange in, blue out! +4 per warp." },
	comet = { Name = "Comet Pegs", Tip = "COMET PEGS: +3, and that ball is worth 1.5x!" },
	vortex = { Name = "Vortex", Tip = "The VORTEX holds a ball, spins it, then drops it! +10." },
	Pop = "+%s", -- %s = points (x PegValue, formatted)
	Split = "SPLIT!",
	Warp = "WARP!",
}

-- rev 8: tooltips (stay until dismissed).
Content.Tooltip = {
	Info = "i",
	Close = "x",
	Cooldown = "Cooldown: %ds", -- %d = seconds
	Duration = "Lasts: %ds", -- %d = seconds
	Price = "Price: %s Tickets", -- %s = price
	Abilities = {
		ability_ringslow = "All rings and the cup slow to 40% for 20 s, for EVERYONE on the server.",
		ability_hypespark = "Instantly adds 25% to the server's Hype Meter. Not during FEVER.",
		ability_luckycup = "Your next 3 drops have double the jackpot chance.",
		ability_ballburst = "Your next pick-up carries twice as many balls.",
		ability_megasplit = "Your next drop: every hit doubles a ball's value badge, up to x64.",
	},
	Upgrades = {
		BallValue = "Base Tickets every ball is worth.",
		PegBonus = "Tickets for every peg or element hit (x its points).",
		BinPower = "Multiplies every Prize Bin. Watch the bins change!",
		RingReach = "Your balls catch rings from a little farther away.",
	},
}

-- rev 8: the GOALS board (daily quests, streak, milestones).
Content.Goals = {
	Button = "GOALS",
	Title = "Goals",
	TabDaily = "Daily Quests",
	TabMilestones = "Milestones",
	Claim = "CLAIM",
	Claimed = "Done!",
	Reward = "Reward: %s", -- %s = Tickets
	Progress = "%s / %s", -- %s = progress, %s = target
	ResetsIn = "New quests in %s", -- %s = "h:mm"
	BoardSign = "GOALS\nQuests and milestones",
	OpenPrompt = "Open GOALS",
	ClaimTip = "Open GOALS to claim!",
	Tracks = {
		strength = "Reach Strength %d", -- %d = level
		speed = "Reach Speed %d",
		floors = "Unlock %s", -- %s = floor name
		drops = "Drop %s times", -- %s = count
		rings = "Thread %s rings",
		jackpots = "Win %s jackpots",
		supersize = "Supersize to S%d",
		bestdrop = "Best drop of %s", -- rev 9, %s = threshold (1K, 10K, ...)
	},
}

-- Overrides merged into the kit's default Content.
Content.Kit = {
	Currency = "Tickets",
	Kinds = { shape = "Shapes" }, -- owner 2026-12-13 (merged over the kit's skin / trail / ability labels)
	Phases = {
		Lobby = "Server event soon", -- rev 7: the HUD shows Content.Events.Next instead
		Countdown = "Event starting!",
		Playing = "SERVER EVENT!",
		Results = "Event over!",
	},
	EndReasons = {
		timeout = "Event over!",
		allOut = "Event over!",
		lastStanding = "Event over!",
		empty = "Event over!",
		forced = "Event over!",
		error = "Event over!",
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
	Deck = "%s Tickets unlocks the %s", -- deprecated (unused)
	Supersize = "SUPERSIZE: %s / %s Tickets", -- patch 5: %s = Tickets now (short), %s = the next Supersize cost
	-- rev 4 (HUD next-goal line, in priority order)
	BuyUpgrade = "BUY %s %d!", -- %s = upgrade name, %d = next level
	Floor = "%s Tickets unlocks %s: %d%%", -- patch 5 (rev 8 costs): %s = floor cost (short), %s = name upper, %d = %
	Ability = "%s: %d%%", -- %s = ability name, %d = percent of price
	Best = "Beat your best drop: %s", -- %s = best
}

-- Store page (Roblox description, <= 1,000 chars).
Content.Store = {
	Name = "Mega Ball Drop",
	Description = "Lift a GIANT stack of balls over your head and climb a 10-floor ball-drop tower, from Tippy Toes past "
		.. "the clouds all the way to Star Summit in space! Pour your balls in: every peg, bumper, spinner and splitter pays "
		.. "Tickets, and the Prize Bins multiply it all. Sweep your pour through moving gem rings (Golden, Emerald, Ruby, "
		.. "Diamond and more). Every ring stacks a bigger multiplier and a chance at the x1,000 JACKPOT! Train Strength for "
		.. "unlimited balls and Speed to climb faster, spend Tickets to unlock higher floors, show off ball skins and trails, "
		.. "and team up for FEVER and server events. Can you reach the top?",
}

-- patch 4 (owner 2026-12-13): the guided chain after drop 1, and the pass promo (patch 5: every 5 min)
Content.Guide = {
	Train = "Train STRENGTH to 5!",
	TrainProgress = "Strength %d / 5",
	Pile2 = "Grab more Mega Balls!",
	Upgrades = "Open UPGRADES!",
	Supersize = "You can SUPERSIZE!",
	Done = "You're a pro now!",
	PileTrain = "Train STRENGTH to 5 first!",
	Shape = "Buy a new SHAPE in the SHOP!", -- owner 2026-12-13: the tutorial step after UPGRADES
	-- owner 2026-12-14: the on-screen pointer's labels (what to tap next, inside menus too)
	PointDrop = "Hold DROP!",
	-- owner 2026-12-17: the free taste of the top, and the locked-stairs gates
	Taste = "FREE ride to the TOP floor!",
	TasteButton = "FREE RIDE TO THE TOP!",
	PointTaste = "Tap for a FREE ride!",
	TasteDone = "That was STAR SUMMIT x60! Unlock floors to climb back up!",
	StairsLocked = "%s\n%s Tickets",
	StairsPrompt = "Unlock",
	PointBuy = "Tap BUY!",
	PointClose = "Close, then SHOP!",
	PointShapesTab = "Tap SHAPES!",
	PointBuyShape = "Buy this shape!",
	PointSupersize = "Tap to SUPERSIZE!",
	Goals = "Claim your first reward in GOALS!", -- owner 2026-12-14: the tutorial step before Supersize
	PointGoals = "Open GOALS!",
	PointMilestones = "Tap MILESTONES!",
	PointClaim = "CLAIM your reward!",
	StepDone = "Step done!",
	Progress = "%d/%d  %s",
	ShapeDone = "New shape! It pays more Tickets!",
	PileSupersize = "SUPERSIZE first! Head to the pad!",
}

-- owner 2026-12-13: every skin / trail / shape card shows its Ticket multiplier
Content.ShopMult = "x%s TICKETS"

Content.Promo = {
	Title = "LIMITED PICK",
	BuyNow = "BUY NOW",
	Close = "X",
	Passes = {
		FlyingCarpet = { name = "Flying Carpet", desc = "Fly straight to any floor you own, from anywhere!" },
		DoubleTickets = { name = "x2 Tickets", desc = "Double every Ticket you win, forever." },
		DoubleBalls = { name = "x2 Balls", desc = "Carry twice the Mega Balls on every trip." },
		SpeedCoil = { name = "Speed Coil", desc = "Zoom around the plaza at top speed." },
		JumpCoil = { name = "Jump Coil", desc = "Leap up the stairs in giant bounds." },
		Vip = { name = "VIP", desc = "+10% Tickets, a VIP tag and a gold name." },
		AllFloors = { name = "All Floors", desc = "Unlock all 10 floors right now." },
		StarterBundle = { name = "Starter Bundle", desc = "A big Ticket boost, x2 Tickets for 30 min and the Sunburst skin!" },
	},
}

return Content
