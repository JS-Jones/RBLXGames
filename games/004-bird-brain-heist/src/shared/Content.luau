--!strict
--[[
	Content: every player-facing string in Don't Shoot the Pigeons! (owner: game-designer). Rules: design/gdd.md v3.
	Kit keys live in Content.Kit and are merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit).
	Kit templates use {name} style (Kit Content.format); game templates use string.format:
	  %s  a name (player names truncated to 12 chars + "…") or an ALREADY formatted value ("0:12", "x2")
	  %d  a small whole number (crumbs, seconds, counts, round numbers)
	Limits: banners/toasts/announcements <= 40 chars, buttons <= 12, card names <= 16, card Desc <= 44, signs <= 3 lines.
	TONE: comedy, family friendly. Pigeons POOF into feathers, get bonked, splatted, swept. Never "kill", "die",
	"shoot dead" or anything gory. The turret is a grumpy cartoon sergeant, never cruel.
	Tags: (M2) = only used by the full build; harmless to keep in M1.
	The heist strings (keycards, vault, loaf, the old NPC turret) were removed in v3.
]]

local Content = {}

Content.GameName = "Don't Shoot the Pigeons!"
Content.Boss = "BIG BRAIN" -- the flock's boss on the Hangar Deck (announcer)
Content.TurretName = "THE TURRET" -- the turret, whoever sits in it

