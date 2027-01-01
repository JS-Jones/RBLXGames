--!strict
--[[
	Content: every player-facing word in Cake Too Far (game designer). Nothing on screen is written anywhere else.
	Placeholders use string.format and are documented beside each key (%d = a whole number, %s = text).
	Subtitles: Content.Lines[Category] is a list; pick one at random, never the same line twice in a row.
	Lines are Mortimer's. Other characters use Content.Cast[key].Lines where they have that category, and stay
	silent otherwise. Every line is short enough to read at a glance (about 40 characters at most).
]]

local Content = {}

Content.Title = "CAKE TOO FAR"
Content.Tagline = "So close. So, so far."

-- The store page (name and description for store_page.py)
Content.Store = {
	Name = "Cake Too Far",
	Description = "Mortimer the walrus, retired lighthouse keeper, will not get up. The cake is across the room. "
		.. "Grab the long fork, hook the table and drag it in, pull by pull, without dropping a crumb. "
		.. "Ten cosy levels, sneaky second solutions, six chubby characters to unlock, and a walrus "
		.. "who blames everything but himself.",
}

-- Shown only if the player does nothing at all for 15 s on level 1 (a wordless mime plays first).
Content.Intro = {
	"Get the cake to Mortimer.",
	"Grab the fork. Hook the table.",
	"Don't let the cake hit the floor.",
}

Content.Buttons = {
	Play = "Play",
	Continue = "Continue",
	Levels = "Levels",
	Characters = "Characters",
	Daily = "Cake of the Day",
	Back = "Back",
	Reset = "Reset",
	Grab = "Grab",
	Next = "Next level",
	Again = "Once more",
	Equip = "Sit here",
	Equipped = "Seated",
	Close = "Close",
}

Content.Hud = {
	Incoming = "Here it comes!",
	Shimmy = "Hold right to tip the chair. Let go to land.",
	Save = "Saved!",
	Caught = "Caught %d of %d!",
	Splash = "%d of %d in the bath!",
	Log = "Log %d", -- %d = tries on this level (a joke tally, never a penalty)
	Pulls = "Pulls %d", -- %d = pulls so far this try
	Par = "Par %d", -- %d = the level's par pulls
	LevelTag = "%d. %s", -- %d = level number, %s = level name
	Speaker = "%s:", -- %s = speaker name in capitals, before a subtitle
}

-- Level names and their luggage-tag line (<= 40 chars). Par = pulls for the Steady Hand medal (mirrors gdd.md).
Content.Levels = {
	{ Name = "Tuesday Tea", Tag = "A cake. A table. A fork.", Par = 5 },
	{ Name = "Ring Ring", Tag = "Somebody get that. Sitting down.", Par = 3 },
	{ Name = "The Good China", Tag = "Mind the teacups.", Par = 5 },
	{ Name = "Whistle Stop", Tag = "Make it stop.", Par = 1 },
	{ Name = "Biscuit", Tag = "Let sleeping cats lie.", Par = 4 },
	{ Name = "Knock Knock", Tag = "It's open! It isn't.", Par = 1 },
	{ Name = "The Birthday Express", Tag = "All aboard. Mind the gap.", Par = 2 },
	{ Name = "Catch!", Tag = "Incoming. Sort of.", Par = 4 },
	{ Name = "On Castors", Tag = "This table wants to travel.", Par = 3 },
	{ Name = "The Open Window", Tag = "Hold on to your table.", Par = 4 },
	{ Name = "Shut It", Tag = "Read a book. At the window.", Par = 3 },
	{ Name = "Hanging Basket", Tag = "It swings both ways.", Par = 2 },
	{ Name = "Bath Time", Tag = "Fruit goes in. Feet follow.", Par = 4 },
	{ Name = "Tall Order", Tag = "A cake stand made of nerves.", Par = 4 },
	{ Name = "Sunday Best", Tag = "Everything wobbles. Or rolls.", Par = 4 },
	{ Name = "Many Happy Returns", Tag = "Everyone came. Even the weather.", Par = 5 },
}

