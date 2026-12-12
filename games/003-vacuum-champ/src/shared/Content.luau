--!strict
--[[
	Content: every player-facing string in Knock Out the Vacuum (owner: game-designer). Rules: design/gdd.md v2.
	Kit keys live in Content.Kit and are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit).
	Kit templates use {name} style (Kit Content.format); game templates use string.format:
	  %s  a name (player names truncated to 12 chars + "…") or a number ALREADY formatted ("$1.2K", "4:00")
	  %d  a small whole number (counts, seconds, percent)
	Limits: banners/toasts/announcer lines <= 40 chars, buttons <= 12, signs <= 3 short lines.
	SAFETY: the boss is K.O. Nozzle, our own character. Never add a real person's name, quotes, catchphrases or
	references to real events anywhere in this file. Wording stays cartoony: KO'd, bagged, bonked. Never "kill".
]]

local Content = {}

Content.GameName = "Knock Out the Vacuum"
Content.Villain = "K.O. NOZZLE"
Content.VillainTitle = "Undefeated Vacuum Champ"

-- Intro card on first join (3 lines, ~0.6 s apart, <= 15 s total, skippable). gdd §13.
Content.Intro = {
	Title = "KNOCK OUT THE VACUUM",
	Lines = {
		"K.O. NOZZLE is the champ.",
		"Blast him! Every hit = CASH.",
		"Red floor = MOVE! Jump the rings!",
	},
	Skip = "Tap to skip",
	WelcomeBack = "Welcome back, %s!", -- %s = display name
}

-- Input labels, picked from the last input type.
Content.Input = {
	Fire = { Touch = "HOLD FIRE", Keyboard = "HOLD CLICK", Gamepad = "HOLD RT" },
	Jump = { Touch = "JUMP", Keyboard = "SPACE", Gamepad = "A" },
	Guns = { Touch = "GUNS", Keyboard = "G", Gamepad = "MENU" },
}

Content.Buttons = {
	Fire = "FIRE",
	Guns = "GUNS",
	Shop = "SHOP",
	Store = "STORE",
	Goals = "GOALS",
	Daily = "DAILY",
	Buy = "BUY",
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	Owned = "OWNED",
	Locked = "LOCKED",
	Close = "Close",
	Skip = "Skip",
	BackIn = "BACK IN!", -- Back in the Ring product on the KO'd card
}

-- ProximityPrompt texts (ActionText / ObjectText).
Content.Prompts = {
	Rack = "Buy / Equip",
	RackObject = "%s", -- %s = gun name
	Wardrobe = "Open",
	WardrobeObject = "Wardrobe",
	HeavyBag = "Train",
	HeavyBagObject = "Heavy Bag",
	BuyPass = "Buy",
	BuyPack = "Buy",
	Starter = "See offer",
	HotGun = "Grab",
	HotGunObject = "Hot Gun",
}

-- World signs (<= 3 short lines each).
Content.Signs = {
	Title = "KNOCK OUT\nTHE VACUUM",
	Poster = "K.O. NOZZLE\nUndefeated\nVacuum Champ",
	Corner = "THE CORNER\nSafe zone",
	NoBlasting = "NO BLASTING\nFROM THE CORNER",
	JumpIn = "JUMP IN!\nBlast the champ",
	GunRack = "GUN RACK\nDamage = Cash",
	Wardrobe = "WARDROBE\nSkins & trails",
	BoardWall = "HALL OF FAME",
	BoardDamage = "TOTAL DAMAGE",
	BoardKOs = "KOs",
	BoardMvps = "MVPs",
	Podium = "LAST FIGHT'S BEST",
	PassStand = "CHAMP PASSES",
	CashStand = "CASH STAND",
	StarterKiosk = "ROOKIE BUNDLE\nNew fighters only!",
	HeavyBags = "HEAVY BAGS\nTrain while AFK",
	RingBell = "RING THE BELL\n2x Cash for all!",
}

