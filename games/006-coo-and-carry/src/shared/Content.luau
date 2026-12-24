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
	Kinds = { satchel = "Satchel", wings = "Wings", roost = "Roost", skin = "Skins", trail = "Trails" },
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
	Thermal = "SUNFLOWERS = FREE LIFT!",
	Stamina = "CLIMBING USES STAMINA",
	Upgrade = "BUY UPGRADES AT ANY POST OFFICE",
	Fledged = "High sky open! Guard your tower!",
	SnatchEye = "SHIFTY EYE? IT WANTS YOUR CRATE!",
	Snatch = "BEAK BUTTON = SNATCH THEIR TOP CRATE",
	Glint = "WHITE GLINT? DASH TO DODGE!",
	Flash = "MARKET FLASH! FOLLOW THE GOLD!",
	BigOrder = "BIG ORDER! RACE TO THE BEACON!",
	Home = "EMPTY BAG? TAP HOME TO FLY BACK",
	Tube2 = "2 TUBES NOW: CARRY 2 LETTERS!",
	Tube3 = "3 TUBES! YOU'RE A POST LEGEND!",
}

---------------------------------------------------------------- HUD and buttons
Content.Buttons = {
	Flap = "FLAP",
	Dash = "DASH",
	Snatch = "SNATCH",
	Home = "HOME",
	Fill = "FILL",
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
	ArcDone = "Story complete: {title}",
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
}

