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
	Description = "It's Mortimer's birthday, and he has decided not to get up. At all. Hook the cake with a very long fork, waddle his chair "
		.. "to the telephone, fish for the curtains, steer the cat with a laser dot, and ride a leaf blower across the cottage. "
		.. "Fifteen absurd ways to do a chore without standing, one cosy day, six chubby friends. "
		.. "Everyone stays in their seat. Nobody will say why.",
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
	Next = "Next",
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
	Splash = "%d of %d in the basket!",
	Toys = "%d in!",
	Cups = "%d of %d cups",
	Friend = "%s!", -- a friend he passes
	Log = "Try %d", -- %d = tries on this level (a joke tally, never a penalty)
	Pulls = "%d huffs", -- %d = effort so far this try (one huff a pull, cast, throw, hop or puff)
	Par = "Par %d", -- %d = the level's par huffs
	Result = "%d of 3 cushions. %d huffs.", -- at the end of a scene
	LevelTag = "%d. %s", -- %d = level number, %s = level name
	Speaker = "%s:", -- %s = speaker name in capitals, before a subtitle
}

-- Level names, their luggage-tag line (<= 40 chars), par in huffs (Sim/Levels has the same), and How: one short line the
-- first time a scene is played.
Content.Levels = {
	{ Name = "Cake Too Far", Tag = "A cake. A table. A fork.", Par = 5 },
	{ Name = "Ring Ring Ring", Tag = "Somebody get that. Sitting down.", Par = 24 },
	{ Name = "Let the Light In", Tag = "Curtains. Fishing tackle. Obviously.", Par = 8, How = "Pull back and let go to cast. Then hold to reel, and ease off when it goes red." },
	{ Name = "Laundry Basketball", Tag = "Four socks. He counted.", Par = 6, How = "Grab a sock, swing, and let go." },
	{ Name = "Biscuit Tidies Up", Tag = "The cat does the work.", Par = 8, How = "Move the red dot. Hold it up high and he leaps." },
	{ Name = "Special Delivery", Tag = "Incoming. Sort of.", Par = 5, How = "Catch them before they land." },
	{ Name = "Full Blast", Tag = "Blow left. Go right. Hope.", Par = 7, How = "Hold to blow. He rolls the other way. Stop on the chalk." },
	{ Name = "Up the Bunting", Tag = "Three loops. Three hooks.", Par = 4, How = "Take the fork. Carry each loop up gently." },
	{ Name = "The Washing Line", Tag = "Lunch swings both ways.", Par = 10, How = "Cast at the basket. Ease off when the wind blows." },
	{ Name = "Tea Train", Tag = "Mind the gap. And the cups.", Par = 6, How = "Slide the tray under the cups. Gently!" },
	{ Name = "Yuzu's Nap", Tag = "Shh.", Par = 8, How = "Short puffs. Blow her to the cushion, and don't wake her." },
	{ Name = "Down Comes Dolores's Present", Tag = "Let go on the high notes.", Par = 6, How = "Hold the present to steady it. Let go when she breathes in!" },
	{ Name = "Bartleby's Crown", Tag = "The cat does the work. Again.", Par = 9, How = "Move the red dot. He can't leap under the sofa." },
	{ Name = "Lights Down", Tag = "Pop. Click. Dark.", Par = 6, How = "Pull back the bottle and let go." },
	{ Name = "Many Happy Returns", Tag = "Don't blow them out yet.", Par = 20, How = "Small steps. Too high, and a candle goes out." },
}