-- HUD labels. gdd §12.4.
Content.Hud = {
	BossName = "K.O. NOZZLE",
	BossHp = "%d%%", -- %d = HP percent
	OneMoreHit = "ONE MORE HIT!",
	Clock = "%s", -- %s = "3:42"
	Cash = "$%s", -- %s = formatted cash
	FightBoard = "DAMAGE",
	BoardRow = "%d. %s  %s", -- %d = rank, %s = name, %s = formatted damage
	You = "YOU",
	Target = "HE'S AFTER YOU!",
	TargetOther = "TARGET",
	Gassed = "GASSED!",
	SecondWind = "SECOND WIND!",
	Guard = "GUARD UP!",
	Protected = "Safe for %d s", -- %d = seconds
	Grace = "Rookie round: his hits only BONK you!",
	KOd = "K.O.'d!",
	BackIn = "Back in %d", -- %d = seconds
	Bagged = "BAGGED!",
	HotGun = "HOT GUN %d s", -- %d = seconds left
	Golden = "GOLDEN %d s", -- %d = seconds left
	Boost = "x%s CASH %s", -- %s = multiplier ("2"), %s = time left ("9:12")
	Mvp = "MVP",
	Holstered = "Holstered in the Corner",
}

-- Floating hit numbers (game pops; Cash already multiplied). %s = formatted cash.
Content.Pops = {
	Hit = "$%s",
	Crit = "CRIT $%s",
	Gassed = "x3 $%s",
	Blocked = "BLOCKED $%s",
	Golden = "GOLDEN $%s",
	Jumped = "JUMPED IT!",
	Dodged = "DODGED!",
	Staggered = "STAGGERED!",
}

-- Short toasts (<= 40 chars).
Content.Toasts = {
	NeedMore = "Need $%s more!", -- %s = formatted shortfall
	CanBuy = "You can buy the %s!", -- %s = gun name
	Bought = "%s unlocked!", -- %s = gun name
	Equipped = "%s equipped!", -- %s = gun name
	HotGunGrabbed = "HOT GUN! %s for 20 s!", -- %s = gun name
	HotGunGolden = "GOLDEN GUN! +50%% for 20 s!",
	HotGunGone = "The Hot Gun fizzled out!",
	HotGunIncoming = "A HOT GUN is dropping!",
	KOdHint = "K.O.'d! Back in %d. Try again!", -- %d = seconds
	BaggedHint = "Bagged! Back in %d", -- %d = seconds
	Ragdolled = "BONKED!",
	RookieBonk = "BONKED! Next time it's a K.O.!",
	EveryoneDown = "EVERYONE'S DOWN!",
	JoinedMid = "Fight's on! Jump in!",
	NextFight = "You're in for the next fight!",
	AfkCorner = "You were away. Back to the Corner!",
	NoBlasting = "No blasting from the Corner!",
	BackInRefused = "Can't skip now. Almost over!",
	BackInUsed = "Already used this fight",
	BellRung = "%s rang the bell! x2 CASH!", -- %s = buyer name
	NewBest = "New best fight: $%s!", -- %s = formatted damage
}

-- Objective line under the clock (<= 40 chars).
Content.Objective = {
	Break = "Shop up! Next fight soon",
	Fight = "Blast him! Dodge the floor!",
	Gassed = "GASSED! Hit the glow for x3!",
	Target = "He's on you! Keep moving!",
	Corner = "Jump in and blast!",
	KOd = "Back in the fight soon",
}

-- One-time tips (once per account; <= 40 chars). gdd §13.
Content.Tips = {
	JumpIn = "JUMP IN! Hold FIRE to blast",
	HoldFire = "HOLD to blast. Every hit = $",
	Haymaker = "RED = KO! Get out!",
	Suction = "BLUE = SUCTION! Run sideways!",
	Slam = "JUMP the shockwave ring!",
	Gassed = "He's GASSED! Shoot the glow! x3",
	WeakSpot = "Gold tooth and back vent = CRIT!",
	Aggro = "Top damage = his target!",
	FirstKOd = "K.O.'d! Watch the floor colors",
	CanBuy = "Tap GUNS to buy your next gun!",
	HotGun = "Grab the gold case first!",
}

