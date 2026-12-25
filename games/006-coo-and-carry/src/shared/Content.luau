--!strict
--[[
	Content: every player-facing string in Coo & Carry (owner: game-designer). Rules: design/gdd.md. DATA ONLY.

	Templates use Kit {key} style, filled with Lib.Kit.Shared.Content.format(template, params). Param keys:
	  {name}   a player's display name (truncate to 12 chars + "…")
	  {to} {from} {other}   recipient display names (Recipients[id].Name); {other} = any third recipient
	  {town}   a town name (Towns[id].Name)       {good}  a good name (Goods[id].Name)
	  {qty} {coins} {tip} {need} {n} {secs} {cap} {tier} {pct}   whole numbers, already formatted (1.2K style)
	  {time}   "2:41"     {title}  an arc title   {item}  an upgrade name
	Limits: announcements and toasts <= 40 chars, buttons <= 12, signs <= 3 lines, letter Text <= 110 chars
	(a 2-line speech bubble), Say <= 50 chars. Reaction ids = Theme.Reactions keys:
	  Cheer, Gasp, Stomp, Faint, Laugh, HappyCry, Deadpan, Sniff
	Tone: funny for 9-14, family friendly. Birds get bonked, ruffled, dizzy; never hurt. No romance letters.
	Grow it by ADDING ROWS only: Arcs, OneOffs.Bodies[personality], OneOffs.Parcel, OneOffs.Reactions, Recipients,
	Gus.Quips, Npc.Names. Tags: (4B) rows are only used by the full build; harmless in M1.
]]

local Content = {}

Content.GameName = "Coo & Carry"

-- Merged over the kit defaults with Kit.Shared.Content.merge(Content.Kit)
Content.Kit = {
	Currency = "Coins",
	Kinds = {
		satchel = "Satchel",
		wings = "Wings",
		roost = "Roost",
		skin = "Skins",
		trail = "Trails",
		cap = "Caps",
		satchelstyle = "Satchels",
		paint = "Paint",
	},
}

---------------------------------------------------------------- onboarding (gdd 15)
Content.Intro = {
	Title = "COO & CARRY",
	Lines = { -- Gus, as the basket lid pops on Windy Hill (<= 15 s)
		"Pigeons only fly HOME, so we carry you out!",
		"Fly through the rings to Crumbsby.",
		"And take this to Granny Pip!",
	},
	Skip = "Tap to skip",
	SkipKeyboard = "Click to skip",
	WelcomeBack = "Welcome back, {name}!",
	FirstLetter = "To: Granny Pip, clock tower window",
}

-- Just-in-time hints, each shown once per player (Tooltip, stays until dismissed)
Content.Hints = {
	Flap = "HOLD FLAP TO CLIMB",
	FlapKeyboard = "HOLD SPACE TO CLIMB",
	Glide = "LET GO TO GLIDE",
	Rings = "FLY THROUGH THE RINGS!",
	Deliver = "FLY TO THE RED DIAMOND!",
	Buy = "BIG PILE = CHEAP! TAP FILL",
	BuyKeyboard = "BIG PILE = CHEAP! PRESS E TO FILL",
	Bubble = "BIG BUBBLE = THEY PAY MORE",
	Chute = "PERCH ON THE CHUTE TO SELL",
	OnTheWay = "BOTH TARGETS ONE WAY? BONUS TRIP!",
	Parcel = "PARCEL! BRING THE GOODS TOO",
	Hawks = "HAWKS HUNT ABOVE THE CLOUDS!",
	Dash = "RING CLOSING? DASH NOW!",
	DashKeyboard = "RING CLOSING? SHIFT NOW!",
	HighSky = "HIGH SKY: FASTER, BUT HAWKS!",
	LowSky = "LOW SKY: SLOWER, BUT SAFE",
	Ribbon = "RIDE THE BLUE WIND RIBBONS!",
	Thermal = "SUNFLOWERS = FREE LIFT!", -- (4B)
	Stamina = "CLIMBING USES STAMINA",
	Upgrade = "BUY UPGRADES AT ANY POST BOARD",
	Fledged = "High sky open! Guard your tower!",
	SnatchEye = "SHIFTY EYE? IT WANTS YOUR CRATE!",
	Snatch = "SNATCH BUTTON = GRAB THEIR TOP CRATE",
	SnatchKeyboard = "SHIFT NEAR A TOWER = SNATCH ITS TOP",
	Glint = "WHITE GLINT? DASH TO DODGE!",
	Flash = "MARKET FLASH! FOLLOW THE GOLD!",
	BigOrder = "BIG ORDER! RACE TO THE BEACON!",
	Home = "EMPTY BAG? TAP HOME TO FLY BACK",
	Tube2 = "2 TUBES NOW: CARRY 2 LETTERS!",
	Tube3 = "3 TUBES! YOU'RE A POST LEGEND!",
	Dive = "HOLD DASH TO DIVE",
	DiveKeyboard = "HOLD SHIFT TO DIVE",
	DivePad = "HOLD X TO DIVE",
	DiveRelease = "LET GO TO SWOOP!",
	DiveCrate = "CRATE FALLING! DIVE AFTER IT!",
	DiveDown = "HIGH UP? DIVE TO GET DOWN FAST!",
	-- FULL DELIVERY (decision 42): a letter AND goods to one town = that letter pays x2
	Full = "LETTER + GOODS TO ONE TOWN = x2 PAY!",
	Stock = "FILL {good} FOR {town}!", -- the objective: your letter's town buys what this town makes
	FullSell = "SELL HERE TOO: x2 PAY!", -- delivered here; you carry goods this town buys
	FullMail = "DELIVER HERE TOO: x2 PAY!", -- sold here; your letter goes here
}

---------------------------------------------------------------- HUD and buttons
Content.Buttons = {
	Flap = "FLAP",
	Dash = "DASH",
	Snatch = "SNATCH",
	Home = "HOME",
	Fill = "FILL",
	FillKeyboard = "FILL (E)",
	BuyOne = "+1",
	Take = "TAKE",
	Return = "RETURN",
	Close = "CLOSE",
	Buy = "BUY",
	Owned = "OWNED",
	Max = "MAX",
}

Content.Hud = {
	Safe = "SAFE",
	HighSky = "HIGH SKY",
	LowSky = "LOW SKY",
	OnTheWay = "ON THE WAY +",
	OnTheWayFull = "SAME TOWN: x2!",
	CatchIt = "CATCH IT!", -- the red target on YOUR falling letter (4B letter stealing) -- your letter's town buys what you carry (FULL DELIVERY)
	Full = "FULL",
	Puffed = "PUFFED!",
	Fledgling = "FLEDGLING",
	Ruffled = "RUFFLED",
	Dizzy = "DIZZY",
	Homing = "Homing...",
	HomeNeedsEmpty = "Empty bag and tube to fly HOME",
	HomeCooldown = "HOME in {secs}s",
	Load = "{n}/{cap}",
	Tube = "Tube {n}/{cap}",
	TargetLetter = "{to}", -- the red diamond label
	TargetBuyer = "{town} +{coins}", -- the gold ring label
	Par = "On time: {secs}s",
	ParMissed = "Late: no tip",
	Stamina = "STAMINA",
	Coins = "{coins}",
	Rank = "Post Rank {tier}",
}

Content.Toasts = {
	Delivered = "DELIVERED! +{coins}",
	OnTime = "ON TIME! +{tip} tip",
	Late = "Late! No tip this time",
	ParcelPaid = "Parcel paid! +{coins}",
	NoParcel = "No parcel goods: postage only",
	Reply = "Reply: to {to}, {town}",
	ReplyWaits = "Reply waits on the {town} board",
	Finale = "STORY FINALE! +{coins}",
	NewArc = "NEW STORY: {title}",
	ArcDone = "THE END: {title}",
	SecondCopy = "Second Copy waiting in {town}",
	LetterLost = "Letter lost!",
	LetterStolen = "{name} grabbed your letter!",
	LetterBack = "Got it back!",
	StolenDelivered = "Delivered (not yours): +{coins}",
	Sold = "SOLD {qty} {good}! +{coins}",
	SoldOut = "SOLD OUT",
	FullUp = "{town} is full of {good}",
	Bought = "{qty} {good} for {coins}",
	BagFull = "SATCHEL FULL!",
	NotHere = "{town} doesn't want {good}",
	Funds = "Not enough coins yet!",
	Dodge = "DODGE! +{coins}",
	HawkHit = "BONKED! Lost {qty} {good}",
	Snatch = "SNATCH! Catch it!",
	Snatched = "{name} snatched your crate!",
	Dodged = "DODGED! {name} is dizzy!",
	SnatchMissed = "Missed! Dash is slow now",
	YouDizzy = "DIZZY! Your crate popped!",
	Caught = "CAUGHT!",
	Missed = "MISSED!",
	CatchFull = "FULL! Can't catch",
	Shattered = "CRASH! Teacups everywhere",
	Ruffled = "RUFFLED: safe from snatches",
	Sploosh = "SPLOOSH! Lost {qty} {good}",
	Upgraded = "{item} bought!",
	Fledged = "Sprout off! You're a real postie!",
	FlashStart = "{town} is OUT of {good}! x2",
	FlashEnd = "Flash over in {town}",
	Rest = "Rest well, {name}!",
	Respawn = "Gus fished you out!",
	NpcSell = "Hot goods: sold at {pct}%",
	BigOrderStart = "BIG ORDER: {town} needs {need} {good}!",
	BigOrderFilled = "FILLED! The party's on!",
	BigOrderFizzled = "The party fizzled! Pay kept",
	Dive = "DIVE!",
	Swoop = "SWOOP!",
	LetterOut = "CATCH YOUR LETTER!", -- the stamp when a snatch knocks your letter out (4B)
	Nicked = "NICKED!", -- the stamp when another bird catches it
	FullDelivery = "FULL DELIVERY!", -- the stamp (with Board.Full and the bonus coins)
	FullBonus = "+{coins} x2 BONUS",
}

