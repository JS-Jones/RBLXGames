--!strict
--[[
	Content: every player-facing string in "Be the Pinball: Ghost Rex" (owner: narrative-designer).
	Tone, characters, placement rules and the event -> key map: design/story.md.

	Placeholder conventions (use string.format):
	  %s  a BIG number, passed PRE-FORMATTED with thousands commas by the caller ("25,000"),
	      or a name / label string (each use is documented next to the key).
	  %d  a small whole number (counts, ball numbers, percentages, Fossil amounts under 1,000).
	  %%  a literal percent sign.
	  Player names: truncate to 12 characters plus "…" before formatting, so banners stay within 40 characters.
	Length limits (checked when written): banners, announcements and toasts <= 40 characters with typical
	values; buttons <= 12; signs <= 3 short lines.
	Ids match design/gdd.md: tiers 1-7 follow Config.Rarity order; species Raptor/Trike; shop item ids (16.2);
	challenge ids (17.2); event names (section 20).
	Rev 4 (GDD 26, owner redesign): play is in shared 5-minute ROUNDS with 3 balls each, PvP KNOCKOUTs and a lobby
	terrace. The scripted game 1 is cut; the account's first round only adds the one-time prompts in Onboarding.Game1.
	Keys whose comment says deprecated are still referenced by code: engineers remove the reference, then we delete the key.
]]

local Content = {}

-- The game's name, as shown on the title card and the cliff marquee.
Content.GameName = "Be the Pinball: Ghost Rex"

-- Currency words.
Content.Currency = {
	One = "Fossil",
	Many = "Fossils",
}

---------------------------------------------------------------------------------------------------
-- Intro: the title card on the first visit (rev 4: over the 2.0 s swoop to the terrace). Lines appear ~0.6 s apart.
---------------------------------------------------------------------------------------------------
Content.Intro = {
	Title = "BE THE PINBALL!",
	Subtitle = "Ghost Rex",
	Lines = {
		"You ARE the pinball!",
		"Catch ghost dinos. Dodge the Rex!",
		"Top score this round WINS!",
	},
	Skip = "Tap to skip",
	-- Returning player swoop (gamesPlayed >= 1). %s = player display name (truncated to 12).
	WelcomeBack = "Welcome back, %s!",
}

---------------------------------------------------------------------------------------------------
-- Input words, picked by the client from the last input type (Touch / Keyboard / Gamepad).
---------------------------------------------------------------------------------------------------
Content.Input = {
	Hold = { Touch = "HOLD", Keyboard = "HOLD SPACE", Gamepad = "HOLD A" },
	Tap = { Touch = "TAP", Keyboard = "PRESS SPACE", Gamepad = "PRESS A" },
	Lantern = { Touch = "Tap LANTERN", Keyboard = "Press L", Gamepad = "Press Y" },
}

---------------------------------------------------------------------------------------------------
-- Onboarding (rev 4, GDD 26.11). The account's FIRST ROUND only: 4 one-time prompts, each gone after its beat or 6 s.
-- (The key names Game1/Game1Ids stay so code keeps working; they now mean "first round".)
-- Prompts sit in the top third of the screen, never over the flippers or the FLIP button.
---------------------------------------------------------------------------------------------------
Content.Onboarding = {
	Game1 = {
		-- [1] Launch + skill shot (ball in the plunger). %s = Input.Hold[device].
		"%s... let go in the GREEN!",
		-- [2] Flip (ball first comes down near a flipper). %s = Input.Tap[device].
		"%s to FLIP!",
		-- [3] First time prints are within 60 (points at the first-round Rare Lure first).
		"Footprints = a ghost! Roll into it!",
		-- [4] The first GROW.
		"GIANT! Bonk the Rex!",
	},
	-- TutorialPrompt ids for Game1[1..4], in order. ("Potion" is cut: an unknown id shows nothing.)
	Game1Ids = { "Launch", "Flip", "Footprints", "Giant" },

	-- CrownAppear, the first time a player sees the crown (any round).
	CrownIntro = "GIANTS can steal the leader's CROWN!",

	-- deprecated (rev 4: the hub stages 17.5 and the cycle bar are cut). Remove once no code reads them.
	Game2Cycle = "Every 5 min: REX RAMPAGE! Earn medals!", -- deprecated
	Hub1Index = "%d/%d! Add %s to your squad!", -- deprecated. %d = owned, %d = 14, %s = entry name
	Hub1IndexTap = "Tap a ghost to add it to your squad!", -- deprecated
	Hub2Shop = "The FOSSIL SHOP is open!", -- deprecated
	Hub3Challenges = "Daily challenges unlocked!", -- deprecated
	Hub3Lantern = "Free LANTERN! It shows hidden ghosts.", -- deprecated
	Hub3LanternHow = "%s to see ghosts for 5 s!", -- deprecated. %s = Input.Lantern[device]

	-- AFK hint: 8 s idle in the plunger (FLIP button pulses). %s = Input.Hold[device].
	PlungerIdle = "%s, then let go!",
}

