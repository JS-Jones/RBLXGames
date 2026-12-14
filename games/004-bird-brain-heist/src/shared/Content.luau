--!strict
--[[
	Content: every player-facing string in Don't Shoot the Pigeons! (owner: game-designer). Rules: design/gdd.md v3.
	Kit keys live in Content.Kit and are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit).
	Kit templates use {name} style (Kit Content.format); game templates use string.format:
	  %s  a name (player names truncated to 12 chars + "…") or an ALREADY formatted value ("0:12", "x2")
	  %d  a small whole number (crumbs, seconds, counts, round numbers)
	Limits: banners/toasts/announcements <= 40 chars, buttons <= 12, card names <= 16, card Desc <= 44, signs <= 3 lines.
	TONE: comedy, family friendly. Pigeons POOF into feathers, get bonked, splatted, swept. Never "kill", "die",
	"shoot dead" or anything gory. The turret is a grumpy snowman, never cruel.
	Tags: (M2) = only used by the full build; harmless to keep in M1.
	The heist strings (keycards, vault, loaf, SGT. SNOWCONE) were removed in v3.
]]

local Content = {}

Content.GameName = "Don't Shoot the Pigeons!"
Content.Boss = "BIG BRAIN" -- the flock's boss on the barn balcony (announcer)
Content.TurretName = "THE TURRET" -- the snowman turret, whoever sits in it