---------------------------------------------------------------- the world
Content.Towns = {
	Crumbsby = { Name = "Crumbsby", Sign = { "CRUMBSBY", "Makes: Crusts", "Wants: Seeds, Cheese" } },
	Millwhistle = { Name = "Millwhistle", Sign = { "MILLWHISTLE", "Makes: Seeds", "Wants: Crusts, Fish" } },
	Gullhaven = { Name = "Gullhaven", Sign = { "GULLHAVEN", "Makes: Fish", "Wants: Seeds, Teacups" } },
	Saucerton = { Name = "Saucerton", Sign = { "SAUCERTON", "Makes: Teacups", "Wants: Fish, Cheese" } },
	Rindleford = { Name = "Rindleford", Sign = { "RINDLEFORD", "Makes: Cheese", "Wants: Crusts, Teacups" } },
}

Content.Places = {
	RoostRow = { Name = "Roost Row", Sign = { "ROOST ROW", "Home, sweet nest" } },
	PostOffice = { Name = "Post Office", Sign = { "POST OFFICE", "Upgrades and letters", "Gus is in. Probably." } },
	WindyHill = { Name = "Windy Hill", Sign = { "WINDY HILL", "Pigeon release point" } },
	Scarecrow = { Name = "The Giant Scarecrow", Sign = { "THE GIANT SCARECROW", "Please do not tickle" } },
	HawkCrag = { Name = "Hawk Crag", Sign = { "HAWK CRAG", "Beware of the birds", "(the big ones)" } },
	PostBoard = { Name = "Post Board", Sign = { "POST BOARD", "Letters for you!" } },
	Chute = { Name = "Post Chute", Sign = { "POST CHUTE", "Perch here to sell" } },
}

Content.Goods = {
	Crusts = { Name = "Crusts", Tip = "Crunchy bread ends. Cheap, light, popular." },
	Seeds = { Name = "Seeds", Tip = "Sacks of seeds. Every farm wants more." },
	Fish = { Name = "Fish", Tip = "Fresh fish. A bit smelly. Pays well far away." },
	Teacups = { Name = "Teacups", Tip = "FRAGILE! A dropped teacup crate shatters." },
	Cheese = { Name = "Cheese", Tip = "Big heavy wheels (2 weight each). Pays big." },
}

Content.Market = {
	Stall = "{good}: {coins} each",
	Fill = "Fill: {qty} {good} for {coins}",
	Chute = "+{coins}",
	PileBig = "Big pile: cheap!",
	PileSmall = "Small pile: pricey",
	BubbleBig = "Big bubble: pays well!",
	BubbleSmall = "Small bubble: pays less",
	FlashRim = "FLASH x2",
	Best = "Best buyer",
}

---------------------------------------------------------------- upgrades (gdd 6)
Content.Upgrades = {
	Satchel = {
		Name = "Satchel",
		Tiers = { "Satchel I", "Satchel II", "Satchel III", "Satchel IV", "Satchel V", "Satchel VI" },
		Desc = "Carry {cap} weight. Same speed when full!",
		Perk3 = "Adds a 2nd leg tube: carry 2 letters",
		Perk5 = "Adds a 3rd leg tube: carry 3 letters",
		Rank = "Post Rank {tier}: postage and tips x{pct}%",
	},
	Wings = {
		Name = "Wings",
		Tiers = { "Wings I", "Wings II", "Wings III", "Wings IV", "Wings V" },
		Desc = "Faster flight, more stamina, quicker dash",
	},
	Roost = {
		Name = "Roost",
		Tiers = { "Twig", "Nest", "Loft", "Dovecote" },
		Desc = {
			"A twig. It's a start.",
			"Nest: a Home Letter waits at your roost",
			"Loft: letter pay +15%",
			"Dovecote: Big Order pay +10%. Fancy!",
		},
	},
	Counter = "Gus's Upgrades",
}

---------------------------------------------------------------- Postmaster Gus (worrier, kind)
Content.Gus = {
	Name = "Postmaster Gus",
	Greet = {
		"Ah, a customer! Mind the counter, it's new.",
		"Bigger bag? Faster wings? Fancier nest?",
		"Back again! You haven't lost a feather!",
	},
	Thanks = {
		"Lovely! Spend it wisely. Or wildly!",
		"Oh, that suits you. Very postie.",
		"Splendid! Off you flap!",
	},
	Broke = { "Not enough coins yet. Fly some mail!", "A few more trips and it's yours!" },
	Quips = {
		"One in six pigeons gets lost, you know. Not you!",
		"Big piles mean cheap. Big bubbles mean they PAY.",
		"A light bird makes the tip. A heavy one makes coins!",
		"Lost a letter? They'll write a Second Copy. Crossly.",
		"Hawks hate a good DASH. Wait for the ring!",
		"A pigeon with a shifty eye wants your top crate!",
		"Real pigeons only fly home. You fly everywhere!",
		"Inside the bunting poles it's safe. I checked. Twice.",
		"Parcel letters pay best. Bring the goods along!",
		"I once delivered a letter to myself. Lovely surprise.",
		"Hold DASH and tuck those wings. Down you go, whoosh!",
		"Dropped a crate? DIVE! Crates don't wait for anyone.",
		"Diving's free. No puff needed. Just a strong stomach!",
	},
}

---------------------------------------------------------------- recipients (ids = Theme.Recipients keys; gdd 7.1)
-- Personality ids: deadpan, boaster, worrier, excitable, grumpy, gossip, fussy
Content.Recipients = {
	GrannyPip = { Name = "Granny Pip", Town = "Crumbsby", Spot = "clock tower window", Personality = "deadpan" },
	BakerCrumble = { Name = "Baker Crumble", Town = "Crumbsby", Spot = "bakery window", Personality = "boaster" },
	PostmasterGus = { Name = "Postmaster Gus", Town = "Crumbsby", Spot = "Post Office counter", Personality = "worrier" },
	Barnaby = { Name = "Barnaby", Town = "Millwhistle", Spot = "mill window", Personality = "excitable" },
	FarmerOats = { Name = "Farmer Oats", Town = "Millwhistle", Spot = "turnip field", Personality = "worrier" },
	BakerDough = { Name = "Baker Dough", Town = "Millwhistle", Spot = "mill bakery window", Personality = "grumpy" },
	CaptainFlounder = { Name = "Captain Flounder", Town = "Gullhaven", Spot = "moored boat", Personality = "boaster" },
	KeeperWick = { Name = "Keeper Wick", Town = "Gullhaven", Spot = "lighthouse balcony", Personality = "gossip" },
	Bess = { Name = "Bess", Town = "Saucerton", Spot = "teashop window", Personality = "gossip" },
	MadameBrew = { Name = "Madame Brew", Town = "Saucerton", Spot = "teapot balcony", Personality = "fussy" },
	MayorBrie = { Name = "Mayor Brie", Town = "Rindleford", Spot = "town hall window", Personality = "fussy" },
	ShepherdFennel = { Name = "Shepherd Fennel", Town = "Rindleford", Spot = "chalet balcony", Personality = "grumpy" },
}
-- PostmasterGus's spot is on Roost Row; his Town is Crumbsby for board and compass grouping.

