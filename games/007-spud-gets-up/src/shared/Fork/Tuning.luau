--!strict
--[[
	Fork/Tuning: every number the fork simulation uses (design/advice.md, binding for M0). Owner: gameplay-engineer.
	Pure data. Units: studs, seconds, mass units (the chair = 1). The sim copies this table into sim.t at create, so the
	TunePanel can patch a live sim (Sim.setTuning) without touching these defaults. A patched sim is "tuned" and its
	checkpoints are never verified by the server.

	Tuning.Id   -- bump whenever a default or the checkpoint layout changes: checkpoints carry it
	Id 3 (2026-12-30, decision 14): the final checkpoint layout (Fork/Sim header): fixed 4-number records for dynamic
	polygons, digs stored in the polygon's own frame, the pinned / frozen / turn / summit rules, worldN.

	MEASURED (M0 tuning pass 2, 2026-12-30; tests/02, 07 and the offline bot):
	- Perfect standing vault (dig, wood): 7.3 studs of chair gain (was 10.7 at SliderForce 2.5). Pogo without HOLD:
	  6.3 on wood, 7.2 on metal, 7.4 on glass. So the highest hookable point from standing is about
	  2.9 + 7.4 + 9 = 19.3 studs above the floor you stand on; without a pogo, 2.9 + 9 = 11.9.
	- Ledge haul (dig on the top, pull): 4-14 stud ledges cleared by the bot in 0.6-1.6 s.
	- Floor haul (dig ahead, pull back): holds at 2, 6 and 12 studs/s of cursor (DigDriveCap 0.95).
	- Catch: falls up to 3 studs (19 studs/s) are caught; 4-6 rip (catch jerk); 8+ skid (approach > 30).
	- Ceiling: hanging loads a dig to 70 % (no Creak: Creak starts at 85 %); pull-ups hold at any cursor speed; a
	  swing of +-5 studs every 1 s or harder rips (jerk); a gentle +-3 every 2 s holds.
	- Cost: 5-8 us per step on a Roblox server.
	- Fling carry (tests/14_fling.luau, 2026-12-30): the widest gap the chair crosses and comes to rest on the far ledge
	  with HOLD up, from a ledge edge. Standing dig = one stroke from rest at the edge; running swing = rest 7.5-9 back,
	  dig ahead near the edge, haul in and vault over the dig (needs 9 studs of runway). Ordinary = what half of 117
	  sloppy copies clear (release +-0.1 s, stroke end +-0.5 studs).
	                 standing perfect / ordinary    running perfect / ordinary
	    level              16.5 / 15.0                   26.0 / 25.5
	    3 up               12.25 / 10.5                  21.5 / 21.0
	    4 up               10.75 / unreliable            20.75 / 20.0
	    8 up               none lands                    none lands (hook needed)
	    4 down             21.25 / 20.0                  30.75 / 30.0
	    8 down             25.0 / 23.0                   34.25 / 34.0
	  Size route flings at 70-80 % of the perfect number for the launch spot (gdd F4 caps gaps at 14).
]]

