--!strict
--[[
	Models/Dolores: the grand opera-diva hippo, the sixth character, on the shared rig (owner: world-builder). Pure
	visuals. Art: assets/hippo/build.py (Mortimer's rig and seat contact, Prudence's hands and Lap); frames and
	pivots: MeshNodes.Dolores / MeshNodes.DoloresPivots.

	Exactly Mortimer's API (see Models/Mortimer): Dolores.Build(parent) -> Body with Pose, SetArm, SetReachSide,
	SetHolding, SetCurl, SetExpression (Theme.Walrus.Expressions), SetTalk (the big Muzzle flaps), model, mouth, mesh.
	Her jewelled turban is the Hat node (it slips like Mortimer's hat) and its feather plume the Bobble (it wobbles);
	the Boa rides the body, the Lap (her gown over her knees) the seat. Poking: Body / Lap "Belly", Muzzle "Muzzle",
	Hat / Bobble "Hat", Boa "Scarf", Head "Head", ShinL / ShinR "Foot".
	Dolores.Expressions, Dolores.Nodes, Dolores.PokeParts
]]
local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)

local Dolores = {}

Dolores.PokeParts = {
	Body = "Belly", Lap = "Belly", Muzzle = "Muzzle", Hat = "Hat", Bobble = "Hat", Boa = "Scarf", Head = "Head",
	ShinL = "Foot", ShinR = "Foot",
}

-- per-expression extras (degrees): the turban slips, the plume sways, her chin lifts like a diva's
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { hat = -10, hatx = -5, bobble = -22, pitch = 4 },
	Bend = { hat = -5, bobble = -12 },
	Grab = { hat = 2, bobble = 10 },
	NearMiss = { hat = 5, bobble = 22, pitch = 6 },
	Smash = { hat = -4, bobble = -10, pitch = -5 },
	Tipped = { hat = 9, pitch = -8 },
	Floor = { hat = 4, bobble = 14, pitch = 14 },
	Sulk = { hat = -2, pitch = 12 },
	Win = { hat = 4, bobble = 24, pitch = 16 },
}

local SKIN = Color3.fromRGB(138, 126, 150)
local MIDNIGHT = Color3.fromRGB(32, 40, 92)
local CREAM = Color3.fromRGB(244, 236, 216)
local COLORS: { [string]: Color3 } = {
	Muzzle = Color3.fromRGB(178, 166, 186), Hat = Color3.fromRGB(26, 104, 108), Bobble = CREAM, Boa = CREAM,
	Jumper = MIDNIGHT, Lap = MIDNIGHT, LowerL = CREAM, LowerR = CREAM, TipL = CREAM, TipR = CREAM,
	ShinL = SKIN, ShinR = SKIN, LidL = Color3.fromRGB(26, 104, 108), LidR = Color3.fromRGB(26, 104, 108),
}

export type Body = SeatedBody.Body

local C = SeatedBody.new({
	name = "Dolores", nodes = (MeshNodes :: any).Dolores, pivots = (MeshNodes :: any).DoloresPivots,
	muzzle = "Muzzle", poke = Dolores.PokeParts, colors = COLORS, skin = SKIN, extra = EXTRA,
	mouth = Vector3.new(0, 7.2, -2.0), bodyNodes = { "Boa" }, rootNodes = { "Lap" },
})
Dolores.Nodes = C.Nodes
Dolores.Expressions = C.Expressions
Dolores.Build = C.Build

return Dolores
