--!strict
--[[
	Models: every builder for Be the Pinball: Ghost Rex (owner: modeler). Contract section 10, style.md "Model list".

	Rules for every builder: returns a Model with PrimaryPart set and NO side effects (safe headless); every part is
	Anchored with CanCollide/CanQuery/CanTouch false (the only exception: SpawnPad's SpawnLocation collides); colours and
	materials come from Theme. Builders add no Highlights (ApplyGhostLook adds the ghost/Rex one). Move models with
	PivotTo / BulkMoveTo; there are no welds. The model pivot is the build-space origin:
	  dinos and characters  the ground under the body (the feet), facing -Z
	  orbs                  the shell centre
	  table pieces          table-local (+Y normal, +X table +x, -Z table +y) at the element's 2D centre; RibSlingshot,
	                        Fence, SpineRamp and RexSkullGate are in table coordinates (origin = table (0, 0))
	  scenery, rim, rooms   world-upright, the base centre, the front toward +Z
	Each sub-module's header lists the parts, pivots and named parts:
	  Ghosts (GhostRaptor, GhostTrike, GhostRex, Companion*, SetJaw, SetRexArms, SetRexStars, SetMastery)
	  GhostLook (ApplyGhostLook, SetGhostHighlight, FlickerOutline)
	  Orb (Orb, ApplyOrbSkin, StepOrbSkin, ApplyTrail, DemoOrb, Mannequin)
	  Pickups (PotionPad, Flask, Egg, Footprint, Crown)
	  TableKit (Flipper, SkullBumper, NestSkull, RibSlingshot, Fence, Post, LaneGuide, LanePlate, SetLanePlate, TarPit,
	            Catapult, SetCatapult, Kickback, SetKickback, RampArrow, SpineRamp, RexSkullGate)
	  NestRoom (NestRoom)   Rim (Board, Sign, Podium)   Scenery (CliffChunk, DeadTree, Fern, FossilArch, Rock, Moon, SpawnPad)
]]

local Ghosts = require(script.Ghosts)
local GhostLook = require(script.GhostLook)
local Orb = require(script.Orb)
local Pickups = require(script.Pickups)
local TableKit = require(script.TableKit)
local NestRoom = require(script.NestRoom)
local Rim = require(script.Rim)
local Scenery = require(script.Scenery)

local Models = {
	-- ghosts and characters
	GhostRaptor = Ghosts.GhostRaptor,
	GhostTrike = Ghosts.GhostTrike,
	GhostRex = Ghosts.GhostRex,
	CompanionRaptor = Ghosts.CompanionRaptor,
	CompanionTrike = Ghosts.CompanionTrike,
	SetJaw = Ghosts.SetJaw,
	SetRexArms = Ghosts.SetRexArms,
	SetRexStars = Ghosts.SetRexStars,
	SetMastery = Ghosts.SetMastery,
	ApplyGhostLook = GhostLook.ApplyGhostLook,
	SetGhostHighlight = GhostLook.SetGhostHighlight,
	FlickerOutline = GhostLook.FlickerOutline,
	Mannequin = Orb.Mannequin,
	-- orb
	Orb = Orb.Orb,
	ApplyOrbSkin = Orb.ApplyOrbSkin,
	StepOrbSkin = Orb.StepOrbSkin,
	ApplyTrail = Orb.ApplyTrail,
	DemoOrb = Orb.DemoOrb,
	-- pickups
	PotionPad = Pickups.PotionPad,
	Flask = Pickups.Flask,
	Egg = Pickups.Egg,
	Footprint = Pickups.Footprint,
	Crown = Pickups.Crown,
	-- table
	Flipper = TableKit.Flipper,
	SkullBumper = TableKit.SkullBumper,
	NestSkull = TableKit.NestSkull,
	RibSlingshot = TableKit.RibSlingshot,
	Fence = TableKit.Fence,
	Post = TableKit.Post,
	LaneGuide = TableKit.LaneGuide,
	LanePlate = TableKit.LanePlate,
	SetLanePlate = TableKit.SetLanePlate,
	TarPit = TableKit.TarPit,
	Catapult = TableKit.Catapult,
	SetCatapult = TableKit.SetCatapult,
	Kickback = TableKit.Kickback,
	SetKickback = TableKit.SetKickback,
	RampArrow = TableKit.RampArrow,
	SpineRamp = TableKit.SpineRamp,
	RexSkullGate = TableKit.RexSkullGate,
	-- rooms, rim, scenery
	NestRoom = NestRoom.NestRoom,
	Board = Rim.Board,
	Sign = Rim.Sign,
	Podium = Rim.Podium,
	CliffChunk = Scenery.CliffChunk,
	DeadTree = Scenery.DeadTree,
	Fern = Scenery.Fern,
	FossilArch = Scenery.FossilArch,
	Rock = Scenery.Rock,
	Moon = Scenery.Moon,
	SpawnPad = Scenery.SpawnPad,
}

return Models
