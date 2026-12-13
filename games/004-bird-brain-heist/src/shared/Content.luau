--!strict
--[[
	Content: every player-facing string in Bird Brain Heist (owner: game-designer). Rules: design/gdd.md v1.
	Kit keys live in Content.Kit and are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit).
	Kit templates use {name} style (Kit Content.format); game templates use string.format:
	  %s  a name (player names truncated to 12 chars + "…") or an ALREADY formatted value ("1:05", "63%")
	  %d  a small whole number (points, seconds, counts, percent)
	Limits: banners/toasts/announcements <= 40 chars, buttons <= 12, signs <= 3 short lines.
	TONE: comedy, family friendly. Pigeons POOF into feathers, get ruffled, bonked, zapped. Never "kill", "die",
	"shoot dead" or anything gory. SGT. SNOWCONE is grumpy, never cruel.
	Tags: (M2) = only used by the full build; harmless to keep in M1.
]]

local Content = {}

Content.GameName = "Bird Brain Heist"
Content.Villain = "SGT. SNOWCONE"
Content.Boss = "BIG BRAIN" -- the flock's boss on the farm balcony (announcer)
Content.Loaf = "Golden Loaf"

-- Intro card on first join: 3 lines, ~0.6 s apart, shown during the first catapult, <= 15 s, skippable. gdd §14
Content.Intro = {
	Title = "BIRD BRAIN HEIST",
	Lines = {
		"You're a MIND-CONTROLLED PIGEON.",
		"Fly KEYCARDS into the VAULT.",
		"Then steal the GOLDEN LOAF!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, Agent %s!", -- %s = display name
}

-- Just-in-time hints, each shown once in a player's first round. gdd §14
Content.Hints = {
	Flap = "HOLD JUMP TO FLAP",
	FlapKeyboard = "HOLD SPACE TO FLAP",
	Glide = "LET GO TO GLIDE",
	GrabCard = "GRAB THE CARD!",
	ToVault = "VAULT ↓ FOLLOW THE ARROW",
	Laser = "RED LASER = MOVE!",
	Poop = "PRESS POOP ON THE DOME!",
	Dropped = "CARD DROPPED! A FRIEND CAN GRAB IT",
	GrabDropped = "GRAB THE GLOWING CARD!",
	Gold = "GOLD CARDS = 3 POINTS. RISKY!",
	Loaf = "GRAB THE LOAF! FLY IT HOME!",
	LoafHome = "TAKE IT TO THE SILO!",
	TurretAimTouch = "DRAG TO AIM. HOLD FIRE!",
	TurretAimMouse = "AIM WITH MOUSE. HOLD CLICK!",
	TurretAimPad = "RIGHT STICK AIM. HOLD RT!",
	TurretPriority = "POOF THE GLOWING ONES FIRST!",
	TurretHeat = "SHORT BURSTS! DON'T OVERHEAT!",
	TurretSplat = "SPLATTED! WIPERS ON. WAIT IT OUT.",
}

-- Input labels, picked from the last input type.
Content.Input = {
	Flap = { Touch = "FLAP", Keyboard = "SPACE", Gamepad = "A" },
	Poop = { Touch = "POOP", Keyboard = "F", Gamepad = "X" },
	Fire = { Touch = "FIRE", Keyboard = "CLICK", Gamepad = "RT" },
}

Content.Buttons = {
	Flap = "FLAP",
	Poop = "POOP",
	Fire = "FIRE",
	SitOut = "SIT OUT",
	Play = "PLAY",
	TurretOptOut = "NO TURRET",
	TurretOptIn = "TURRET: ON",
	Shop = "SHOP", -- (M2)
	Store = "STORE", -- (M2)
	Goals = "GOALS", -- (M2)
	Daily = "DAILY", -- (M2)
	Hats = "HATS", -- (M2)
	Buy = "BUY",
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	Owned = "OWNED",
	Locked = "LOCKED",
	Close = "Close",
	Skip = "Skip",
}

-- Big announcements (centre banner, everyone). <= 40 chars.
Content.Announce = {
	FlockIncoming = "FLOCK INCOMING!",
	RoundStart = "GO GO GO! GET THE KEYCARDS!",
	VaultCracked = "VAULT CRACKED! GRAB THE LOAF!",
	Malfunction = "ALARM MALFUNCTION!",
	MalfunctionSub = "The vault popped open anyway!",
	LoafGrabbed = "%s HAS THE LOAF!", -- %s = name
	LoafDropped = "LOAF DROPPED! GRAB IT!",
	LoafReturned = "LOAF RETURNED TO THE VAULT",
	LoafHome = "THE LOAF IS HOME!",
	TurretJammed = "TURRET JAMMED!",
	TurretUnjammed = "Turret wiped clean!",
	SnowconeTakesOver = "SGT. SNOWCONE TAKES OVER!",
	RankUp = "SNOWCONE RANKED UP: %s!", -- %s = Content.Tiers name
	OneMinute = "1 MINUTE LEFT!",
	TenSeconds = "10 SECONDS!",
	PigeonsWin = "PIGEONS WIN!",
	TurretWins = "TURRET WINS!",
	SnowconeWins = "SGT. SNOWCONE WINS!",
	TurretIs = "TURRET: %s", -- %s = name
	TurretIsNpc = "TURRET: SGT. SNOWCONE",
	YoureTurret = "YOU'RE TURRET NEXT ROUND!",
	YoureTurretNow = "YOU'RE THE TURRET! STOP THEM!",
	Weapon = "WEAPON: %s", -- (M2) %s = Content.Weapons[id].Name
}

-- SNOWCONE difficulty tiers (shown in RankUp and on the turret's nameplate). gdd §9
Content.Tiers = {
	Cadet = "CADET",
	Sergeant = "SERGEANT",
	Angry = "ANGRY",
}

-- Personal pops / callouts (float over the action with a number). <= 40 chars.
Content.Pops = {
	GotIt = "GOT IT! TAKE IT TO THE VAULT",
	GotGold = "GOLD CARD! YOU'RE GLOWING!",
	Delivered = "BEEP! +%d", -- %d = score
	DeliveredGold = "GOLD BEEP! +%d",
	Saved = "SAVED! +%d",
	Dodged = "DODGED! +%d",
	Splat = "SPLAT! +%d",
	Jam = "JAMMED IT! +%d",
	Miss = "MISS",
	PoopCooldown = "Still digesting...",
	LoafGrab = "LOAF! +%d",
	LoafCarry = "+%d", -- per second while carrying
	LoafHome = "HOME! +%d",
	Ruffled = "RUFFLED!",
	Poofed = "POOF!",
	NextFlock = "NEXT FLOCK %d", -- %d = seconds
	Launching = "LAUNCHING!",
	Protected = "SHIELD UP",
	CardFizzled = "The card fizzled away...",
	CardTaken = "Someone else grabbed it!",
	HoldingCard = "You already have a card!",
	TurnBack = "TURN BACK, BIRD!",
	Ceiling = "AIRSPACE LIMIT!",
	-- turret side
	Hit = "+%d",
	Poof = "POOF! +%d",
	PoofCarrier = "CARD CARRIER! +%d",
	PoofGold = "GOLD CARRIER! +%d",
	PoofLoaf = "LOAF CARRIER! +%d",
	Overheat = "OVERHEAT!",
	Blinded = "MY EYES!",
	Jammed = "JAMMED! WIPING...",
	Wiped = "FRESHLY WIPED",
	-- (M2) chains, steals, rocket
	Chain2 = "DOUBLE POOF!",
	Chain3 = "TRIPLE POOF!",
	Chain4 = "QUAD POOF!",
	Chain5 = "FLOCK BUSTER x%d!", -- %d = chain length (5+)
	Stolen = "STOLEN BY %s!", -- %s = name
	Stole = "SNATCHED IT!",
	Rocket = "ROCKET PIGEON!",
	RocketOut = "Rocket fizzled out",
}

-- Feed lines (small toasts, everyone). <= 40 chars.
Content.Feed = {
	Delivered = "%s slotted a card!", -- %s = name
	DeliveredGold = "%s slotted a GOLD card!",
	Splat = "%s splatted the turret!",
	Jam = "%s JAMMED the turret!",
	Saved = "%s saved a dropped card!",
	LoafPoofed = "%s fumbled the loaf!",
	Poofed = "%s poofed %s!", -- turret name, pigeon name
	Joined = "%s joined the flock!",
}

-- HUD labels. gdd §13
Content.Hud = {
	Vault = "VAULT %d%%", -- %d = percent filled
	VaultOpen = "VAULT OPEN!",
	Loaf = "LOAF!",
	LoafDistance = "%d studs to home", -- %d = distance
	Feathers = "FEATHERS",
	Card = "CARD",
	GoldCard = "GOLD CARD",
	Heat = "HEAT",
	Overheat = "OVERHEAT",
	Splats = "SPLATS %d/%d", -- splats, jam threshold
	Poofs = "POOFS %d",
	Watching = "Watching from the silo...",
	NextRound = "You'll fly next round!",
	Tier = "SNOWCONE: %s", -- %s = Content.Tiers name
	Weapon = "%s", -- (M2) weapon name
}

-- SGT. SNOWCONE's taunt bubbles (BillboardGui, picked at random per trigger, never the same line twice in a row).
Content.Taunts = {
	Idle = {
		"I SEE YOU, BIRD.",
		"NO BREAD FOR YOU.",
		"THIS IS A NO-COO ZONE.",
		"I EAT PIGEONS FOR BREAKFAST. CEREAL.",
		"MY BERET IS VERY SERIOUS.",
		"PERIMETER: SECURE. MOSTLY.",
		"STAND STILL, PLEASE.",
		"I HAVE A CARROT AND I'M NOT AFRAID.",
	},
	Lock = {
		"TARGET LOCKED!",
		"HOLD STILL...",
		"GOTCHA... MAYBE.",
		"SAY CHEESE!",
	},
	LostYou = {
		"LOST YOU!",
		"WHERE'D YOU GO?!",
		"NO FAIR, A HANGAR!",
		"COME BACK HERE!",
	},
	Poof = {
		"POOF! HA!",
		"FEATHER DUSTER!",
		"BACK TO THE FARM!",
		"NICE FEATHERS. MINE NOW.",
		"NEXT!",
	},
	Splat = {
		"MY EYES!",
		"WHO ATE BLUEBERRIES?!",
		"WIPERS! WIPERS!",
		"THAT'S DISGUSTING!",
		"I JUST GOT POLISHED!",
	},
	Jam = {
		"I CAN'T SEE ANYTHING!",
		"MAYDAY! MAYDAY!",
		"SOMEBODY CALL THE CAR WASH!",
	},
	Vault = {
		"NOT THE BREAD!!",
		"RED ALERT! CARB EMERGENCY!",
		"PROTECT THE LOAF!",
	},
	Malfunction = {
		"WHO BUILT THIS ALARM?!",
		"THAT WAS NOT SUPPOSED TO OPEN!",
	},
	Loaf = {
		"DROP THE BREAD, BIRD!",
		"THAT LOAF IS GOVERNMENT PROPERTY!",
		"YOU'RE TOO SLOW WITH THAT LOAF!",
	},
	RankUp = {
		"PROMOTED! NOW I'M SERIOUS.",
		"OK. NOW I'M ANGRY.",
	},
	Overheat = {
		"TOO HOT! TOO HOT!",
		"I'M MELTING!",
	},
	Win = {
		"BASE SECURED. GOOD NIGHT.",
		"NOT TODAY, FEATHERBRAINS.",
	},
	Lose = {
		"I WILL REMEMBER THIS.",
		"THAT WAS MY LUNCH...",
	},
	Lobby = {
		"COME AND TRY IT, BIRDS.",
		"I'VE BEEN PRACTICING.",
		"THE VAULT IS 100% SAFE.",
	},
}

-- BIG BRAIN, the flock boss (lobby speech bubble + a few round lines).
Content.BigBrain = {
	Lobby = {
		"Agents! The bread is in that vault.",
		"Grab keycards. Fly them in. Easy.",
		"Gold cards are worth 3. Risky ones.",
		"Poop on the turret. It hates that.",
		"Five splats jams it. Trust me.",
		"Dropped cards glow. Save them!",
	},
	Launch = "FLOCK INCOMING!",
	Vault = "THE VAULT! GET THE LOAF!",
	Win = "Bread acquired. Good birds.",
	Lose = "We'll get it next time, agents.",
}

-- World signs (SurfaceGui), <= 3 short lines each.
Content.Signs = {
	Balcony = "BIRD BRAIN HEIST\nFly keycards into the vault\nSteal the Golden Loaf!",
	Silo = "PIGEON LAUNCH SILO\nBring the Loaf home here!",
	HomeRing = "BRING\nTHE LOAF\nHERE",
	Vault = "GIANT VAULT\nKEYCARDS ONLY",
	VaultSlot = "INSERT\nKEYCARD",
	Fence = "ARMY BASE\nNO PIGEONS\nNO BREAD",
	Turret = "SGT. SNOWCONE\nON DUTY",
	Gold = "GOLD CARD\nWORTH 3",
	TurretQueue = "TURRET SEAT\nEveryone gets a turn!",
	HowTo = "HOLD JUMP = FLAP\nLET GO = GLIDE\nPOOP THE DOME!",
	Shop = "FEATHER SHOP", -- (M2)
	Hats = "LOAF HATS", -- (M2)
	Boards = "HALL OF HEISTS", -- (M2)
}

-- ProximityPrompt texts. (M2)
Content.Prompts = {
	Shop = "Shop",
	ShopObject = "Feather Shop",
	Hats = "Open",
	HatsObject = "Loaf Hats",
}

-- Results screen. gdd §11
Content.Results = {
	PigeonsWin = "PIGEONS WIN!",
	TurretWins = "TURRET WINS!",
	SnowconeWins = "SGT. SNOWCONE WINS!",
	HeistTime = "Loaf home in %s", -- %s = "1:41"
	VaultTime = "Vault cracked in %s",
	VaultShut = "Vault stayed shut",
	MalfunctionNote = "(alarm malfunction)",
	TurretLine = "Turret: %d poofs", -- %d = poofs
	PigeonsLine = "Pigeons: %d cards, %d splats",
	YourRole = { Pigeon = "You flew as a PIGEON", Turret = "You were the TURRET" },
	Mvp = "MVP: %s", -- %s = name
	Next = "Next round in %d",
	TurretNext = "YOU'RE TURRET NEXT ROUND!",
}

-- Weapons (the twist, M2). Name <= 16, Tip <= 40.
Content.Weapons = {
	Minigun = { Name = "PELLET MINIGUN", Tip = "JUKE IT! BREAK LINE OF SIGHT!" },
	Flak = { Name = "SNOWBALL FLAK", Tip = "FLY LOW! IT CAN'T BURST DOWN THERE!" },
	Net = { Name = "NET CANNON", Tip = "SPREAD OUT!" },
	Roulette = "TODAY'S TURRET WEAPON...",
	Netted = "NETTED! WIGGLE FREE...",
}

-- Shop items (M2). Names <= 16 chars.
Content.Items = {
	-- skins (feather colours)
	CityGrey = "City Grey",
	SnowWhite = "Snow White",
	SunsetOrange = "Sunset Orange",
	MidnightBlue = "Midnight Blue",
	Mint = "Minty Fresh",
	Hologram = "Hologram",
	-- hats (helmets)
	TinCan = "Tin Can Helmet",
	Aviator = "Aviator Goggles",
	Beret = "Army Beret",
	SantaHat = "Santa Hat",
	PartyCone = "Party Cone",
	Astronaut = "Astronaut Dome",
	-- trails
	FeatherPuff = "Feather Puff",
	Snowflakes = "Snowflakes",
	CandyStripe = "Candy Stripe",
	Rainbow = "Rainbow",
	-- turret ammo
	Pellets = "Pellets",
	Popcorn = "Popcorn",
	Gumballs = "Gumballs",
	SnowflakeAmmo = "Snowflake Ammo",
	-- Robux pass rewards
	GoldenFeathers = "Golden Feathers",
	GoldTrail = "Gold Trail",
	VipBeret = "VIP Gold Beret",
}

-- Collection: Loaf Crumb Hats (M2). gdd §15
Content.Hats = {
	CrustCap = "Crust Cap",
	BagelRing = "Bagel Ring",
	ToastSlice = "Toast Slice",
	CroissantCrown = "Croissant Crown",
	PretzelHalo = "Pretzel Halo",
	BaguetteAntenna = "Baguette Antenna",
	GoldenLoafCrown = "Golden Loaf Crown",
	Rarity = { Common = "Common", Rare = "Rare", Epic = "Epic", Legendary = "LEGENDARY" },
	Drop = "NEW HAT: %s!", -- %s = hat name
	Dupe = "%s again! +%d Crumbs", -- hat name, crumbs
}

-- Robux store words (M2). Ids stay 0 ("SOON") until the owner approves. gdd §15
Content.Store = {
	VIP = { Name = "VIP Pigeon", Desc = "x1.5 Crumbs, gold beret, VIP tag" },
	DoubleCrumbs = { Name = "2x Crumbs", Desc = "Double Crumbs forever" },
	GoldenFeathers = { Name = "Golden Feathers", Desc = "Gold feathers + gold trail" },
	CrumbsS = { Name = "Crumb Bag", Desc = "+500 Crumbs" },
	CrumbsM = { Name = "Crumb Sack", Desc = "+2,500 Crumbs" },
	CrumbsL = { Name = "Crumb Truck", Desc = "+9,000 Crumbs" },
	BreadRain = { Name = "Bread Rain", Desc = "x2 Crumbs for the whole server, 10 min" },
	Starter = { Name = "Rookie Flock", Desc = "1,500 Crumbs, Aviator Goggles, 30 min x2" },
	Thanks = "Thanks, agent! Go get that bread!",
}

-- Milestone and daily challenge labels (M2).
Content.Goals = {
	Cards = "Deliver %d keycards",
	Splats = "Splat the turret %d times",
	TurretPoofs = "Poof %d pigeons as turret",
	Loaves = "Fly %d Golden Loaves home",
	CarrySeconds = "Carry the loaf for %d s",
	Wins = "Win %d rounds",
	Rescues = "Save %d dropped cards",
}

-- Boards (M2).
Content.Boards = {
	FastestHeist = "Fastest Heist",
	MostPoofs = "Most Poofs",
	LoavesHome = "Loaves Home",
}

-- Kit overrides (merged with Kit.Shared.Content.merge(Content.Kit)). Kit templates use {name} placeholders.
Content.Kit = {
	Currency = "Crumbs",
	Phases = {
		Lobby = "Next heist soon",
		Countdown = "Flock getting ready!",
		Playing = "FLOCK INCOMING!",
		Results = "Heist over!",
	},
	Waiting = "Waiting for pigeons",
	EndReasons = {
		loaf = "PIGEONS WIN!",
		timeout = "TURRET WINS!",
		allOut = "TURRET WINS!",
		lastStanding = "Heist over",
		empty = "The flock flew away",
		forced = "Heist over",
		error = "Heist over",
	},
	CoinLines = {
		Score = "From your score",
		Minimum = "Flew a mission",
		Winner = "Winning side bonus",
		Friends = "Flock bonus (friends)",
		Cap = "Round limit",
	},
	Kinds = { skin = "Feathers", hat = "Helmets", trail = "Trails", ammo = "Turret Ammo", ability = "Moves" },
	Reasons = {
		funds = "Not enough Crumbs yet!",
		phase = "Only during a heist!",
		next = "You'll fly in the next wave!",
		out = "Poofed! Back with the next flock!",
		blocked = "Can't do that right now.",
		notOwned = "Buy it first!",
		cooldown = "Still digesting...",
	},
	NextGoal = {
		BuyNow = "You can buy {name} now!",
		Save = "{left} more Crumbs for {name}",
		Challenge = "Daily challenge: {progress}/{target}",
		Collect = "Loaf hats: {progress}/{target}",
		Best = "Beat your best: {target}",
		Play = "One more heist!",
	},
	Results = {
		Title = "Heist Results",
		Winner = "MVP",
		YourScore = "Your score",
		NewBest = "New best!",
		PlayAgain = "Next heist",
		Total = "Total",
	},
	Daily = {
		Title = "Daily bread",
		Claim = "Claim",
		Day = "Day {day}",
		Challenges = "Daily missions",
	},
	Collection = {
		Title = "Loaf Hats",
		Found = "{found}/{total} found",
		Slot = "Hat",
		New = "NEW!",
	},
	Robux = {
		Title = "Store",
		Passes = "Passes",
		Products = "Crumbs",
		Offers = "Offers",
		Starter = "Rookie Flock",
		NotEnough = "Not enough Crumbs!",
		Thanks = "Thanks, agent! Go get that bread!",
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