-- Big centre stamps.
Content.Stamps = {
	Bell = "DING DING!",
	Gassed = "GASSED!",
	OneMoreHit = "ONE MORE HIT!",
	KO = "K.O.!",
	ChampRetains = "THE CHAMP RETAINS!",
	SecondWind = "SECOND WIND!",
	KOd = "K.O.'d!",
	Bagged = "BAGGED!",
	FinalBlow = "FINAL BLOW: %s!", -- %s = player name
	Mvp = "MVP: %s", -- %s = player name
}

-- Boss move names (shown on the first-sight tip card and in the feed).
Content.Moves = {
	Haymaker = "Haymaker",
	Suction = "Suction",
	Slam = "Canvas Slam",
	Jab = "Jab",
	Charge = "Gallop Charge",
	Uppercut = "Uppercut",
	Barrage = "Dust Bunny Barrage",
	Guard = "Peek-a-Boo Guard",
}

-- Ring announcer and ref (all original gags; <= 40 chars). Lists are picked at random.
Content.Announcer = {
	Intro = { "In this corner...", "the UNDEFEATED...", "K.O. NOZZLE!" },
	FightStart = { "DING DING! Knock him out!", "He's hungry, folks!", "Blast away, fighters!" },
	Haymaker = { "Here comes the HAYMAKER!", "Red glove! Clear out!" },
	Suction = { "He's switched to SUCTION!", "Hold onto your shoelaces!" },
	Slam = { "CANVAS SLAM! Jump, jump!", "The whole den is shaking!" },
	Charge = { "He's GALLOPING!", "Clear the rug!" },
	Uppercut = { "Uppercut incoming!", "Up, up and away!" },
	Barrage = { "Dust bunnies incoming!", "Watch the red circles!" },
	Guard = { "Peek-a-boo! Get behind him!", "Gloves up! Hit the vent!" },
	Whiff = { "Swing and a miss!", "All motor, no aim!", "He punched the breeze!" },
	Gassed = { "He's GASSED, folks!", "The motor needs a breather!", "Somebody check his filter!" },
	Bagged = { "Into the bin they go!", "Bagged and boxed!" },
	EveryoneDown = { "Everybody's on the rug!", "Get back up, fighters!" },
	SecondWind = { "He found a SECOND WIND!", "The motor is roaring now!" },
	OneMoreHit = { "He's wobbling!", "ONE MORE HIT!" },
	KO = { "DOWN GOES NOZZLE!", "What a shot!", "The crowd goes wild!" },
	RefCount = { "1...", "2...", "3...", "...10! IT'S OVER!" },
	GetUp = { "He's back up, and he's MAD!", "The champ shakes it off!" },
	ChampRetains = { "THE CHAMP RETAINS!", "He flexes on his wheels!" },
	HalfTime = { "Two minutes left!", "Keep that pressure on!" },
	LastMinute = { "ONE MINUTE LEFT!", "Empty those clips!" },
}

-- Feed lines (kit {name} style; <= 40 chars). Merged into the kit Feed via Content.Kit.Feed.
-- {name} = player name (truncated), {gun} = gun name, {amount} = formatted cash.
local Feed = {
	FightStart = "DING DING! Knock out the champ!",
	KO = "DOWN GOES NOZZLE! It's a K.O.!",
	FinalBlow = "{name} landed the FINAL BLOW!",
	EveryoneDown = "Everybody's on the rug! Get up!",
	GunBought = "{name} unlocked the {gun}!",
	Mvp = "{name} is the MVP!",
	HotGun = "{name} grabbed a HOT GUN!",
	NewGun = "{name} unlocked the {gun}!",
	TopGun = "{name} got the TITLE BELT CANNON!",
	Bell = "{name} rang the bell! x2 CASH!",
	Bagged = "{name} got BAGGED!",
}

-- Results screen extras (the kit draws the podium and coin lines).
Content.ResultsExtra = {
	KO = "K.O.!",
	ChampRetains = "THE CHAMP RETAINS!",
	FightTime = "KO in %s", -- %s = "2:41"
	YourDamage = "Your damage: %s", -- %s = formatted damage
	YourRank = "Rank #%d of %d", -- %d = rank, %d = fighters
	YourShare = "Your share: %d%%", -- %d = percent
	Mvp = "MVP: %s", -- %s = player name
	FinalBlow = "Final Blow: %s", -- %s = player name
	TimesKOd = "Times K.O.'d: %d",
	Crits = "CRITs: %d",
	LinePool = "KO bonus",
	LineMvp = "MVP bonus",
	LineFinal = "Final Blow bonus",
	LineLive = "Earned in the fight",
}