-- The story, one entry per scene (design/story.md): Time and Place head the card, Intro opens the scene, Hook closes it, said
-- by Caller if there is one (Visit: the camera goes to see them). Keep every line under 100 characters.
Content.Story = {
	{ Time = "8 o'clock", Place = "Mortimer's cottage", Intro = "It's Mortimer's birthday. He has decided not to get up. At all.",
		Hook = "" },
	{ Time = "5 past 8", Place = "Mortimer's cottage", Intro = "The telephone. All the way over there. He is NOT getting up.",
		Hook = "Happy birthday, dear! Party at seven, like always. And do open your curtains.", Caller = "Prudence", Visit = true },
	{ Time = "Half past 8", Place = "Mortimer's cottage", Intro = "He's back where he started. He did not stand. Don't ask. Now: the curtains.",
		Hook = "Ah. Daylight. It shows the socks." },
	{ Time = "9 o'clock", Place = "Mortimer's cottage", Intro = "Four socks on the stool, one basket over there. The tiny one isn't his.",
		Hook = "Biscuit was asleep in that basket. He isn't now." },
	{ Time = "10 o'clock", Place = "Mortimer's cottage", Intro = "Tidying up is a young cat's game. Point, and let him do the running.",
		Hook = "Somebody's at the window. Somebody small, with a good throwing arm." },
	{ Time = "11 o'clock", Place = "Mortimer's cottage", Intro = "Pip won't come in. Pip has parcels. Catch four of them!",
		Hook = "I put WHEELS on your chair! You're welcome! There's a blower too!", Caller = "Pip", Visit = true },
	{ Time = "Noon", Place = "Mortimer's cottage", Intro = "The chair has wheels now, and he has a leaf blower. Stop on the chalk marks.",
		Hook = "Perfect parking. Now, who's going to put up the bunting?" },
	{ Time = "1 o'clock", Place = "Mortimer's cottage", Intro = "He is. From here. Lift each loop onto its hook with the fork.",
		Hook = "HAPPY BIRTHDAY. And one flag left over. Odd." },
	{ Time = "2 o'clock", Place = "Mortimer's cottage", Intro = "Prudence is sending lunch along the washing line. She never stops it in time.",
		Hook = "Six sandwiches. For all of you. For... well. Eat up, dear.", Caller = "Prudence", Visit = true },
	{ Time = "3 o'clock", Place = "Mortimer's cottage", Intro = "Pip's tea train does not stop either. Catch the cups on the tray, and keep them there.",
		Hook = "Mm. Is it party time? I'm on my way. Any minute. Zzz.", Caller = "Yuzu", Visit = true },
	{ Time = "4 o'clock", Place = "Mortimer's cottage", Intro = "Yuzu came. Yuzu fell asleep in the middle of the floor. Blow her over to the cushion. Softly.",
		Hook = "Darling! I have a gift! I'm not coming down, so IT is! Mi mi mi!", Caller = "Dolores", Visit = true },
	{ Time = "5 o'clock", Place = "Mortimer's cottage", Intro = "Dolores lowers the present and sings. Steady it, but let go before the high notes.",
		Hook = "My crown has rolled under your sofa. One does not bend. One has people for that.", Caller = "Bartleby", Visit = true },
	{ Time = "6 o'clock", Place = "Mortimer's cottage", Intro = "Bartleby's crown is under there, and his pouffe is in the way. Biscuit! Fetch. Sort of.",
		Hook = "Everyone's here. Somebody get the lights." },
	{ Time = "Quarter to 7", Place = "Mortimer's cottage", Intro = "The switches are all the way over there. Corks fly. Dominoes fall.",
		Hook = "Shh. Here it comes." },
	{ Time = "7 o'clock", Place = "Mortimer's cottage", Intro = "Carry the cake to the end of the table, past everyone. Small steps, or the candles go out.",
		Hook = "Same time tomorrow.", Caller = "Mortimer" },
}

Content.Visits = { Prudence = "Prudence's parlour", Pip = "Pip's shed", Yuzu = "Yuzu's den", Dolores = "Upstairs", Bartleby = "A throne, by a pond" }

Content.LevelSelect = {
	Title = "One Lazy Day",
	Locked = "Finish scene %d first", -- %d = the level before
	Stamps = "Sneaky stamps %d/%d", -- %d = found, %d = total
	Medals = "Medals %d/%d", -- %d = earned, %d = total
}

-- Three cushions a scene (Served, Tidy, Steady), and the secret stamp (Sneaky).
Content.Medals = {
	Served = { Name = "Done", Hint = "Finish without getting up." },
	Tidy = { Name = "Neat", Hint = "Nothing broken, spilled or fallen over." },
	Steady = { Name = "Lazy", Hint = "%d huffs or fewer." }, -- %d = par
	Sneaky = { Name = "True Lazy", Hint = "There's a lazier way." },
}