---------------------------------------------------------------------------------------------------
-- Buttons (<= 12 characters each).
---------------------------------------------------------------------------------------------------
Content.Buttons = {
	Flip = "FLIP",
	Hold = "HOLD", -- the FLIP button's label while the ball is in the plunger
	Launch = "LAUNCH",
	Lantern = "LANTERN",
	Play = "PLAY",
	PlayAgain = "PLAY AGAIN", -- deprecated (rev 4: no PLAY AGAIN; the next round drops players in)
	Lobby = "LOBBY", -- OUT: back to the terrace with the personal results card
	Continue = "CONTINUE", -- closes the results card
	Squad = "SQUAD", -- HUD, kiosk and results card: opens the Index/Equip panel
	Unequip = "UNEQUIP",
	Abilities = "ABILITIES", -- Shop tab
	Index = "INDEX",
	Shop = "SHOP",
	Invite = "INVITE",
	Challenges = "CHALLENGES",
	Close = "CLOSE",
	Back = "BACK",
	Ok = "OK",
	Skip = "SKIP",
	Buy = "BUY",
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	Owned = "OWNED",
	Locked = "LOCKED",
	Claim = "CLAIM!",
	AddToSquad = "ADD TO SQUAD",
	RemoveFromSquad = "REMOVE",
	Orbs = "ORBS",
	Trails = "TRAILS",
}

---------------------------------------------------------------------------------------------------
-- HUD (the 5 always-on items plus contextual slide-ins).
---------------------------------------------------------------------------------------------------
Content.Hud = {
	Score = "%s", -- %s = score
	Multiplier = "x%d", -- %d = ROAR multiplier (1-5)
	Balls = "BALL %d/%d", -- %d = current ball, %d = balls in this game (rev 4: the HUD shows orb icons instead)
	Best = "BEST %s", -- slide-in. %s = best score
	Jackpot = "REX JACKPOT %s", -- slide-in. %s = jackpot value
	CrownArrow = "CROWN", -- edge arrow label while GIANT
	LanternCharges = "x%d", -- %d = lantern charges (1-3)
	Afk = "AFK", -- tag over a dimmed AFK orb
}

---------------------------------------------------------------------------------------------------
-- Rarity tiers, indexed 1-7 in Config.Rarity order. Name = the ghost's tier name; Rarity = the label.
---------------------------------------------------------------------------------------------------
Content.Tiers = {
	{ Id = "Fog", Name = "Fog", Rarity = "Common", RarityCaps = "COMMON" },
	{ Id = "Moss", Name = "Moss", Rarity = "Uncommon", RarityCaps = "UNCOMMON" },
	{ Id = "Bone", Name = "Bone", Rarity = "Rare", RarityCaps = "RARE" },
	{ Id = "Moon", Name = "Moon", Rarity = "Epic", RarityCaps = "EPIC" },
	{ Id = "Ember", Name = "Ember", Rarity = "Legendary", RarityCaps = "LEGENDARY" },
	{ Id = "Golden", Name = "Golden", Rarity = "Golden", RarityCaps = "GOLDEN" },
	{ Id = "Shadow", Name = "Shadow", Rarity = "Mythic", RarityCaps = "MYTHIC" },
}

-- Index entry name. %s = tier Name, %s = species Name. Example: "Moon Trike".
Content.EntryName = "%s %s"

---------------------------------------------------------------------------------------------------
-- Species. Shrieks are indexed by tier (1-7) and pop above the ghost at its reveal.
---------------------------------------------------------------------------------------------------
Content.Species = {
	Raptor = {
		Name = "Raptor",
		Caps = "RAPTOR",
		Blurb = "Quick, giggly, loves to dodge.",
		Shrieks = { "eep!", "eek!", "EEK!", "SKREE!", "SKRAAAW!", "SKREE-HEE!", "...boo." },
		Caught = { "Aww, you got me!", "Hee hee! Again!", "No fair!" },
	},
	Trike = {
		Name = "Trike",
		Caps = "TRIKE",
		Blurb = "Slow, sleepy, worth 1.5x points.",
		Shrieks = { "honk?", "honk!", "HONK!", "HOOONK!", "HOOOONK!!", "HONK-A-DOO!", "...honk." },
		Caught = { "Hmph. Fine.", "Five more minutes...", "Oof. You win." },
	},
	Rex = {
		Name = "Ghost Rex",
		Caps = "GHOST REX",
		Blurb = "Hungry. Huge. Tiny arms.",
	},
}