-- The Post Board card
Content.Board = {
	Title = "POST BOARD",
	From = "From: {from}",
	To = "To: {to}, {town}",
	Pay = "Pays {coins} + tip",
	Parcel = "PARCEL: bring {qty} {good} ({coins} each)",
	Story = "STORY",
	NewArc = "NEW STORY!",
	SecondCopy = "SECOND COPY",
	Empty = "New letters soon!",
	TubeFull = "Tube full! Deliver one first",
	ReturnLock = "You just returned that one",
	HomeLetter = "HOME LETTER",
	Stolen = "NOT YOURS", -- a caught letter in the thief's tube
	StolenPay = "Pays {coins}: postage only",
	Full = "x2", -- the card badge: this letter's town buys this town's goods
	FullLine = "Bring {good} too: x2 pay!",
}

---------------------------------------------------------------- handwritten arcs (gdd 7.4)
-- Row: Id, From, To (recipient ids), Text (read aloud by the recipient), Say (their reaction line), React,
-- Second (the crosser Second Copy text), Parcel (good id or nil; qty follows gdd 7.2). Each letter's reply is the
-- next row; the last row is the finale. Unlock: Whistle first; its 2nd delivery unlocks CrustFeud and PenPals;
-- PenPals' 2nd unlocks BigWheel; CrustFeud's 2nd unlocks TeaParty. Wave 2: BigWheel -> Ghost -> Election,
-- TeaParty -> Mavis -> Birthday.
export type ArcLetter = {
	Id: string,
	From: string,
	To: string,
	Text: string,
	Say: string,
	React: string,
	Second: string,
	Parcel: string?,
}
export type Arc = { Id: string, Title: string, Unlock: string?, Wave: number?, Letters: { ArcLetter } }
-- Wave: nil/1 = the first five arcs; 2 = unlock after them (each chained to a first-wave parent)

