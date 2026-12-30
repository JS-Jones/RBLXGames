--!strict
--[[
	Content: every player-facing string in Spud Gets Up (owner: game-designer). Rules: design/gdd.md. DATA ONLY.

	Placeholders are string.format specifiers:
	  %d  a whole number (height in m, counts, crumbs, generation)
	  %s  a preformatted string (a time "4:12.35", a variety name, a zone name, an item name)
	Each template's comment lists its arguments in order.
	Limits: toasts and announcements <= 40 chars, buttons <= 12, signs <= 3 lines, notes <= 90 chars.
	Words: fall, plop, bonk, sleep, bloom. Never kill, die, dead, hurt. Never mock the player for falling.
	Note ids are stable save keys (notesFound): add new notes with new ids, never renumber.
	Hands (style.md): "Mum" (PatrickHand; Shout = PermanentMarker), "Kin" (IndieFlower on parchment),
	"Previous" (PatrickHand + potato doodle; From is the variety's name).
]]

local Content = {}

Content.GameName = "Spud Gets Up"

-- Merged over the kit defaults
Content.Kit = {
	Currency = "Golden Crumbs",
	CurrencyShort = "Crumbs",
	Kinds = {
		chair = "Chairs",
		fork = "Forks",
		spud = "Spuds",
	},
	PrestigeName = "Generation",
	PrestigeShort = "Gen",
}

---------------------------------------------------------------- onboarding (gdd 12)
Content.Intro = {
	Title = "SPUD GETS UP",
	Lines = { -- <= 15 s, one line at a time
		"Spud has sat so long, he grew roots.",
		"Use his giant fork to reach the cake.",
		"It's midnight. Snack time.",
	},
	Skip = "Tap to skip",
	SkipKeyboard = "Click to skip",
	WelcomeBack = "Back where you left off: %d m", -- height
	WelcomeBackPrologue = "The kitchen is waiting.",
}

-- Just-in-time hints, each shown once (Tooltip). Keyboard / Touch / Gamepad variants.
Content.Hints = {
	Aim = { Keyboard = "Move the mouse to aim the fork", Touch = "Drag the right side to aim", Gamepad = "Right stick aims the fork" },
	Drag = { Keyboard = "Reach past the cake. Pull it in!", Touch = "Reach past the cake. Pull it in!", Gamepad = "Reach past the cake. Pull it in!" },
	Hold = { Keyboard = "Hold click to dig in, move to haul", Touch = "Hold HOLD to dig in, drag to haul", Gamepad = "Hold RT to dig in, move to haul" },
	Materials = "Shiny slips. Matte grips.",
	Hook = "Hook the lip, then haul up and over",
	Fling = { Keyboard = "Swing, then let go to fling!", Touch = "Swing, then lift your thumb to fling!", Gamepad = "Swing, then release RT to fling!" },
	Pogo = "Push down to pop up. Works on anything!",
	Creak = "Creaking? Ease off or it lets go",
	Spring = "Puffy things spring back. Bounce!",
	Roots = "Roots swing on their own. Ride them!",
	Rot = "Grey lets go fast. Keep moving!",
	Wind = "Leaves blowing? Dig in and hold on!",
	Notebook = "Notes you find live in the Notebook",
	Crumb = "Golden Crumbs buy chair and fork skins",
}

Content.Controls = {
	Hold = "HOLD",
	Menu = "Menu",
	FreeCursor = "M frees the mouse",
	Wiggle = "WIGGLE",
	WiggleTip = "Stuck? Wiggle free (never upward).",
}

---------------------------------------------------------------- prologue (gdd 5)
Content.Cakes = {
	[1] = "Sponge Slice",
	[2] = "Choc Drizzle",
	[3] = "Strawberry Roll",
	[4] = "Tall Cupcake",
	[5] = "Old Cake",
	Tonight = "Tonight's Cake",
	Grey = "Old Cake", -- the one grey cake of later generations
}

Content.Prologue = {
	Eat = "+1 CAKE",
	Count = "Cakes %d/5", -- eaten
	RootsOut = "ROOTS OUT!",
	SugarRush = "Sugar rush! Wiggle wiggle!",
	CakeBack = "Plop. Another one!", -- a lost cake reappears
	Pit = "Oops. Climb out on the left!",
}

---------------------------------------------------------------- the turn (gdd 6)
Content.Turn = {
	Note = {
		Shout = "THE ROT COMES UP WHEN YOU WAIT.\nI'VE GONE UP. FOLLOW ME.",
		Small = "The fork is yours. It always was. - Mum",
	},
	Strain = "Hnnngh...",
	ChairComes = "...the chair is coming too.",
	Title = "SPUD GETS UP",
	Skip = "Skip",
	TapToRead = "Tap to keep reading",
}

---------------------------------------------------------------- the climb (gdd 7)
Content.Zones = {
	[1] = { Name = "Kitchen Heights", Banner = "KITCHEN HEIGHTS" },
	[2] = { Name = "The Pantry", Banner = "THE PANTRY" },
	[3] = { Name = "Laundry Chute", Banner = "THE LAUNDRY CHUTE" },
	[4] = { Name = "Stairwell of Chairs", Banner = "STAIRWELL OF CHAIRS" },
	[5] = { Name = "Damp Attic", Banner = "THE DAMP ATTIC" },
	[6] = { Name = "Moonlit Roof", Banner = "THE MOONLIT ROOF" },
	[7] = { Name = "Mum's Garden", Banner = "MUM'S GARDEN" },
}

Content.Hud = {
	Height = "%d m", -- height
	NewBest = "NEW BEST %d m", -- height
	Lost = "-%d", -- studs lost in a fall, shown quietly on a paper tag
	Crumb = "+1 GOLDEN CRUMB",
	Crumbs = "%d", -- crumbs owned
	Generation = "Gen %d", -- generation
	Unverified = "Run not verified: no speed board",
	Saved = "Saved",
}

Content.Materials = { -- tooltips (tap a surface in the Notebook's guide page)
	Grip = "Matte: wood, cork, books, card, carpet, soil, brick. Digs in.",
	Slip = "Shiny: glass, glaze, metal, paint, wet. Never digs in.",
	Spring = "Puffy: sags and springs back. Digs in.",
	Root = "Swinging root: digs in, swings on its own rhythm.",
	Rot = "Grey: digs in, then lets go after a moment.",
	Cake = "Cake: push it, pull it, hook it. No stabbing!",
}

---------------------------------------------------------------- notes (gdd 10)
-- Pinned notes: Notes.Pinned[id] = { Text, From, Hand }
Content.Notes = {}

Content.Notes.Pinned = {
	-- prologue (Mum, cute nagging). P5 is the turn note above.
	P1 = { Text = "Midnight snack! Fork it in, sleepyhead.", From = "Mum", Hand = "Mum" },
	P2 = { Text = "Roots out? Good. Now dig in and PULL. GET UP.", From = "Mum", Hand = "Mum" },
	P3 = { Text = "Hook the lip, haul yourself up. Easy as pie. Easier. Pie is hard.", From = "Mum", Hand = "Mum" },
	P4 = { Text = "Swing, then let go. Trust the fork. I'm so proud of you.", From = "Mum", Hand = "Mum" },

	-- zone 1, Kitchen Heights (cute, one crack)
	N1_1 = { Text = "Wood grips. Glass slips. Don't hug the jam jars.", From = "Mum", Hand = "Mum" },
	N1_2 = { Text = "Push down to pop up. Your father did this in his slippers.", From = "Mum", Hand = "Mum" },
	N1_3 = { Text = "Day 4,017. Still here. Still baking.", From = "Mum", Hand = "Mum" },
	N1_4 = { Text = "The floor is very patient. So am I. Mostly.", From = "Mum", Hand = "Mum" },
	N1_5 = { Text = "Pantry next. Mind the jars. They have opinions.", From = "Mum", Hand = "Mum" },

	-- zone 2, Pantry (warm, first odd note)
	N2_1 = { Text = "The pantry smells like Sundays. It always will.", From = "Mum", Hand = "Mum" },
	N2_2 = { Text = "Tins don't grip, but you can still push off them. Most things are like that.", From = "Mum", Hand = "Mum" },
	N2_3 = { Text = "One cake for every night I can't tuck you in.", From = "Mum", Hand = "Mum" },
	N2_4 = { Text = "Grandspud's last jar of jam. Eat it on the way up, not the way down.", From = "Mum", Hand = "Mum" },
	N2_5 = { Text = "From here the house gets quieter. That's all right. Keep going.", From = "Mum", Hand = "Mum" },

	-- zone 3, Laundry Chute (quiet, strange)
	N3_1 = { Text = "The pipes groan. It's only the house stretching. Houses grow too.", From = "Mum", Hand = "Mum" },
	N3_2 = { Text = "I counted the pegs on my way up. Two hundred and twelve. Counting helps.", From = "Mum", Hand = "Mum" },
	N3_3 = { Text = "These tiny socks aren't yours. They were Pip's and Hashie's.", From = "Mum", Hand = "Mum" },
	N3_4 = { Text = "Your big sisters climbed before you sprouted. Ask them, up top.", From = "Mum", Hand = "Mum" },
	N3_5 = { Text = "The stairs are next. Be quiet on them. Someone's sleeping.", From = "Mum", Hand = "Mum" },

	-- zone 4, Stairwell of Chairs (hushed, tender, unsettling)
	N4_1 = { Text = "They aren't sad. They're asleep. They just never got up.", From = "Mum", Hand = "Mum" },
	N4_2 = { Text = "Uncle Mash said 'tomorrow'. He's said it for forty years. Tuck him in.", From = "Mum", Hand = "Mum" },
	N4_3 = { Text = "Grandspud knitted the whole stairwell a blanket. Then she sat to rest her eyes.", From = "Mum", Hand = "Mum" },
	N4_4 = { Text = "Her root still swings. Some part of her wants you up there.", From = "Mum", Hand = "Mum" },
	N4_5 = { Text = "I sat on this step a whole winter. Then I heard you laugh downstairs.", From = "Mum", Hand = "Mum" },

	-- zone 5, Damp Attic (dimmest, mysterious)
	N5_1 = { Text = "The Rot is thick up here. Don't hold on to anything too long.", From = "Mum", Hand = "Mum" },
	N5_2 = { Text = "I was going grey. Just a little, at the edges. That's when I climbed.", From = "Mum", Hand = "Mum" },
	N5_3 = { Text = "My chair. My roots didn't want to come. I did.", From = "Mum", Hand = "Mum" },
	N5_4 = { Text = "If you're reading this, you got further than I dared hope. I hoped wrong.", From = "Mum", Hand = "Mum" },
	N5_5 = { Text = "The moon is right outside. It's so big. Come and see.", From = "Mum", Hand = "Mum" },

	-- zone 6, Moonlit Roof (tender)
	N6_1 = { Text = "The wind comes in breaths. Hold on when it breathes out.", From = "Mum", Hand = "Mum" },
	N6_2 = { Text = "I'm nearly a flower now. Petals itch, sweetpea. Nobody tells you that.", From = "Mum", Hand = "Mum" },
	N6_3 = { Text = "Every midnight my vine takes a cake down the chimney. I hope you ate them.", From = "Mum", Hand = "Mum" },
	N6_4 = { Text = "From up here I can see the kitchen window. I watched your light every night.", From = "Mum", Hand = "Mum" },
	N6_5 = { Text = "Look down once. Look how far you came. Now look up.", From = "Mum", Hand = "Mum" },
}

-- Landmark labels and signs (<= 3 lines)
Content.Signs = {
	CakeJar = "CAKES FOR SPUD\nfor after I've gone up",
	Calendar = "DAYS", -- the giant calendar's header; the crosses are painted
	MumsChair = "MUM'S CHAIR",
	UncleMash = "UNCLE MASH\n(back in a minute)",
	Grandspud = "GRANDSPUD",
	GrandadTuber = "GRANDAD TUBER",
}

-- Fall notes: one per 40+ stud fall, from the zone the fall started in, in order, never repeated.
Content.Notes.Fall = {
	[1] = {
		{ Text = "Your father once fell off the fridge into the fruit bowl. Best day of his life.", From = "Mum" },
		{ Text = "When you were a sprout you rolled off the table nine times. Giggled every time.", From = "Mum" },
		{ Text = "Grandspud says the floor is just where the next go starts.", From = "Mum" },
		{ Text = "Pip got stuck on these shelves one afternoon. She sang the whole time.", From = "Mum" },
		{ Text = "I left the kettle on for you. Not really. Kettles are for grown-ups.", From = "Mum" },
		{ Text = "Breathe. Wiggle your roots. Off you go again.", From = "Mum" },
	},
	[2] = {
		{ Text = "Your father slipped on these jars too. He laughed for a week.", From = "Mum" },
		{ Text = "Hashie dropped a jar of pickles from up here. Pickle floor for a month.", From = "Mum" },
		{ Text = "Gran said a fall is just the house giving you a very fast hug.", From = "Mum" },
		{ Text = "Jam is sticky. Jars are not. That's just how jars are. I love you.", From = "Mum" },
		{ Text = "Your father climbed this shelf four times before it let him. He liked the fourth.", From = "Mum" },
		{ Text = "Have a crumb. Have a sit. Then have another go.", From = "Mum" },
	},
	[3] = {
		{ Text = "The chute used to carry our washing down. Now it only carries you, sometimes.", From = "Mum" },
		{ Text = "Pip fell down here once and came up with a sock on her head. Wore it for years.", From = "Mum" },
		{ Text = "The pipes hummed lullabies for all my sprouts. Listen.", From = "Mum" },
		{ Text = "When I fell here I lay on the towels and looked up a while. That was nice too.", From = "Mum" },
		{ Text = "Hashie swore the socks were giggling at her. Socks don't giggle. Probably.", From = "Mum" },
		{ Text = "Every climber in this family has landed right where you are. Good company.", From = "Mum" },
	},
	[4] = {
		{ Text = "Back in a minute.", From = "Uncle Mash" },
		{ Text = "Ten more minutes.", From = "Grandad Tuber" },
		{ Text = "Somebody tucks us in every night. I think it's your mum's vine.", From = "Grandspud" },
		{ Text = "The sleepers don't mind the noise. Wave as you pass.", From = "Mum" },
		{ Text = "I fell off Grandspud's root and landed in her lap. She smiled in her sleep.", From = "Mum" },
		{ Text = "We had Sunday dinners on these stairs. Then fewer of us came down.", From = "Grandspud" },
	},
	[5] = {
		{ Text = "The dark is just the house with its eyes shut.", From = "Mum" },
		{ Text = "I fell through these boards three times. The fourth time I ran.", From = "Mum" },
		{ Text = "The first of us built this attic to be nearer the moon. Then forgot why.", From = "Grandspud" },
		{ Text = "Don't fear the grey. Fear the waiting. Grey is just what waiting looks like.", From = "Mum" },
		{ Text = "When I fell, I heard you snoring through the floor. It got me up every time.", From = "Mum" },
		{ Text = "Laugh at the falls. I did. It makes the next climb lighter.", From = "Mum" },
	},
	[6] = {
		{ Text = "The wind knocked me down too. Then it brought me the smell of the garden.", From = "Mum" },
		{ Text = "From here the moon looks close enough to fork. Don't. It isn't cake.", From = "Mum" },
		{ Text = "Your father reached the top on his ninth go. He made me count.", From = "Mum" },
		{ Text = "I could have carried the cakes down. Then you'd never come up. Sorry. Not sorry.", From = "Mum" },
		{ Text = "Even after a fall, you're higher than the chair you started in.", From = "Mum" },
		{ Text = "I can feel you climbing. The whole vine hums.", From = "Mum" },
	},
	Leaf = "A leaf drifts down.", -- when a zone's pool is spent
}

-- Rebirth notes: Notes.Rebirth[generation] = { From, Lines = 5 notes } at the spots Hearth, Calendar, JamStack, SockLine, GrandSwing.
-- From = the previous variety's name.
Content.Notes.Rebirth = {
	[1] = {
		From = "Spud",
		Lines = {
			"Hi. I was you, one cake ago. The cakes are a trail. Follow it faster than I did.",
			"I added a cross to the calendar. Day one of you.",
			"I fell off this stack nineteen times. I'm telling you so you can beat me.",
			"These were Pip's socks. I said thank you to each one on the way up.",
			"I tucked Uncle Mash in on my way past. Do it again for me.",
		},
	},
	[2] = {
		From = "Russet",
		Lines = {
			"Two of us before you now. The chair remembers. It leans up.",
			"The grey crept further. Don't sit long. Not even to read this. Okay, finish.",
			"I ate the jar cake on the way up. Grandspud was right.",
			"The pipes hum a new note now. I think it's mine.",
			"Up top I'm the little white flower by the chimney. Wave.",
		},
	},
	[3] = {
		From = "Sweet",
		Lines = {
			"Hello, little Purple. I'm the orange one in the garden.",
			"The kitchen looks sad now. It isn't. It was always waiting for you to go.",
			"I stopped counting falls and started counting notes. Better number.",
			"The sleepers' roots point up a bit more each time one of us climbs. I checked.",
			"Mum says hello. Well, she sways hello. Same thing.",
		},
	},
	[4] = {
		From = "Purple",
		Lines = {
			"Golden! You're shiny. I'm purple. We're both potatoes. Get up.",
			"There's a cross on the calendar for each of us now. Four.",
			"The grey is on the stairs. It's slow. You're not.",
			"I sat in Mum's old chair for one second, just to see. Then I got up.",
			"I can almost hear the garden from here. It hums like a happy fridge.",
		},
	},
	[5] = {
		From = "Golden",
		Lines = {
			"Last note, little Hash Brown. Then it's your story.",
			"Grandspud told me the oldest story. The first of us sat down to wait for the rain.",
			"The rain stopped. He didn't notice. That's all the Rot is: not noticing.",
			"He sleeps at the very bottom of the stairs, still smiling. Wave to him.",
			"Every one of us since got up a little faster. Your turn to be the fastest.",
		},
	},
}

---------------------------------------------------------------- summit and rebirth (gdd 8)
Content.Summit = {
	Tag = "You got up.\nPlant yourself where the moon can see you.",
	TagFrom = "Mum",
	Arrive = "You made it to the top!",
	Cake = "Tonight's cake is still warm.",
	Time = "Climb time: %s", -- "1:42:07.50"
	TimeUnverified = "Climb time: %s (not verified)", -- time
	NewBestTime = "NEW BEST TIME %s", -- time
	FirstBonus = "+5 GOLDEN CRUMBS",
	Plant = "PLANT ME",
	Stay = "STAY A WHILE",
	PlantConfirm = "Plant Spud beside Mum? A new sprout starts the climb.",
	Yes = "Plant",
	No = "Not yet",
	Bloom = "%s is blooming.", -- variety name
	Seed = "A seed rolls down the chimney...",
	Sprout = "Hello, %s!", -- new variety name
}

-- Garden plant labels (garden tags, one line each)
Content.Garden = {
	Mum = "MUM",
	Dad = "DAD",
	Pip = "PIP",
	Hashie = "HASHIE",
	Wedge = "GREAT-AUNT WEDGE",
	YourPlant = "%s, gen %d", -- variety name, generation
	More = "and %d more", -- count beyond the shown plants
}

Content.Varieties = {
	[0] = "Spud",
	[1] = "Russet",
	[2] = "Sweet",
	[3] = "Purple",
	[4] = "Golden",
	[5] = "Hash Brown",
	Repeat = "%s %s", -- variety name, numeral ("Russet II")
	Numerals = { "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" },
}

---------------------------------------------------------------- shop and goals (gdd 9)
Content.Shop = {
	Title = "Skins",
	Tabs = { chair = "Chairs", fork = "Forks", spud = "Spuds" },
	Buy = "Buy",
	Equip = "Equip",
	Equipped = "Equipped",
	Price = "%d", -- crumbs
	NeedMore = "Need %d more crumbs", -- crumbs short
	Locked = "Reach Gen %d", -- generation needed (variety skins)
	Items = {
		chair_plum = { Name = "Plum Office", Desc = "Spud's trusty chair. Roots included." },
		chair_gingham = { Name = "Gingham", Desc = "A picnic blanket chair." },
		chair_biscuit = { Name = "Biscuit Tin", Desc = "Smells faintly of shortbread." },
		chair_teacup = { Name = "Teacup", Desc = "Pinky out while you climb." },
		chair_bubblegum = { Name = "Bubblegum", Desc = "Very pink. Very bouncy-looking." },
		chair_moonbeam = { Name = "Moonbeam", Desc = "Glows like the roof at midnight." },
		fork_steel = { Name = "Kitchen Steel", Desc = "The fork. It always was yours." },
		fork_wooden = { Name = "Wooden", Desc = "A fork carved by Grandspud." },
		fork_candy = { Name = "Candy Stripe", Desc = "Do not lick. It's a fork." },
		fork_rosegold = { Name = "Rose Gold", Desc = "Fancy enough for cake." },
		fork_jam = { Name = "Jam Drizzle", Desc = "Grandspud's jam, forever." },
		fork_starlight = { Name = "Starlight", Desc = "Twinkles when it digs in." },
		spud_0 = { Name = "Classic Spud", Desc = "The original." },
		spud_1 = { Name = "Russet", Desc = "Netted and tough." },
		spud_2 = { Name = "Sweet", Desc = "Orange, smooth, determined." },
		spud_3 = { Name = "Purple", Desc = "Violet with a cream eye-dot." },
		spud_4 = { Name = "Golden", Desc = "Buttery and a bit shiny." },
		spud_5 = { Name = "Hash Brown", Desc = "Crispy at the edges." },
	},
}

Content.Goals = {
	Title = "Goals",
	Tracks = {
		height = { Name = "Climb", Step = "Reach %d m" }, -- height
		notes = { Name = "Notes", Step = "Find %d notes" }, -- count
		rebirth = { Name = "Generations", Step = "Plant %d Spuds" }, -- count
	},
	Claim = "CLAIM",
	Reward = "+%d crumbs", -- crumbs
	Done = "All done!",
}

Content.Notebook = {
	Title = "Notebook",
	Count = "%d / %d found", -- found, total
	ZoneCount = "%s: %d / %d", -- zone name, found, total
	Unknown = "?",
	Prologue = "The Kitchen",
	FallPage = "Notes that fluttered down",
	RebirthPage = "Notes from the ones before",
	GuidePage = "What grips?",
}

---------------------------------------------------------------- boards (gdd 8)
Content.Boards = {
	Title = "Top Climbers",
	Height = "Best Height",
	Rebirths = "Generations",
	Fastest = "Fastest Climb",
	HeightValue = "%d m", -- height
	RebirthValue = "Gen %d", -- generation
	FastestValue = "%s", -- time "m:ss.ss"
	Empty = "No one yet. Be first!",
}

---------------------------------------------------------------- settings (gdd 12)
Content.Settings = {
	Title = "Settings",
	MouseSens = "Mouse sensitivity",
	TouchSens = "Touch sensitivity",
	StickSens = "Stick speed",
	InvertY = "Invert up and down",
	Music = "Music",
	Sounds = "Sounds",
	NotePopups = "Note pop-ups",
	NotePopupsShow = "Show",
	NotePopupsBook = "Notebook only",
	Camera = "Camera",
	CameraNormal = "Normal",
	CameraWide = "Wider",
	SkipTurn = "Skip the turn",
	Reset = "Reset climb",
	ResetConfirm1 = "Go back to the kitchen floor?",
	ResetConfirm2 = "Really? Your height on the climb restarts.",
	ResetYes = "Reset",
	ResetNo = "Keep climbing",
	On = "On",
	Off = "Off",
	Close = "Close",
	Value = "%s", -- slider value, e.g. "1.0"
}

Content.Menu = {
	Shop = "Skins",
	Goals = "Goals",
	Notebook = "Notebook",
	Boards = "Boards",
	Settings = "Settings",
	Plant = "PLANT ME",
}

---------------------------------------------------------------- system lines
Content.System = {
	LoadFail = "Couldn't load your climb. Please rejoin.",
	Wiggled = "Wiggled free!",
	Settle = "Settling in...",
}

return Content