-- Ghost Rex speech pops (shown above the Rex or the Rex Echo; pick one at random from each pool).
Content.Rex = {
	Roar = { "RAAAWR!", "ooo-ROAR!", "*sniff sniff*" }, -- RexReveal, RexEchoAppear
	Gulp = { "GULP!", "Mmm, gumball!", "NOM!" }, -- Gulp
	Spit = { "PTOO!", "BLEH! Too bouncy!", "Ptooey!" }, -- GulpSpit
	Bonk = { "OOF! My snoot!", "Ow ow ow!", "Not the face!" }, -- RexBonk, RexEchoBonk
	Rampage = { "SNACK TIME!", "WHO'S HUNGRY? ME!", "RAAAWR!" }, -- RampageStart
	Respawn = { "I'm baaack...", "Grumble grumble..." }, -- RexRespawn (rev 4: always visible, with a roar)
}

---------------------------------------------------------------------------------------------------
-- Reveal and catch (GhostReveal, GhostCatch, Assist, GhostFade, IndexNew).
---------------------------------------------------------------------------------------------------
Content.Reveal = {
	-- Rev 4 (26.7): leads with the standard tier word. %s = Tiers[t].RarityCaps, %s = entry name.
	-- Example: "LEGENDARY! Ember Raptor".
	Nameplate = "%s! %s",
	Rex = "GHOST REX!", -- deprecated (rev 4: the Rex is always visible; no reveal)
	-- Golden / Shadow centre card under the nameplate, indexed by tier (only 6 and 7 exist).
	Card = {
		[6] = "1 in 200! SO SHINY!",
		[7] = "1 in 1,000! MYTHIC!",
	},
	CatchPoints = "+%s", -- %s = points
	Caught = "CAUGHT!",
	Assist = "ASSIST! %s", -- %s = entry name
	Fade = "Poof! It got away.",
	NewEntry = "NEW! %s (%d/%d)", -- %s = entry name, %d = owned, %d = 14
}

---------------------------------------------------------------------------------------------------
-- Banners: big centre text (<= 40 characters). Shown for a moment, then gone.
---------------------------------------------------------------------------------------------------
Content.Banners = {
	BallNumber = "BALL %d OF %d", -- BallReady. %d = ball number, %d = balls in this game
	LastBall = "LAST BALL!", -- small line under BallNumber on the final ball
	Game1LastBall = "LAST BALL! Go for a HIGH score!", -- deprecated (rev 4: the Rex Echo and game 1 are cut)
	BallSaved = "BALL SAVED!", -- BallSave
	ExtraBall = "EXTRA BALL!", -- ExtraBall
	GameOver = "GAME OVER", -- GameOver
	FinalScore = "%s POINTS", -- %s = final score
	NewBest = "NEW BEST!", -- NewBest: the round score passes the best (from the first round)
	SkillShot = "SKILL SHOT! +%s", -- %s = points
	PerfectFlip = "PERFECT FLIP!",
	Roar = "R-O-A-R! MULTIPLIER x%d", -- RoarComplete. %d = new multiplier
	Ramp = "SPINE RAMP! +%s", -- RampRun. %s = points
	RampCombo = "RAMP COMBO! +%s", -- RampRun with combo. %s = points
	Giant = "GIANT!", -- PotionGrow (own)
	Tiny = "TINY!", -- PotionShrink (own)
	MegaGiant = "MEGA GIANT!", -- PotionMegaGrow (own)
	Gulped = "GULPED!", -- Gulp (own ball)
	GulpedSub = "Only a GIANT can free you now!", -- rev 4: the 1.5 s hold; a GIANT's bonk = RexRescue
	Spit = "PTOO!", -- GulpSpit (own ball; only while the ball save is active, rev 4)
	RexLoss = "SPAT IN THE TAR PIT!", -- RexLoss (own ball): the gulp ended and a ball is lost
	RexBonk = "BONK! REX JACKPOT +%s", -- RexBonk. %s = jackpot paid
	RexBonkDouble = "BONK! DOUBLE JACKPOT +%s", -- RexBonk during Rampage. %s = jackpot paid
	CrownSteal = "CROWN STEAL! +%s", -- thief. %s = game points (2,500 + stolen)
	CrownGain = "YOU HAVE THE CROWN!",
	Medal = "%s MEDAL! +%d Fossils", -- MedalEarned. %s = Medals[id].Caps, %d = Fossils

	-- Server-wide (ServerBanner), all players. Names truncated to 12.
	Server = {
		Golden = "%s caught a GOLDEN %s!", -- %s = player, %s = Species.Caps
		Shadow = "%s caught a SHADOW %s!", -- %s = player, %s = Species.Caps
		RexBonk = "%s bonked the Rex! +%s", -- %s = player, %s = jackpot
		CrownSteal = "%s stole the crown!", -- %s = thief
	},
}

