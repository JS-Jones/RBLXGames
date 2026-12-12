--!strict
--[[
	Content: every player-facing string in Escape the Vacuum Champ (owner: game-designer). Rules: design/gdd.md.
	Kit keys (Currency, Phases, EndReasons, Reasons, NextGoal, Results, Daily, Collection, CoinLines, Kinds) live in
	Content.Kit and are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit). Kit templates use
	{name} style; game templates use string.format:
	  %s  a name (player names truncated to 12 chars + "…") or a number ALREADY formatted ("1.2K")
	  %d  a small whole number (counts, seconds, score)
	Limits: banners/toasts/announcer lines <= 40 chars, buttons <= 12, signs <= 3 short lines.
	SAFETY: the villain is K.O. Nozzle, our own character. Never add a real person's name, quotes, catchphrases or
	references to real events anywhere in this file. Wording stays cartoony: caught, binned, K.O.'d, bonked.
]]

local Content = {}

Content.GameName = "Escape the Vacuum Champ"
Content.Villain = "K.O. NOZZLE"

-- Intro card on first join (3 lines, ~0.6 s apart, <= 15 s total, skippable).
Content.Intro = {
	Title = "ESCAPE THE VACUUM CHAMP",
	Lines = {
		"K.O. NOZZLE is hungry!",
		"Slip his punches. Don't get binned!",
		"Crank the gloves and KNOCK HIM DOWN!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, %s!", -- %s = display name
}

-- Input labels, picked from the last input type.
Content.Input = {
	Crank = { Touch = "HOLD", Keyboard = "HOLD E", Gamepad = "HOLD X" },
	Rescue = { Touch = "TAP", Keyboard = "E", Gamepad = "X" },
	Eat = { Touch = "TAP", Keyboard = "E", Gamepad = "X" },
	Shove = { Touch = "TAP", Keyboard = "F", Gamepad = "B" },
	Ability = { Touch = "TAP", Keyboard = "Q", Gamepad = "Y" },
	Steer = { Touch = "TAP < >", Keyboard = "A / D", Gamepad = "STICK" },
	Ping = { Touch = "TAP IT", Keyboard = "CLICK IT", Gamepad = "AIM + X" },
}

Content.Buttons = {
	Action = "ACTION",
	Crank = "CRANK",
	Rescue = "RESCUE",
	Eat = "EAT",
	Shove = "SHOVE",
	Ability = "ABILITY", -- shows the equipped ability's name when one is equipped
	SteerLeft = "<",
	SteerRight = ">",
	SelfEject = "SELF-EJECT",
	SelfEjectUsed = "Used",
	Ping = "PING",
	Shop = "SHOP",
	Cards = "CARDS",
	Titles = "TITLES",
	Store = "STORE",
	Daily = "DAILY",
	Buy = "BUY",
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	Close = "Close",
	PlayAgain = "Play again",
	TapToPlay = "Tap to play",
	SitOut = "Sit out",
}

-- ProximityPrompt texts (ActionText / ObjectText).
Content.Prompts = {
	Crank = "Crank",
	CrankObject = "Spring Glove",
	Latch = "Rescue",
	LatchObject = "Bin Latch",
	Enter = "Enter the ring",
	EnterObject = "Fight Night",
	BuyPass = "Buy",
	BuyPack = "Buy",
	Starter = "See offer",
}

-- World signs (<= 3 short lines each).
Content.Signs = {
	LobbyTitle = "KNOCK OUT\nTHE CHAMP",
	Poster = "K.O. NOZZLE\nUndefeated\nVacuum Champion",
	EntryPad = "STEP IN\nFight Night",
	ShopStand = "CORNER SHOP\nSkins, trails, moves",
	CollectionStand = "CHAMP CARDS\n& TITLES",
	BoardTitle = "TOP ROUND SCORES",
	Podium = "TONIGHT'S BEST",
	PassStand = "CHAMP PASSES",
	PopcornStand = "POPCORN STAND",
	StarterKiosk = "ROOKIE BUNDLE\nNew fighters only!",
	SelfEjectSign = "SELF-EJECT\nOnce per round",
	ModifierScreen = "TONIGHT:\n%s", -- %s = modifier name (upper case)
	-- In the den
	Glove1 = "SPRING GLOVE 1\nFireplace",
	Glove2 = "SPRING GLOVE 2\nMemorabilia Wall",
	Glove3 = "SPRING GLOVE 3\nTrophy Hatch",
	CrankHere = "CRANK\nHold to arm",
	ZoneUnarmed = "STRIKE ZONE",
	ZoneArmed = "ARMED!\nLure him here!",
	ZoneDented = "DENTED",
	GapSmall = "SMALL\nfits here",
	GapTiny = "TINY\nfits here",
	TrophyRoom = "TROPHY ROOM",
	TVCabinet = "CORNER",
	Wastebasket = "TRASH",
}

-- Size names (gdd §10.1).
Content.Sizes = {
	Normal = "Normal",
	Small = "Small",
	Tiny = "Tiny",
}

-- HUD labels.
Content.Hud = {
	Bell = "ROUND %d", -- %d = bell 1-3 (style.md ring card: "ROUND 2 · 1:43")
	BellFinal = "CHAMPIONSHIP ROUND",
	Knockdowns = "KNOCKDOWNS %d/%d", -- %d = landed, %d = needed (M1: 1, M2: 3)
	Lives = "LIVES %d",
	Size = "SIZE: %s", -- %s = Content.Sizes name
	Belly = "BELLY %d/%d", -- %d = kernels, %d = needed
	BellyFull = "BELLY FULL! Tap EAT",
	BinTimer = "%d", -- %d = seconds left, shown over Nozzle per binned player
	YouBinned = "BINNED! %d s", -- %d = seconds left
	NoseMeter = "He smells you!",
	LatchBillboard = "EJECT!", -- over the bin latch while anyone is binned
	Gassed = "GASSED!",
	Target = "HE'S AFTER YOU!",
	Protected = "Safe for %d s", -- %d = seconds
	TeamFree = "FREE",
	TeamBinned = "BINNED",
	TeamBunny = "BUNNY",
	ArrowCrank = "CRANK",
	ArrowZone = "LURE HERE",
	CrankProgress = "%d%%", -- %d = 0-100
	Modifier = "Tonight: %s", -- %s = modifier name
	Spectating = "You're a Dust Bunny! Help your team!",
	PingReady = "PING ready",
	PingCooldown = "PING in %d s", -- %d = seconds
	Record = "%d-%d", -- %d = wins, %d = losses
	Streak = "x%d", -- %d = streak (shown at 3+)
	Overhead = "%s · %s", -- %s = record ("12-3"), %s = title
}

-- Floating score pop-ups and toasts (<= 40 chars). %d = points unless noted.
Content.Pops = {
	Kernel = "+%d",
	Slip = "SLIPPED! +%d",
	BellSurvived = "STILL STANDING! +%d",
	FinalBell = "WENT THE DISTANCE! +%d",
	Rescue = "RESCUE! +%d",
	Clutch = "CLUTCH RESCUE! +%d",
	GloveArmed = "GLOVE ARMED! +%d",
	Knockdown = "KNOCKDOWN! +%d",
	Lured = "LURED! +%d",
	InsideJob = "INSIDE JOB! +%d",
	Door = "DOOR UNLOCKED! +%d",
	NewChampion = "NEW CHAMPION! +%d",
	GoldenKernel = "GOLDEN KERNEL! +%d",
	Ping = "PING! +%d",
	Bump = "BUMP!",
	Whiff = "He whiffed!",
	Ate = "CHOMP! You grew!",
}

-- Short toasts (<= 40 chars).
Content.Toasts = {
	Binned = "You got BINNED!",
	Emptied = "POOF! Into the trash!",
	LifeLost = "-1 life! %d left", -- %d = lives left
	LastLife = "Last life! Be careful!",
	Freed = "You're free! Run!",
	FreedBy = "%s freed you!", -- %s = rescuer name
	SniffWarn = "He smells you! Move!",
	Sniffed = "SNIFFED!",
	CrankInterrupted = "Bonked off the crank!",
	CrankHelp = "%s is cranking! Help!", -- %s = player name
	GloveArmedAll = "Glove %d is ARMED!", -- %d = 1-3
	GloveDented = "That glove is spent!",
	NeedSmall = "Too big! Shrink to fit!",
	NeedTiny = "Only TINY fighters fit!",
	EatNormal = "You're already full size!",
	EatInGap = "No room to grow here!",
	EatNotFull = "Fill your Belly first!",
	ShoveCooldown = "Shove recharging!",
	ShoveTooSoon = "No shoving yet!",
	ShoveProtected = "They're safe right now!",
	BinFull = "BIN FULL! He's slowing down!",
	SelfEjectUsed = "Self-Eject used this round",
	SelfEjectBlocked = "Can't eject right now!",
	JoinedMid = "You joined mid-fight! Go!",
	WaitNext = "You'll join the next round!",
	AfkSatOut = "You were away. Tap to play!",
	GoldenSpawn = "A GOLDEN KERNEL appeared!",
	PopcornPartyGift = "%s bought a POPCORN PARTY!", -- %s = buyer name
	Pinged = "%s pinged this!", -- %s = Dust Bunny name
	NewTitle = "New title: %s!", -- %s = title name
	NewCard = "New card: %s!", -- %s = card name
	DupeCard = "Duplicate! +%d Popcorn", -- %d = Popcorn
	StreakUp = "Win streak x%d!", -- %d = streak
	EjectSaved = "Self-Eject saved for your next bin!",
}

-- Objective line under the timer, per phase (<= 40 chars).
Content.Objective = {
	Lobby = "Step in the ring for Fight Night!",
	Bell1 = "Crank a glove. Lure him in!",
	Bell2 = "Squeeze under chairs! Arm glove 2!",
	Bell3 = "Go TINY! Mouse hole to glove 3!",
	Binned = "Steer him! Wait for the latch!",
	Out = "Dust Bunny: ping gloves for your team!",
}

-- Server-wide feed lines (kit-style {name} placeholders, use Content.format / Kit Content.format; <= 40 chars).
-- {name} = player name (truncated to 12 chars + "…"); {n} = knockdowns landed; {need} = knockdowns needed.
Content.Feed = {
	Binned = "{name} got BINNED!",
	Rescued = "{name} popped the latch!",
	RescuedClutch = "{name} made a CLUTCH rescue!",
	Knockdown = "{name} lured him in! DOWN {n}/{need}!",
	TeamWin = "NEW CHAMPIONS! The belt is yours!",
	Emptied = "{name} got dusted into the trash!",
}

-- Ring announcer and ref (all original gags; <= 40 chars). Lists are picked at random.
Content.Announcer = {
	Intro = { "In this corner...", "the UNDEFEATED...", "K.O. NOZZLE!" },
	RoundStart = { "DING DING! Fight Night is ON!", "He's hungry, folks!", "Keep those feet moving!" },
	Bell2 = { "BELL! Round two!", "Everybody's getting smaller!" },
	Bell3 = { "CHAMPIONSHIP ROUND!", "He's seeing red, folks!" },
	RearUp = { "He's rearing up!", "Here comes the glove!", "Peek-a-boo, here's the punch!" },
	Whiff = { "Swing and a miss!", "All motor, no aim!", "He punched the breeze!" },
	Slip = { "What a slip!", "Smooth as a fresh rug!", "Too slick for the champ!" },
	Gassed = { "He's GASSED, folks!", "The motor needs a breather!", "Somebody check his filter!" },
	Suction = { "He's switched to suction!", "Hold onto your shoelaces!" },
	Binned = { "Into the bin they go!", "Bagless and helpless!", "Somebody empty that bin!" },
	Rescue = { "Latch popped! They're out!", "What a save!", "Teamwork in the den!" },
	Emptied = { "Straight to the trash can!", "Poof! That's a dust-out!" },
	Armed = { "A glove is loaded!", "That spring is READY!" },
	Knockdown = { "DOWN GOES NOZZLE!", "BOING! What a shot!", "The crowd goes wild!" },
	RefCount = { "1...", "2...", "3..." },
	GetUp = { "He's up, and he's MAD!", "The champ shakes it off!" },
	Sniff = { "He's sniffing the furniture!", "No hiding from that nose!" },
	BinFull = { "The bin is PACKED!", "He's carrying the whole team!" },
	Charge = { "He's GALLOPING!", "Clear the rug!" },
	Uppercut = { "Uppercut incoming!", "Up, up and away!" },
	DustStorm = { "DUST STORM!", "Cover your eyes, folks!" },
	Shrink = { "YOU SHRINK!" },
	NewChampion = { "WE HAVE A NEW CHAMPION!", "The belt changes hands!" },
	ChampWins = { "THE CHAMP RETAINS!", "He flexes on his wheels!" },
	TimeUp = { "FINAL BELL!", "They went the distance!" },
	LastSurvivor = { "%s is the last one free!" }, -- %s = player name
}

-- One-time tips (gdd §18; once per account; <= 40 chars).
Content.Tips = {
	FirstArrow = "Run to the glove crank!",
	FirstRearUp = "He rears up = PUNCH! Move!",
	FirstSuction = "Blue light = SUCTION! Run sideways!",
	FirstGassed = "He's GASSED! Slip past or rescue!",
	FirstCrank = "Hold ACTION to crank!",
	FirstArmed = "Lure him into the gold zone!",
	FirstBinned = "Tap < > to steer! Friends can free you!",
	FirstFriendBinned = "Hit the gold latch on his bin!",
	FirstShrink = "Squeeze under the armchairs!",
	FirstTiny = "Find the mouse hole!",
	FirstBellyFull = "Belly full! EAT to grow back!",
	FirstSniff = "Don't camp! He sniffs you out!",
}

-- Bell stamps (big centre text).
Content.Stamps = {
	Bell = "DING DING!",
	Shrink = "YOU SHRINK!",
	NewMoves2 = "NEW MOVES: SWEEP + CHARGE",
	NewMoves3 = "NEW MOVES: UPPERCUT + DUST STORM",
	Knockdown = "KNOCKDOWN!",
	NewChampion = "NEW CHAMPION!",
	ChampWins = "THE CHAMP RETAINS!",
	FinalBell = "FINAL BELL!",
	Binned = "BINNED!",
	Slipped = "SLIPPED!",
	Gassed = "GASSED!",
}

-- Fight Night modifiers (gdd §13).
Content.Modifiers = {
	Standard = { Name = "Standard", Desc = "A classic Fight Night." },
	LightsOut = { Name = "Lights Out", Desc = "Only his lights glow. Listen close!" },
	PopcornParty = { Name = "Popcorn Party", Desc = "Popcorn everywhere!" },
	SugarRush = { Name = "Sugar Rush", Desc = "Everyone is FAST. Him too!" },
	Heavyweight = { Name = "Heavyweight", Desc = "He's HUGE and slow. Big suction!" },
}

-- Results screen extras (the kit draws the podium and coin lines).
Content.ResultsExtra = {
	TeamWin = "NEW CHAMPION!",
	ChampWins = "THE CHAMP RETAINS!",
	TimeUp = "WENT THE DISTANCE!",
	YourRecord = "Fight Record %d-%d", -- %d = wins, %d = losses
	RecordW = "+1 WIN",
	RecordL = "+1 LOSS",
	Knockdowns = "Knockdowns: %d/%d", -- %d = landed, %d = needed
	Mvp = "MVP: %s", -- %s = player name
	StatSlips = "Slips: %d",
	StatRescues = "Rescues: %d",
	StatDoors = "Doors: %d",
	StatKernels = "Popcorn: %d",
}

-- Shop (gdd §12.3). Desc shows on hover/tap (<= 40 chars).
Content.Shop = {
	RedRobe = { Name = "Red Corner Robe", Desc = "Walk out like a contender." },
	BlueRobe = { Name = "Blue Corner Robe", Desc = "Cool, calm, un-binnable." },
	Headgear = { Name = "Sparring Headgear", Desc = "Safety first, style second." },
	BucketHat = { Name = "Popcorn Bucket Hat", Desc = "Snack on your head." },
	RefStripes = { Name = "Ref Stripes", Desc = "Call the count yourself." },
	BunnyOnesie = { Name = "Dust Bunny Onesie", Desc = "Fluffy. Very fluffy." },
	GoldenRobe = { Name = "Golden Robe", Desc = "Shine brighter than the belt." },
	Toaster = { Name = "Toaster Challenger", Desc = "The champ's old rival." },
	TrailPopcorn = { Name = "Popcorn Pop", Desc = "Leave a snack trail." },
	TrailDust = { Name = "Dust Swirl", Desc = "Fast feet kick up dust." },
	TrailSunset = { Name = "Sunset Streak", Desc = "Golden hour, every hour." },
	TrailRope = { Name = "Ring Rope", Desc = "Red, white and blue ropes." },
	TrailConfetti = { Name = "Confetti Belt", Desc = "Celebrate every step." },
	SprintBurst = { Name = "Sprint Burst", Desc = "+40% speed for 2 s. 20 s recharge." },
	QuickCrank = { Name = "Quick Crank", Desc = "Arm gloves 20% faster." },
	BigShove = { Name = "Big Shove", Desc = "Longer shove, shorter recharge." },
	LightSnack = { Name = "Light Snack", Desc = "EAT with a smaller Belly (7)." },
	-- Robux-only cosmetics (never sold for Popcorn)
	RookieRobe = { Name = "Rookie Robe", Desc = "From the Rookie Bundle." },
	VipRobe = { Name = "VIP Robe", Desc = "For VIP fighters." },
	TitleBelt = { Name = "Title Belt", Desc = "From the Champ Pack." },
	GoldenGlove = { Name = "Golden Glove Trail", Desc = "From the Champ Pack." },
	Price = "%s Popcorn", -- %s = formatted price
	Owned = "Owned",
}

-- Champ Cards (gdd §12.4). Names are fight posters; all original.
Content.Cards = {
	RookieYear = "Rookie Year",
	RumbleRug = "Rumble on the Rug",
	BaglessBout = "The Bagless Bout",
	VsToaster = "Nozzle vs. The Toaster",
	CushionClassic = "Couch Cushion Classic",
	LampPost = "Lamp Post Brawl",
	CrumbCatcher = "Crumb Catcher",
	Roadwork = "Morning Roadwork",
	VsLeafBlower = "Nozzle vs. The Leaf Blower",
	BigBelt = "Big Belt Energy",
	SteamWeek = "Steam Week",
	NightDen = "Night at the Den",
	SpringSurprise = "Spring Glove Surprise",
	LightsOutSpecial = "Lights Out Special",
	GoldenBelt = "The Golden Belt",
}

Content.Rarity = {
	Common = "Common",
	Rare = "Rare",
	Epic = "Epic",
	Legendary = "Legendary",
}

-- Titles (gdd §12.4): Name shown overhead; How shown on the locked tile.
Content.Titles = {
	Rookie = { Name = "Rookie", How = "Everyone starts here." },
	Contender = { Name = "Contender", How = "Win 10 Fight Nights." },
	SlipArtist = { Name = "Slip Artist", How = "Slip 50 punches." },
	LatchHero = { Name = "Latch Hero", How = "Rescue 25 fighters." },
	ClutchMaster = { Name = "Clutch Master", How = "Land 5 clutch rescues." },
	BeltHolder = { Name = "Belt Holder", How = "Win as NEW CHAMPION once." },
	Undisputed = { Name = "Undisputed", How = "Win as NEW CHAMPION 10 times." },
	TinyTerror = { Name = "Tiny Terror", How = "Lure a knockdown while Tiny." },
	InsideJob = { Name = "Inside Job", How = "Steer him into a glove from the bin." },
	DustBunny = { Name = "Dust Bunny", How = "Become a Dust Bunny 10 times." },
	Superfan = { Name = "Superfan", How = "Collect all 15 Champ Cards." },
	SpringLoaded = { Name = "Spring Loaded", How = "Find the Spring Glove Surprise card." },
	NightOwl = { Name = "Night Owl", How = "Find the Lights Out Special card." },
	GoldenBelt = { Name = "Golden Belt", How = "Find The Golden Belt card." },
	DayOne = { Name = "Day One", How = "From the Rookie Bundle." },
	Vip = { Name = "VIP", How = "Own the VIP pass." },
}

-- Daily challenges (gdd §12.5). %d = target.
Content.Challenges = {
	Slips = "Slip %d punches",
	Rescues = "Rescue %d fighters",
	Gloves = "Arm %d gloves",
	Doors = "Unlock %d doors",
	FinalBells = "Survive %d final bells",
	Knockdowns = "Land %d knockdown",
	Kernels = "Grab %d popcorn",
}

-- Store and offers (gdd §14). Desc <= 40 chars where shown on cards.
Content.Store = {
	Title = "STORE",
	TabPasses = "Passes",
	TabPopcorn = "Popcorn",
	TabOffers = "Offers",
	Passes = {
		Vip = { Name = "VIP", Desc = "x1.5 Popcorn, gold tag, VIP Robe." },
		ExtraLife = { Name = "Extra Life", Desc = "3 lives every round." },
		DoublePopcorn = { Name = "Double Popcorn", Desc = "x2 Popcorn from every round." },
		ChampPack = { Name = "Champ Pack", Desc = "Title Belt skin + Golden Glove trail." },
	},
	Packs = {
		Handful = "Handful of Popcorn",
		Bucket = "Bucket of Popcorn",
		Tub = "Tub of Popcorn",
		Vault = "Popcorn Vault",
		Amount = "%s Popcorn", -- %s = formatted amount
	},
	SelfEject = { Name = "Self-Eject", Desc = "Pop out of the bin. Once per round." },
	PartyVote = { Name = "Popcorn Party", Desc = "Next round is a Popcorn Party for all!" },
	Starter = {
		Name = "Rookie Bundle",
		Desc = "3,000 Popcorn, Rookie Robe, Day One title, 30 min x2!",
		EndsIn = "Ends in %s", -- %s = "13:42:10"
	},
	DailyDeal = {
		Name = "DAILY DEAL",
		Desc = "+50%% Popcorn on this pack!", -- string.format: %% = percent sign
		EndsIn = "Ends in %s", -- %s = "05:12:44"
	},
	Owned = "Owned",
	Thanks = "Thanks! Enjoy the fight!",
	BoostLeft = "x2 Popcorn: %s left", -- %s = "24:10"
	CantAfford = "Not enough Popcorn!",
}

-- Kit overrides (merged with Kit.Shared.Content.merge(Content.Kit)).
Content.Kit = {
	Currency = "Popcorn",
	Phases = {
		Lobby = "Next Fight Night soon",
		Countdown = "Get in the ring!",
		Playing = "DING DING!",
		Results = "Fight's over!",
	},
	Waiting = "Waiting for challengers",
	EndReasons = {
		timeout = "FINAL BELL!",
		allOut = "THE CHAMP RETAINS!",
		teamWin = "NEW CHAMPION!",
		lastStanding = "FINAL BELL!",
		empty = "Fight's over",
		forced = "Fight's over",
		error = "Fight's over",
	},
	CoinLines = {
		Score = "From your score",
		Minimum = "Showed up to fight",
		Winner = "Team win bonus",
		Friends = "Friend bonus",
		Cap = "Round limit",
		Vip = "VIP bonus",
		Double = "Double Popcorn",
		Boost = "x2 boost",
	},
	Kinds = { skin = "Skins", trail = "Trails", ability = "Moves" },
	Reasons = {
		funds = "Not enough Popcorn yet!",
		phase = "Only during a fight!",
		out = "You're a Dust Bunny this round!",
		next = "You'll join the next round!",
		cooldown = "Move recharging!",
		none = "Equip a move first!",
	},
	NextGoal = {
		BuyNow = "You can buy {name} now!",
		Save = "{left} more Popcorn for {name}",
		Collect = "Champ Cards: {progress}/{target}",
		Best = "Beat your best: {target}",
		Play = "One more Fight Night!",
		Title = "Next title: {name} ({progress}/{target})",
	},
	Results = {
		Title = "Fight Results",
		Winner = "Top fighter",
		YourScore = "Your score",
		NewBest = "New best!",
		PlayAgain = "Play again",
		Total = "Total",
	},
	Daily = {
		Title = "Daily rewards",
		Claim = "Claim",
		Day = "Day {day}",
		Challenges = "Daily challenges",
	},
	Collection = {
		Title = "Champ Cards",
		Found = "{found}/{total} found",
		Slot = "Title",
		New = "NEW!",
	},
}

-- Roblox store page (gdd §18; never the real person's name).
Content.StorePage = {
	Name = "Escape the Vacuum Champ",
	Description = "DING DING! The undefeated Heavyweight Vacuum Champion, K.O. NOZZLE, is crawling through the den, "
		.. "and YOU are what's for dinner! Dodge his giant boxing gloves, slip his haymakers and don't get sucked into "
		.. "his dust bin! Every time the bell rings you SHRINK: squeeze under armchairs and through mouse holes to "
		.. "reach the Spring Gloves, then lure the champ in for a KNOCKDOWN. Land 3 knockdowns and your team is the "
		.. "NEW CHAMPION! Friend got binned? Smack the release latch to free them, or steer the champ from inside the "
		.. "bin! Every Fight Night is different: Lights Out, Popcorn Party, Sugar Rush and more. Earn Popcorn, unlock "
		.. "skins, trails and titles, collect rare Champ Cards and build your Fight Record. Play solo or with friends, "
		.. "on mobile or PC!",
}

return Content
