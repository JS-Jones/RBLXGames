--!strict
--[[
	Config: every gameplay number for Fork It Over! (game 008). Owner: gameplay-engineer.
	Units are studs and seconds in the table's own frame (design/contract.md "Table space"):
	x = across, z = along, top surface = y 0. Side 1 sits at z = -SeatZ facing +z, side 2 at +SeatZ facing -z.
	Each comment says what the number FEELS like, so tuning stays readable.
]]

local Config = {}

Config.Table = {
	HalfWidth = 5, -- cake centre past |x| 5 = off the side = SPLAT
	HalfLength = 10, -- cake centre past |z| 10 = off the end = SPLAT (a flick that overshoots your plate)
	SeatZ = 12, -- where each player sits
	PlateZ = 7.5, -- side 1 scores at z <= -7.5, side 2 at z >= 7.5 (the plate zone is 2.5 deep: aim a flick)
	Reach = 16, -- tip distance from your pivot: you reach 5 studs past the middle, never the other plate
	ReachMin = 3, -- the fork can't fold closer than this to you (you can still drag onto your own plate)
	PivotZ = 11, -- your shoulder/pivot along z (side 1 at -11, side 2 at +11)
	PivotY = 2, -- pivot height above the table (visual only)
}

Config.Duel = {
	Step = 1 / 60, -- fixed sim step
	PointsToWin = 3, -- first to 3 cakes wins the match
	CakeTime = 30, -- seconds per cake; on time-out the cake goes to whichever half it's on
	CentreBand = 0.5, -- |z| below this on time-out = dead centre = replay the cake, nobody scores
	Countdown = 3, -- "3, 2, 1, FORK!" before every match
	PointPause = 2.5, -- the munch / splat moment between cakes (forks frozen)
	OverPause = 0, -- the sim stays "over" until the server resets it (rematch)
	CakeKinds = { "strawberry", "chocolate", "lemon", "mint" }, -- a fresh cake each point (world-builder's Cake.build)
}

Config.Fork = {
	Speed = 26, -- tip speed with the fork up, studs/s: snappy, crosses the table in ~0.5 s
	SpeedDown = 12, -- tip speed while held down on the table and not hooked: a dragging tine feels heavy
	Accel = 160, -- how fast the tip gets up to speed: high = responsive, low = floaty
	StabRate = 9, -- down goes 0 -> 1 in ~0.11 s: a quick, readable stab
	LiftRate = 9, -- and back up as fast
	HookRadius = 1.3, -- tip within 1.3 studs of the cake centre when the stab lands = hooked (the cake is ~3 wide)
	HookMinGrip = 0.2, -- you need at least 20% grip to hook: an exhausted hand has to rest first
}

Config.Grip = {
	DrainHold = 0.04, -- per s, just holding a hooked cake (25 s solo hold, never the limit alone)
	DrainPull = 0.08, -- per s at full pull effort, extra
	DrainTug = 0.14, -- per s at full effort while BOTH are hooked: a full-strength tug lasts ~2.5-3.5 s
	Leverage = 1.0, -- drain x (1 + Leverage * extension): reaching far strains you, near your plate you're strong.
	-- This is the anti-stalemate rule: whoever falls behind drains faster, so equal tugs tip over and resolve.
	Regen = 0.45, -- per s while not hooked: ~2 s from empty to full, so releasing early is a real choice
	StrengthMin = 0.45, -- pull strength at 0 grip (x of full): a tired hand still pulls, just weaker
	PopStun = 1.0, -- grip hits 0: the fork pops out and can't stab for 1 s (your opening, or theirs)
	ReleaseLock = 0.2, -- after letting go you can't re-hook for 0.2 s (no hook/unhook spam)
}

Config.Cake = {
	DragSpeed = 5, -- a solo hooked drag at full effort, studs/s: centre to your plate in ~1.5 s
	PullRange = 2.5, -- target this far from the cake (or more) = full effort; closer = gentler, saves grip
	Accel = 18, -- how fast the cake follows the pull: weighty but not sluggish
	Friction = 6, -- loose cake slows by 6 studs/s per s: a 9 studs/s flick slides ~6.75 studs
	FlickBoost = 1.8, -- release while pulling: the cake shoots on at 1.8x its speed (too fast = SPLAT)
	ScoreSpeed = 1.5, -- a loose cake scores once it's in a plate zone and slower than this
	Wobble = 0.35, -- random jitter (studs/s) during a tug, seeded: two dead-equal tugs still tip one way
	SpinRate = 0.6, -- visual spin (rad per stud travelled sideways)
	Radius = 1.5, -- visual / knock size
}

Config.Knock = {
	Speed = 18, -- your tip must move at least this fast (a real wind-up swing, not a nudge)
	Radius = 1.4, -- swept tip passing within this of their hooked tip = KNOCK
	Stun = 0.6, -- the knocked fork can't stab for 0.6 s
	Cooldown = 2.5, -- one knock per 2.5 s: a weapon you time, not spam
	Bump = 2.5, -- the cake gets nudged this fast in the swing direction
}

Config.Net = {
	InputRate = 30, -- client sends at most 30 inputs/s (server drops more: budget below)
	InputBurst = 45, -- token bucket size: lag bursts are fine, floods are dropped
	StateRate = 30, -- server snapshots per second to the two seats and nearby watchers
	WatchRadius = 60, -- watchers within 60 studs of a table get its state
	ActionCooldown = 0.5, -- DuelAction ("rematch" | "leave") at most twice a second
}

Config.Match = {
	Tables = 6,
	BotFillDelay = 5, -- seated alone this long = a bot sits opposite
	RematchWindow = 15, -- after a match both sides have 15 s to press Rematch, then the table resets
	BotRematchDelay = 1.5, -- the bot always wants a rematch, after this beat
	StandUpCooldown = 1.5, -- after leaving a seat you can't instantly re-sit (no seat spam)
}

-- Bots: same inputs and limits as a player. Skill 0..1 interpolates every number below (Lo at 0, Hi at 1).
Config.Bot = {
	StartSkill = 0.375, -- a new player's bot: tuned so a simulated beginner wins ~60% (tests/03_beginner)
	StepUp = 0.04, -- you beat the bot: next bot is this much better
	StepDown = 0.06, -- the bot beat you: next is this much easier (1.5x StepUp -> settles at a 60% player win rate)
	Reaction = { Lo = 0.55, Hi = 0.14 }, -- seconds behind what's happening (it sees an old snapshot)
	AimError = { Lo = 1.1, Hi = 0.25 }, -- studs of aim wobble, re-rolled every decision
	StabDelay = { Lo = 0.35, Hi = 0.04 }, -- hesitation over the cake before stabbing
	Decide = { Lo = 0.3, Hi = 0.1 }, -- seconds between decisions
	ReleaseAt = { Lo = 0.0, Hi = 0.3 }, -- lets go of a losing tug at this grip (0 = never, pops instead)
	KnockChance = { Lo = 0, Hi = 0.3 }, -- per decision while the rival is hooked and it isn't
	FlickChance = { Lo = 0, Hi = 0.6 }, -- per solo drag, tries a flick instead of dragging all the way
	FlickError = { Lo = 2.5, Hi = 0.6 }, -- studs of error in where it thinks a flick will stop
	Names = { "Crumbs", "Sprinkles", "Muffin", "Biscotti", "Truffle", "Macaron", "Pudding", "Scone" },
	NameSuffix = " [BOT]", -- every bot's name says it's a bot
}

-- A simulated beginner for tests/14: slow, sloppy, no tactics (never releases, flicks or knocks).
Config.Beginner = {
	Reaction = 0.35,
	AimError = 0.7,
	StabDelay = 0.2,
	Decide = 0.2,
	ReleaseAt = 0,
	KnockChance = 0,
	FlickChance = 0,
	FlickError = 2,
}

Config.Data = {
	StoreName = "ForkDuel_v1",
	Defaults = { wins = 0, played = 0, botSkill = 0.375 },
}

return Config