---------------------------------------------------------------------------------------------------
-- Toasts: small top-centre slide-ins (<= 40 characters).
---------------------------------------------------------------------------------------------------
Content.Toasts = {
	KickbackReady = "Kickback ready!", -- RoarComplete arms the kickback
	Kickback = "KICKBACK!", -- KickbackFire
	PotionDenied = "Too slow! Someone got it.", -- PotionDenied
	SizeEnd = "Back to normal size.", -- SizeEnd
	Shove = "SHOVE!", -- GiantShove (the giant)
	Shoved = "Bumped by a GIANT!", -- Shoved (the target)
	RexRescuer = "REX RESCUE! You freed %s!", -- RexRescue. %s = rescued player
	RexRescued = "%s freed you!", -- RexRescue. %s = rescuer
	BallRescue = "Oops! Ball reset.", -- BallRescue
	FriendBoost = "FRIEND BOOST +%d%%!", -- FriendBoost. %d = percent (10/20/30)
	SquadMatch = "SQUAD MATCH! +%d Fossils", -- SquadMatch. %d = Fossils
	SquadJoined = "%s joined your squad!", -- CompanionEquip. %s = entry name
	MasteryStar = "%s %s STAR! +%d", -- MasteryStar. %s = entry name, %s = Index.StarCaps[n], %d = Fossils
	IndexSkin = "UNLOCKED: %s!", -- IndexSkinUnlocked. %s = item name
	ChallengeTick = "%s: %d/%d", -- ChallengeTick. %s = Challenges[id].Name, %d = progress, %d = target
	ChallengeDone = "CHALLENGE DONE! +%d Fossils", -- ChallengeDone. %d = Fossils
	ChallengesAllDone = "ALL 3 DONE! +%d Fossils + LANTERN", -- ChallengesAllDone. %d = Fossils
	LanternGain = "+1 LANTERN!", -- LanternGain
	LanternLit = "LANTERN LIT!", -- LanternUse
	LanternWait = "Lantern recharging...", -- LANTERN pressed during its cooldown
	LanternFull = "Lanterns full: +%d Fossils", -- a 4th charge. %d = Fossils
	Bought = "%s is yours!", -- ShopBuy. %s = item name
	Equipped = "%s equipped!", -- Equip. %s = item name
	PodiumReward = "PODIUM #%d! +%d Fossils", -- Podium (own place). %d = place, %d = Fossils
	AfkWarn = "Still there? Tap to keep playing!", -- AfkOn
	AfkEnded = "You're OUT: you were away.", -- 180 s AFK in a round
	-- LureSpawn(kind). Lures are private and leave warm (pale gold) prints.
	Lure = {
		Epic = "Psst... a special ghost is near!",
		Legendary = "Psst... a VERY rare ghost is near!",
		Rare = "Day 7 Lure: a rare ghost is near!",
	},
}

---------------------------------------------------------------------------------------------------
-- The Egg Nest (EyeEnter, EggCrack, NestExit). Overlay text inside the Nest room.
---------------------------------------------------------------------------------------------------
Content.Nest = {
	Enter = "SECRET EGG NEST!",
	TapHint = "%s to crack faster!", -- %s = Input.Tap[device]
	Crack = "CRACK! +%s", -- EggCrack points pop. %s = egg points (2,000)
	-- Egg reward pops (GDD 11.3 rev 1).
	Rewards = {
		Fossils = "+%d Fossils!", -- %d = 25
		Lantern = "+1 LANTERN!",
		MegaGrow = "MEGA GROW!",
		ExtraBall = "+1 BALL!", -- capped at 4 balls (rev 4); then ExtraBallOverflow
	},
	-- Overflow conversions. %d = Fossils.
	LanternOverflow = "Lanterns full: +%d Fossils!",
	ExtraBallOverflow = "Ball limit: +%d Fossils!",
}

---------------------------------------------------------------------------------------------------
-- The Haunt Cycle (CyclePhase, SurgeStart, RampageWarning, RampageStart, RampageEnd, CycleEnd).
---------------------------------------------------------------------------------------------------
Content.Cycle = {
	Name = "HAUNT CYCLE",
	-- Rev 4: the phase name under the big round countdown (GDD 26.1).
	Phases = {
		Intermission = "GET READY",
		Calm = "CALM",
		Surge = "GHOST SURGE!",
		Rising = "RISING",
		Rampage = "REX RAMPAGE!",
		Results = "RESULTS",
		Podium = "RESULTS", -- old phase id, kept for code that still sends it
	},
	-- deprecated (rev 4: the cycle bar is replaced by the round countdown). %s = countdown.
	Bar = {
		Calm = "Ghost Surge in %s",
		Surge = "GHOST SURGE x2! %s",
		Rising = "REX RAMPAGE in %s",
		Rampage = "REX RAMPAGE! %s",
		Podium = "New cycle in %s",
	},
	Countdown = "%d:%02d", -- %d = minutes, %02d = seconds
	NextMedal = "%s in %s", -- %s = Medals[id].Name, %s = points still needed. "Silver in 6,200"
	AllMedals = "All medals earned!",
	-- Announcements (banners, <= 40).
	SurgeStart = "GHOST SURGE! POINTS x2!",
	SurgeEnd = "The fog clears...",
	RampageWarning = "The ground is shaking...",
	RampageStart = "REX RAMPAGE! Go GIANT and BONK it!",
	RampageEnd = "The Rex hides again...",
	CycleEnd = "ROUND OVER!",
	YourPoints = "Your round: %s", -- %s = your round points
	SoloBest = "Round best: %s (yours)", -- solo player at 300 s. %s = round points
}

