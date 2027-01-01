--!strict
--[[
	Models/Pip: the penguin chick, the third character, on the shared rig (owner: world-builder). Pure visuals.
	Art: assets/penguin/build.py (Mortimer's rig and seat contact, Prudence's paws and Lap); frames and pivots:
	MeshNodes.Pip / MeshNodes.PipPivots.

	Exactly Mortimer's API (see Models/Mortimer): Pip.Build(parent) -> Body with Pose, SetArm, SetReachSide,
	SetHolding, SetCurl, SetExpression (Theme.Walrus.Expressions), SetTalk (the beak, node Muzzle, flaps), model,
	mouth, mesh. Extra nodes: Tufts ride the head, the Scarf rides the leaning body, the Lap (romper shorts) the seat.
	Poking: Body / Lap "Belly", Muzzle "Muzzle", Tufts "Head", Head "Head", Scarf "Scarf", ShinL / ShinR "Foot".
	Pip.Expressions, Pip.Nodes, Pip.PokeParts
]]
local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)

local Pip = {}

Pip.PokeParts = {
	Body = "Belly", Lap = "Belly", Muzzle = "Muzzle", Tufts = "Head", Head = "Head", Scarf = "Scarf",
	ShinL = "Foot", ShinR = "Foot",
}

-- per-expression extras (head pitch in degrees): an impatient toddler throws his head about
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { pitch = 8 },
	NearMiss = { pitch = 6 },
	Smash = { pitch = -8 },
	Tipped = { pitch = -12 },
	Floor = { pitch = 16 },
	Sulk = { pitch = -12 },
	Win = { pitch = 12 },
}

local GREY = Color3.fromRGB(120, 122, 130)
local TEAL = Color3.fromRGB(34, 110, 114)
local MUSTARD = Color3.fromRGB(206, 154, 48)
local ORANGE = Color3.fromRGB(230, 122, 36)
local COLORS: { [string]: Color3 } = {
	Muzzle = ORANGE, Tufts = GREY, Scarf = MUSTARD, Jumper = TEAL, Lap = TEAL, UpperL = TEAL, UpperR = TEAL,
	LowerL = TEAL, LowerR = TEAL, TipL = MUSTARD, TipR = MUSTARD, ShinL = ORANGE, ShinR = ORANGE,
	BrowL = Color3.fromRGB(62, 64, 72), BrowR = Color3.fromRGB(62, 64, 72),
}

export type Body = SeatedBody.Body

local C = SeatedBody.new({
	name = "Pip", nodes = (MeshNodes :: any).Pip, pivots = (MeshNodes :: any).PipPivots, muzzle = "Muzzle",
	poke = Pip.PokeParts, colors = COLORS, skin = GREY, extra = EXTRA, mouth = Vector3.new(0, 7.3, -1.9),
	headNodes = { "Tufts" }, bodyNodes = { "Scarf" }, rootNodes = { "Lap" },
})
Pip.Nodes = C.Nodes
Pip.Expressions = C.Expressions
Pip.Build = C.Build

return Pip