-- Guns (gdd §8). Desc shows on hover/tap (<= 40 chars).
Content.Guns = {
	PopPistol = { Name = "Pop Pistol", Desc = "Your trusty starter. Never quits." },
	JabRevolver = { Name = "Jab Revolver", Desc = "Six big shots. Great for CRITs." },
	ComboSmg = { Name = "Combo SMG", Desc = "Fast and spicy. Hold it down!" },
	KnockdownPump = { Name = "Knockdown Pump", Desc = "Huge hits up close." },
	SouthpawRifle = { Name = "Southpaw Rifle", Desc = "Steady, strong, full auto." },
	StraightRight = { Name = "Straight Right", Desc = "One shot, one CRIT. x2.5 weak spots." },
	BellRinger = { Name = "Bell Ringer", Desc = "Zap beam. Arcs to weak spots. DING!" },
	UppercutLauncher = { Name = "Uppercut Launcher", Desc = "Spring-glove rockets. Lead your shot!" },
	Flurry = { Name = "Flurry", Desc = "Triple-barrel spin. Pure fury." },
	TitleBeltCannon = { Name = "Title Belt Cannon", Desc = "The champ's own belt. As a cannon." },
	Price = "$%s", -- %s = formatted price
	Free = "FREE",
	Dps = "%s DPS", -- %s = formatted DPS
	Tier = "Tier %d", -- %d = 1-10
}

-- Shop cosmetics (gdd §10.1). Desc <= 40 chars.
Content.Shop = {
	SunsetChrome = { Name = "Sunset Chrome", Desc = "Warm chrome with a golden glow." },
	GloveRed = { Name = "Glove Red", Desc = "Glossy red, laced up." },
	RefStripes = { Name = "Ref Stripes", Desc = "Call the count yourself." },
	NeonDen = { Name = "Neon Den", Desc = "Pink and cyan, after dark." },
	ChampGold = { Name = "Champ Gold", Desc = "Solid gold. Belt plate included." },
	GoldPlated = { Name = "Gold Plated", Desc = "For VIP fighters." },
	RookieGold = { Name = "Rookie Gold", Desc = "From the Rookie Bundle." },
	TrailDust = { Name = "Dust Swirl", Desc = "Fast feet kick up dust." },
	TrailRope = { Name = "Ring Rope", Desc = "Red, white and blue ropes." },
	TrailSunset = { Name = "Sunset Streak", Desc = "Golden hour, every hour." },
	TrailConfetti = { Name = "Confetti Belt", Desc = "Celebrate every step." },
	TrailSpark = { Name = "Spark Tracer", Desc = "Leave a line of sparks." },
	Price = "$%s", -- %s = formatted price
	Owned = "Owned",
}

-- Daily challenges (gdd §10.3). %s = formatted target, %d = small count.
Content.Challenges = {
	Damage = "Deal %s damage",
	Crits = "Land %d CRITs",
	Jumps = "Jump %d shockwaves",
	HotGun = "Grab a Hot Gun",
	KOs = "Be in %d KOs",
	FinalBlow = "Land a Final Blow",
}

-- Goals board tracks (kit Milestones; gdd §10.3).
Content.Goals = {
	KOs = "Help KO the champ %d times", -- %d = target
	Crits = "Land %s CRITs", -- %s = formatted target
	FinalBlows = "Land %d Final Blows",
	HotGuns = "Grab %d Hot Guns",
}

-- Overhead titles from MVP counts.
Content.Titles = {
	Mvp10 = "MVP x10",
	Mvp50 = "MVP x50",
	Mvp100 = "Belt Taker",
}