---------------------------------------------------------------------------------------------------
-- Medals, Podium, Crown.
---------------------------------------------------------------------------------------------------
Content.Medals = {
	Bronze = { Name = "Bronze", Caps = "BRONZE" },
	Silver = { Name = "Silver", Caps = "SILVER" },
	Gold = { Name = "Gold", Caps = "GOLD" },
	None = "No medal this time. Next round!",
}

Content.Podium = {
	Title = "ROUND CHAMPS",
	Banner = "TOP 3 THIS ROUND!",
	Places = { "1st", "2nd", "3rd" },
	Points = "%s pts", -- %s = cycle points under each podium avatar
	Reward = "PODIUM #%d! +%d Fossils", -- %d = place, %d = Fossils
	Empty = "Champs crowned every round!", -- terrace podium before the first Results
}

Content.Crown = {
	Intro = "GIANTS can steal the leader's CROWN!", -- CrownAppear (first time, any round)
	Gain = "YOU HAVE THE CROWN!", -- CrownGain (own)
	Lost = "You lost the crown!", -- CrownLost (own, passed on normally)
	Stolen = "%s stole your crown!", -- CrownSteal (victim). %s = thief
	Steal = "CROWN STEAL! +%s", -- CrownSteal (thief). %s = game points
	Shield = "Shield up! Safe for 5 s.", -- CrownShield (victim)
	Arrow = "CROWN",
	Tag = "LEADER", -- small tag above the crowned orb
}

---------------------------------------------------------------------------------------------------
-- The Ghost Index and the squad (companions).
---------------------------------------------------------------------------------------------------
Content.Index = {
	Title = "GHOST INDEX",
	Count = "%d/%d", -- %d = owned, %d = 14
	SquadBonus = "Squad bonus +%d%% Fossils", -- %d = total squad %
	Odds = "1 in %s", -- %s = odds denominator ("308")
	CaughtCount = "x%d caught", -- %d = catches + assists
	Unknown = "???",
	RowRaptor = "RAPTORS",
	RowTrike = "TRIKES",
	Stars = { "Bronze star", "Silver star", "Gold star" },
	StarCaps = { "BRONZE", "SILVER", "GOLD" },
	StarProgress = "Next star: %d/%d", -- %d = count, %d = next threshold
	SquadTitle = "YOUR SQUAD",
	SquadEmpty = "Tap a ghost to add it!",
	SquadHelp = "Squad ghosts orbit you and add Fossils.",
	SquadFull = "Squad full! Remove one first.",
	CompanionPct = "+%d%% Fossils", -- %d = this entry's companion %
}

-- Squad reactions (CompanionChirp pops a tiny word over that companion; SquadMatch uses Toasts.SquadMatch).
Content.Squad = {
	Chirp = "chirp!",
}

---------------------------------------------------------------------------------------------------
-- The results hub (GameOver -> Hub, FossilsEarned, NextGoal).
---------------------------------------------------------------------------------------------------
Content.Hub = {
	Title = "ROUND RESULTS",
	Place = "#%d of %d", -- rev 4 results card. %d = your place, %d = players in the round
	WelcomeTitle = "Welcome back!",
	Score = "SCORE %s", -- %s = this game's score
	Best = "BEST %s", -- %s = best score
	FromBest = "%s from your best", -- %s = points short of the best
	NewBest = "NEW BEST!",
	FossilsTitle = "FOSSILS EARNED",
	-- Count-up lines (GDD 16.1), in this order. Lines that are 0 are hidden.
	Lines = {
		Score = "Score",
		Catches = "Catches (%d)", -- %d = catches
		Assists = "Assists (%d)", -- %d = assists
		RexBonk = "Rex bonk",
		Squad = "Squad earned you +%d", -- %d = squad % bonus + reaction Fossils
		FriendBoost = "Friend Boost +%d%%", -- %d = percent
		FirstGame = "First game bonus",
		Welcome = "Welcome bonus",
		Minimum = "Minimum reward",
		Total = "TOTAL",
		AlsoEarned = "Also earned this game",
		Medals = "Medals",
		Stars = "Mastery stars",
		Eggs = "Eggs",
		Podium = "Podium",
		Challenges = "Challenges",
		Streak = "Daily chest",
		Amount = "+%s", -- %s = Fossils on a line
		Balance = "You have %s Fossils", -- %s = balance
	},
	NextGoalTitle = "NEXT GOAL",
	-- INVITE card (hub after game 2; Friend Boost below +30%). %d = 10.
	InviteLabel = "Invite a friend: +%d%% Fossils",
	AutoPlay = "Next game in %d", -- deprecated (rev 4: no auto PLAY AGAIN). %d = seconds
}