-- Intro card on first join: 3 lines, ~0.6 s apart, <= 15 s, skippable. gdd §15
Content.Intro = {
	Title = "DON'T SHOOT THE PIGEONS!",
	Lines = {
		"You're a PIGEON. The turret is NOT your friend.",
		"Fly to the GOAL NEST. One shell = POOF!",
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
	Storm = { Touch = "BARRAGE", Keyboard = "E", Gamepad = "Y" },
}

Content.Buttons = {
	Flap = "FLAP",
	Dash = "DASH",
	Fire = "FIRE",
	Zoom = "ZOOM",
	Storm = "BARRAGE",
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
	Ready = "READY",
	NotReady = "NOT READY",
	Blink = "BLINK", -- (B2)
	ShowOff = "DANCE", -- (B2)
	Disco = "DISCO", -- (B2)
	FlockShield = "SHIELDS", -- (B2)
	Crate = "CRATE", -- (Later)
	SlowMo = "SLOW-MO", -- (Later)
	Mega = "MEGA", -- (B2) turret
	Emp = "EMP", -- (B2) turret
	Lockdown = "LOCK", -- (B2) turret
	Mortar = "MORTAR", -- (Later) turret
	AirStrike = "STRIKE", -- (Later) turret
	Preview = "PREVIEW",
}

-- Lobby (Kit lobby on the barn balcony). gdd §7, §11
Content.Lobby = {
	Waiting = "Waiting for 1 more player...",
	WaitingN = "Waiting for %d more players...", -- %d = players missing
	FreeFly = "Free-fly while you wait!",
	Practice = "PRACTICE: dodge the shells!", -- (M2)
	PracticeDodges = "DODGES %d", -- (M2) %d = dodges this practice
	PracticeBonk = "BONK!", -- (M2) soft practice hit, no poof
	NextTurret = "NEXT TURRET: %s", -- %s = name
	YouAreNext = "YOU'RE THE TURRET!",
	YouArePigeon = "You're a PIGEON this match",
	Starting = "MATCH STARTS IN %d", -- %d = seconds
	MatchRunning = "Match in progress: round %d/10", -- %d = round
	JoinNext = "You'll fly in the next round!",
	JoinNextMatch = "You'll fly next match!",
	Ready = "READY!",
	ReadyCount = "%d/%d READY", -- ready, queued
	AllReady = "EVERYONE'S READY!",
	ShopsOpen = "Shops are open! Spend your Crumbs",
	EquipNextMatch = "Equipped! You'll wear it next match.",
	NewBirds = "NEW BIRDS!",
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

-- Pigeon cards (29). Name <= 16, Desc <= 44 (one line on a phone card), Stack = what another copy adds. Full rules: design/cards.md.
-- Untagged = M1 (built); (B2) = next build; (Later) = after B2.
Content.Cards = {
	SpeedFeathers = { Name = "Speed Feathers", Rarity = "Common", Desc = "+12% flight speed. Dash too!", Stack = "+12% more speed" },
	FeatherShield = { Name = "Feather Shield", Rarity = "Common", Desc = "Survive 1 shot every round.", Stack = "+1 hit per round" },
	PoopBomb = { Name = "Poop Bomb", Rarity = "Common", Desc = "Splat the turret's view for 1.5 s. 1/round.", Stack = "+1 use per round" },
	DashPlus = { Name = "Dash+", Rarity = "Rare", Desc = "+1 Dash charge.", Stack = "+1 charge, then faster" },
	SmallerBird = { Name = "Smaller Bird", Rarity = "Rare", Desc = "20% smaller. Harder to hit!", Stack = "20% smaller again" },
	Invisibility = { Name = "Invisibility", Rarity = "Epic", Desc = "Vanish for 5 s, once per round.", Stack = "+2 s invisible" },
	SecondChance = { Name = "Second Chance", Rarity = "Legendary", Desc = "Once per match: poofed? Back to Start!", Stack = "+1 more chance" },
	BiggerFlap = { Name = "Bigger Flap", Rarity = "Common", Desc = "+15% climb speed.", Stack = "+15% more climb" }, -- (B2)
	LuckyFeather = { Name = "Lucky Feather", Rarity = "Common", Desc = "10% of hits just bounce off!", Stack = "+10% luck" }, -- (B2)
	HeadStart = { Name = "Head Start", Rarity = "Common", Desc = "+40% speed for 2 s after the gate.", Stack = "+1 s of rush" }, -- (B2)
	GlideMaster = { Name = "Glide Master", Rarity = "Common", Desc = "Glide longer: you sink slower.", Stack = "Sink even slower" }, -- (B2)
	Adrenaline = { Name = "Adrenaline", Rarity = "Common", Desc = "Close calls recharge your Dash 1 s.", Stack = "+0.5 s recharge" }, -- (B2)
	Hover = { Name = "Hover", Rarity = "Common", Desc = "Let go of the stick to hover still.", Stack = "Maxed at 1" }, -- (B2)
	ShowOff = { Name = "Show Off", Rarity = "Common", Desc = "Dance! Not hit for 2 s = +3 Crumbs.", Stack = "+2 Crumbs" }, -- (B2)
	DecoyPigeon = { Name = "Decoy Pigeon", Rarity = "Rare", Desc = "A fake you flies on for 4 s. 1/round.", Stack = "+1 decoy per round" }, -- (Later)
	Boing = { Name = "Boing!", Rarity = "Rare", Desc = "Shield pops fling you toward the Goal.", Stack = "+10 studs fling" }, -- (B2)
	NestEgg = { Name = "Nest Egg", Rarity = "Rare", Desc = "First across = +1 shield next round.", Stack = "+1 more shield" }, -- (B2)
	QuietWings = { Name = "Quiet Wings", Rarity = "Rare", Desc = "Gliding makes you see-through.", Stack = "Even fainter" }, -- (B2)
	Bodyguard = { Name = "Bodyguard", Rarity = "Rare", Desc = "Your shield can save a nearby pigeon.", Stack = "+5 studs reach" }, -- (B2)
	FeatherBomb = { Name = "Feather Bomb", Rarity = "Rare", Desc = "Poofed? Your feathers hide the flock 3 s.", Stack = "Bigger cloud" }, -- (Later)
	FlockUp = { Name = "Flock Up", Rarity = "Epic", Desc = "Pigeons near you fly 10% faster.", Stack = "+10 studs range" }, -- (B2)
	SmokeCloud = { Name = "Smoke Cloud", Rarity = "Epic", Desc = "A cloud the turret can't see into. 1/round.", Stack = "Bigger cloud" }, -- (Later)
	CrateDisguise = { Name = "Crate Disguise", Rarity = "Epic", Desc = "Hold still to become a crate. 1/round.", Stack = "+2 s as a crate" }, -- (Later)
	Blink = { Name = "Blink", Rarity = "Epic", Desc = "Teleport 25 studs ahead. 1/round.", Stack = "+1 blink per round" }, -- (B2)
	MirrorFeathers = { Name = "Mirror Feathers", Rarity = "Epic", Desc = "First hit bounces back: splat the turret!", Stack = "+1 more bounce" }, -- (B2)
	BulletTime = { Name = "Bullet Time", Rarity = "Epic", Desc = "Shots near you go slow-mo 2 s. 1/round.", Stack = "+1 s slow-mo" }, -- (Later)
	MindSwap = { Name = "Mind Swap", Rarity = "Legendary", Desc = "Once per match: turret aim wobbles 3 s.", Stack = "+1.5 s wobble" }, -- (B2)
	DiscoPigeon = { Name = "Disco Pigeon", Rarity = "Legendary", Desc = "Once per match: shots become confetti 4 s!", Stack = "+2 s of party" }, -- (B2)
	FlockShield = { Name = "Flock Shield", Rarity = "Legendary", Desc = "Once per match: +1 shield for every pigeon.", Stack = "+1 more use" }, -- (B2)
}

-- Turret upgrades (30). Same limits and tags.
Content.Upgrades = {
	FasterReload = { Name = "Faster Reload", Rarity = "Common", Desc = "-0.2 s reload (min 1.0 s, 5 stacks).", Stack = "-0.2 s more" },
	BiggerShells = { Name = "Bigger Shells", Rarity = "Common", Desc = "Shots 25% bigger.", Stack = "+25% bigger" },
	FasterShot = { Name = "Faster Shot", Rarity = "Common", Desc = "Shots fly 20% faster.", Stack = "+20% faster" },
	SplashShot = { Name = "Splash Shot", Rarity = "Rare", Desc = "Shots burst: 5-stud splash.", Stack = "Bigger splash" },
	RadarPing = { Name = "Radar Ping", Rarity = "Rare", Desc = "Every 6 s, reveal hidden pigeons.", Stack = "Pings 1.5 s sooner" },
	DoubleShot = { Name = "Double Shot", Rarity = "Epic", Desc = "Fire 2 shots in a V.", Stack = "+1 shot" },
	Barrage = { Name = "Barrage", Rarity = "Legendary", Desc = "Once per round: 3 s of rapid fire!", Stack = "+1 s of barrage" },
	Scope = { Name = "Scope", Rarity = "Common", Desc = "Zoom in further.", Stack = "Even more zoom" }, -- (B2)
	ShieldBreaker = { Name = "Shield Breaker", Rarity = "Common", Desc = "Popping a shield slows that bird 1.5 s.", Stack = "+0.5 s slow" }, -- (B2)
	OpeningSalvo = { Name = "Opening Salvo", Rarity = "Common", Desc = "Fast reloads right after the gate.", Stack = "+1 fast shot" }, -- (B2)
	TracerRounds = { Name = "Tracer Rounds", Rarity = "Common", Desc = "See where every shot flew.", Stack = "Maxed at 1" }, -- (B2)
	Bounty = { Name = "Bounty", Rarity = "Common", Desc = "Top pigeon wears a star: +10 Crumbs.", Stack = "+5 Crumbs" }, -- (B2)
	Piercing = { Name = "Piercing Shot", Rarity = "Rare", Desc = "Shots fly through 1 pigeon.", Stack = "+1 more pigeon" }, -- (B2)
	Ricochet = { Name = "Ricochet", Rarity = "Rare", Desc = "Shots bounce once off cover.", Stack = "+1 bounce" }, -- (B2)
	StickyPaint = { Name = "Sticky Paint", Rarity = "Rare", Desc = "Near misses paint birds orange 4 s.", Stack = "+2 s of paint" }, -- (B2)
	CamoBarrel = { Name = "Camo Barrel", Rarity = "Rare", Desc = "Pigeons get less aim warning.", Stack = "Even sneakier" }, -- (B2)
	WindCannon = { Name = "Wind Cannon", Rarity = "Rare", Desc = "Shots blow nearby birds sideways.", Stack = "Stronger gust" }, -- (B2)
	SpotterDrone = { Name = "Spotter Drone", Rarity = "Rare", Desc = "A drone lights up birds near it.", Stack = "Bigger spotlight" }, -- (Later)
	Homing = { Name = "Homing", Rarity = "Epic", Desc = "Shots curve toward pigeons.", Stack = "Curves harder" }, -- (B2)
	NetShot = { Name = "Net Shot", Rarity = "Epic", Desc = "Every 3rd shot nets a pigeon 1.5 s.", Stack = "+0.5 s net" }, -- (B2)
	FlakBurst = { Name = "Flak Burst", Rarity = "Epic", Desc = "Shots burst after 1.2 s of flight.", Stack = "Bigger burst" }, -- (B2)
	Mortar = { Name = "Mortar", Rarity = "Epic", Desc = "Lob a big splash at a marked spot. 1/round.", Stack = "+1 mortar per round" }, -- (Later)
	HotStreak = { Name = "Hot Streak", Rarity = "Epic", Desc = "Quick hits reload faster.", Stack = "+0.25 s faster" }, -- (B2)
	ScatterShot = { Name = "Scatter Shot", Rarity = "Epic", Desc = "Shots split into 5 after 60 studs.", Stack = "+2 pellets" }, -- (Later)
	EmpPulse = { Name = "EMP Pulse", Rarity = "Epic", Desc = "Birds near the tower lose Dash 3 s. 1/round.", Stack = "+20 studs range" }, -- (B2)
	JammerField = { Name = "Jammer Field", Rarity = "Legendary", Desc = "Pigeons near you fly 30% slower.", Stack = "Bigger jammer ring" }, -- (B2)
	MegaShell = { Name = "Mega Shell", Rarity = "Legendary", Desc = "Once per round: one HUGE slow shot!", Stack = "+1 per round" }, -- (B2)
	Lockdown = { Name = "Lockdown", Rarity = "Legendary", Desc = "Once per match: Goal gate shuts 4 s.", Stack = "+2 s locked" }, -- (B2)
	SentryDrone = { Name = "Sentry Drone", Rarity = "Legendary", Desc = "A mini sentry shoots every 5 s.", Stack = "Shoots 1 s faster" }, -- (Later)
	AirStrike = { Name = "Air Strike", Rarity = "Legendary", Desc = "Once per match: a plane paints a lane!", Stack = "+1 strike" }, -- (Later)
}

-- Reveal step (3 s, both sides). gdd §7
Content.Reveal = {
	TurretGot = "TURRET GOT: %s", -- %s = upgrade name (upper case)
	FlockGot = "FLOCK GOT:",
	FlockLine = "%dx %s", -- %d = count, %s = card name
	FlockNothing = "nothing new",
	Counter = "Heads up: %s", -- %s = a Content.Counters line
	CatchUp = "CATCH-UP: +%d SHIELDS", -- %d = bonus shields from pigeons alive (gdd §8)
	CatchUpOne = "CATCH-UP: +1 SHIELD",
}

-- One-line counter tips shown under the Reveal when the turret picked a counter. gdd §8
Content.Counters = {
	FasterReload = "it shoots more often now!",
	BiggerShells = "bigger shots: dodge earlier!",
	FasterShot = "faster shots: use cover!",
	SplashShot = "don't fly in a clump!",
	RadarPing = "hidden birds get pinged!",
	DoubleShot = "two shots: dodge wide!",
	Barrage = "a barrage is coming!",
	Scope = "it can see you from far away!",
	ShieldBreaker = "shield pops slow you now!",
	OpeningSalvo = "wait in cover after the gate!",
	TracerRounds = "it sees its misses: keep juking!",
	Bounty = "the leader has a star on them!",
	Piercing = "spread out!",
	Ricochet = "shots bounce off cover!",
	StickyPaint = "near misses paint you!",
	CamoBarrel = "less aim warning: stay alert!",
	WindCannon = "shots blow you sideways!",
	SpotterDrone = "fly low under the drone!",
	Homing = "dash late, it curves!",
	NetShot = "every 3rd shot is a net!",
	FlakBurst = "shots burst far out: fly close!",
	Mortar = "move off the red marker!",
	HotStreak = "it reloads fast after a hit!",
	ScatterShot = "shots split far out!",
	EmpPulse = "keep wide or lose your Dash!",
	JammerField = "stay away from the tower!",
	MegaShell = "a HUGE slow shot is coming!",
	Lockdown = "the Goal gate can shut!",
	SentryDrone = "a mini sentry joins in!",
	AirStrike = "watch for the red lane!",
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
	TurretFled = "TURRET FLED! +%d", -- %d = crumbs (turretFled bonus, living pigeons)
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
	Storm = "BARRAGE!",
	Ping = "PING!",
	GhostSplat = "SPLAT! +%d", -- (M2) ghost side
	-- (B2 / Later) card callouts
	Lucky = "LUCKY!",
	Boing = "BOING!",
	ReturnToSender = "RETURN TO SENDER!",
	PartyTime = "PARTY TIME!",
	ShowOff = "SHOW OFF! +%d", -- %d = crumbs
	TookOne = "TOOK ONE FOR THE FLOCK!",
	FlockShield = "FLOCK SHIELD!",
	NestEgg = "NEST EGG! +1 SHIELD",
	Blink = "BLINK!",
	Rush = "HEAD START!",
	DashRefund = "DASH RECHARGED!",
	Painted = "PAINTED!",
	Jammed = "NO DASH!",
	Slowed = "SLOWED!",
	Crate = "...I'M A CRATE.",
	SlowMo = "BULLET TIME!",
	MegaShell = "MEGA SHELL!",
	Ricochet = "RICOCHET!",
	BountyStar = "BOUNTY! +%d", -- %d = crumbs
	Lockdown = "GOAL LOCKED %d", -- %d = seconds left
	Mortar = "INCOMING MORTAR!",
	AirStrike = "AIR STRIKE!",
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
	Bought = "%s got the %s!", -- name, item name (Rare or better only)
	BreadRain = "%s made it rain bread! x2!",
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
		"Agents! Cross the base. Don't get bonked.",
		"One shell and you're feathers.",
		"Dash! Dash like the wind!",
		"Hide behind hangars. Shells can't pass.",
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
		"I HAVE A BIG CANNON AND A SMALL HAT.",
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
		"BASE SECURED.",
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
	Balcony = "DON'T SHOOT\nTHE PIGEONS!\nCross the base. 10 rounds.",
	StartNest = "START NEST\nWait for the siren",
	GoalNest = "GOAL NEST\nFLY IN HERE!",
	Turret = "TURRET\nON DUTY",
	Fence = "ARMY BASE\nNO PIGEONS\nNO EXCEPTIONS",
	TurretQueue = "TURRET SEAT\nEveryone gets a turn!",
	HowTo = "HOLD JUMP = FLAP\nSHIFT / DASH = DODGE\nGET TO THE GOAL!",
	Cards = "PICK CARDS\nTHEY STACK\nBEAT THE TURRET",
	Shop = "FEATHER SHOP", -- (M2)
	Boards = "HALL OF FEATHERS", -- (M2)
	Practice = "PRACTICE\nDodge the dummy!", -- (M2)
	BirdCoop = "BIRD COOP\nNew birds!",
	HatRack = "HAT RACK",
	TrailStand = "TRAILS & POOFS",
	Armory = "TURRET ARMORY\nSkins & shots",
	SupplyDrop = "SUPPLY DROP",
	ReadyPad = "READY PAD\nStand here to ready up",
	Vip = "VIP PIGEON",
	DoubleCrumbs = "2x CRUMBS",
	HangarDeck = "HANGAR DECK\nPigeons welcome.\nTurrets tolerated.",
	Invite = "BRING A BIRD!",
	InviteSub = "More pigeons = more targets\n...we mean FRIENDS!",
}

-- ProximityPrompt texts. (M2)
Content.Prompts = {
	Shop = "Shop",
	ShopObject = "Feather Shop",
	BirdCoop = "Browse",
	BirdCoopObject = "Bird Coop",
	HatRack = "Browse",
	HatRackObject = "Hat Rack",
	TrailStand = "Browse",
	TrailStandObject = "Trails & Poofs",
	Armory = "Browse",
	ArmoryObject = "Turret Armory",
	SupplyDrop = "Open",
	SupplyDropObject = "Supply Drop",
	Ready = "Ready up",
	ReadyObject = "Ready Pad",
}

-- Field hazards (M2). Name <= 16, Tip <= 40. gdd §10
Content.Hazards = {
	Searchlight = { Name = "SEARCHLIGHT", Tip = "Stay out of the light!" },
	Wind = { Name = "WIND GUSTS", Tip = "Watch the windsock!" },
	Shuffle = { Name = "COVER SHUFFLE", Tip = "The crates moved. New routes!" },
}

-- Shop items (M2). Names <= 16 chars. gdd §14
Content.Items = {
	-- birds (kind "bird"; whole new looks, same hitbox)
	CityPigeon = "City Pigeon",
	Dove = "Dove",
	Sparrow = "Sparrow",
	Seagull = "Seagull",
	Duck = "Duck",
	Crow = "Crow",
	Parrot = "Parrot",
	Owl = "Owl",
	Flamingo = "Flamingo",
	Toucan = "Toucan",
	GoldenPigeon = "Golden Pigeon",
	Phoenix = "Phoenix", -- Exotic Flock pass
	RoboPigeon = "Robo-Pigeon", -- Exotic Flock pass
	Peacock = "Peacock", -- Exotic Flock pass
	-- hats
	NoHat = "No Hat",
	MindHelmet = "Mind Helmet",
	PilotCap = "Pilot Cap",
	PartyHat = "Party Hat",
	ChefHat = "Chef Hat",
	CowboyHat = "Cowboy Hat",
	ArmyBeret = "Army Beret",
	TopHat = "Top Hat",
	VikingHelmet = "Viking Helmet",
	RoyalCrown = "Royal Crown",
	VipBeret = "VIP Gold Beret", -- VIP pass
	-- Dash trails
	FeatherStreak = "Feather Streak",
	JetStream = "Jet Stream",
	Bubbles = "Bubbles",
	CandyStripe = "Candy Stripe",
	Lightning = "Lightning",
	Rainbow = "Rainbow",
	GoldenComet = "Golden Comet",
	-- poof effects
	FeatherPoof = "Feathers",
	Confetti = "Confetti",
	PopcornPoof = "Popcorn",
	Fireworks = "Fireworks",
	RubberDucks = "Rubber Ducks",
	GoldCoins = "Gold Coins",
	-- turret skins
	Sentry = "Sentry",
	DesertCamo = "Desert Camo",
	JungleCamo = "Jungle Camo",
	ToySoldier = "Toy Soldier",
	RoboSentry = "Robo Sentry",
	DiscoDome = "Disco Dome",
	GoldSentry = "Gold Sentry",
	ChromeSentry = "Chrome Sentry", -- Gold Arsenal pass
	-- shot skins
	PaintShell = "Paint Shell",
	WaterBalloon = "Water Balloon",
	Tomato = "Tomato",
	PopcornBall = "Popcorn Ball",
	Gumball = "Gumball",
	CreamPie = "Cream Pie",
	RubberChicken = "Rubber Chicken",
	GlitterBomb = "Glitter Bomb", -- Gold Arsenal pass
}

-- Robux store words (M2). Ids stay 0 ("SOON") until the owner approves. gdd §14
Content.Store = {
	VIP = { Name = "VIP Pigeon", Desc = "x1.25 Crumbs, VIP tag, VIP Gold Beret" },
	DoubleCrumbs = { Name = "2x Crumbs", Desc = "Double Crumbs from every match, forever" },
	ExoticFlock = { Name = "Exotic Flock", Desc = "Phoenix, Robo-Pigeon and Peacock birds" },
	GoldArsenal = { Name = "Gold Arsenal", Desc = "Chrome Sentry turret + Glitter Bomb shots" },
	CrumbsS = { Name = "Crumb Bag", Desc = "+750 Crumbs" },
	CrumbsM = { Name = "Crumb Sack", Desc = "+3,500 Crumbs" },
	CrumbsL = { Name = "Crumb Truck", Desc = "+12,000 Crumbs" },
	BreadRain = { Name = "Bread Rain", Desc = "x2 Crumbs for the whole server, 10 min" },
	RookieFlock = { Name = "Rookie Flock", Desc = "2,000 Crumbs, Parrot, Pilot Cap, 30 min x2" },
	Thanks = "Thanks, agent! Fly safe!",
	CosmeticNote = "Looks and Crumbs only. No match power.",
	DealTag = "TODAY +50%",
	StarterTag = "ONE TIME",
	Soon = "SOON",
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
		bird = "Birds",
		hat = "Hats",
		trail = "Dash Trails",
		poof = "Poofs",
		turret = "Turret Skins",
		shell = "Shots",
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