-- The story, one entry per level (design/story.md): Time and Place head the card, Intro opens the scene, Hook closes
-- it (Caller = whose voice it is). Keep every line under 90 characters.
Content.Story = {
	{ Time = "8 o'clock", Place = "Mortimer's cottage", Intro = "It's Mortimer's birthday. He has decided not to get up. At all.",
		Hook = "", Flow = true }, -- the camera carries straight on to the telephone
	{ Time = "5 past 8", Place = "Mortimer's cottage", Intro = "The telephone. All the way over there. He is NOT getting up.",
		Hook = "Happy birthday, dear! I baked. But I'm sitting down, and I can't possibly get up.", Caller = "Prudence" },
	{ Time = "Half past 8", Place = "Prudence's parlour", Intro = "Prudence can't send a cake she hasn't tasted. Mind her good china!",
		Hook = "Adequate. He may have some. Oh, for heaven's sake, the kettle!", Caller = "Prudence" },
	{ Time = "20 to 9", Place = "Prudence's parlour", Intro = "WHEEEE! The kettle won't stop. Poke its switch with the fork. Mind the cups.",
		Hook = "Peace. Now, who put the cat there?", Caller = "Prudence" },
	{ Time = "9 o'clock", Place = "Prudence's parlour", Intro = "One more slice, to be certain. Biscuit is asleep in the way. Poke him kindly.",
		Hook = "Pip! Take the rest to Mortimer's. By rail, if you must.", Caller = "Prudence" },
	{ Time = "Half past 9", Place = "Mortimer's cottage", Intro = "Somebody's knocking. Hook the big brass ring with the fork, and pull it down.",
		Hook = "It's Pip! He takes one look at that face and stays by the door." },
	{ Time = "10 o'clock", Place = "Mortimer's cottage", Intro = "Special delivery! Pip has sent the cake on his train. It isn't stopping.",
		Hook = "More post! Pip is at the door, and he's winding up to throw." },
	{ Time = "11 o'clock", Place = "Mortimer's cottage", Intro = "Pip won't come any closer. Catch three parcels before they hit the floor!",
		Hook = "To help, Pip has put wheels on the table. Nobody asked him to." },
	{ Time = "Noon", Place = "Mortimer's cottage", Intro = "Lunch is cake. The table has wheels now. It has opinions, too.",
		Hook = "Pip left in a hurry. He also left the window open." },
	{ Time = "2 o'clock", Place = "Mortimer's cottage", Intro = "A draught! Watch the curtains, and hold on to your table.",
		Hook = "Brrr. That window has to shut, and he is not getting up." },
	{ Time = "3 o'clock", Place = "Mortimer's cottage", Intro = "Grab a book, swing your arm and let go. Hit the window hard enough to shut it!",
		Hook = "Oh, hello. It's Yuzu. Is it raining at yours? Mine's raining inside.", Caller = "Yuzu" },
	{ Time = "4 o'clock", Place = "Yuzu's den", Intro = "Yuzu hung her cake out of the drips. Give it a push, and take it as it swings in.",
		Hook = "Mmm. Nice. Now for a warm footbath.", Caller = "Yuzu" },
	{ Time = "5 o'clock", Place = "Yuzu's den", Intro = "A proper footbath needs three fruits in it. Toss them in. No hurry.",
		Hook = "Ahh. Oh. I think the party's tonight.", Caller = "Yuzu" },
	{ Time = "6 o'clock", Place = "Mortimer's cottage", Intro = "A cake on a glass stand on a table. What could go wrong? Gently.",
		Hook = "Bartleby has arrived. He crowned himself on the way in." },
	{ Time = "7 o'clock", Place = "Mortimer's cottage", Intro = "Best cups, tall stand, and the table with wheels. Everyone's watching.",
		Hook = "That was Dolores upstairs, warming up. She's coming down to sing." },
	{ Time = "8 o'clock", Place = "Mortimer's cottage", Intro = "One last slice. Everything at once. Happy birthday, Mortimer.",
		Hook = "He never got up. Not once. Best birthday yet." },
}

Content.LevelSelect = {
	Title = "A Week of Cake",
	Locked = "Serve level %d first", -- %d = the level before
	Stamps = "Sneaky stamps %d/%d", -- %d = found, %d = total
	Medals = "Medals %d/%d", -- %d = earned, %d = total
}

Content.Medals = {
	Served = { Name = "Served", Hint = "Get the cake to Mortimer." },
	Tidy = { Name = "Tidy", Hint = "Win with nothing smashed or tipped." },
	Steady = { Name = "Steady Hand", Hint = "Win in %d pulls or fewer." }, -- %d = par
	Sneaky = { Name = "Sneaky", Hint = "There's another way." },
}

