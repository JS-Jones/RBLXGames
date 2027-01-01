--!strict
--[[
	Models/Prudence: the hedgehog lady, the second character, on the shared rig (owner: world-builder). Pure visuals.
	Art: assets/prudence/build.py (her rig, seat contact and arm / leg lengths are Mortimer's); frames and pivots:
	MeshNodes.Prudence / MeshNodes.PrudencePivots.

	Exactly Mortimer's API (see Models/Mortimer): Prudence.Build(parent) -> Body with Pose, SetArm, SetReachSide,
	SetHolding, SetCurl, SetExpression (Theme.Walrus.Expressions), SetTalk (the Muzzle flaps), model, mouth, mesh.
	Her extras: the Glasses slide down her snout when she strains; the Quills bristle (tip back) on Strain / NearMiss.
	Her skirt is one Lap node on the seat (root frame; no thigh nodes), so the legs always read as attached.
	Poking: Body "Belly", Lap "Belly", Muzzle "Muzzle", Quills "Quills", Glasses "Glasses", ShinL / ShinR "Foot", Head "Head".
	Prudence.Expressions, Prudence.Nodes, Prudence.PokeParts
]]
local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)

local Prudence = {}

Prudence.PokeParts = {
	Body = "Belly", Muzzle = "Muzzle", Quills = "Quills", Glasses = "Glasses", ShinL = "Foot", ShinR = "Foot",
	Head = "Head", Lap = "Belly",
}

-- per-expression extras (glasses slip in 1/100 stud steps along the snout, quill bristle and head pitch in degrees)
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { glasses = 8, quills = 6, pitch = 6 },
	Bend = { glasses = 5, quills = 3 },
	NearMiss = { glasses = 3, quills = 9 },
	Smash = { quills = 5, pitch = -6 },
	Tipped = { glasses = 10, pitch = -10 },
	Floor = { glasses = 4, pitch = 14 },
	Sulk = { pitch = -8 },
	Win = { quills = 4, pitch = 10 },
}

local CREAM = Color3.fromRGB(232, 214, 184)
local PLUM = Color3.fromRGB(92, 44, 72)
local TWEED = Color3.fromRGB(62, 70, 92)
local MOSS = Color3.fromRGB(102, 110, 80)
local QUILL = Color3.fromRGB(104, 88, 76)
local COLORS: { [string]: Color3 } = {
	Head = CREAM, Muzzle = CREAM, Quills = QUILL, Glasses = Color3.fromRGB(70, 38, 22), Jumper = PLUM,
	UpperL = PLUM, UpperR = PLUM, LowerL = PLUM, LowerR = PLUM, Lap = TWEED, ShinL = MOSS,
	ShinR = MOSS, LidL = QUILL, LidR = QUILL, BrowL = Color3.fromRGB(196, 192, 184), BrowR = Color3.fromRGB(196, 192, 184),
	TipL = Color3.fromRGB(118, 92, 80), TipR = Color3.fromRGB(118, 92, 80),
}

export type Body = SeatedBody.Body

local C = SeatedBody.new({
	name = "Prudence", nodes = (MeshNodes :: any).Prudence, pivots = (MeshNodes :: any).PrudencePivots,
	muzzle = "Muzzle", poke = Prudence.PokeParts, colors = COLORS, skin = QUILL, extra = EXTRA,
	mouth = Vector3.new(0, 6.8, -1.7), rootNodes = { "Lap" },
})
Prudence.Nodes = C.Nodes
Prudence.Expressions = C.Expressions
Prudence.Build = C.Build

return Prudence