local Tuning = {
	Id = 3,

	-- Time
	Step = 1 / 240, -- one simulation step (s)
	InputEvery = 4, -- the aim is sampled once every 4 steps (60 Hz)
	MaxStepsPerFrame = 16, -- Sim.advance drops time beyond this (frame drops slow the sim, never explode it)
	AimQuant = 32, -- aim offsets are quantised to 1/32 stud

	-- World
	Gravity = 60, -- studs/s^2

	-- Chair (rigid body, rotates; pivot of the fork at its centre of mass)
	ChairMass = 1,
	ChairInertia = 2.2,
	ChairFriction = 0.8, -- the wheels don't roll (roots grew through them)
	ChairSpeedCap = 70, -- absolute
	RightingPeriod = 0.4, -- critically damped righting spring, about 0.4 s
	AngularDamping = 1.5, -- extra, per second
	ChairSpinCap = 12, -- rad/s
	-- Colliders in the chair frame (x right, y up, origin = centre of mass = fork pivot)
	ChairCircles = {
		{ x = -1.0, y = -2.4, r = 0.5 }, -- back wheel
		{ x = 1.0, y = -2.4, r = 0.5 }, -- front wheel
		{ x = 0.0, y = -1.05, r = 1.25 }, -- seat and Spud's body
		{ x = 0.15, y = 0.6, r = 0.85 }, -- Spud's head
	},
	RestHeight = 2.9, -- the centre of mass (= the fork's pivot, at Spud's hands) above a flat floor
	MouthX = 1.0,
	MouthY = 0.5,
	MouthRadius = 2.4, -- a cake whose centre comes this close is eaten (Spud leans in and chomps)

	-- Fork (a hinge plus a slider from the pivot; the aim is a world-frame offset from the pivot)
	ReachMin = 2.5,
	ReachMax = 9,
	HardMin = 2.0, -- rigid stops a little outside the drive range
	HardMax = 9.25,
	TipMass = 0.12,
	TipRadius = 0.3, -- the tines
	NeckRadius = 0.35,
	NeckBack = 1.0, -- the neck circle sits this far back from the tip, along the fork
	ShaftRadius = 0.25,
	ShaftFriction = 0.3,
	DriveOmega = 30, -- rad/s: the drive's stiffness as a natural frequency of the driven mass
	DriveDamping = 1.0, -- damping ratio
	SliderForce = 1.8, -- x m*g, along the fork (2.5 in the advice: cut to bring a perfect vault from 10.7 to 7.3 studs)
	HingeTorque = 2.2, -- x m*g*ReachMax; the tip force limit is this / current length
	DriveAngSpeed = 9, -- rad/s the drive target can turn
	DriveLinSpeed = 35, -- studs/s the drive target can extend or retract
	DriveMaxLead = 0.6, -- rad: the drive target never leads the real fork by more (no wind-up)
	DriveMaxLeadLen = 2, -- studs, the same for length
	TipSpeedCap = 110, -- relative to the chair

	-- HOLD (design/advice.md addendum)
	DigRange = 0.15, -- a tine within this of a grip surface can dig
	DigMaxApproach = 30, -- studs/s relative to the surface; faster hits skid
	DigNormalLimit = 1.6, -- x m*g pull straight out of the surface
	DigShearLimit = 3.2, -- x m*g along the surface
	DigLoadAvgSteps = 4,
	DigDriveCap = 0.95, -- while dug, the drive never loads the dig past this fraction of its limit, so your own pull
	-- never rips it: only swings, caught falls (the jerk), the rigid stop and rot do. 0 = the advisor's raw ellipse
	CatchGrace = 0.15, -- s after a dig forms before the force rule applies (the tines bite in); the jerk rule applies at once
	DigCreakAt = 0.85, -- load fraction that sends the Creak event (0.7 in the advice: plain hanging is 0.70)
	CatchJerk = 20, -- studs/s: the fork taut (in tension or on its stop) while the chair moves faster than this rips it
	RedigNeedsPress = true, -- after a rip, HOLD must be released and pressed again
	RotGrip = 1.5, -- s of grip before rot lets go
	RotCrumble = 1.0, -- s: the Crumble cue
	RotReset = 0.5, -- s off a rot patch resets its timer

	-- Cakes (pushed, dragged or hooked; never speared)
	CakeMass = 0.25,
	CakeHalfWidth = 0.55, -- a flat pill: two circles this far left and right of the centre
	CakeRadius = 0.5,
	CakeSpeedCap = 60,
	CakeFriction = 0.3, -- against terrain (the table)
	CakeDropBelow = 1.5, -- a cake this far below its spawn height is dropped (off its table)
	CakeRespawnSteps = 240,

	-- Rules that live inside the sim (decision 9; contract section 3)
	TurnMinFirst = 10, -- s: the first turn can't be skipped before this
	TurnMinSeen = 0.5, -- s: a seen turn skips after this
	TurnLength = 11, -- s: the turn ends by itself
	SummitMin = 12, -- s: the summit scene before STAY A WHILE
	SummitBoxHeight = 6, -- the chair's centre counts as in the summit box up to this above its floor
	RestAimX = 3, -- Sim.place: the fork's rest offset from the pivot (world frame)
	RestAimY = 1.5,

	-- Contacts
	Slop = 0.01,
	SleepSpeed = 0.05, -- studs/s; never sleeps while the aim moves
	SleepSteps = 60,
	LandMinAir = 12, -- steps airborne before a touch counts as a Land event
	LandMinSpeed = 6,

	-- Materials (data; the sim only reads these fields)
	-- kind: "grip" digs; "slip" never digs; "rot" digs then lets go; "spring" and "moving" are M1 hooks (grip for now)
	Materials = {
		wood = { friction = 0.9, kind = "grip" },
		soil = { friction = 0.95, kind = "grip" },
		fabric = { friction = 0.9, kind = "grip" },
		cake = { friction = 0.9, kind = "slip" }, -- the tines sink into the frosting: press and pull to drag
		glass = { friction = 0.15, kind = "slip" },
		metal = { friction = 0.25, kind = "slip" },
		wet = { friction = 0.08, kind = "slip" },
		rot = { friction = 0.7, kind = "rot" },
		spring = { friction = 0.85, kind = "spring", restitution = 0.6 },
	},
}

return Tuning