Content.Arcs = {
	{
		Id = "Whistle",
		Title = "The Whistle",
		Unlock = nil,
		Letters = {
			{
				Id = "Whistle1",
				From = "Barnaby",
				To = "GrannyPip",
				Text = "Dear Gran! I have learned to WHISTLE! Love, Barnaby",
				Say = "...He has not.",
				React = "Deadpan",
				Second = "Gran! SECOND COPY! I CAN whistle. A pigeon lost the first one! B",
			},
			{
				Id = "Whistle2",
				From = "GrannyPip",
				To = "Barnaby",
				Text = "Dear Barnaby. Prove it. Whistle into this envelope and post it back. Gran",
				Say = "Easy! ...How do you post a whistle?",
				React = "Gasp",
				Second = "Barnaby. Second Copy. Same envelope. Still waiting for that whistle. Gran",
			},
			{
				Id = "Whistle3",
				From = "Barnaby",
				To = "GrannyPip",
				Text = "Dear Gran! I whistled in here really hard. It's a bit damp now. Love, B",
				Say = "It's empty. And soggy.",
				React = "Deadpan",
				Second = "Gran, SECOND COPY. I whistled in this one too. It's EXTRA damp. B",
			},
			{
				Id = "Whistle4",
				From = "GrannyPip",
				To = "Barnaby",
				Text = "Barnaby. I tried whistling too. The clock tower stopped. Let's call it a tie. Gran",
				Say = "Gran broke TIME?! LEGEND!",
				React = "Cheer",
				Second = "Barnaby. Second Copy. The clock is STILL stopped. Tell no one. Gran",
			},
		},
	},
	{
		Id = "CrustFeud",
		Title = "The Crust Feud",
		Unlock = "Whistle",
		Letters = {
			{
				Id = "Crust1",
				From = "BakerCrumble",
				To = "BakerDough",
				Text = "Dough. MY crusts are the crunchiest in the land. Yours go 'squish'. Crumble",
				Say = "SQUISH?! My crusts go CRONCH!",
				React = "Stomp",
				Second = "Dough. SECOND COPY, since you 'lost' it. Your crusts STILL squish. Crumble",
			},
			{
				Id = "Crust2",
				From = "BakerDough",
				To = "BakerCrumble",
				Text = "Crumble. Here are some seeds. Plant them. Maybe they'll grow you some TASTE. Dough",
				Say = "He sent me SEEDS! The cheek of it!",
				React = "Gasp",
				Second = "Crumble. Second Copy. More seeds. You clearly need them. Dough",
				Parcel = "Seeds",
			},
			{
				Id = "Crust3",
				From = "BakerCrumble",
				To = "BakerDough",
				Text = "Dough. BAKE-OFF. The Giant Scarecrow judges. Bring your best loaf. Crumble",
				Say = "A scarecrow judge? Fair. He can't be bribed.",
				React = "Laugh",
				Second = "Dough. Second Copy. BAKE-OFF. Don't pretend you didn't get it. Crumble",
			},
			{
				Id = "Crust4",
				From = "BakerDough",
				To = "BakerCrumble",
				Text = "Crumble. The Scarecrow didn't move for six hours. I think he hated both loaves. Dough",
				Say = "He hated mine LESS. I could tell!",
				React = "Cheer",
				Second = "Crumble. Second Copy. Still no word from the Scarecrow. Rude. Dough",
			},
			{
				Id = "Crust5",
				From = "BakerCrumble",
				To = "BakerDough",
				Text = "Dough. A pigeon ate BOTH loaves and did a little dance. Best review ever. Bake together? C",
				Say = "...Fine. But I'm doing the crusts.",
				React = "HappyCry",
				Second = "Dough. Second Copy. The pigeon is still dancing. Bake together? C",
			},
		},
	},
	{
		Id = "PenPals",
		Title = "Pen Pals",
		Unlock = "Whistle",
		Letters = {
			{
				Id = "Pen1",
				From = "FarmerOats",
				To = "KeeperWick",
				Text = "Dear Lighthouse Keeper. I've never seen the sea. Is it big? Is it wet? Does it bite? Oats",
				Say = "Big, wet, and it nicked my hat once!",
				React = "Laugh",
				Second = "Dear Keeper. SECOND COPY. Does the sea bite? I worry. A lot. Oats",
			},
			{
				Id = "Pen2",
				From = "KeeperWick",
				To = "FarmerOats",
				Text = "Dear Farmer. I've never seen a turnip. My cousin says they're purple potatoes with plans. Wick",
				Say = "Plans?! My turnips have DREAMS!",
				React = "Gasp",
				Second = "Dear Farmer. Second Copy. What ARE turnips planning? Wick",
			},
			{
				Id = "Pen3",
				From = "FarmerOats",
				To = "KeeperWick",
				Text = "Dear Keeper. Here are turnip seeds. Plant them by your lighthouse and sing to them. Oats",
				Say = "Planted! Wait till I tell the gulls!",
				React = "Cheer",
				Second = "Dear Keeper. Second Copy. More seeds. Sing LOUDER this time. Oats",
				Parcel = "Seeds",
			},
			{
				Id = "Pen4",
				From = "KeeperWick",
				To = "FarmerOats",
				Text = "Dear Oats. A turnip grew so big the ships think it's a second lighthouse. You're a hero. Wick",
				Say = "My turnip... GUIDES SHIPS?!",
				React = "HappyCry",
				Second = "Dear Oats. Second Copy. The turnip now has its own lamp. Hero! Wick",
			},
		},
	},
	{
		Id = "BigWheel",
		Title = "Who Nicked the Big Wheel?",
		Unlock = "PenPals",
		Letters = {
			{
				Id = "Wheel1",
				From = "MayorBrie",
				To = "ShepherdFennel",
				Text = "Shepherd! Rindleford's prize cheese, the BIG WHEEL, is gone! Did your sheep eat it? Mayor Brie",
				Say = "My sheep eat GRASS. Mostly. ...Hmm.",
				React = "Stomp",
				Second = "Shepherd. SECOND COPY. The cheese is still missing. Count your sheep. Mayor",
			},
			{
				Id = "Wheel2",
				From = "ShepherdFennel",
				To = "Bess",
				Text = "Bess. The Mayor's lost a giant cheese. You see everything from that teashop. Spill. Fennel",
				Say = "I saw it ROLL past! Downhill! Fast!",
				React = "Gasp",
				Second = "Bess. Second Copy. Still a missing cheese. Still need gossip. Fennel",
			},
			{
				Id = "Wheel3",
				From = "Bess",
				To = "KeeperWick",
				Text = "Wick! A giant cheese rolled past at dawn, heading for the harbour! Did it swim?! Bess",
				Say = "From up here I saw it land on a boat!",
				React = "Gasp",
				Second = "Wick! SECOND COPY! A cheese! Rolling! Harbour! Did you SEE it?! Bess",
			},
			{
				Id = "Wheel4",
				From = "KeeperWick",
				To = "CaptainFlounder",
				Text = "Captain. Is there a giant cheese on your boat? Asking for a Mayor. Wick",
				Say = "That's my new steering wheel! ...Oh. OH.",
				React = "Faint",
				Second = "Captain. Second Copy. Look at your steering wheel. Closely. Wick",
			},
			{
				Id = "Wheel5",
				From = "CaptainFlounder",
				To = "MayorBrie",
				Text = "Mayor. I found your cheese. I've steered with it all week. It's a bit nibbled. Fish to say sorry! Capt.",
				Say = "CASE CLOSED! ...Wait. NIBBLED?!",
				React = "Faint",
				Second = "Mayor. Second Copy. Still sorry. Still nibbled. More fish! Capt.",
				Parcel = "Fish",
			},
		},
	},
	{
		Id = "TeaParty",
		Title = "The Tea Party",
		Unlock = "CrustFeud",
		Letters = {
			{
				Id = "Tea1",
				From = "MadameBrew",
				To = "MayorBrie",
				Text = "Mayor. You're invited to my Tea Party. Dress code: FANCY. Little fingers UP. Madame Brew",
				Say = "Fancy? I'll wear my second-best top hat!",
				React = "Cheer",
				Second = "Mayor. SECOND COPY. Still invited. Still FANCY. Madame Brew",
			},
			{
				Id = "Tea2",
				From = "MayorBrie",
				To = "PostmasterGus",
				Text = "Postmaster. Please send the Tea Party invites by pigeon. All 400 of them. Mayor Brie",
				Say = "400?! One in six pigeons gets lost!",
				React = "Faint",
				Second = "Postmaster. Second Copy. Make that 401 invites. Mayor Brie",
			},
			{
				Id = "Tea3",
				From = "PostmasterGus",
				To = "Bess",
				Text = "Bess, the Party needs teacups. Madame Brew says, and I quote, 'ALL OF THEM'. Gus",
				Say = "All?! Even the one shaped like a duck?",
				React = "Gasp",
				Second = "Bess, Second Copy. Teacups. All. Even the duck. Sorry! Gus",
			},
			{
				Id = "Tea4",
				From = "Bess",
				To = "MadameBrew",
				Text = "Madame! Everyone came! The Mayor's hat fell in the teapot! Here are the cups back! Bess",
				Say = "My teapot wears a top hat now. Divine!",
				React = "HappyCry",
				Second = "Madame! SECOND COPY! The hat is STILL in the teapot! Cups enclosed! Bess",
				Parcel = "Teacups",
			},
		},
	},
	-- Wave 2 (unlock after the first five): each unlocks when its parent's 2nd letter is delivered
	{
		Id = "Ghost",
		Title = "The Haunted Lighthouse",
		Unlock = "BigWheel",
		Wave = 2,
		Letters = {
			{
				Id = "Ghost1",
				From = "KeeperWick",
				To = "Bess",
				Text = "Bess! My lighthouse goes 'OOOooOOO' every night. It's a GHOST. Or a cow. Wick",
				Say = "A GHOST?! Ooh, can I tell people?!",
				React = "Gasp",
				Second = "Bess! SECOND COPY! Still OOOooOOO. Still haunted. Still maybe a cow. Wick",
			},
			{
				Id = "Ghost2",
				From = "Bess",
				To = "MadameBrew",
				Text = "Madame! Keeper Wick has a GHOST! Lend me your biggest teapot to catch it in! Bess",
				Say = "Ghosts don't drink tea. How RUDE.",
				React = "Stomp",
				Second = "Madame! Second Copy! The ghost needs a teapot! A big one! Bess",
			},
			{
				Id = "Ghost3",
				From = "MadameBrew",
				To = "CaptainFlounder",
				Text = "Captain. Ghost catching needs a boat and bravery. You have one of those. Madame Brew",
				Say = "A boat AND bravery! ...Which one have I got?",
				React = "Laugh",
				Second = "Captain. Second Copy. You still have the boat. Bravery pending. Madame Brew",
			},
			{
				Id = "Ghost4",
				From = "CaptainFlounder",
				To = "KeeperWick",
				Text = "Wick. Sat by your lighthouse all night. No ghost. Fell asleep. Woke up. Ghost was back! Capt.",
				Say = "Captain... that ghost was YOUR SNORING!",
				React = "Laugh",
				Second = "Wick. Second Copy. Slept there again. Ghost came back AGAIN. Spooky! Capt.",
			},
		},
	},
	{
		Id = "Mavis",
		Title = "The Sheep Who Wanted to Fly",
		Unlock = "TeaParty",
		Wave = 2,
		Letters = {
			{
				Id = "Mavis1",
				From = "ShepherdFennel",
				To = "Barnaby",
				Text = "Barnaby. My sheep Mavis watches pigeons all day. Now she's on my roof. Flapping. Fennel",
				Say = "A FLYING SHEEP?! Best day of my LIFE!",
				React = "Cheer",
				Second = "Barnaby. SECOND COPY. Mavis is STILL on the roof. Still flapping. Fennel",
			},
			{
				Id = "Mavis2",
				From = "Barnaby",
				To = "FarmerOats",
				Text = "Mr Oats! How do you make a sheep fly? It's for Mavis! She's VERY determined! B",
				Say = "You... don't? Oh no. Oh, it's spreading.",
				React = "Faint",
				Second = "Mr Oats! Second Copy! Flying sheep! How?! Mavis is waiting! B",
			},
			{
				Id = "Mavis3",
				From = "FarmerOats",
				To = "ShepherdFennel",
				Text = "Shepherd. Pigeons fly on seeds, so feed Mavis these. Actually, don't. Actually, do. Oats",
				Say = "She ate them. Now she's on the WINDMILL.",
				React = "Stomp",
				Second = "Shepherd. Second Copy. More seeds. I'm still not sure about this. Oats",
				Parcel = "Seeds",
			},
			{
				Id = "Mavis4",
				From = "ShepherdFennel",
				To = "GrannyPip",
				Text = "Pip. You're sensible. My sheep is on top of a windmill. Advice? Fennel",
				Say = "Get a taller windmill.",
				React = "Deadpan",
				Second = "Pip. Second Copy. Sheep. Windmill. Still. Please. Fennel",
			},
			{
				Id = "Mavis5",
				From = "GrannyPip",
				To = "ShepherdFennel",
				Text = "Fennel. Mavis came down for tea. Lovely manners. She took the stairs. Pip",
				Say = "She took the STAIRS? She's all grown up.",
				React = "HappyCry",
				Second = "Fennel. Second Copy. Mavis is fine. She's on my sofa now. Pip",
			},
		},
	},
	{
		Id = "Election",
		Title = "Vote for Mayor Brie!",
		Unlock = "Ghost",
		Wave = 2,
		Letters = {
			{
				Id = "Vote1",
				From = "MayorBrie",
				To = "BakerCrumble",
				Text = "Crumble. Election day! I'm up against a goat named Gerald. I need votes. And pastries. Mayor",
				Say = "A goat? I'd beat a goat! ...Am I running?",
				React = "Laugh",
				Second = "Crumble. SECOND COPY. The goat is ahead. Send pastries FASTER. Mayor",
			},
			{
				Id = "Vote2",
				From = "BakerCrumble",
				To = "Bess",
				Text = "Bess, spread the word: vote Brie! The goat promises free grass. We can't beat free grass. C",
				Say = "FREE GRASS?! I'm telling the whole town!",
				React = "Gasp",
				Second = "Bess, Second Copy: vote Brie! Ignore the grass! Mostly! C",
			},
			{
				Id = "Vote3",
				From = "Bess",
				To = "PostmasterGus",
				Text = "Gus! Everyone's voting for the goat! Should I worry? Please say no. Bess",
				Say = "Too late! I've started worrying for you!",
				React = "Faint",
				Second = "Gus! SECOND COPY! The goat has a hat now! Should I worry MORE?! Bess",
			},
			{
				Id = "Vote4",
				From = "PostmasterGus",
				To = "MayorBrie",
				Text = "Mayor, the votes are in. You won by one vote. The goat voted for you. Lovely goat. Gus",
				Say = "Gerald! My greatest ally!",
				React = "HappyCry",
				Second = "Mayor, Second Copy. Still won. Gerald sends his regards. And a nibble. Gus",
			},
		},
	},
	{
		Id = "Birthday",
		Title = "The Birthday Surprise",
		Unlock = "Mavis",
		Wave = 2,
		Letters = {
			{
				Id = "Bday1",
				From = "PostmasterGus",
				To = "BakerDough",
				Text = "Dough, it's Granny Pip's birthday. She said 'no fuss'. So, a small cake. Tiny. Gus",
				Say = "Tiny?! I only bake HUGE. Hmph.",
				React = "Stomp",
				Second = "Dough, Second Copy. Small cake. SMALL. You heard me the first time. Gus",
			},
			{
				Id = "Bday2",
				From = "BakerDough",
				To = "Barnaby",
				Text = "Barnaby. Cake's done. It's the size of a cart. Bring friends. Bring a cart. Dough",
				Say = "A CART-SIZED CAKE! I'm bringing EVERYONE!",
				React = "Cheer",
				Second = "Barnaby. Second Copy. The cake got BIGGER while I waited. Hurry. Dough",
			},
			{
				Id = "Bday3",
				From = "Barnaby",
				To = "CaptainFlounder",
				Text = "Captain! Can your boat take a cake to Gran? It's a SURPRISE! Don't tell her! B",
				Say = "I once carried a whale! A cake's EASY!",
				React = "Laugh",
				Second = "Captain! SECOND COPY! Cake! Boat! Gran! Shhh! B",
			},
			{
				Id = "Bday4",
				From = "CaptainFlounder",
				To = "GrannyPip",
				Text = "Pip. Happy birthday! The cake sank. Here's some fish instead. SURPRISE! Capt.",
				Say = "...Best birthday in years.",
				React = "Deadpan",
				Second = "Pip. Second Copy. Still sorry about the cake. More fish! Happy birthday! Capt.",
				Parcel = "Fish",
			},
		},
	},
} :: { Arc }

