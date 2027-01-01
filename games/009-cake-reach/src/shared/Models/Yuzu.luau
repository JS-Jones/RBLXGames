--!strict
--[[
	Models/Yuzu: the sleepy capybara, the fourth character, on the shared rig (owner: world-builder). Pure visuals.
	Art: assets/capybara/build.py (Mortimer's rig and seat contact, Prudence's hands and Lap); frames and pivots:
	MeshNodes.Yuzu / MeshNodes.YuzuPivots.

	Exactly Mortimer's API (see Models/Mortimer): Yuzu.Build(parent) -> Body with Pose, SetArm, SetReachSide,
	SetHolding, SetCurl, SetExpression (Theme.Walrus.Expressions), SetTalk (the boxy Muzzle flaps), model, mouth, mesh.
	The citrus on her head is the Hat node (it slips like Mortimer's hat) and its leaf the Bobble (it wobbles).
	The Lap (pyjama trousers) rides the seat. Poking: Body / Lap "Belly", Muzzle "Muzzle", Hat / Bobble "Hat",
	Head "Head", ShinL / ShinR "Foot".
	Yuzu.Expressions, Yuzu.Nodes, Yuzu.PokeParts
]]
local MeshNodes = require(script.Parent.MeshNodes)
local SeatedBody = require(script.Parent.SeatedBody)

local Yuzu = {}

Yuzu.PokeParts = {
	Body = "Belly", Lap = "Belly", Muzzle = "Muzzle", Hat = "Hat", Bobble = "Hat", Head = "Head",
	ShinL = "Foot", ShinR = "Foot",
}

-- per-expression extras (degrees): the citrus slips and its leaf wobbles; she barely moves her head
local EXTRA: { [string]: { [string]: number } } = {
	Strain = { hat = -14, hatx = -6, bobble = -20, pitch = 4 },
	Bend = { hat = -6, bobble = -10 },
	Grab = { hat = 2, bobble = 6 },
	NearMiss = { hat = 6, bobble = 18 },
	Smash = { hat = -4, pitch = -4 },
	Tipped = { hat = 10, pitch = -8 },
	Floor = { hat = 4, bobble = 10, pitch = 10 },
	Sulk = { hat = -2, pitch = -6 },
	Win = { hat = 5, bobble = 20, pitch = 6 },
}

local FUR = Color3.fromRGB(150, 100, 62)
local CREAM = Color3.fromRGB(238, 228, 204)
local SAGE = Color3.fromRGB(128, 156, 136)
local COLORS: { [string]: Color3 } = {
	Muzzle = Color3.fromRGB(178, 128, 86), Hat = Color3.fromRGB(246, 204, 48), Bobble = Color3.fromRGB(86, 140, 60),
	Jumper = CREAM, UpperL = CREAM, UpperR = CREAM, LowerL = CREAM, LowerR = CREAM, Lap = SAGE, ShinL = SAGE,
	ShinR = SAGE, TipL = Color3.fromRGB(112, 74, 48), TipR = Color3.fromRGB(112, 74, 48),
}

export type Body = SeatedBody.Body

local C = SeatedBody.new({
	name = "Yuzu", nodes = (MeshNodes :: any).Yuzu, pivots = (MeshNodes :: any).YuzuPivots, muzzle = "Muzzle",
	poke = Yuzu.PokeParts, colors = COLORS, skin = FUR, extra = EXTRA, mouth = Vector3.new(0, 7.3, -1.9),
	rootNodes = { "Lap" },
})
Yuzu.Nodes = C.Nodes
Yuzu.Expressions = C.Expressions
Yuzu.Build = C.Build

return Yuzu