Content.Results = {
	Win = "Served!",
	MedalNew = "New medal: %s", -- %s = medal name
	StampNew = "Sneaky stamp!",
	BestPulls = "Best: %d pulls", -- %d = best pull count on this level
	AllDone = "Every cake in the week. Served.",
}

Content.Toasts = {
	Unlocked = "%s wants a turn!", -- %s = character name
	CapFound = "A bottle cap. How regal.",
	StreakDay = "Cake of the Day: day %d", -- %d = streak length
}

Content.Characters = {
	Title = "Who's hungry?",
	Locked = "Locked",
	Progress = "%d / %d", -- %d = current count, %d = needed
}

-- The cast: names, the unlock text (<= 40 chars) and the few lines each newcomer says.
Content.Cast = {
	Mortimer = {
		Name = "Mortimer",
		Who = "Retired lighthouse keeper. Won't get up.",
		Unlock = "Here from the start.",
	},
	Prudence = {
		Name = "Prudence",
		Who = "Hedgehog. Has standards. Many of them.",
		Unlock = "Answer the telephone.",
		Pitch = 1.3, -- her gibberish sits this much higher than Mortimer's
		Lines = {
			Win = { "Adequate. Barely.", "A lady always gets her slice.", "I shall allow it.", "Finally. Some standards." },
			Floor = { "Well, I never.", "How thoroughly ordinary.", "I saw that. We all saw that.", "Somebody will be hearing from me." },
			Idle = { "I do hope someone's timing this.", "I have been waiting very politely.", "In my day, cake came to you.", "My tea is getting ideas." },
			FirstGrab = { "Sleeves up. Gently.", "One does not snatch." },
			Hooked = { "There. Technique.", "Elbow in. Chin up." },
			LongDrag = { "Mind the floorboards.", "Steady. We are not animals." },
			NearMiss = { "Do not test me, cake.", "My glasses saw everything." },
			Smash = { "That was the good set.", "I shall need a dustpan. And a word." },
			Tipped = { "Tables have legs. Use them.", "Most irregular." },
			Fling = { "I did not approve that.", "Airborne. How vulgar." },
			ResetSpam = { "Do make up your mind, dear." },
		},
	},
	Pip = {
		Name = "Pip",
		Who = "Penguin chick. Stamps when impatient.",
		Unlock = "Take in Pip's delivery.",
		Lines = {
			Win = { "MINE! Mine mine mine.", "Best day ever. Again." },
			Floor = { "Nooo! Again! Again!", "The floor's cheating." },
			Idle = { "Is it cake time yet? Is it now?" },
		},
	},
	Yuzu = {
		Name = "Yuzu",
		Who = "Capybara. Has never once hurried.",
		Unlock = "Shut the window.",
		Pitch = 0.9,
		Lines = {
			Win = { "Oh. Nice.", "Cake arrives. As it does.", "That was a good wait." },
			Floor = { "Oh well.", "The floor looks happy.", "It had somewhere to be." },
			Idle = { "No rush. Ever.", "The drips have a nice rhythm.", "I might nap. I might have napped." },
			FirstGrab = { "Hello, you.", "There we are." },
			Hooked = { "Gently does it.", "Like a leaf on a pond." },
			LongDrag = { "We'll get there.", "The long way is also a way." },
			NearMiss = { "Nearly is nice too.", "Almost. Lovely." },
			Smash = { "Now it's many cups.", "That's a new sound." },
			Tipped = { "The table's resting.", "Same." },
			Fling = { "It wanted to fly.", "Bye for now." },
			ResetSpam = { "Again? All right. Again." },
		},
	},
	Bartleby = {
		Name = "Bartleby",
		Who = "Toad. Crowned himself. Nobody objected.",
		Unlock = "Serve the tall cake.",
		Pitch = 0.82,
		Lines = {
			Win = { "The crown is pleased.", "As is my royal due.", "Let the bells ring. Quietly." },
			Floor = { "Treason, by furniture.", "Strike that from the record.", "The floor shall be exiled." },
			Idle = { "The king awaits his pudding.", "One does not fetch. One is fetched for.", "My crown itches. Nobody may know." },
			FirstGrab = { "We take what is ours.", "The royal hand. Behold it." },
			Hooked = { "Come, subject.", "The table kneels." },
			LongDrag = { "Onward, loyal furniture.", "A slow parade. Fitting." },
			NearMiss = { "We meant to do that.", "So near the throne." },
			Smash = { "Send the bill to nobody.", "That cup was a rebel." },
			Tipped = { "The table bows. Too low.", "An uprising!" },
			Fling = { "The cake has fled the court.", "After it! Anyone!" },
			ResetSpam = { "We decree: again. And again." },
		},
	},
	Dolores = {
		Name = "Dolores",
		Who = "Hippo. Every moment is a finale.",
		Unlock = "Serve it in the best cups.",
		Pitch = 1.12,
		Lines = {
			Win = { "Bravo! Encore! For me!", "And the crowd goes wild.", "Flowers, please. Any flowers." },
			Floor = { "A tragedy in one act.", "Curtain. Close the curtain.", "I shall weep in a high C." },
			Idle = { "I'm waiting for my cue, darling.", "The silence adores me.", "Mi mi mi. Ahem. Mi." },
			FirstGrab = { "And... scene!", "Places, everyone." },
			Hooked = { "The duet begins.", "Oh, it follows me. They all do." },
			LongDrag = { "A slow second act.", "Build. Build. Build!" },
			NearMiss = { "The audience gasped.", "Suspense! Delicious." },
			Smash = { "Percussion! At last.", "I broke a glass once. With a note." },
			Tipped = { "The set is collapsing!", "Such drama. Such furniture." },
			Fling = { "It flies! It soars!", "Exit, stage left." },
			ResetSpam = { "From the top, darlings." },
		},
	},
}