-- The intro letter is Arcs[1].Letters[1] (Whistle1), handed over by Gus in the basket.
Content.IntroArc = "Whistle"

---------------------------------------------------------------- one-off templates (gdd 7.4)
-- Bodies are written in the SENDER's voice; Reactions are said by the RECIPIENT. Any body x any reaction works.
Content.OneOffs = {
	Bodies = {
		deadpan = {
			"Dear {to}. It rained in {town}. Then it stopped. Riveting. {from}",
			"Dear {to}. I saw {other} trip over a cat. I didn't laugh. Out loud. {from}",
			"Dear {to}. Thanks for the scarf. It's very long. Sixty feet long. {from}",
			"Dear {to}. The clock struck thirteen today. I've decided to allow it. {from}",
			"Dear {to}. I took up skydiving. Joking. I took up napping. {from}",
			"Dear {to}. This pigeon is better than your pigeon. That's all. {from}",
			"Dear {to}. I finally understood a joke from 1962. Ha. {from}",
			"Dear {to}. I bought a kettle. It whistles better than my grandson. {from}",
			"Dear {to}. {other} asked if I was having fun. I said yes. With this face. {from}",
			"Dear {to}. My cat learned to open the fridge. We have an agreement now. {from}",
			"Dear {to}. I watched paint dry. Then it rained. The sequel was better. {from}",
			"Dear {to}. Writing to say nothing happened today. It was wonderful. {from}",
		},
		boaster = {
			"Dear {to}! I arm-wrestled a walrus. I won. Twice. Yours truly, {from}",
			"Dear {to}! Everyone in {town} says I'm the best. I'm everyone. {from}",
			"Dear {to}! I sneezed so hard I invented wind. You're welcome. {from}",
			"Dear {to}! Rate my moustache from 1 to 10. Hint: it's 11. {from}",
			"Dear {to}! I beat {other} at chess. And checkers. And napping. {from}",
			"Dear {to}! I wrote this with my LEFT hand. Show-off? Yes. {from}",
			"Dear {to}! I won the {town} hide-and-seek contest. Nobody's found me yet. {from}",
			"Dear {to}! My muscles have muscles. The small ones are jealous. {from}",
			"Dear {to}! I taught a fish to swim. It already could. I helped anyway. {from}",
			"Dear {to}! I'm so fast I beat my own shadow home. It sulked. {from}",
			"Dear {to}! {other} asked for my autograph. I signed their whole fence. {from}",
			"Dear {to}! I lifted a cheese wheel with one finger! A small finger! {from}",
		},
		worrier = {
			"Dear {to}. Is it normal for clouds to look at you? Asking for me. {from}",
			"Dear {to}. {other} is cross with me. They waved with the WRONG hand. {from}",
			"Dear {to}. Please check your pigeon has all its feathers. Count twice. {from}",
			"Dear {to}. What if the hawks start sending letters? What would they SAY? {from}",
			"Dear {to}. I locked the door, then checked it eleven times. It's fine. Probably. {from}",
			"Dear {to}. If this letter's late, a hawk got it. If it's on time: PHEW. {from}",
			"Dear {to}. My shadow followed me all day. Is that allowed? {from}",
			"Dear {to}. What if turnips are just shy potatoes? I can't stop thinking. {from}",
			"Dear {to}. I sneezed and a bird flew off. I hope it wasn't personal. {from}",
			"Dear {to}. The Giant Scarecrow winked at me. Or it was windy. PLEASE be windy. {from}",
			"Dear {to}. I packed an umbrella, a spare umbrella, and one for the spare. {from}",
			"Dear {to}. Gus says one pigeon in six gets lost. I counted six. Help. {from}",
		},
		excitable = {
			"Dear {to}! I found a stick that looks EXACTLY like a slightly different stick! {from}",
			"Dear {to}! I saw a pigeon carrying TEN crates! TEN! Was it you?! {from}",
			"Dear {to}! Guess what! No, really, guess! ...Okay, I forgot. Bye! {from}",
			"Dear {to}! I'm teaching {other} to juggle! We've only lost three teacups! {from}",
			"Dear {to}! I built a rocket! It's a bucket! But a FAST bucket! {from}",
			"Dear {to}! I ate my own weight in {good}! Well, half! Okay, one! {from}",
			"Dear {to}! I can touch my nose with my tongue! My chin! NEAR my chin! {from}",
			"Dear {to}! I named a cloud Steve! He left! COME BACK, STEVE! {from}",
			"Dear {to}! I ran so fast I lost a shoe! Then the other one! I'm FREE! {from}",
			"Dear {to}! {other} gave me a sticker! It says GOOD JOB! I did a good job! {from}",
			"Dear {to}! I stayed up till NINE! I saw the moon! It saw me back! {from}",
			"Dear {to}! I've got a wobbly tooth! When it falls out I'll be RICH! {from}",
		},
		grumpy = {
			"Dear {to}. Your rooster woke me up. I live in {town}. That's FAR. {from}",
			"Dear {to}. Stop waving at me. I'm not waving back. ...Fine, I waved. {from}",
			"Dear {to}. {other} borrowed my ladder. Now they're up there. Forever. {from}",
			"Dear {to}. Today I smiled by accident. It won't happen again. {from}",
			"Dear {to}. The pigeon was late. I won't say WHICH pigeon. Ahem. {from}",
			"Dear {to}. Who keeps leaving {good} on my doorstep? Thank you. Now STOP. {from}",
			"Dear {to}. Birds sang at my window at dawn. I sang back. Louder. They left. {from}",
			"Dear {to}. I'm writing to complain about the weather. It's too weathery. {from}",
			"Dear {to}. Someone said 'have a nice day'. I'll have whatever day I like. {from}",
			"Dear {to}. {other} hugged me. Without asking. I'm still recovering. {from}",
			"Dear {to}. My kettle is too cheerful. It WHISTLES. Tea is serious. {from}",
			"Dear {to}. I liked your last letter. Don't let it go to your head. {from}",
		},
		gossip = {
			"Dear {to}! Guess who {other} talked to for an hour. A goat! A GOAT! {from}",
			"Dear {to}! Psst. The Giant Scarecrow moved. Just a bit. I SAW it. {from}",
			"Dear {to}! Word is someone in {town} has a pet rock called Kevin. {from}",
			"Dear {to}! Don't tell, but {other} sings to their teapot. Badly. {from}",
			"Dear {to}! Big news! No news! Isn't that news?! Write back! {from}",
			"Dear {to}! They say hawks are scared of the Scarecrow's hat. Pass it on! {from}",
			"Dear {to}! {other} has a SECRET! It's that they don't have one! Suspicious! {from}",
			"Dear {to}! A gull stole the Mayor's chip! The Mayor stole it BACK! Scandal! {from}",
			"Dear {to}! Rumour says the clock tower is a minute fast. Or we're all slow! {from}",
			"Dear {to}! I won't say who ate the last biscuit. It was {other}. Shh! {from}",
			"Dear {to}! Someone in {town} wore socks with sandals! I nearly fainted! {from}",
			"Dear {to}! I heard pigeons can READ! Is this pigeon reading this?! Hi! {from}",
		},
		fussy = {
			"Dear {to}. Your last letter had a crease. A CREASE. Do better. {from}",
			"Dear {to}. Please reply in your neatest writing. In ink. Purple ink. {from}",
			"Dear {to}. I polished every cobblestone in {town}. Some of them twice. {from}",
			"Dear {to}. {other} used the wrong spoon at dinner. I fainted. Twice. {from}",
			"Dear {to}. Kindly ask your pigeon to wipe its feet. It's a pigeon. Still. {from}",
			"Dear {to}. I've sorted my socks A to Z. There are 26. Obviously. {from}",
			"Dear {to}. I ironed my sheets. Then my bed. Then the cat objected. {from}",
			"Dear {to}. Your handwriting has improved. It's merely terrible now. {from}",
			"Dear {to}. {other} served tea in a MUG. A mug! I needed a lie-down. {from}",
			"Dear {to}. I've labelled my labels. The label maker is labelled too. {from}",
			"Dear {to}. A leaf fell in my garden. I've written to the tree. {from}",
			"Dear {to}. Please don't fold this letter. ...Too late? Of course it is. {from}",
		},
	} :: { [string]: { string } },

	-- Parcel letters: the recipient also gets {qty} {good} (gdd 7.2)
	Parcel = {
		deadpan = {
			"Dear {to}. Here are {qty} {good}. Don't make it weird. {from}",
			"Dear {to}. {qty} {good}, as asked. Try not to cry. {from}",
			"Dear {to}. {qty} {good}. Counting them was the highlight of my week. {from}",
			"Dear {to}. Here are {qty} {good}. Thrilling. Try to stay calm. {from}",
		},
		boaster = {
			"Dear {to}! {qty} of the FINEST {good} in history. You're welcome. {from}",
			"Dear {to}! Here are {qty} {good}. Best ever. I checked. {from}",
			"Dear {to}! {qty} {good}! I could've sent a hundred. I'm being modest. {from}",
			"Dear {to}! These {qty} {good} were picked by a champion. Me. {from}",
		},
		worrier = {
			"Dear {to}. Here are {qty} {good}. Count them. Then count them again. {from}",
			"Dear {to}. {qty} {good}. Please say they arrived. Please. {from}",
			"Dear {to}. {qty} {good}, wrapped in a blanket in case they get cold. {from}",
			"Dear {to}. {qty} {good}. If one's missing, it ran off. Not my fault! {from}",
		},
		excitable = {
			"Dear {to}! Here are {qty} {good}! I nearly ate them! NEARLY! {from}",
			"Dear {to}! {qty} {good}! Do a happy dance when they land! {from}",
			"Dear {to}! {qty} {good}! I named every one! Don't eat Gary! {from}",
			"Dear {to}! {qty} {good}! And a hug! It's in the box! Probably! {from}",
		},
		grumpy = {
			"Dear {to}. Here are {qty} {good}. Don't thank me. I mean it. {from}",
			"Dear {to}. {qty} {good}. Take them before I change my mind. {from}",
			"Dear {to}. {qty} {good}. I had too many. NOT because I like you. {from}",
			"Dear {to}. Here's {qty} {good}. Say 'aww' and I'll take them back. {from}",
		},
		gossip = {
			"Dear {to}! Here are {qty} {good}. Don't tell {other} I sent them! {from}",
			"Dear {to}! {qty} {good}! The whole town's talking about them! {from}",
			"Dear {to}! {qty} {good}! All of {town} is jealous! I told them! {from}",
			"Dear {to}! These {qty} {good} have a STORY. I'll tell you later! {from}",
		},
		fussy = {
			"Dear {to}. {qty} {good}, in a ribbon. Untie it PROPERLY. {from}",
			"Dear {to}. Here are {qty} {good}. Count them in pairs, please. {from}",
			"Dear {to}. {qty} {good}, sorted by size. Keep them in order. {from}",
			"Dear {to}. Here are {qty} {good}. Each one polished. Twice. {from}",
		},
	} :: { [string]: { string } },

	-- Said by the recipient after reading (one picked at random). React = Theme.Reactions key.
	Reactions = {
		deadpan = {
			{ Say = "...Lovely.", React = "Deadpan" },
			{ Say = "I'll frame it. In the bin.", React = "Deadpan" },
			{ Say = "Hm. Ha. Hm.", React = "Laugh" },
			{ Say = "Fascinating. Truly. No.", React = "Deadpan" },
			{ Say = "I'm laughing. Inside. Far inside.", React = "Deadpan" },
			{ Say = "Well. That happened.", React = "Deadpan" },
			{ Say = "I've read worse. Once.", React = "Deadpan" },
			{ Say = "Ha. That was my big laugh.", React = "Laugh" },
		},
		boaster = {
			{ Say = "Ha! I'd have written it better!", React = "Laugh" },
			{ Say = "More fan mail! Naturally!", React = "Cheer" },
			{ Say = "I KNEW it! I know everything!", React = "Cheer" },
			{ Say = "Impressive. Almost as good as me.", React = "Laugh" },
			{ Say = "I get ten of these a day! Eleven!", React = "Cheer" },
			{ Say = "Clearly my biggest fan!", React = "Cheer" },
			{ Say = "Not bad! For someone who isn't me!", React = "Laugh" },
			{ Say = "I'll read it to my mirror. It loves me.", React = "Laugh" },
		},
		worrier = {
			{ Say = "Oh no. Oh no no. Oh. Oh, it's fine!", React = "Faint" },
			{ Say = "Is it safe to read? ...Phew.", React = "Gasp" },
			{ Say = "Was that a hawk?! No? Okay.", React = "Gasp" },
			{ Say = "I'll worry about this later. And now.", React = "Faint" },
			{ Say = "Why is it so short?! Is it a CODE?!", React = "Gasp" },
			{ Say = "Good news! I think! Is it?!", React = "Gasp" },
			{ Say = "I'll read it sitting down. Lying down.", React = "Faint" },
			{ Say = "Phew. Wait. What if it's TOO nice?", React = "Faint" },
		},
		excitable = {
			{ Say = "BEST. LETTER. EVER!", React = "Cheer" },
			{ Say = "WOW! Wait, what did it say?!", React = "Cheer" },
			{ Say = "Reading it again! And AGAIN!", React = "Laugh" },
			{ Say = "AAAH! A LETTER! FOR ME!", React = "Cheer" },
			{ Say = "I'm keeping it FOREVER! In my sock!", React = "Cheer" },
			{ Say = "GREATEST DAY EVER! Again!", React = "Cheer" },
			{ Say = "HA! HAHA! Read it again!", React = "Laugh" },
			{ Say = "So happy I could BURST! Not really!", React = "HappyCry" },
		},
		grumpy = {
			{ Say = "Hmph. Fine. Thanks. Go away.", React = "Stomp" },
			{ Say = "A letter? At THIS hour?", React = "Stomp" },
			{ Say = "I'm not smiling. This is my face.", React = "Deadpan" },
			{ Say = "Bah! ...Read it to me again.", React = "Stomp" },
			{ Say = "Nobody tell anyone I liked this.", React = "Deadpan" },
			{ Say = "Too many words. All good ones. Hmph.", React = "Stomp" },
			{ Say = "I'm not crying. It's onions.", React = "HappyCry" },
			{ Say = "Fine. FINE. It's funny. Leave.", React = "Stomp" },
		},
		gossip = {
			{ Say = "Ooh! Wait till everyone hears!", React = "Gasp" },
			{ Say = "No WAY! Who else knows?!", React = "Gasp" },
			{ Say = "Juicy! Tell me more, pigeon!", React = "Laugh" },
			{ Say = "I'm telling the whole harbour!", React = "Cheer" },
			{ Say = "A secret! Mine now! Everyone's soon!", React = "Gasp" },
			{ Say = "Wait till the gulls hear THIS!", React = "Laugh" },
			{ Say = "I KNEW it! I didn't! Now I DO!", React = "Gasp" },
			{ Say = "Pigeon, you're my favourite gossip!", React = "Cheer" },
		},
		fussy = {
			{ Say = "Smudged. But acceptable.", React = "Deadpan" },
			{ Say = "On time? How very proper!", React = "Cheer" },
			{ Say = "The stamp is crooked! I'll cope.", React = "Faint" },
			{ Say = "Lovely. Now wipe your feet.", React = "Stomp" },
			{ Say = "The full stop is wobbly. Shocking.", React = "Faint" },
			{ Say = "Delightful. Almost tidy enough to keep.", React = "Cheer" },
			{ Say = "Lovely! Hold it by the edges, please.", React = "Cheer" },
			{ Say = "Was this written on a bumpy cart?!", React = "Stomp" },
		},
	} :: { [string]: { { Say: string, React: string } } },

	ParcelThanks = "And {qty} {good}! Lovely!", -- shown after the Say line when a parcel is paid
}