-- Store and offers (gdd §11). Desc <= 40 chars where shown on cards.
Content.Store = {
	Passes = {
		Vip = { Name = "VIP", Desc = "x1.5 Cash, gold tag, Gold Plated skin." },
		DoubleCash = { Name = "2x Cash", Desc = "Double Cash from every hit. Forever." },
	},
	Products = {
		Pocket = { Name = "Pocket of Cash", Desc = "A quick boost to your next gun." },
		Bag = { Name = "Bag of Cash", Desc = "A big step up the gun rack." },
		Bin = { Name = "Bin of Cash", Desc = "A full bin of Cash!" },
		Vault = { Name = "Cash Vault", Desc = "The champ's whole savings." },
		RingBell = { Name = "Ring the Bell", Desc = "x2 Cash for EVERYONE for 10 min!" },
		BackIn = { Name = "Back in the Ring", Desc = "Skip your respawn wait. Once a fight." },
	},
	Starter = {
		Name = "Rookie Bundle",
		Desc = "$15,000, Rookie Gold skin, 30 min x2!",
	},
	Thanks = "Thanks! Now go knock him out!",
}

-- Kit overrides (merged with Kit.Shared.Content.merge(Content.Kit)).
Content.Kit = {
	Currency = "Cash",
	Phases = {
		Lobby = "Next fight soon",
		Countdown = "Get ready!",
		Playing = "DING DING!",
		Results = "Fight over!",
	},
	Waiting = "Waiting for fighters",
	EndReasons = {
		ko = "K.O.!",
		timeout = "THE CHAMP RETAINS!",
		allOut = "THE CHAMP RETAINS!",
		lastStanding = "Fight over",
		empty = "Fight over",
		forced = "Fight over",
		error = "Fight over",
	},
	CoinLines = {
		Score = "Earned in the fight",
		Minimum = "Showed up to fight",
		Winner = "KO bonus",
		Friends = "Friend bonus",
		Cap = "Fight limit",
	},
	Kinds = { weapon = "Guns", skin = "Gun Skins", trail = "Trails", ability = "Moves" },
	Reasons = {
		funds = "Not enough Cash yet!",
		phase = "Only during a fight!",
		next = "You're in for the next fight!",
		out = "You're K.O.'d! Back in a sec!",
		blocked = "Can't do that right now.",
		notOwned = "Buy that gun first!",
	},
	NextGoal = {
		BuyNow = "You can buy the {name}!",
		Save = "${left} more for the {name}",
		Challenge = "Daily challenge: {progress}/{target}",
		Best = "Beat your best fight: {target}",
		Play = "One more fight!",
	},
	Results = {
		Title = "Fight Results",
		Winner = "MVP",
		YourScore = "Your damage",
		NewBest = "New best!",
		PlayAgain = "Next fight",
		Total = "Total",
	},
	Daily = {
		Title = "Daily rewards",
		Claim = "Claim",
		Day = "Day {day}",
		Challenges = "Daily challenges",
	},
	Robux = {
		Title = "Store",
		Passes = "Passes",
		Products = "Cash",
		Offers = "Offers",
		Starter = "Rookie Bundle",
		NotEnough = "Not enough Cash!",
		Thanks = "Thanks! Go knock him out!",
	},
	Milestones = {
		Title = "Goals",
	},
	Events = {
		Fever = "x2 CASH {time}",
		Names = {},
	},
	Stations = {
		Training = "Hitting the bag...",
		Stop = "STOP",
		Rep = "+${amount}",
	},
	Feed = Feed,
}

-- Roblox store page (never the real person's name, never brands).
Content.StorePage = {
	Name = "Knock Out the Vacuum",
	Description = "DING DING! The undefeated Heavyweight Vacuum Champ, K.O. NOZZLE, has crawled into the den, and "
		.. "the whole server has to team up to knock him out! Grab a blaster and blast away: EVERY HIT EARNS CASH. "
		.. "But watch the floor! His giant Haymaker, Canvas Slam and super Suction will knock you out in one hit, so "
		.. "read the red and blue zones, jump the shockwaves and wait for him to get GASSED, then hit the glowing "
		.. "canister for x3 CRITS! Hit his gold tooth and back vent for CRITs too. Knock him out before the final "
		.. "bell to split the KO bonus. Top damage wins MVP and the last hit gets the FINAL BLOW! Spend your Cash on "
		.. "10 guns, from the Pop Pistol to the Combo SMG, the Bell Ringer and the legendary Title Belt Cannon. Play "
		.. "solo or with friends, on mobile or PC!",
}

return Content