Content.Results = {
	Win = "Done. Sitting.",
	MedalNew = "New medal: %s", -- %s = medal name
	StampNew = "True Lazy!",
	BestPulls = "Best: %d huffs", -- %d = least effort on this scene
	AllDone = "The whole day. Sitting.",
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
		Unlock = "Catch the parcels.",
		Lines = {
			Win = { "MINE! Mine mine mine.", "Best day ever. Again." },
			Floor = { "Nooo! Again! Again!", "The floor's cheating." },
			Idle = { "Is it cake time yet? Is it now?" },
		},
	},
	Yuzu = {
		Name = "Yuzu",
		Who = "Capybara. Has never once hurried.",
		Unlock = "Let her nap.",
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
		Unlock = "Find the crown.",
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
		Unlock = "Take the present.",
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
	Title = "Least Effort",
	Sub = "The whole day, fewest huffs",
	Row = "%d. %s  %d", -- %d = rank, %s = display name, %d = total pulls
	Empty = "Finish the whole day to sign the board.",
	You = "You: %d huffs", -- %d = the player's total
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
	-- the acts (Sim/Acts)
	Cast = { "Keeper's wrist, that.", "Forty years of fishing. Two fish.", "And away she goes." },
	Missed2 = { "It moved.", "I was testing the floor.", "That was a practice one.", "The wind. Indoors." },
	Decoy = { "I have caught a lamp.", "Not that. The other thing.", "Well, now that's swinging." },
	Snap = { "They don't make string like they used to.", "Too much enthusiasm. From the string.", "It let go first." },
	Reeled = { "Landed.", "There. Nobody stood.", "That's how you open things." },
	Light = { "Bright. Too bright. Fine." },
	CatNap = { "Biscuit. Biscuit? He's off duty.", "Union rules, I expect.", "I know how he feels." },
	CatStare = { "He always stops at that one.", "Leave it, Biscuit." },
	CatStuck = { "One at a time, lad.", "He's jammed. He's blaming the book." },
	CatBonk = { "Mind your head. Too late.", "There's a sofa there. There always was." },
	ToyIn = { "Good lad.", "Tidy. I did that.", "We make a fine team. He runs." },
	TinySock = { "Not mine. Never was mine.", "That one always comes back.", "Leave it. It likes it there." },
	Puff = { "Full steam!", "Wheee. I mean: hm.", "This is hardly any effort at all." },
	Bump = { "That wall is new.", "Docked.", "I meant to stop there." },
	Parked = { "Textbook mooring.", "Parked. Sitting. As ever." },
	LoopDrop = { "Slippery stuff, string.", "Slower. It's a party, not a race." },
	Hung = { "Up she goes.", "Very festive. Hm." },
	Gust = { "Hold her there. Let it blow.", "Every door in the house is open." },
	Spill = { "That cup had it coming.", "The floor was thirsty.", "We have other cups." },
	Cup = { "Got it. Warm.", "Steady as she goes." },
	OldCup = { "Nobody fills that one. Leave it be." },
	Woke = { "Shh. Shhhh. Back to sleep.", "Nobody saw that. Nobody's awake." },
	Tucked = { "Out like a lamp." },
	Breath = { "She's breathing in. Brace." },
	Yanked = { "She has the lungs of a foghorn.", "My arm is now longer. It isn't." },
	Singed = { "That's toasted. Gifts like that.", "Less fire, Dolores!" },
	Present = { "For me? She shouldn't have. She really shouldn't." },
	Pop = { "Bang. Delicious.", "Mind your eyes." },
	Topple = { "Wait for it." },
	Dark = { "One down.", "Cosy.", "I can't see a thing. Lovely." },
	CandleOut = { "Mind the flames!", "One fewer birthday. Good.", "Smaller steps. Small." },
	AllOut = { "We light them again. We always do." },
	Friend = { "Evening.", "You came. You always come." },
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
		"Rougher seas than this floor, I've seen.",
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
		"The floor is having dessert.",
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
	Catch = "Caught it. Obviously.",
	FirstTry = "Right. Fork. Table. Cake.",
}

-- What nobody explains (design/lore.md).
Content.Lore = {
	Day = "TUESDAY",
	Number = "13",
	Crackle = "(a crackle, like wind)",
	Returned = "M., THE LIGHTHOUSE\nRETURN TO SENDER\nNO SUCH ADDRESS",
	YuzuAsleep = "...is the boat gone yet?",
	SixCups = "For all of you.",
	Tomorrow = "Same time tomorrow.",
	Marigold = "You can get up now.",
	HoldUp = "Hold UP",
	Next = "WEDNESDAY",
	NextNumber = "14",
	GotUp = "Got Up",
}

return Content