-- A STOLEN letter delivered by another bird (React = "Sniff"; gdd 7.3)
Content.Stolen = {
	"...Why does this smell of a DIFFERENT pigeon?",
	"Hmm. You're not my usual pigeon.",
	"Sticky feathers on this envelope. Suspicious.",
	"Did you... nab this? I'll pretend I didn't see.",
}

-- (4B, decision 34) the same joke in each recipient personality's voice; React = "Sniff"
Content.StolenBy = {
	deadpan = "This smells of a different pigeon. I'll allow it.",
	boaster = "A different pigeon?! MY pigeon is far better!",
	worrier = "Not my usual pigeon! Is my pigeon okay?!",
	excitable = "It smells of a NEW pigeon! Hi, new pigeon!",
	grumpy = "...Why does this smell of a DIFFERENT pigeon?",
	gossip = "A different pigeon?! Ooh, who nicked it?!",
	fussy = "This smells of a DIFFERENT pigeon. How common.",
} :: { [string]: string }

-- Second Copy read-aloud tag (shown above Second text)
Content.SecondCopy = {
	Stamp = "SECOND COPY",
	Sub = "(be more CAREFUL)",
	Say = { "Took you long enough!", "Second time lucky, eh?", "Don't lose THIS one!" },
}

---------------------------------------------------------------- hawks and the Snatch (gdd 9-10)
-- the Unstuck toast (UI/Home.unstuckText): "ok" or the server's refusal reason
Content.Unstuck = {
	ok = "Unstuck! Back on a perch",
	hawk = "Not now: a hawk is diving!",
	glint = "Not now: dash away first!",
	cooldown = "Unstuck again in {secs}s",
	intro = "Finish Gus's first letter first!",
}