---------------------------------------------------------------- handwritten arcs (gdd 7.4)
-- Row: Id, From, To (recipient ids), Text (read aloud by the recipient), Say (their reaction line), React,
-- Second (the crosser Second Copy text), Parcel (good id or nil; qty follows gdd 7.2). Each letter's reply is the
-- next row; the last row is the finale. Unlock: Whistle first; its 2nd delivery unlocks CrustFeud and PenPals;
-- PenPals' 2nd unlocks BigWheel; CrustFeud's 2nd unlocks TeaParty.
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
export type Arc = { Id: string, Title: string, Unlock: string?, Letters: { ArcLetter } }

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
		},
		boaster = {
			"Dear {to}! I arm-wrestled a walrus. I won. Twice. Yours truly, {from}",
			"Dear {to}! Everyone in {town} says I'm the best. I'm everyone. {from}",
			"Dear {to}! I sneezed so hard I invented wind. You're welcome. {from}",
			"Dear {to}! Rate my moustache from 1 to 10. Hint: it's 11. {from}",
			"Dear {to}! I beat {other} at chess. And checkers. And napping. {from}",
			"Dear {to}! I wrote this with my LEFT hand. Show-off? Yes. {from}",
		},
		worrier = {
			"Dear {to}. Is it normal for clouds to look at you? Asking for me. {from}",
			"Dear {to}. {other} is cross with me. They waved with the WRONG hand. {from}",
			"Dear {to}. Please check your pigeon has all its feathers. Count twice. {from}",
			"Dear {to}. What if the hawks start sending letters? What would they SAY? {from}",
			"Dear {to}. I locked the door, then checked it eleven times. It's fine. Probably. {from}",
			"Dear {to}. If this letter's late, a hawk got it. If it's on time: PHEW. {from}",
		},
		excitable = {
			"Dear {to}! I found a stick that looks EXACTLY like a slightly different stick! {from}",
			"Dear {to}! I saw a pigeon carrying TEN crates! TEN! Was it you?! {from}",
			"Dear {to}! Guess what! No, really, guess! ...Okay, I forgot. Bye! {from}",
			"Dear {to}! I'm teaching {other} to juggle! We've only lost three teacups! {from}",
			"Dear {to}! I built a rocket! It's a bucket! But a FAST bucket! {from}",
			"Dear {to}! I ate my own weight in {good}! Well, half! Okay, one! {from}",
		},
		grumpy = {
			"Dear {to}. Your rooster woke me up. I live in {town}. That's FAR. {from}",
			"Dear {to}. Stop waving at me. I'm not waving back. ...Fine, I waved. {from}",
			"Dear {to}. {other} borrowed my ladder. Now they're up there. Forever. {from}",
			"Dear {to}. Today I smiled by accident. It won't happen again. {from}",
			"Dear {to}. The pigeon was late. I won't say WHICH pigeon. Ahem. {from}",
			"Dear {to}. Who keeps leaving {good} on my doorstep? Thank you. Now STOP. {from}",
		},
		gossip = {
			"Dear {to}! Guess who {other} talked to for an hour. A goat! A GOAT! {from}",
			"Dear {to}! Psst. The Giant Scarecrow moved. Just a bit. I SAW it. {from}",
			"Dear {to}! Word is someone in {town} has a pet rock called Kevin. {from}",
			"Dear {to}! Don't tell, but {other} sings to their teapot. Badly. {from}",
			"Dear {to}! Big news! No news! Isn't that news?! Write back! {from}",
			"Dear {to}! They say hawks are scared of the Scarecrow's hat. Pass it on! {from}",
		},
		fussy = {
			"Dear {to}. Your last letter had a crease. A CREASE. Do better. {from}",
			"Dear {to}. Please reply in your neatest writing. In ink. Purple ink. {from}",
			"Dear {to}. I polished every cobblestone in {town}. Some of them twice. {from}",
			"Dear {to}. {other} used the wrong spoon at dinner. I fainted. Twice. {from}",
			"Dear {to}. Kindly ask your pigeon to wipe its feet. It's a pigeon. Still. {from}",
			"Dear {to}. I've sorted my socks A to Z. There are 26. Obviously. {from}",
		},
	} :: { [string]: { string } },

	-- Parcel letters: the recipient also gets {qty} {good} (gdd 7.2)
	Parcel = {
		deadpan = {
			"Dear {to}. Here are {qty} {good}. Don't make it weird. {from}",
			"Dear {to}. {qty} {good}, as asked. Try not to cry. {from}",
		},
		boaster = {
			"Dear {to}! {qty} of the FINEST {good} in history. You're welcome. {from}",
			"Dear {to}! Here are {qty} {good}. Best ever. I checked. {from}",
		},
		worrier = {
			"Dear {to}. Here are {qty} {good}. Count them. Then count them again. {from}",
			"Dear {to}. {qty} {good}. Please say they arrived. Please. {from}",
		},
		excitable = {
			"Dear {to}! Here are {qty} {good}! I nearly ate them! NEARLY! {from}",
			"Dear {to}! {qty} {good}! Do a happy dance when they land! {from}",
		},
		grumpy = {
			"Dear {to}. Here are {qty} {good}. Don't thank me. I mean it. {from}",
			"Dear {to}. {qty} {good}. Take them before I change my mind. {from}",
		},
		gossip = {
			"Dear {to}! Here are {qty} {good}. Don't tell {other} I sent them! {from}",
			"Dear {to}! {qty} {good}! The whole town's talking about them! {from}",
		},
		fussy = {
			"Dear {to}. {qty} {good}, in a ribbon. Untie it PROPERLY. {from}",
			"Dear {to}. Here are {qty} {good}. Count them in pairs, please. {from}",
		},
	} :: { [string]: { string } },

	-- Said by the recipient after reading (one picked at random). React = Theme.Reactions key.
	Reactions = {
		deadpan = {
			{ Say = "...Lovely.", React = "Deadpan" },
			{ Say = "I'll frame it. In the bin.", React = "Deadpan" },
			{ Say = "Hm. Ha. Hm.", React = "Laugh" },
			{ Say = "Fascinating. Truly. No.", React = "Deadpan" },
		},
		boaster = {
			{ Say = "Ha! I'd have written it better!", React = "Laugh" },
			{ Say = "More fan mail! Naturally!", React = "Cheer" },
			{ Say = "I KNEW it! I know everything!", React = "Cheer" },
			{ Say = "Impressive. Almost as good as me.", React = "Laugh" },
		},
		worrier = {
			{ Say = "Oh no. Oh no no. Oh. Oh, it's fine!", React = "Faint" },
			{ Say = "Is it safe to read? ...Phew.", React = "Gasp" },
			{ Say = "Was that a hawk?! No? Okay.", React = "Gasp" },
			{ Say = "I'll worry about this later. And now.", React = "Faint" },
		},
		excitable = {
			{ Say = "BEST. LETTER. EVER!", React = "Cheer" },
			{ Say = "WOW! Wait, what did it say?!", React = "Cheer" },
			{ Say = "Reading it again! And AGAIN!", React = "Laugh" },
			{ Say = "AAAH! A LETTER! FOR ME!", React = "Cheer" },
		},
		grumpy = {
			{ Say = "Hmph. Fine. Thanks. Go away.", React = "Stomp" },
			{ Say = "A letter? At THIS hour?", React = "Stomp" },
			{ Say = "I'm not smiling. This is my face.", React = "Deadpan" },
			{ Say = "Bah! ...Read it to me again.", React = "Stomp" },
		},
		gossip = {
			{ Say = "Ooh! Wait till everyone hears!", React = "Gasp" },
			{ Say = "No WAY! Who else knows?!", React = "Gasp" },
			{ Say = "Juicy! Tell me more, pigeon!", React = "Laugh" },
			{ Say = "I'm telling the whole harbour!", React = "Cheer" },
		},
		fussy = {
			{ Say = "Smudged. But acceptable.", React = "Deadpan" },
			{ Say = "On time? How very proper!", React = "Cheer" },
			{ Say = "The stamp is crooked! I'll cope.", React = "Faint" },
			{ Say = "Lovely. Now wipe your feet.", React = "Stomp" },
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

-- Second Copy read-aloud tag (shown above Second text)
Content.SecondCopy = {
	Stamp = "SECOND COPY",
	Sub = "(be more CAREFUL)",
	Say = { "Took you long enough!", "Second time lucky, eh?", "Don't lose THIS one!" },
}

---------------------------------------------------------------- hawks and the Snatch (gdd 9-10)
Content.Hawk = {
	Name = "Hawk",
	Warn = "HAWK!",
	Demo = "Hawks hunt above the clouds!",
}

Content.Snatch = {
	Eye = "Shifty pigeon nearby!",
	Ready = "SNATCH!",
	Glint = "DASH!",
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
	Stamina = "Climbing uses stamina. Glide or ride a sunflower thermal to refill.",
	Home = "Fly home to your roost. Only with an empty bag and tube.",
	OnTheWay = "Your letter and the best buyer are the same way. Do both!",
}

return Content
