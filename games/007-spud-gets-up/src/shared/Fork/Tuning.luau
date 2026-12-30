--!strict
--[[
	Fork/Tuning: every number the fork simulation uses (design/advice.md, binding for M0). Owner: gameplay-engineer.
	Pure data. Units: studs, seconds, mass units (the chair = 1). The sim copies this table into sim.t at create, so the
	TunePanel can patch a live sim (Sim.setTuning) without touching these defaults. A patched sim is "tuned" and its
	checkpoints are never verified by the server.

	Tuning.Id   -- bump whenever a default changes: checkpoints carry it, Verify rejects a mismatch
]]

local Tuning = {
	Id = 1,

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
	SliderForce = 2.5, -- x m*g, along the fork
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
	DigDriveCap = 0, -- 0 = off (the advisor's rules). > 0: while dug, the drive never loads the dig past this fraction
	-- of its limit, so only falls, the rigid stop and rot rip it (a feel option for the TunePanel; see the M0 report)
	CatchGrace = 0.15, -- s after a dig forms before the force rule applies (the tines bite in); the jerk rule applies at once
	DigCreakAt = 0.7, -- load fraction that sends the Creak event
	CatchJerk = 20, -- studs/s: the fork braking the chair (taut) while it moves faster than this rips the dig out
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