Content.Hawk = {
	Name = "Hawk",
	Warn = "HAWK!",
	Demo = "Hawks hunt above the clouds!",
}

Content.Snatch = {
	Eye = "Shifty pigeon nearby!",
	Ready = "SNATCH!",
	Glint = "DASH!",
	GlintKeyboard = "SHIFT!",
	GlintPad = "X!",
}

---------------------------------------------------------------- Big Order (gdd 12)
Content.BigOrder = {
	Title = "BIG ORDER!",
	Announce = "{town} needs {need} {good}!", -- <= 40 chars with the longest names
	Events = {
		Crumbsby = "Crumbsby's Bake Sale",
		Millwhistle = "Millwhistle Harvest Fair",
		Gullhaven = "Gullhaven Boat Race",
		Saucerton = "Saucerton's Tea Party",
		Rindleford = "Rindleford Cheese Fest",
	},
	Timer = "{time} left",
	Tally = "{name} {n}",
	TallyYou = "You {n}",
	Progress = "{n}/{need}",
	First = "FIRST DELIVERY! x1.5",
	Delivered = "+{qty} for the order! +{coins}",
	Filled = "FILLED! The party's on!",
	Fizzled = "The party fizzled!",
	FillBonus = "Order filled bonus +{coins}",
	Podium = { "1st! +{coins}", "2nd! +{coins}", "3rd! +{coins}" },
	Winner = "{name} wins the Big Order!",
	Lane = "Snatching allowed near {town}!",
	Next = "Next Big Order in {time}",
}

---------------------------------------------------------------- NPC Postbirds (gdd 11)
Content.Npc = {
	Tag = "Postbird",
	Names = { "Pidge", "Dot", "Biscuit", "Flapjack", "Noodle", "Sprocket", "Pebbles", "Rusty" },
	Hit = { "Oof! My crates!", "Not again!", "Help! Catch those!" },
	Snatched = { "Hey! That was mine!", "Rude!", "I'm telling Gus!" },
}

---------------------------------------------------------------- respawn, home, sea
Content.Misc = {
	Respawn = "Gus fished you out!",
	HomeArrive = "Home sweet nest!",
	RoostPlot = "{name}'s {item}",
	Sploosh = "SPLOOSH!",
	Sniff = "*sniff... sniff*",
	Someone = "Someone", -- a thief whose name we don't know (left the server) -- the pause before a stolen letter's StolenBy line
}

---------------------------------------------------------------- tooltips (stay until dismissed)
Content.Tooltips = {
	Satchel = "How much you can carry. Bigger bag = more coins a trip. Full bags fly slower.",
	Wings = "Faster flight, more stamina for climbing, quicker DASH.",
	Roost = "Your home on Roost Row. Everyone can see it!",
	Rank = "Your Satchel tier is your Post Rank: postage and tips grow with it.",
	Par = "Deliver within the time to earn a tip. Light birds are faster!",
	Parcel = "Bring the goods with the letter: they pay 1.5x the best price!",
	Flash = "A town ran out! It pays x2 for a minute. Follow the gold ring!",
	BigOrder = "Everyone races to deliver one good. Podium pays extra!",
	Fledgling = "You can't be snatched (or snatch) until Satchel II and 10 minutes.",
	Ruffled = "You were just snatched: nobody can snatch you for 45 s.",
	Safe = "Inside the bunting poles: no hawks, no snatching.",
	HighSky = "Above the clouds: wind ribbons are fast, but hawks and snatchers hunt here.",
	Stamina = "Climbing uses stamina. Stop flapping to glide and refill.",
	Home = "Fly home to your roost. Only with an empty bag and tube.",
	OnTheWay = "Your letter and the best buyer are the same way. Do both!",
}

---------------------------------------------------------------- wave 2 (design/wave2.md; 4B rows)
-- Pigeongrams: preset phrases only, kind or silly; no free text, numbers, places, or real-life details.
-- A gram = Greetings[i] .. " " .. Messages[j] .. " " .. SignOffs[k]; {to} = the receiver's display name.
Content.Grams = {
	Greetings = {
		"Coo-ee, {to}!",
		"Dear {to},",
		"Ahoy, {to}!",
		"Psst, {to}!",
		"Hello hello, {to}!",
		"Good day, {to}!",
		"Hey there, {to}!",
		"Hiya, {to}!",
		"Greetings, {to}!",
		"Yoo-hoo, {to}!",
	},
	Messages = {
		"Your crate tower is AMAZING!",
		"Nice flying out there!",
		"That dive was SO cool!",
		"Thanks for the help!",
		"Race you to the next Big Order!",
		"Watch out for hawks!",
		"You're a top postie!",
		"Let's do a delivery together!",
		"Your roost looks fancy!",
		"I like your hat!",
		"Granny Pip says hello. Probably.",
		"I found a really good crust today.",
		"Sorry I snatched your crate!",
		"Nice dodge back there!",
		"This gram contains one (1) wave.",
		"The Scarecrow winked at me again.",
		"Cheese is the best. No arguments.",
		"Here's a present for you!",
		"Have a coo-l day!",
		"Good luck with your next upgrade!",
	},
	SignOffs = {
		"Flap on!",
		"Coo coo!",
		"Your pal,",
		"From a fellow postie!",
		"Happy flying!",
		"See you in the sky!",
		"Keep stacking!",
		"Beak regards,",
		"Wing-wave!",
		"Feathery high five!",
	},
	-- 12 stamps (collectible; the first 4 are free). Look: Theme.Stamps by the same key.
	Stamps = {
		Classic = { Name = "Classic Coo", Free = true },
		Crust = { Name = "Golden Crust", Free = true },
		Wave = { Name = "Sea Breeze", Free = true },
		Teacup = { Name = "Tea Time", Free = true },
		Cheese = { Name = "Big Cheese" },
		Windmill = { Name = "Windy Mill" },
		Lighthouse = { Name = "Lighthouse Beam" },
		Scarecrow = { Name = "Giant Scarecrow" },
		Hawk = { Name = "Hawk Dodger" },
		Ribbon = { Name = "Tailwind" },
		Crown = { Name = "Royal Post" },
		GoldenWing = { Name = "Golden Wing" },
	},
	Ui = {
		Send = "SEND GRAM",
		Post = "POST",
		To = "To",
		Greeting = "Hello",
		Message = "Message",
		SignOff = "Goodbye",
		Stamp = "Stamp",
		Gift = "Gift",
		GiftNone = "No gift",
		GiftCoins = "{coins} coins",
		GiftCrate = "Top crate ({qty} {good})",
		Fee = "Stamp fee: {coins}",
		NoOne = "Nobody can get grams right now",
		Card = "PIGEONGRAM",
		CardFrom = "From {from} to {to}",
		CardGift = "Gift inside!",
		CardPay = "Pays {coins} + tip",
		Tray = "Mail",
		ReadNow = "READ",
		Block = "Block {name}",
		Blocked = "{name} can't send you grams now",
		Setting = "Pigeongrams",
		Everyone = "Everyone",
		Friends = "Friends",
		Off = "Off",
		Album = "Stamp Album",
		AlbumCount = "{n}/{need} stamps",
	},
	Toasts = {
		Posted = "Gram posted! A pigeon will fly it",
		Taken = "{name} is flying your gram!",
		Postbird = "A Postbird took your gram",
		Delivered = "Your gram reached {name}! +{coins}",
		Waiting = "Gram from {from} at your roost!",
		GotGift = "Gift: +{coins} coins!",
		GotCrate = "Gift: {qty} {good}!",
		GotStamp = "New stamp: {item}!",
		Carried = "GRAM DELIVERED! +{coins}",
		ToLoft = "Posted to their home loft",
		Inbox = "You've got mail! {n} grams",
		AlreadyTaken = "Already taken!",
		Limit = "That's enough grams for now!",
		NoCoins = "Not enough coins",
		FanMail = "Fan mail from {from}!",
	},
}

