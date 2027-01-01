--!strict
--[[
	Models/Mortimer: the starter walrus as a Body on the shared rig (owner: world-builder). Pure visuals: anchored,
	no collisions. Art: assets/walrus/build.py (meshes); frames and pivots: MeshNodes.luau.

	Mortimer.Build(parent: Instance): Body
		Same shape as Sim/Bodies' bodies ({ model, mouth, parts, Pose }), so Bodies can return it for "Mortimer".
		Builds at once with plain ellipsoids (the fallback) and swaps in the meshes when Assets.Mortimer lands.
	body:Pose(pose: IK.Pose)
		Per frame. Uses pose.hip, torsoDir (the whole body leans about the seat's front edge), shoulder / elbow /
		hand (the reaching flipper), headLook, lean, stretch. The reaching side is the flipper whose shoulder is
		nearer pose.shoulder (or body:SetReachSide). The other flipper rests on his belly unless body:SetArm drives it.
		The legs swing a little when idle, lift and splay when he strains (clip-tested in assets/walrus/cliptest.py).
	body:SetArm(side, arm?)           side 1 = his right (+X in the model, away from the camera), -1 = his left.
	                                  arm = { shoulder, elbow, hand: Vector3, holding: boolean?, curl: number? }
	                                  drives that flipper every frame (both flippers use the same arm function: reach,
	                                  clay stretch, curl round a grip). nil = back to the pose / rest.
	body:SetReachSide(side?)          which flipper follows pose.shoulder/elbow/hand (nil = automatic)
	body:SetHolding(on, side?)        the hand holds something: the paddle curls 80 deg round the hand sphere, which
	                                  looks right anywhere along the fork's shaft (the grip slides; the curl follows)
	body:SetCurl(deg?, side?)         override the curl (nil = automatic: 80 holding, 12 open)
	body:SetExpression(name)          Theme.Walrus.Expressions: Idle, Bored, Strain, Bend, Grab, NearMiss, Smash,
	                                  Tipped, Floor, Sulk, Win (lids, brows, moustache puff, tusks, hat slip, head pitch)
	body:SetTalk(amount)              0..1: gibberish talking. The moustache (muzzle) flaps and the brows bob every
	                                  frame; only CFrames change, so it is cheap.
	Poking: these parts have CanQuery = true and a "Poke" attribute the client can raycast for:
	                                  Body "Belly", Moustache "Muzzle", Hat / Bobble "Hat", TuskL / TuskR "Tusk",
	                                  ShinL / ShinR "Foot", Head "Head". Everything else: CanQuery false.
	body.model: Model, body.mouth: Vector3, body.mesh: boolean (true once the meshes are in)
	Mortimer.Expressions, Mortimer.Nodes, Mortimer.PokeParts
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Mortimer = {}
Mortimer.PokeParts = {
	Body = "Belly", Moustache = "Muzzle", Hat = "Hat", Bobble = "Hat", TuskL = "Tusk", TuskR = "Tusk",
	ShinL = "Foot", ShinR = "Foot", Head = "Head",
}

-- per-expression extras beyond lids / brow / moustache (degrees): tusks forward, hat slip, bobble, head pitch
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { tusks = 8, hat = -16, hatx = -8, bobble = -25, pitch = 6 },
	Bend = { tusks = 4, hat = -6, bobble = -10 },
	Grab = { hat = 3, bobble = 8 },
	NearMiss = { hat = 5, bobble = 15 },
	Smash = { tusks = -3, hat = -4, pitch = -6 },
	Tipped = { hat = 8, pitch = -10 },
	Floor = { hat = 4, bobble = 10, pitch = 14 },
	Sulk = { hat = -3, pitch = -8 },
	Win = { tusks = 3, hat = 6, bobble = 20, pitch = 10 },
}

local CORD = Color3.fromRGB(118, 78, 48)
local COLORS: { [string]: Color3 } = {
	Moustache = Theme.Walrus.Muzzle, TuskL = Theme.Walrus.Tusk, TuskR = Theme.Walrus.Tusk, Hat = Theme.Walrus.Hat,
	Bobble = Theme.Walrus.Hat, Jumper = Color3.fromRGB(40, 52, 78), ThighL = CORD, ThighR = CORD, ShinL = CORD,
	ShinR = CORD, LidL = Theme.Walrus.Crease, LidR = Theme.Walrus.Crease, BrowL = Theme.Walrus.Crease,
	BrowR = Theme.Walrus.Crease,
}

export type Body = SeatedBody.Body
export type Arm = SeatedBody.Arm

local C = SeatedBody.new({
	name = "Mortimer", nodes = (MeshNodes :: any).Mortimer, pivots = (MeshNodes :: any).Pivots, muzzle = "Moustache",
	poke = Mortimer.PokeParts, colors = COLORS, skin = Theme.Walrus.Hide, extra = EXTRA, mouth = Vector3.new(0, 6.5, -1.7),
})
Mortimer.Nodes = C.Nodes
Mortimer.Expressions = C.Expressions
Mortimer.Build = C.Build

return Mortimer
