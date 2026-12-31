--!strict
--[[
	Config: every feel and rule number for the prototype (gameplay engineer). One table, read live every frame, so the
	Studio tune panel can patch it in place. Characters never change these: every body uses the same rig numbers.

	Units: studs, seconds, studs/s. The floor top is y = 0; the seated character is on the right facing -X; the
	camera looks toward -Z.
]]

local Config = {
	Id = "proto-1",

	-- World
	Gravity = 110, -- slower than Roblox's 196: big, heavy, stop-motion objects

	-- The shared rig (every character uses it; bodies are only visuals on top)
	HipX = 8.6, HipY = 2.7, HipZ = 0.4, -- the seat pivot the torso leans around
	TorsoLen = 2.5, -- hip to shoulder
	UpperArm = 2.5,
	ForeArm = 2.7,
	ShoulderSide = 0.9, -- the reaching shoulder sits this far toward the camera (+Z)
	MaxLean = 78, -- degrees the torso may tip from upright toward the hand
	BellyX = 7.25, BellyY = 3.1, BellyR = 1.55, -- the hand target is kept outside the belly
	ReachSlack = 0.97, -- the hand target stays inside this fraction of full reach

	-- The hand (a physical sphere driven by a spring)
	HandRadius = 0.45,
	HandMass = 2,
	HandForce = 2600, -- max pull: heavy things lag behind and swing
	HandResponse = 22, -- spring speed (AlignPosition responsiveness)
	HandMaxSpeed = 45,
	HandTorque = 4000,

	-- Grabbing
	GrabRadius = 0.75, -- how far past the hand surface a thing counts as touched
	LongTorque = 1600, -- how hard a held long object is kept pointing along the arm (the tip sags when it's heavy)
	LongResponse = 12,
	LongDroop = 22, -- degrees a held long object tips below the arm line at full stretch (the wrist lets the tip drop)
	DragHold = true, -- big things (rug, trolley) are held on a pivot, not rigidly

	-- Throwing: the release keeps the physical velocity; this adds a small boost along it
	ThrowBoost = 1.15,

	-- Smashing
	SmashSpeed = 22, -- a breakable smashes when its velocity changes by this much in one frame (not while in the hand)
	SmashGrace = 1.2, -- seconds after a reset when nothing can smash (the room settles)
	ShardsPerPiece = 6,
	MaxShards = 90, -- the oldest shards are cleared past this

	-- Fork spear: the tines stick into the cake when they hit it this fast
	SpearSpeed = 9,
	SpearBreakAccel = 1000, -- a jerk that accelerates the tines this hard (studs/s^2) tears the cake off the fork

	-- Rules
	MouthReach = 1.7, -- the cake within this of the mouth wins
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