-- Solo fan grams from the townsfolk (wave2.md 1.7): Text is read at your roost; React = Theme.Reactions key.
Content.FanMail = {
	GrannyPip = {
		{ Text = "Dear Postie. You're my favourite pigeon. Don't tell the others. Pip", React = "Deadpan" },
		{ Text = "Postie. I knitted you a scarf. It's in the post. It's very long. Pip", React = "Deadpan" },
	},
	BakerCrumble = {
		{ Text = "Postie! You deliver nearly as well as I bake! NEARLY! Crumble", React = "Cheer" },
		{ Text = "Postie! I named a loaf after you. It's crusty and FAST. Crumble", React = "Laugh" },
	},
	PostmasterGus = {
		{ Text = "Postie, you came back AGAIN! I was only a little bit worried! Gus", React = "HappyCry" },
		{ Text = "Postie, I've polished your roost sign. Twice. Fly safe! Gus", React = "Cheer" },
	},
	Barnaby = {
		{ Text = "POSTIE! You're the coolest bird in the WHOLE SKY! B", React = "Cheer" },
		{ Text = "Postie! I drew you! You've got six wings in it! Sorry! B", React = "Laugh" },
	},
	FarmerOats = {
		{ Text = "Postie. Please wear a scarf up there. Clouds are cold, I've heard. Oats", React = "Faint" },
		{ Text = "Postie. My turnips cheered when you flew over. Quietly. Oats", React = "HappyCry" },
	},
	BakerDough = {
		{ Text = "Postie. You're not bad. That's my highest praise. Dough", React = "Stomp" },
		{ Text = "Postie. Here. Coins. Don't make a fuss. Dough", React = "Deadpan" },
	},
	CaptainFlounder = {
		{ Text = "Postie! You fly almost as fast as I sail! Almost! Capt.", React = "Laugh" },
		{ Text = "Postie! I told the gulls you're my best mate. They're jealous! Capt.", React = "Cheer" },
	},
	KeeperWick = {
		{ Text = "Postie! The whole harbour talks about your tower! I started it! Wick", React = "Gasp" },
		{ Text = "Postie! My lamp blinks twice when you pass. That means HI! Wick", React = "Cheer" },
	},
	Bess = {
		{ Text = "Postie! Everyone in Saucerton says you're the best! I asked them! Bess", React = "Cheer" },
		{ Text = "Postie! I saved you a teacup. It's shaped like a duck! Bess", React = "Laugh" },
	},
	MadameBrew = {
		{ Text = "Postie. Your delivery was punctual. Splendid. Wipe your feet. Madame Brew", React = "Cheer" },
		{ Text = "Postie. You are invited to tea. Dress code: FEATHERS. Madame Brew", React = "Cheer" },
	},
	MayorBrie = {
		{ Text = "Postie. By order of the Mayor, you are VERY good at this. Mayor Brie", React = "Cheer" },
		{ Text = "Postie. I'm giving you a medal. It's a cheese. It's medal-shaped. Mayor", React = "Laugh" },
	},
	ShepherdFennel = {
		{ Text = "Postie. Mavis the sheep wants your autograph. I said fine. Fennel", React = "Stomp" },
		{ Text = "Postie. You fly better than Mavis. Don't tell her. Fennel", React = "Deadpan" },
	},
}

-- Looks (Kit Shop kinds skin, trail, cap, satchelstyle, paint); ids match Theme.Cosmetics / 004 Looks keys
Content.Looks = {
	Kinds = { skin = "Skins", trail = "Trails", cap = "Caps", satchelstyle = "Satchels", paint = "Paint" },
	Rarity = { "Common", "Rare", "Epic", "Legendary" },
	Items = {
		Dove = "Dove", Sparrow = "Sparrow", Seagull = "Seagull", Crow = "Crow", Duck = "Duck", Parrot = "Parrot",
		Owl = "Owl", Flamingo = "Flamingo", Toucan = "Toucan", GoldenPigeon = "Golden Pigeon",
		JetStream = "Jet Stream", Bubbles = "Bubbles", CandyStripe = "Candy Stripe", Lightning = "Lightning",
		Rainbow = "Rainbow", GoldenComet = "Golden Comet",
		PilotCap = "Pilot Cap", PartyHat = "Party Hat", ChefHat = "Chef Hat", CowboyHat = "Cowboy Hat",
		TopHat = "Top Hat", VikingHelmet = "Viking Helmet", RoyalCrown = "Royal Crown", GoldPostmasterCap = "Gold Postmaster Cap",
		Patchwork = "Patchwork", Tartan = "Tartan", MailSack = "Mail Sack", PicnicBasket = "Picnic Basket",
		ExplorerPack = "Explorer Pack", GoldenSatchel = "Golden Satchel",
		SkyBlue = "Sky Blue", Mint = "Mint", Sunny = "Sunny", Lavender = "Lavender", Stripes = "Stripes",
		PolkaDot = "Polka Dot", GoldLeaf = "Gold Leaf",
	},
	JobReward = "Reward from Postmaster's Jobs",
	Equip = "WEAR",
	Wearing = "WEARING",
}

-- Postmaster's Jobs (Kit Milestones; wave2.md 3)
Content.Jobs = {
	Title = "POSTMASTER'S JOBS",
	Claim = "CLAIM",
	Tracks = {
		letters = "Deliver {need} letters",
		units = "Sell {need} goods",
		dodges = "DODGE! {need} hawks",
		arcs = "Finish {need} stories",
		orders = "Deliver to {need} Big Orders",
		full = "Make {need} Full Deliveries",
		grams = "Carry {need} Pigeongrams",
		catches = "Catch {need} falling crates",
	},
	Done = "Job done! +{coins}",
}

-- Daily challenges (Kit Daily; pool of 10, 3 a day, 100 coins each)
Content.Daily = {
	Title = "DAILY JOBS",
	Streak = "Day {n} streak: +{coins}",
	AllDone = "All 3 done! +{coins}",
	Pool = {
		letters = "Deliver 6 letters",
		units = "Sell 80 goods",
		dodges = "DODGE! 3 hawks",
		full = "Make 2 Full Deliveries",
		order = "Deliver to a Big Order",
		catches = "Catch 2 falling crates",
		gram = "Carry a Pigeongram",
		flash = "Sell in a Market Flash",
		high = "Fly 3 trips in the high sky",
		story = "Deliver 2 story letters",
	},
}

Content.Boards = {
	Richest = "RICHEST COURIER",
	Mail = "MOST MAIL",
	Catches = "BEST CATCHES",
	You = "You: #{n}",
}

-- Tier tricks (wave2.md 4): shown on the upgrade card as "NEW: {item}" plus this tooltip
Content.Tricks = {
	New = "NEW: {item}",
	Satchel2 = { Name = "Side Pockets", Tip = "Catch falling crates from a bit further away." },
	Satchel3 = { Name = "Board Peek", Tip = "Open your Post Board from far away. No landing needed!" },
	Satchel4 = { Name = "Tower Net", Tip = "Crates knocked off your tower fall slower. Easier to catch!" },
	Satchel5 = { Name = "Express Stamp", Tip = "Once every 10 min, a letter gets 15 s more for its tip." },
	Satchel6 = { Name = "Grand Delivery", Tip = "Sell 30+ goods at once and the whole town cheers!" },
	Wings2 = { Name = "Flap Burst", Tip = "Double-tap FLAP for a quick hop up. Free every 10 s." },
	Wings3 = { Name = "Ribbon Surf", Tip = "Jumping into a wind ribbon gives you a speed kick!" },
	Wings4 = { Name = "Long Swoop", Tip = "Pull out of a dive and keep your speed for longer." },
	Wings5 = { Name = "Thermal Nose", Tip = "See thermals from far away. They lift you higher!" },
}

return Content
