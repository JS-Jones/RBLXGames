--!strict
--[[
	Models/Bartleby: the pompous toad, the fifth character, on the shared rig (owner: world-builder). Pure visuals.
	Art: assets/toad/build.py (Mortimer's rig and seat contact, Prudence's hands, waistcoat shape and Lap); frames
	and pivots: MeshNodes.Bartleby / MeshNodes.BartlebyPivots.

	Exactly Mortimer's API (see Models/Mortimer): Bartleby.Build(parent) -> Body with Pose, SetArm, SetReachSide,
	SetHolding, SetCurl, SetExpression (Theme.Walrus.Expressions), SetTalk (the wide jaw, node Muzzle, flaps),
	model, mouth, mesh. His bottle-cap crown is the Hat node (it slips like Mortimer's hat); the Cravat rides the
	body, the Lap (breeches) the seat. Poking: Body / Lap "Belly", Muzzle "Muzzle", Hat "Hat", Head "Head",
	ShinL / ShinR "Foot".
	Bartleby.Expressions, Bartleby.Nodes, Bartleby.PokeParts
]]
local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)

local Bartleby = {}

Bartleby.PokeParts = {
	Body = "Belly", Lap = "Belly", Muzzle = "Muzzle", Hat = "Hat", Head = "Head", ShinL = "Foot", ShinR = "Foot",
}

-- per-expression extras (degrees): the crown slips when he strains; his chin goes up when he is pleased
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { hat = -16, hatx = -8, pitch = 5 },
	Bend = { hat = -7 },
	Grab = { hat = 3 },
	NearMiss = { hat = 7 },
	Smash = { hat = -5, pitch = -5 },
	Tipped = { hat = 12, pitch = -10 },
	Floor = { hat = 5, pitch = 12 },
	Sulk = { hat = -3, pitch = 10 },
	Win = { hat = 6, pitch = 14 },
}

local MOSS = Color3.fromRGB(112, 150, 80)
local CREAM = Color3.fromRGB(240, 232, 212)
local COLORS: { [string]: Color3 } = {
	Hat = Color3.fromRGB(184, 124, 62), Cravat = Color3.fromRGB(170, 70, 46), Jumper = Color3.fromRGB(204, 152, 44),
	Body = CREAM, UpperL = CREAM, UpperR = CREAM, LowerL = CREAM, LowerR = CREAM, Lap = Color3.fromRGB(44, 78, 56),
	ShinL = CREAM, ShinR = CREAM,
}

export type Body = SeatedBody.Body

local C = SeatedBody.new({
	name = "Bartleby", nodes = (MeshNodes :: any).Bartleby, pivots = (MeshNodes :: any).BartlebyPivots,
	muzzle = "Muzzle", poke = Bartleby.PokeParts, colors = COLORS, skin = MOSS, extra = EXTRA,
	mouth = Vector3.new(0, 7.35, -1.8), bodyNodes = { "Cravat" }, rootNodes = { "Lap" },
})
Bartleby.Nodes = C.Nodes
Bartleby.Expressions = C.Expressions
Bartleby.Build = C.Build

return Bartleby