-- Next Goal: exactly one line, never empty (GDD 17.3).
Content.NextGoal = {
	Shop = "%s: %s Fossils to go", -- %s = item name, %s = Fossils short. "Pearl Orb: 40 Fossils to go"
	Index = "Index %d/%d: find %s!", -- %d = owned, %d = 14, %s = most likely missing entry
	Mastery = "%s %s: catch %d more", -- %s = entry name, %s = Index.Stars[n], %d = catches short
	Medal = "%s medal: %s more this round", -- %s = Medals[id].Name, %s = points short
	Best = "Beat your best: %s", -- fallback. %s = best score
	Afford = "You can buy %s! Open SHOP", -- override. %s = item name ("You can afford" in the GDD)
}

-- "Come back tomorrow" (hub after game 2 onward). Build: Line .. (Lantern?) .. (Lure?).
Content.ComeBackTomorrow = {
	Line = "Tomorrow: Day %d chest, %d Fossils", -- %d = tomorrow's streak day, %d = its Fossils
	Lantern = " + LANTERN",
	Lure = " + Rare Lure",
	NewChallenges = "New challenges in %dh %dm", -- %d = hours, %d = minutes
}

---------------------------------------------------------------------------------------------------
-- Login streak (StreakClaim).
---------------------------------------------------------------------------------------------------
Content.Streak = {
	Title = "DAILY CHEST",
	Day = "DAY %d", -- %d = 1-7
	Reward = "+%d Fossils", -- %d = Fossils
	Lantern = "+1 LANTERN",
	Lure = "+ RARE LURE",
	LureHelp = "A rare ghost visits your next game!",
	Total = "%d-day streak!", -- %d = streakTotal
	Restart = "New streak! Day 1",
	Day7 = "Day 7: the BIG chest!",
}

---------------------------------------------------------------------------------------------------
-- Daily challenges (GDD 17.2). Name <= 28 characters (fits "Name: 3/5" in a 40-character toast).
---------------------------------------------------------------------------------------------------
Content.Challenges = {
	CATCH_5 = { Name = "Catch 5 ghosts", Hint = "Assists count too!" },
	SKILL_SHOT = { Name = "Hit a Skill Shot", Hint = "Let go in the GREEN at launch." },
	POTIONS_4 = { Name = "Drink 4 potions", Hint = "GROW, SHRINK and MEGA GROW count." },
	-- RAMP_1 (Hard, rev 3; was RAMP_3). Hint updated after F03's ramp retune landed.
	RAMP_1 = { Name = "Ride the Spine Ramp", Hint = "Flip it up the bone spine!" },
	-- OTHERS_GAME (was FRIEND_GAME): any finished game with 2+ active players, so solo players can finish it too.
	OTHERS_GAME = { Name = "Play a game with others", Hint = "Join a busy server, or bring a friend!" },
	CATCH_RARE = { Name = "Catch a Rare+ ghost", Hint = "Follow the warm gold prints." },
	PERFECT_3 = { Name = "3 Perfect Flips in a row", Hint = "Flip just as the ball lands." },
	GIANT_BUMPERS_15 = { Name = "Hit 15 bumpers as a GIANT", Hint = "Giants score double on skulls!" },
	MEDAL_SILVER = { Name = "Earn a Silver medal", Hint = "Score 40,000 in one round." },
	REX_BONK = { Name = "Bonk the Ghost Rex", Hint = "Go GIANT, then roll into it!" },
	ROAR_2 = { Name = "R-O-A-R twice in one ball", Hint = "Roll over all 4 top lanes." },
	EGGS_2 = { Name = "Crack 2 eggs", Hint = "Go TINY and find the secret door..." },
}

Content.ChallengeCard = {
	Title = "DAILY CHALLENGES",
	Progress = "%d/%d", -- %d = progress, %d = target
	Reward = "+%d", -- %d = Fossils
	Done = "DONE!",
	AllDoneGoal = "Do all 3: +%d Fossils + LANTERN", -- %d = 100
	AllDone = "All done! Come back tomorrow!",
	Refresh = "New challenges in %dh %dm", -- %d = hours, %d = minutes
	Difficulty = { Easy = "EASY", Medium = "MEDIUM", Hard = "HARD" },
}

---------------------------------------------------------------------------------------------------
-- LANTERN (Could tier).
---------------------------------------------------------------------------------------------------
Content.Lantern = {
	Button = "LANTERN",
	Help = "Shows ghosts near you for 5 s.",
}