-- Intro card on first join: 3 lines, ~0.6 s apart, <= 15 s, skippable. gdd §15
Content.Intro = {
	Title = "DON'T SHOOT THE PIGEONS!",
	Lines = {
		"You're a PIGEON. The snowman is NOT your friend.",
		"Fly to the GOAL NEST. One snowball = POOF!",
		"Survive 10 rounds. Pick a card each round!",
	},
	TurretTitle = "YOU'RE THE TURRET!",
	TurretLines = {
		"You're the TURRET.",
		"Hit the pigeons before they cross!",
		"Pick an upgrade each round.",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, Agent %s!", -- %s = display name
}

-- Just-in-time hints, each shown once per player. gdd §15
Content.Hints = {
	Flap = "HOLD JUMP TO FLAP",
	FlapKeyboard = "HOLD SPACE TO FLAP",
	Glide = "LET GO TO GLIDE",
	Dash = "DASH TO DODGE!",
	DashKeyboard = "SHIFT TO DASH!",
	Cover = "HIDE BEHIND COVER!",
	Goal = "FLY INTO THE GOAL NEST!",
	Draft = "PICK 1 CARD. THEY STACK!",
	Reveal = "THE TURRET SEES YOUR CARDS TOO",
	Ability = "TAP YOUR CARD BUTTON TO USE IT!",
	Sweep = "HURRY! LATE BIRDS GET SWEPT!",
	Targeted = "RED GLOW = YOU'RE IN ITS SIGHTS!",
	TurretAimTouch = "DRAG TO AIM. TAP TO SHOOT!",
	TurretAimMouse = "AIM WITH MOUSE. CLICK TO SHOOT!",
	TurretAimPad = "RIGHT STICK AIM. RT TO SHOOT!",
	TurretLead = "AIM AHEAD OF THEM!",
	TurretShield = "POP SHIELDS FIRST?",
	TurretReload = "ONE SHOT EVERY 2 SECONDS. MAKE IT COUNT!",
	TurretSplat = "SPLATTED! WAIT IT OUT!",
}

-- Input labels, picked from the last input type.
Content.Input = {
	Flap = { Touch = "FLAP", Keyboard = "SPACE", Gamepad = "A" },
	Dash = { Touch = "DASH", Keyboard = "SHIFT", Gamepad = "RB" },
	Ability1 = { Touch = "", Keyboard = "1", Gamepad = "X" },
	Ability2 = { Touch = "", Keyboard = "2", Gamepad = "Y" },
	Ability3 = { Touch = "", Keyboard = "3", Gamepad = "LB" },
	Fire = { Touch = "FIRE", Keyboard = "CLICK", Gamepad = "RT" },
	Zoom = { Touch = "ZOOM", Keyboard = "R-CLICK", Gamepad = "LT" },
	Storm = { Touch = "STORM", Keyboard = "E", Gamepad = "Y" },
}

Content.Buttons = {
	Flap = "FLAP",
	Dash = "DASH",
	Fire = "FIRE",
	Zoom = "ZOOM",
	Storm = "STORM",
	Poop = "POOP",
	Invisible = "VANISH",
	Decoy = "DECOY", -- (M2)
	Smoke = "SMOKE", -- (M2)
	MindSwap = "SWAP", -- (M2)
	GhostSplat = "SPLAT", -- (M2)
	Pick = "PICK",
	Picked = "PICKED!",
	PrevPigeon = "◀",
	NextPigeon = "▶",
	SitOut = "SIT OUT",
	Play = "PLAY",
	Invite = "INVITE",
	Shop = "SHOP", -- (M2)
	Store = "STORE", -- (M2)
	Goals = "GOALS", -- (M2)
	Daily = "DAILY", -- (M2)
	Buy = "BUY",
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	Owned = "OWNED",
	Locked = "LOCKED",
	Close = "Close",
	Skip = "Skip",
}

-- Lobby (Kit lobby on the barn balcony). gdd §7, §11
Content.Lobby = {
	Waiting = "Waiting for 1 more player...",
	WaitingN = "Waiting for %d more players...", -- %d = players missing
	FreeFly = "Free-fly while you wait!",
	Practice = "PRACTICE: dodge the snowballs!", -- (M2)
	PracticeDodges = "DODGES %d", -- (M2) %d = dodges this practice
	PracticeBonk = "BONK!", -- (M2) soft practice hit, no poof
	NextTurret = "NEXT TURRET: %s", -- %s = name
	YouAreNext = "YOU'RE THE TURRET!",
	YouArePigeon = "You're a PIGEON this match",
	Starting = "MATCH STARTS IN %d", -- %d = seconds
	MatchRunning = "Match in progress: round %d/10", -- %d = round
	JoinNext = "You'll fly in the next round!",
	JoinNextMatch = "You'll fly next match!",
}

-- The card draft screen. gdd §8
Content.Draft = {
	TitlePigeon = "PICK A CARD",
	TitleTurret = "PICK AN UPGRADE",
	Sub = "Cards stack. Choose fast!",
	Timer = "%d", -- %d = seconds left
	Stack = "x%d → x%d", -- current stacks, stacks after picking
	New = "NEW",
	Maxed = "MAXED",
	AutoPicked = "Too slow! Random pick: %s", -- %s = card name
	WaitingOthers = "Waiting for the others...",
	Round = "ROUND %d DRAFT", -- %d = round
}

-- Rarity labels (colours live in Theme). Odds in gdd §8.
Content.Rarity = {
	Common = "COMMON",
	Rare = "RARE",
	Epic = "EPIC",
	Legendary = "LEGENDARY",
}

-- Pigeon cards. Name <= 16, Desc <= 44 (one line on a phone card), Stack = what another copy adds. gdd §8
Content.Cards = {
	SpeedFeathers = { Name = "Speed Feathers", Rarity = "Common", Desc = "+12% flight speed. Dash too!", Stack = "+12% more speed" },
	FeatherShield = { Name = "Feather Shield", Rarity = "Common", Desc = "Survive 1 snowball every round.", Stack = "+1 hit per round" },
	PoopBomb = { Name = "Poop Bomb", Rarity = "Common", Desc = "Splat the turret's view for 1.5 s. 1/round.", Stack = "+1 use per round" },
	DashPlus = { Name = "Dash+", Rarity = "Rare", Desc = "+1 Dash charge.", Stack = "+1 charge, then faster" },
	SmallerBird = { Name = "Smaller Bird", Rarity = "Rare", Desc = "20% smaller. Harder to hit!", Stack = "20% smaller again" },
	Invisibility = { Name = "Invisibility", Rarity = "Epic", Desc = "Vanish for 5 s, once per round.", Stack = "+2 s invisible" },
	SecondChance = { Name = "Second Chance", Rarity = "Legendary", Desc = "Once per match: poofed? Back to Start!", Stack = "+1 more chance" },
	BiggerFlap = { Name = "Bigger Flap", Rarity = "Common", Desc = "+15% climb speed.", Stack = "+15% more climb" }, -- (M2)
	DecoyPigeon = { Name = "Decoy Pigeon", Rarity = "Rare", Desc = "A fake you flies on for 4 s. 1/round.", Stack = "+1 decoy per round" }, -- (M2)
	FlockUp = { Name = "Flock Up", Rarity = "Epic", Desc = "Pigeons near you fly 10% faster.", Stack = "+10 studs range" }, -- (M2)
	SmokeCloud = { Name = "Smoke Cloud", Rarity = "Epic", Desc = "A cloud the turret can't see into. 1/round.", Stack = "Bigger cloud" }, -- (M2)
	MindSwap = { Name = "Mind Swap", Rarity = "Legendary", Desc = "Once per match: turret aim wobbles 3 s.", Stack = "+1.5 s wobble" }, -- (M2)
}

-- Turret upgrades. Same limits. gdd §8
Content.Upgrades = {
	FasterReload = { Name = "Faster Reload", Rarity = "Common", Desc = "-0.2 s reload (min 0.8 s).", Stack = "-0.2 s more" },
	BiggerSnowball = { Name = "Bigger Snowball", Rarity = "Common", Desc = "Snowballs 25% bigger.", Stack = "+25% bigger" },
	FasterShot = { Name = "Faster Shot", Rarity = "Common", Desc = "Snowballs fly 20% faster.", Stack = "+20% faster" },
	SplashShot = { Name = "Splash Shot", Rarity = "Rare", Desc = "Snowballs burst: 5-stud splash.", Stack = "Bigger splash" },
	RadarPing = { Name = "Radar Ping", Rarity = "Rare", Desc = "Every 6 s, reveal hidden pigeons.", Stack = "Pings 1.5 s sooner" },
	DoubleShot = { Name = "Double Shot", Rarity = "Epic", Desc = "Fire 2 snowballs in a V.", Stack = "+1 snowball" },
	SnowStorm = { Name = "Snow Storm", Rarity = "Legendary", Desc = "Once per round: 3 s of rapid fire!", Stack = "+1 s of storm" },
	Piercing = { Name = "Piercing Shot", Rarity = "Rare", Desc = "Snowballs fly through 1 pigeon.", Stack = "+1 more pigeon" }, -- (M2)
	Homing = { Name = "Homing", Rarity = "Epic", Desc = "Snowballs curve toward pigeons.", Stack = "Curves harder" }, -- (M2)
	NetShot = { Name = "Net Shot", Rarity = "Epic", Desc = "Every 3rd shot nets a pigeon 1.5 s.", Stack = "+0.5 s net" }, -- (M2)
	FreezeField = { Name = "Freeze Field", Rarity = "Legendary", Desc = "Pigeons near you fly 30% slower.", Stack = "Bigger frost ring" }, -- (M2)
}

-- Reveal step (3 s, both sides). gdd §7
Content.Reveal = {
	TurretGot = "TURRET GOT: %s", -- %s = upgrade name (upper case)
	FlockGot = "FLOCK GOT:",
	FlockLine = "%dx %s", -- %d = count, %s = card name
	FlockNothing = "nothing new",
	Counter = "Heads up: %s", -- %s = a Content.Counters line
}

-- One-line counter tips shown under the Reveal when the turret picked a counter. gdd §8
Content.Counters = {
	RadarPing = "invisible birds get pinged!",
	SplashShot = "don't fly in a clump!",
	DoubleShot = "two snowballs: dodge wide!",
	SnowStorm = "a snow storm is coming!",
	BiggerSnowball = "bigger snowballs: dodge earlier!",
	FasterShot = "faster snowballs: use cover!",
	FasterReload = "it shoots more often now!",
	Piercing = "spread out!", -- (M2)
	Homing = "dash late, it curves!", -- (M2)
	NetShot = "every 3rd shot is a net!", -- (M2)
	FreezeField = "stay away from the tower!", -- (M2)
}

-- Big announcements (centre banner, everyone). <= 40 chars. gdd §7
Content.Announce = {
	MatchStart = "THE FLOCK VS THE TURRET!",
	TurretIs = "TURRET: %s", -- %s = name
	YoureTurret = "YOU'RE THE TURRET! STOP THEM!",
	YourePigeon = "YOU'RE A PIGEON! GET ACROSS!",
	Round = "ROUND %d", -- %d = round
	FinalRound = "FINAL ROUND!",
	Ready = "READY...",
	Count = "%d", -- 3, 2, 1
	Go = "FLY!",
	Sweep = "PIGEON SWEEP IN 10!",
	Swept = "SWEEP! Late birds poofed!",
	AllCrossed = "EVERYONE MADE IT!",
	LastPigeon = "LAST PIGEON STANDING: %s!", -- %s = name
	PigeonsWin = "PIGEONS WIN!",
	TurretWins = "TURRET WINS!",
	FlockWiped = "FLOCK WIPED!",
	TurretFled = "THE TURRET FLED! PIGEONS WIN!",
	FlockFled = "The flock flew away...",
	Hazard = "NEW HAZARD: %s", -- (M2) %s = Content.Hazards[id].Name
}

-- Round recap banner (4 s). gdd §7
Content.Recap = {
	Line = "%d crossed, %d poofed", -- crossed, poofed this round
	AllCrossed = "All %d crossed!", -- %d = crossed
	NonePoofed = "Nobody poofed!",
	Left = "%d pigeons left", -- %d = alive
	OneLeft = "1 pigeon left!",
	TurretPoofs = "Turret poofs: %d", -- %d = poofs this round
	Next = "Back to the Start nest...",
	You = { Crossed = "YOU CROSSED! +%d", Out = "You're out. Cheer the flock!" }, -- %d = crumbs
}

-- Personal pops / callouts (float over the action with a number and a sound). <= 40 chars. gdd §9
Content.Pops = {
	-- pigeon side
	Crossed = "CROSSED! +%d", -- %d = crumbs (5 x round)
	FirstAcross = "FIRST ACROSS! +%d",
	CloseCall = "CLOSE CALL! +%d",
	Splat = "SPLAT! +%d", -- Poop Bomb hit the turret
	PoopTooFar = "TOO FAR!",
	PoopNoSight = "CAN'T SEE THE TURRET!",
	FullFlight = "FULL FLIGHT! +%d",
	Finished = "FINISHED! +%d", -- %d = crumbs, everyone at match end
	ShieldPop = "SHIELD POPPED!",
	ShieldsLeft = "SHIELDS: %d", -- %d = shields left this round
	Poofed = "POOF!",
	SecondChance = "SECOND CHANCE! BACK TO START!",
	Invisible = "INVISIBLE %d", -- %d = seconds left
	Visible = "YOU'RE VISIBLE!",
	Pinged = "PINGED!",
	DashReady = "DASH!",
	NoDash = "Dash recharging...",
	AbilityUsed = "Used up this round!",
	TurnBack = "TURN BACK, BIRD!",
	Ceiling = "AIRSPACE LIMIT!",
	Swept = "SWEPT!",
	Netted = "NETTED! WIGGLE FREE...", -- (M2)
	DecoyOut = "DECOY AWAY!", -- (M2)
	Smoke = "SMOKE!", -- (M2)
	MindSwap = "TURRET IS DIZZY!", -- (M2)
	Gust = "GUST!", -- (M2)
	Spotted = "SPOTTED!", -- (M2) searchlight
	-- turret side
	Poof = "POOF! +%d",
	Pop = "POP! +%d",
	MultiHit = "MULTI-HIT! +%d",
	Wipe = "FLOCK WIPED! +%d",
	Decoy = "DECOY!", -- (M2)
	Loading = "LOADING...",
	Reloading = "RELOADING",
	Blinded = "MY EYES!",
	Storm = "SNOW STORM!",
	Ping = "PING!",
	GhostSplat = "SPLAT! +%d", -- (M2) ghost side
}

-- Feed lines (small toasts, everyone). <= 40 chars.
Content.Feed = {
	Poofed = "%s poofed %s!", -- turret name, pigeon name
	Swept = "%s got swept!", -- pigeon name
	Crossed = "%s crossed!",
	FirstAcross = "%s was first across!",
	Splat = "%s splatted the turret!",
	SecondChance = "%s used a Second Chance!",
	Joined = "%s joined the flock!",
	Left = "%s flew away.",
	Legendary = "%s drew a LEGENDARY card!", -- name
}

-- HUD labels. gdd §12
Content.Hud = {
	Round = "ROUND %d/10", -- %d = round
	Timer = "%s", -- formatted "0:24"
	Left = "%d LEFT", -- %d = pigeons alive
	Crossed = "%d HOME", -- %d = crossed this round
	Shields = "SHIELDS",
	Cards = "CARDS",
	Upgrades = "UPGRADES",
	Ready = "READY",
	Spectating = "WATCHING: %s", -- %s = name
	Out = "YOU'RE OUT! CHEER THE FLOCK",
	Ghost = "GHOST PIGEON: splat the turret!", -- (M2)
	Safe = "SAFE IN THE NEST",
}

-- BIG BRAIN, the flock boss (barn balcony speech bubble + round lines).
Content.BigBrain = {
	Lobby = {
		"Agents! Cross the airfield. Don't get bonked.",
		"One snowball and you're feathers.",
		"Dash! Dash like the wind!",
		"Hide behind hangars. Snowballs can't pass.",
		"Pick cards that beat the turret's upgrades.",
		"Survive 10 rounds. I believe in you. Mostly.",
	},
	Round = "Round %d, agents. Fly smart!", -- %d = round
	Final = "LAST ONE! Bring it home!",
	Win = "The flock lives! Good birds.",
	Lose = "Feathers everywhere... next time!",
}

-- The turret's grumpy speech bubble (above the dome; picked at random, never the same line twice in a row).
Content.Taunts = {
	Idle = {
		"I SEE YOU, BIRD.",
		"THIS IS A NO-COO ZONE.",
		"STAND STILL, PLEASE.",
		"I HAVE A CARROT AND I'M NOT AFRAID.",
		"MY BERET IS VERY SERIOUS.",
	},
	Poof = {
		"POOF! HA!",
		"FEATHER DUSTER!",
		"NEXT!",
		"NICE FEATHERS. MINE NOW.",
	},
	Splat = {
		"MY EYES!",
		"WIPERS! WIPERS!",
		"I JUST GOT POLISHED!",
	},
	Win = {
		"AIRFIELD SECURED.",
		"NOT TODAY, FEATHERBRAINS.",
	},
	Lose = {
		"I WILL REMEMBER THIS.",
		"HOW?! I'M A TURRET!",
	},
}

-- Results screen (after the match). gdd §9
Content.Results = {
	PigeonsWin = "PIGEONS WIN!",
	TurretWins = "TURRET WINS!",
	TurretFled = "THE TURRET FLED!",
	FlockFled = "THE FLOCK FLEW AWAY",
	Survivors = "%d pigeons survived all 10 rounds!", -- %d = survivors
	OneSurvivor = "%s survived all 10 rounds!", -- %s = name
	WipedIn = "Flock wiped in round %d", -- %d = round
	TurretLine = "Turret %s: %d poofs", -- name, poofs
	YourRole = { Pigeon = "You flew as a PIGEON", Turret = "You were the TURRET" },
	YouSurvived = "You survived %d rounds", -- %d = rounds crossed
	YourPoofs = "You poofed %d pigeons", -- %d = poofs
	Mvp = "MVP: %s", -- %s = name
	NextTurret = "NEXT TURRET: %s", -- %s = name
	YouNext = "YOU'RE THE TURRET NEXT!",
	Next = "Next match in %d", -- %d = seconds
	Lines = { -- Crumbs breakdown rows (name, then the amount drawn by the UI)
		Crossings = "Rounds crossed",
		FirstAcross = "First across",
		CloseCalls = "Close calls",
		Splats = "Turret splats",
		FullFlight = "Full flight bonus",
		Poofs = "Pigeons poofed",
		Pops = "Shields popped",
		MultiHits = "Multi-hits",
		Wipe = "Wipe bonus",
		Fled = "Turret fled bonus",
		Finished = "Finished the match",
		Ghost = "Ghost splats", -- (M2)
	},
}

-- World signs (SurfaceGui), <= 3 short lines each.
Content.Signs = {
	Balcony = "DON'T SHOOT\nTHE PIGEONS!\nCross the airfield. 10 rounds.",
	StartNest = "START NEST\nWait for the siren",
	GoalNest = "GOAL NEST\nFLY IN HERE!",
	Turret = "TURRET\nON DUTY",
	Fence = "ARMY AIRFIELD\nNO PIGEONS\nNO EXCEPTIONS",
	TurretQueue = "TURRET SEAT\nEveryone gets a turn!",
	HowTo = "HOLD JUMP = FLAP\nSHIFT / DASH = DODGE\nGET TO THE GOAL!",
	Cards = "PICK CARDS\nTHEY STACK\nBEAT THE TURRET",
	Shop = "FEATHER SHOP", -- (M2)
	Boards = "HALL OF FEATHERS", -- (M2)
	Practice = "PRACTICE\nDodge the dummy!", -- (M2)
}

-- ProximityPrompt texts. (M2)
Content.Prompts = {
	Shop = "Shop",
	ShopObject = "Feather Shop",
}

-- Field hazards (M2). Name <= 16, Tip <= 40. gdd §10
Content.Hazards = {
	Searchlight = { Name = "SEARCHLIGHT", Tip = "Stay out of the light!" },
	Wind = { Name = "WIND GUSTS", Tip = "Watch the windsock!" },
	Shuffle = { Name = "COVER SHUFFLE", Tip = "The crates moved. New routes!" },
}

-- Shop items (M2). Names <= 16 chars. gdd §14
Content.Items = {
	-- skins (feather colours)
	CityGrey = "City Grey",
	SnowWhite = "Snow White",
	SunsetOrange = "Sunset Orange",
	MidnightBlue = "Midnight Blue",
	Mint = "Minty Fresh",
	Hologram = "Hologram",
	-- hats
	TinCan = "Tin Can Helmet",
	Aviator = "Aviator Goggles",
	Beret = "Army Beret",
	SantaHat = "Santa Hat",
	PartyCone = "Party Cone",
	GoldenLoafHat = "Golden Loaf Hat",
	-- Dash trails
	FeatherStreak = "Feather Streak",
	Snowflakes = "Snowflakes",
	CandyStripe = "Candy Stripe",
	Rainbow = "Rainbow",
	-- poof effects
	FeatherPoof = "Feathers",
	Confetti = "Confetti",
	SnowBurst = "Snowflake Burst",
	GoldenCrumbs = "Golden Crumbs",
	-- snowball skins (turret ammo)
	Snowball = "Snowball",
	Popcorn = "Popcorn",
	Gumball = "Gumball",
	Pie = "Cream Pie",
	-- turret skins
	Snowman = "Snowman",
	Gingerbread = "Gingerbread",
	RoboPenguin = "Robo-Penguin",
	DiscoDome = "Disco Dome",
	-- Robux pass rewards
	GoldenFeathers = "Golden Feathers",
	GoldTrail = "Gold Trail",
	VipBeret = "VIP Gold Beret",
}

-- Robux store words (M2). Ids stay 0 ("SOON") until the owner approves. gdd §14
Content.Store = {
	VIP = { Name = "VIP Pigeon", Desc = "x1.5 Crumbs, gold beret, VIP tag" },
	DoubleCrumbs = { Name = "2x Crumbs", Desc = "Double Crumbs forever" },
	GoldenFeathers = { Name = "Golden Feathers", Desc = "Gold feathers + gold Dash trail" },
	CrumbsS = { Name = "Crumb Bag", Desc = "+500 Crumbs" },
	CrumbsM = { Name = "Crumb Sack", Desc = "+2,500 Crumbs" },
	CrumbsL = { Name = "Crumb Truck", Desc = "+9,000 Crumbs" },
	BreadRain = { Name = "Bread Rain", Desc = "x2 Crumbs for the whole server, 10 min" },
	Starter = { Name = "Rookie Flock", Desc = "1,500 Crumbs, Aviator Goggles, 30 min x2" },
	Thanks = "Thanks, agent! Fly safe!",
}

-- Milestone and daily challenge labels (M2). gdd §14
Content.Goals = {
	Crossings = "Cross %d rounds",
	TurretPoofs = "Poof %d pigeons as turret",
	FullFlights = "Survive all 10 rounds %d times",
	Dashes = "Dash %d times",
	Splats = "Splat the turret %d times",
	ReachRound = "Survive to round %d",
	RareCards = "Pick %d Rare or better cards",
}

-- Boards (M2).
Content.Boards = {
	RoundsSurvived = "Rounds Survived",
	TurretPoofs = "Turret Poofs",
	FullFlights = "Full Flights",
}

-- Kit overrides (merged with Kit.Shared.Content.merge(Content.Kit)). Kit templates use {name} placeholders.
Content.Kit = {
	Currency = "Crumbs",
	Phases = {
		Lobby = "Next match soon",
		Countdown = "Match starting!",
		Playing = "Match on!",
		Results = "Match over!",
	},
	Waiting = "Waiting for 1 more player...",
	EndReasons = {
		survived = "PIGEONS WIN!",
		wipe = "TURRET WINS!",
		turretLeft = "THE TURRET FLED!",
		flockLeft = "The flock flew away",
		timeout = "Match over",
		allOut = "TURRET WINS!",
		lastStanding = "Match over",
		empty = "The flock flew away",
		forced = "Match over",
		error = "Match over",
	},
	CoinLines = {
		Score = "From the match",
		Minimum = "Finished the match",
		Winner = "Winning side bonus",
		Friends = "Flock bonus (friends)",
		Cap = "Match limit",
	},
	Kinds = {
		skin = "Feathers",
		hat = "Hats",
		trail = "Dash Trails",
		poof = "Poofs",
		ammo = "Snowballs",
		turret = "Turret Skins",
		ability = "Moves",
	},
	Reasons = {
		funds = "Not enough Crumbs yet!",
		phase = "Only during a match!",
		next = "You'll fly in the next round!",
		out = "Poofed! Cheer the flock!",
		blocked = "Can't do that right now.",
		notOwned = "Buy it first!",
		cooldown = "Still recharging...",
	},
	NextGoal = {
		BuyNow = "You can buy {name} now!",
		Save = "{left} more Crumbs for {name}",
		Challenge = "Daily challenge: {progress}/{target}",
		Collect = "Collected: {progress}/{target}",
		Best = "Beat your best: {target}",
		Play = "One more match!",
	},
	Results = {
		Title = "Match Results",
		Winner = "MVP",
		YourScore = "Crumbs this match",
		NewBest = "New best!",
		PlayAgain = "Next match",
		Total = "Total",
	},
	Daily = {
		Title = "Daily bread",
		Claim = "Claim",
		Day = "Day {day}",
		Challenges = "Daily missions",
	},
	Robux = {
		Title = "Store",
		Passes = "Passes",
		Products = "Crumbs",
		Offers = "Offers",
		Starter = "Rookie Flock",
		NotEnough = "Not enough Crumbs!",
		Thanks = "Thanks, agent! Fly safe!",
	},
	Milestones = {
		Title = "Missions",
	},
	Events = {
		Fever = "BREAD RAIN x2 {time}",
		Names = {},
	},
	Feed = {
		Fever = "BREAD RAIN! Everything pays double!",
		ServerFever = "{name} made it rain bread! x2!",
	},
	Invite = {
		Button = "INVITE",
		Joined = "{name} joined your flock! +{amount}",
		Gift = "Welcome, agent: +{amount}",
	},
}

return Content
