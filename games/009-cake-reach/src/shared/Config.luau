--!strict
--[[
	Config: every feel and rule number for the prototype (gameplay engineer). One table, read live every frame, so the
	Studio tune panel can patch it in place. Characters never change these: every body uses the same rig numbers.

	Units: studs, seconds, studs/s. The floor top is y = 0; the seated character is on the right facing -X; the
	camera looks toward -Z.
]]

local Config = {
	Id = "proto-2",

	-- The play plane (owner, decision 9): the hand, fork, cake, plate, table, rug, crate, china and lamp move only
	-- left-right and up-down on the plane z = PlaneZ, and only turn within it (PlaneConstraint + an axis-locked
	-- AlignOrientation on every body: real contacts, stacking, tipping and sliding, no position resets). The mouse
	-- ray maps onto the same plane. Between his mouth (z = HipZ) and his reaching shoulder (HipZ + ShoulderSide).
	PlaneZ = 1.6,
	PlaneLock = true,

	-- Sizes the sculptor builds the real models from (studs). The fork's head must fit the table's rails with room:
	-- tines resting on the floor or rug stand ForkTineRise tall, taller than RailGap, so they catch the low rail
	-- instead of slipping under it; the tine gaps are wider than the rail so a rail can sit between tines.
	TableW = 4.6, -- along X (toward the chair): wide, so the cake on its far half is well beyond the near rail
	TableD = 3.0, -- along Z (depth); the gap between the legs leaves the fork head room on both sides
	TableTopY = 2.6, -- top surface above the floor it stands on
	TableTopThick = 0.3,
	LipDepth = 0.35, -- the apron under the top's edge hangs this far below the top
	LipInset = 0.15, -- the apron sits this far in from the top's edge (the overhang tines catch under)
	LegSize = 0.3,
	RailGap = 0.1, -- clear gap between the floor and the bottom of the low rail (tines can't slip under it)
	RailThick = 0.35, -- the low rail's height (and depth): taller than a tine, so tines catch instead of riding over
	TableDensity = 0.9,
	CatHopX = 16, CatHopY = 15, -- Biscuit: a poked cat hops this way (toward him, up), still asleep
	CatRest = 0.8, -- ... at most once in this many seconds
	TrainFar = -7.0, TrainNear = -2.0, -- The Birthday Express: the track's two ends (the wagon's middle)
	TrainSpeed = 1.5, TrainPause = 1.5, TrainForce = 250, -- studs/s, seconds waiting at each end, the motor's pull
	RingEvery = 2, RingCount = 40, RingPause = 4, -- Ring Ring: seconds between rings, rings before the caller gives up, seconds until they try again
	WhistleEvery = 1.5, PokeSwitch = 2.5, -- Whistle Stop: seconds between whistles; the tines must touch the switch at least this fast (studs/s)
	ParcelEvery = 3.2, ParcelWarn = 0.9, ParcelAir = 1.05, ParcelFloat = 0.62, CatchCount = 3, -- Catch!: seconds between throws, the wind-up, flight time, how much of gravity a parcel shrugs off, catches needed
	BellPull = 1.2, BellSpring = 60, -- Knock Knock: how far down the bell ring must be pulled (studs), and how stiff its cord is
	TossCount = 3, TubX = -4.6, -- Bath Time: fruits needed in the tub, and where it stands
	SashSpeed = 12, BookBack = 1.2, -- Shut It: how hard a book must hit the window; seconds until a thrown book is replaced
	-- The chair shimmy (Sim/Shimmy.luau): half the distance between its leg pairs, the angle it tips over at, how hard he
	-- leans, how hard the weight pulls back, damping, studs moved per radian tipped; seconds on the floor after a fall, studs lost
	ShimmyBase = 2.3, ShimmyTip = 28, ShimmyPush = 2.75, ShimmyWeight = 2.2, ShimmyDamp = 3, ShimmyStride = 4.5, ShimmyDown = 1.8, ShimmyLose = 2,
	ShimmyIntro = 6, ShimmyTurn = 1.1, -- the camera's look at the far wall and back, then he hops the chair round
	PhoneX = 31.6, PhoneY = 6.7, -- the telephone's hook on the right end wall
	ChairStop = 26.3, -- where the chair is near enough to take the receiver
	CordLen = 7, -- the telephone's curly cord
	EarBack = 0.9, EarUp = 1.1, EarReach = 1.6, -- the ear from his mouth, and how near the handset must come
	GustEvery = 7, GustLen = 1.5, GustWarn = 1.2, GustPush = 11, -- The Open Window: seconds between gusts, how long, the curtain's warning, studs/s^2 on the table
	CastorFriction = 0.067, -- On Castors: with weight 100 against the floor this rolls on about 3 studs after a pull
	TableFootFriction = 0.7, -- felt feet: about 0.56 on the rug, 0.4 on the floor; dragged low it slides smoothly, yanked by the lip it can tip
	ChairSeatY = 2.1, -- the captain's chair: seat top above the floor
	ChairW = 7.4, -- outside width across the arms (Mortimer's belly is 6.4 wide)
	ChairD = 5.4,
	ChairArmY = 3.2, -- armrest top
	ChairBackY = 6.0, -- top of the back rail
	ForkLen = 7.3, -- handle end to tine tips (decision 10: at full lean and stretch the tines only just catch the near rail)
	ForkHeadW = 1.4,
	ForkHeadL = 2.4, -- neck + dished palm + tines
	ForkTineThick = 0.14,
	ForkTineCurve = 15, -- degrees the last part of each tine turns up
	ForkTineRise = 0.36, -- a tine's height off the floor at its upturned tip (must exceed RailGap)
	ForkHeadDensity = 4,

	-- The layout along the play plane (x; the chair is at HipX): the table stands on the far end of the rug by the
	-- left wall (x = -10), the cake on its far half, so only a dragged table brings it in; the rug's near end is
	-- only just within reach of a fully leaning hand.
	TableX = -7.3, -- at full length the tines get about 0.3 studs behind the low rail (owner: just barely in reach)
	
	CakeOnTable = -1.3, -- the plate's centre from the table's centre (negative = away from him)
	RugLen = 12.1, -- its far end just short of the wall, past the table's far feet
	RugNearX = 2.3,
	StandH = 1.87, -- level 3's glass cake stand: base, stem and dish (the cake sits on top)
	ForkStandX = 3.3, ForkStandY = 0.35, -- the fork waits upright in an umbrella stand by his knees, handle up: no reaching down or back

	-- World
	Gravity = 110, -- slower than Roblox's 196: big, heavy, stop-motion objects

	-- The shared rig (every character uses it; bodies are only visuals on top)
	HipX = 7.6, HipY = 2.7, HipZ = -1.1, -- the hip (the chair's centre; Mortimer's rig origin)
	LeanPivotForward = 0.3, LeanPivotY = 2.1, -- he bends at the hips: his bottom stays on the cushion (owner: never tip out of the chair)
	TorsoLen = 2.5, -- hip to shoulder
	UpperArm = 3.2,
	ForeArm = 3.4,
	ArmTuck = 1, -- owner: no arm stretching (and no shrinking): one length, always
	ArmStretch = 1,
	ShoulderSide = 2.55, -- the reaching shoulder sits this far toward the camera (+Z)
	MaxLean = 16, -- degrees the torso may tip toward the hand
	BellyForward = 1.0, BellyUp = 0.7, BellyR = 3.0, -- the belly sphere (from the hip, leaning with him): the hand stays outside it
	MouthForward = 1.6, MouthUp = 3.55, -- the mouth from the hip, leaning with him
	ReachSlack = 0.97, -- the hand target stays inside this fraction of full reach

	-- The hand (a physical sphere driven by a spring)
	HandRadius = 0.45,
	HandMass = 2,
	HandForce = 2600, -- max pull: heavy things lag behind and swing
	HandResponse = 22, -- spring speed (AlignPosition responsiveness)
	HandMaxSpeed = 45,
	HandTorque = 4000,

	-- Grabbing
	GrabRadius = 0.85, -- how far past the hand surface a thing counts as touched (generous: the mirror can't judge grabs)
	LongTorque = 3500, -- how hard a held long object is kept pointing along the arm (the tip sags when it's heavy)
	LongResponse = 20,
	GripReachMin = 2.8, -- holding the fork, the hand stays this far out from the shoulder; nearer, the grip slides
	GripSlideSpeed = 5, -- studs/s the grip slides along the shaft (he takes the fork in hand over hand)
	LongGrabBonus = 0.5, -- the fork counts as this much nearer the hand than it is (it wins over the rug under it)
	PullStroke = 2.0, -- while caught, the hand comes in at most this far: then let go, reach, catch again
	PullWobbleSpeed = 3.5, -- the table pulled faster than this (studs/s) makes the cake wobble (a warning)
	PullFlingSpeed = 5.2, -- ... faster than this for PullFlingTime flings the cake off (a hard yank: funny, never silent)
	PullFlingTime = 0.12,
	CatchSlack = 0.7, -- a caught fork lets go when pushed toward the table this much past the catch
	CatchLift = 0.9, -- ... or when the tines are lifted this far above the caught rail's top
	LongDroop = 0, -- degrees a held long object tips below the arm line at full stretch (the wrist lets the tip drop)
	DragHold = true, -- big things (rug, trolley) are held on a pivot, not rigidly

	-- Throwing: a flick counts by its fastest moment just before the release (not the instant of letting go, when
	-- the hand has often slowed), times the boost. A gentle let-go stays gentle.
	ThrowBoost = 1.7,
	ThrowWindow = 0.2, -- seconds looked back for the fastest moment
	ThrowMin = 9, -- slower than this is putting down, not throwing
	ThrowMax = 65, -- studs/s, the hardest throw
	CarryGrip = 120, -- how firmly things ride a table, rug or train being pulled (per second): the table lurches, they must not lag

	-- Smashing
	SmashSpeed = 18, -- a breakable smashes when its velocity changes by this much in one frame (not while in the hand)
	SmashGrace = 1.2, -- seconds after a reset when nothing can smash (the room settles)
	ShardsPerPiece = 6,
	MaxShards = 90, -- the oldest shards are cleared past this

	-- Fork spear: the tines stick into the cake when they hit it this fast
	SpearSpeed = 7.5,
	SpearBreakAccel = 1000, -- a jerk that accelerates the tines this hard (studs/s^2) tears the cake off the fork

	-- Rules
	MouthReach = 1.7, -- the cake within this of the mouth (seen on the play plane) wins
	MouthReachFork = 3.9, -- ... and this far when the cake is on the tines (the fork is too long to bring its tip right to his mouth: he leans in and bites)
	FloorTouch = 0.12, -- the cake within this of the floor or rug loses
	LoseBeat = 1.4, -- the beat after a drop before the reset
	ResetTime = 2.0, -- the drop-to-playable time in total
	WinHold = 0, -- the cake only has to touch the mouth zone (a flung cake counts)

	-- Camera
	CamFov = 34,
	CamPushIn = 0.22, -- 0..1 of the way toward the mouth when the cake is close
	CamPushDist = 5, -- the cake within this of the mouth starts the push-in

	-- Input
	MouseDepthRate = 6, -- how fast the hand slides to the depth of what's under the cursor
	TouchGain = 1.35, -- relative drag: screen px of cursor per px of finger
	PadSpeed = 0.9, -- gamepad: screen heights per second at full stick
}

return Config