---------------------------------------------------------------------------------------------------
-- The Fossil Shop (GDD 16.2). Names follow the naming rule (story.md). Flavour <= 40 characters.
---------------------------------------------------------------------------------------------------
Content.Shop = {
	Title = "FOSSIL SHOP",
	Subtitle = "Spend Fossils on new looks!",
	Balance = "%s Fossils", -- %s = balance
	Price = "%s", -- %s = price
	NeedMore = "Need %s more", -- %s = Fossils short
	Prestige = "PRESTIGE",
	IndexUnlock = "Unlock: Index %d/%d", -- %d = entries needed, %d = 14
	-- Abilities tab (rev 4, GDD 26.4): one equipped at a time, locked for the round; never a score boost.
	AbilityHelp = "Equip one. Swap it in the lobby.",
	AbilityLocked = "Locked in for this round!", -- tried to swap mid-round
	Items = {
		-- Abilities (Flavor = the one-line effect description).
		ab_ghostsense = { Name = "Ghost Sense", Flavor = "See ghost colors from farther away." },
		ab_ironshell = { Name = "Iron Shell", Flavor = "Rival bumps push you 30% less." },
		ab_longsave = { Name = "Long Save", Flavor = "Ball save lasts 12 s instead of 8 s." },
		-- Orbs and trails.
		orb_classic = { Name = "Classic Orb", Flavor = "The glowing glass you started in." },
		trail_none = { Name = "No Trail", Flavor = "Clean and simple." },
		orb_ivory = { Name = "Pearl Orb", Flavor = "Smooth and shiny, like a river pebble." },
		orb_swampglass = { Name = "Swamp Glass Orb", Flavor = "Bubbly green glass. Smells fine. Mostly." },
		trail_mist = { Name = "Mist Trail", Flavor = "A soft swirl wherever you roll." },
		orb_lavalamp = { Name = "Lava Lamp Orb", Flavor = "Groovy blobs float around inside." },
		orb_firefly = { Name = "Firefly Orb", Flavor = "A jar full of tiny friendly lights." },
		trail_spark = { Name = "Spark Trail", Flavor = "Crackle, pop, ZOOM!" },
		orb_storm = { Name = "Storm Orb", Flavor = "A tiny thunderstorm. Bring an umbrella!" },
		orb_meteor = { Name = "Meteor Orb", Flavor = "The dinos' least favorite rock." },
		trail_smoke = { Name = "Volcano Trail", Flavor = "Puff, puff, ka-BOOM!" },
		orb_glacier = { Name = "Ice Age Orb", Flavor = "Way too cool for the Tar Pit." },
		orb_aurora = { Name = "Aurora Orb", Flavor = "Northern lights, rolled into a ball." },
		trail_starfall = { Name = "Starfall Trail", Flavor = "Make a wish on every bounce." },
		trail_comet = { Name = "Great Comet Trail", Flavor = "A blazing tail the whole valley sees." },
		orb_magmaheart = { Name = "Magma Heart Orb", Flavor = "A glowing core of pure volcano." },
		orb_nightglass = { Name = "Night-Glass Orb", Flavor = "Starry midnight glass. Very fancy." },
		orb_fern = { Name = "Fern Orb", Flavor = "Index 5/14 reward. Leafy and lucky." },
		orb_wisp = { Name = "Wisp Orb", Flavor = "Index 10/14 reward. Swirly spirit light." },
		orb_spectral = { Name = "Spectral Orb", Flavor = "Index 14/14! True ghost hunters only." },
	},
}

---------------------------------------------------------------------------------------------------
-- In-world signs (SurfaceGui text). Each sign is <= 3 short lines, top to bottom.
-- Ranger Pip is never seen: only signs signed by Pip.
---------------------------------------------------------------------------------------------------
Content.Signs = {
	ValleyArch = { "RUMBLETOOTH VALLEY", "Home of the Ghost Rex" }, -- arch over the cliff rim
	Marquee = { "BE THE PINBALL!", "Ghost Rex" }, -- big marquee on the cliff above the boards
	Catapult = { "BONE CATAPULT", "Hold... and FLING!" }, -- beside the launch lane
	TarPit = { "TAR PIT", "No swimming!", "FLIP to escape." }, -- below the flippers, facing up-table
	SpineRamp = { "SPINE RAMP", "Ride the backbone!" }, -- at the ramp channel mouth
	NestSkull = { "Tiny visitors only." }, -- carved on the Nest Skull's brow, above the eyes
	RoarLanes = { "R", "O", "A", "R" }, -- lane letters (left to right)
	PotionGrow = { "GROW" }, -- tag on a GROW flask
	PotionShrink = { "SHRINK" }, -- tag on a SHRINK flask
	PipFeed = { "Do NOT feed the Rex.", "It spits.", "- Ranger Pip" }, -- cliff rim, left
	PipPrints = { "See footprints?", "Something's there...", "- Ranger Pip" }, -- cliff rim, right
	PipPotions = { "GROW = GIANT", "SHRINK = TINY", "- Ranger Pip" }, -- cliff rim, near P1/P2 side
	EggNest = { "SECRET EGG NEST", "Shh! Crack them all!" }, -- inside the Nest room
	EggNestLore = { "Whose eggs are these?", "Not the Rex's. Probably.", "- Ranger Pip" }, -- Nest room wall
	-- Rev 4: the Rim terrace lobby (GDD 26.3) and the table's neon signs (26.9).
	KioskShop = { "FOSSIL SHOP", "Orbs, trails, abilities" }, -- over the SHOP kiosk
	KioskSquad = { "GHOST SQUAD", "Pick your ghost pals" }, -- over the SQUAD kiosk
	PlayPad = { "PLAY", "Step on to jump in!" }, -- on the PLAY pad's rim
	RoundClock = { "ROUND CLOCK" }, -- title over the countdown sign; its live line is Round.NextRound / Round.Live
	PipRounds = { "Most points wins the round.", "Mind the Rex. It's hungry.", "- Ranger Pip" }, -- terrace rail
	RampArrow = "RAMP %s", -- the RAMP neon sign. %s = ramp points ("2,500")
	RampCombo = "COMBO %s", -- while a ramp combo is lit. %s = combo points ("5,000")
	JackpotSign = "REX JACKPOT", -- top line of the Skull Gate sign; the value line uses Format.commas(Jackpot)
}