Content.Board = {
	Title = "Fewest Pulls",
	Sub = "All the scenes, best pulls added up",
	Row = "%d. %s  %d", -- %d = rank, %s = display name, %d = total pulls
	Empty = "Serve every scene to sign the board.",
	You = "You: %d pulls", -- %d = the player's total
}

Content.Daily = {
	Title = "Cake of the Day",
	Tag = "Today: %s, with extras", -- %s = level name
	Done = "Today's cake: served.",
	Locked = "Serve level 1 first",
}

Content.Errors = {
	SaveFailed = "The log got wet. Trying again.",
}

-- Mortimer's subtitles. Dry, proud, deadpan; blames anything but himself; never mean to the player.
Content.Lines = {
	-- the chair shimmy: tipped over, upright again, nearly over, bumped into something, made it
	Fell = { "This is fine. I'm still sitting.", "I meant to lie down.", "The floor has always been here for me.", "Technically, I did not get up." },
	Upright = { "Nobody saw that.", "And we're back.", "I did not stand. Write that down." },
	Saved = { "Whoa. Whoa. Whoa.", "Entirely under control.", "I felt that in my tusks." },
	Bonk = { "Something's in the way. Typical.", "Higher, then. Ugh.", "Who leaves a floor lying around?" },
	Arrived = { "Sat the whole way.", "And that's how it's done. Sitting." },
	-- Catch!: a parcel caught, a parcel dropped
	Caught = { "Got it. Obviously.", "Reflexes of a younger walrus.", "Mine. Next." },
	Dropped = { "I was letting that one go.", "Throw it TO me.", "The floor signed for it." },
	-- Shut It: a book that hit too softly
	SoftHit = { "Knocking isn't shutting.", "Put your flipper into it.", "A harder book, perhaps." },
	-- the telephone stopped before he got to it
	Missed = {
		"Missed it. They'll ring again. They always do.",
		"It stopped. Peace at last. Oh.",
		"Whoever that was, they gave up. Sensible.",
	},
	-- nothing happens for a while
	Idle = {
		"The cake isn't coming to me. Rude.",
		"Forty years of waiting. I can wait.",
		"I'm resting my arm. Tactically.",
		"That table is further than it was.",
		"Somebody keeps moving this room.",
		"Any time now. Any time at all.",
		"Rougher seas than this rug, I've seen.",
		"I kept a light lit for forty years.",
	},
	-- the first grab of a session (anything)
	FirstGrab = {
		"A firm grip. As always.",
		"Got it. Never in question.",
		"Keeper's hands. Steady as rock.",
		"This is mine now.",
		"I'll take that, thank you.",
		"Now we're getting somewhere.",
		"Held fast, like a rope in a gale.",
		"Textbook. Someone write it down.",
	},
	-- the cake came within a stud of the mouth, then got away
	NearMiss = {
		"I brushed it. That counts.",
		"The cake flinched first.",
		"It leaned away. I saw it.",
		"Close enough to smell the icing.",
		"The table did that on purpose.",
		"Almost. Tell nobody.",
		"The tip of a flipper. Nearly.",
		"The air in here is too thick.",
	},
	-- a hard yank throws the cake
	Fling = {
		"It wanted to see the world.",
		"I have seen gulls fly worse.",
		"Man overboard.",
		"The cake resigned.",
		"Too much enthusiasm. From the table.",
		"A fine arc. Wrong direction.",
		"Steady hands, they used to call me.",
		"That was the wind.",
	},
	-- something breaks
	Smash = {
		"That cup was already cracked.",
		"Never liked that one.",
		"The floor came up too fast.",
		"Gravity. Very unprofessional.",
		"A gift. From nobody I liked.",
		"Someone will sweep that. Later.",
		"It wanted to be a puzzle.",
		"Crash. Moving on.",
	},
	-- the table (or trolley, or stand) falls over
	Tipped = {
		"The table panicked.",
		"Built it myself. Bad wood.",
		"That leg was always short.",
		"Tables aren't meant to lie down.",
		"The table has had enough, it seems.",
		"It capsized. Tables do that.",
		"I'll right it. Someday.",
		"All hands. Well. One hand.",
	},
	-- the cake touches the floor or the rug
	Floor = {
		"That one's for the mice.",
		"The floor wins this round.",
		"We'll call that a sample.",
		"It was a fine cake, once.",
		"I'll have the next one.",
		"The rug is having dessert.",
		"Cake overboard.",
		"Lost at sea. Rest well, sponge.",
	},
	-- the fork catches a rail, lip or handle
	Hooked = {
		"Hooked. Like a mackerel.",
		"Caught. Haul away.",
		"Got the rail. Steady now.",
		"She's on the line.",
		"Fast to the table. Pull.",
		"There we are. Gently, gently.",
		"Secured. Reel her in.",
		"That's proper seamanship, that.",
	},
	-- the fourth pull or more in one try without a drop
	LongDrag = {
		"Heave. And heave.",
		"Forty years of rope work, this.",
		"Nearly in harbour.",
		"Slow seas, steady hands.",
		"Come along, furniture.",
		"My arm's fine. Don't ask.",
		"The table's enjoying the trip.",
		"Pull. Breathe. Pull.",
	},
	-- the cake reaches the mouth
	Win = {
		"As planned. Entirely.",
		"Worth every crumb.",
		"The keeper is fed.",
		"Lemon sponge. Probably.",
		"Never in doubt.",
		"Lighthouse standards. Met.",
		"That goes in the log.",
		"Delicious. And earned.",
	},
	-- three resets within a second of each other
	ResetSpam = {
		"Again? Already?",
		"The room is getting dizzy.",
		"Let's pretend that one didn't start.",
		"Fresh table. Fresh hope.",
		"Steady. The cake can wait.",
		"Patience is a keeper's trade.",
		"Someone keeps shuffling the furniture.",
		"Slowly. We're not a storm.",
	},
	-- first reset of a session after a day or more away
	Returning = {
		"Back again. The cake missed you.",
		"Ah. You. Good. I'm peckish.",
		"I kept the lamp on for you.",
		"Same chair. Same cake. New luck.",
		"You were away. I didn't move.",
		"Welcome aboard. Again.",
		"The log noted your absence.",
		"Fresh cake. Fresh tea. Let's go.",
	},
}

-- One-off lines for new objects (said the first time it happens in a try).
Content.Moments = {
	CatPoked = "Biscuit. Shift. Please.",
	CatRolled = "Thank you, Biscuit.",
	StandRings = "Hear that? That's the stand worrying.",
	TrolleyRuns = "Brakes! Who sold me this?",
	TrainStops = "End of the line. Good.",
	BasketBop = "The basket started it.",
	Gust = "Shut that window. Someone.",
	Catch = "Caught it. Obviously.",
	FirstTry = "Right. Fork. Table. Cake.",
}

return Content