-- Lobby kiosk ProximityPrompts (rev 4, GDD 26.3). ObjectText = what it is, ActionText = what pressing does.
Content.Kiosk = {
	Shop = { Object = "FOSSIL SHOP", Action = "Open" },
	Squad = { Object = "GHOST SQUAD", Action = "Open" },
	Play = { Object = "PLAY", Action = "Jump in!" }, -- only if the PLAY pad also gets a prompt
}

-- Cliff boards (SurfaceGui titles and column labels).
Content.Boards = {
	Live = { Title = "THIS ROUND", Name = "Player", Cycle = "Round", Best = "Best" },
	Global = { Title = "ALL-TIME TOP 10", Empty = "Be the first!", Rank = "#%d" }, -- %d = rank
	Jackpot = { Title = "REX JACKPOT", Hint = "Go GIANT and BONK the Rex!", Rampage = "x2 DURING RAMPAGE!" },
	Cycle = { Title = "HAUNT CYCLE", NextMedal = "Next medal: %s" }, -- %s = Cycle.NextMedal text
	Loading = "Loading...",
}

-- Roblox leaderstats names (player list).
-- Must match the server's fixed names (Registry STAT_ORDER: Points, Balls, Best).
Content.Leaderstats = {
	Points = "Points", -- this round's points
	Balls = "Balls", -- balls left this round
	Best = "Best", -- best round score
}

---------------------------------------------------------------------------------------------------
-- Rounds (rev 4, GDD 26.1-26.2). Countdown values (%s) are formatted with Cycle.Countdown ("0:20").
---------------------------------------------------------------------------------------------------
Content.Round = {
	Out = "OUT! Final: %s", -- 0 balls. %s = round score
	Winner = "WINNER: %s!", -- round end, 2+ players, to everyone. %s = winner name (truncated to 12)
	YouWin = "YOU WIN THE ROUND!", -- the winner's own banner (instead of Winner)
	Complete = "ROUND COMPLETE!", -- round end, solo (medal and best under it)
	NextRound = "NEXT ROUND %s", -- Intermission countdown (HUD and the terrace sign). %s = M:SS
	Live = "ROUND LIVE %s", -- the terrace sign during a round. %s = M:SS left
	WaitNext = "Next round in %s", -- late entry refused (< 90 s left). %s = M:SS
	Joined = "YOU'RE IN! 3 BALLS!", -- dropped into the launch lane (round start or late entry)
	BallLost = "BALL LOST! %d LEFT", -- a lost ball with balls to spare. %d = balls left
	LastBall = "LAST BALL!", -- one ball left
	Spectating = "Watching %s", -- OUT: the camera follows the leader. %s = leader name
	SpectateHint = "Tap to switch", -- under Spectating: tap to watch another player
	Board = { Title = "ROUND", Out = "OUT", Balls = "x%d" }, -- the live round board. %d = balls left
}

---------------------------------------------------------------------------------------------------
-- PvP (rev 4, GDD 26.5). Names truncated to 12.
---------------------------------------------------------------------------------------------------
Content.Pvp = {
	KnockoutBy = "KNOCKOUT! You bonked %s", -- the bumper. %s = victim name
	KnockedOut = "%s knocked you out!", -- the victim. %s = bumper name
	KnockoutPoints = "+%s", -- under KnockoutBy. %s = points ("5,000")
}

---------------------------------------------------------------------------------------------------
-- Spawn callouts (rev 4, GDD 26.7): a 2.5 s HUD callout when a tier 5+ ghost spawns.
---------------------------------------------------------------------------------------------------
Content.Callout = {
	Legendary = "LEGENDARY nearby!",
	Golden = "GOLDEN ghost!",
	Mythic = "MYTHIC ghost!",
}

---------------------------------------------------------------------------------------------------
-- Errors (the UI must never hide data loss).
---------------------------------------------------------------------------------------------------
Content.Errors = {
	DataNotSaved = "Progress can't be saved right now",
	BuyFailed = "Couldn't buy that. Try again!",
	NotEnough = "Not enough Fossils yet!",
	InviteUnavailable = "Invites aren't available right now",
	Generic = "Oops! Something went wrong. Try again!",
}

return Content
