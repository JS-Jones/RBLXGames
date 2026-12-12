--!strict
--[[
	Models: every builder for Escape the Vacuum Champ (owner: world-builder). Contract §6.2, style.md "Model list".

	Rules for every builder: pure (no side effects, safe headless), returns a Model with PrimaryPart set, pivot = the
	base centre at y = 0, FRONT toward -Z. opts { scale?, anchored? (default false: welded to the PrimaryPart and
	unanchored), cframe?, color? }. Every part has a "Role" attribute; colours and materials come from Theme.
	Models with setters (NozzleRig, SpringGloveRig, CrankRig) move parts from stored "Rest" CFrames: build them with
	{ anchored = true } and call the setters after every PivotTo.

	K.O. Nozzle      Nozzle(opts) + NozzleRig.SetPose / Blend / SetTell / SetGauge / SetHatch / SetBell3 /
	                 SetWheelSpin / SetLatchLit / Geometry / BinCFrame / Poses; BinLatch(hatch?)
	Traps            SpringGlove(opts) + SpringGloveRig.SetArmed / Fire / SetDented; StrikeZone(opts) +
	                 StrikeZoneRig.SetState(container, state); Crank(height, opts) + CrankRig.SetProgress; GapSign(size)
	Pickups          PopcornPile, PopcornBucket
	Furniture        Window, Rug, Armchair, Sofa, Fireplace, TvCabinet, Ottoman, FloorLamp, PosterFrame(w, h, art),
	                 Trophy(kind), MountedGloves
	Locker Room      RingRopes(w), LockerBank(n)
	Short aliases for the setters: Models.SetArmed / Fire / SetDented (glove), Models.SetState (zone),
	Models.SetProgress (crank), Models.SetPose (Nozzle).
	Animation (client, per frame): NozzleRig.SetPose(model, pose, secondsSincePoseStart, tellTime?) after
	model:PivotTo(smoothedRootCFrame); SetWheelSpin(model, deg) while moving; SetTell / SetGauge on attribute changes.
]]

local Nozzle = require(script.Nozzle)
local Traps = require(script.Traps)
local Pickups = require(script.Pickups)
local Furniture = require(script.Furniture)
local Locker = require(script.Locker)

local Models = {
	-- the villain
	Nozzle = Nozzle.Nozzle,
	NozzleRig = Nozzle.NozzleRig,
	BinLatch = Nozzle.BinLatch,
	SetPose = Nozzle.NozzleRig.SetPose,
	-- traps
	SpringGlove = Traps.SpringGlove,
	SpringGloveRig = Traps.SpringGloveRig,
	SetArmed = Traps.SpringGloveRig.SetArmed,
	Fire = Traps.SpringGloveRig.Fire,
	SetDented = Traps.SpringGloveRig.SetDented,
	StrikeZone = Traps.StrikeZone,
	StrikeZoneRig = Traps.StrikeZoneRig,
	SetState = Traps.StrikeZoneRig.SetState,
	Crank = Traps.Crank,
	CrankRig = Traps.CrankRig,
	SetProgress = Traps.CrankRig.SetProgress,
	GapSign = Traps.GapSign,
	-- pickups
	PopcornPile = Pickups.PopcornPile,
	PopcornBucket = Pickups.PopcornBucket,
	-- furniture
	Window = Furniture.Window,
	Rug = Furniture.Rug,
	Armchair = Furniture.Armchair,
	Sofa = Furniture.Sofa,
	Fireplace = Furniture.Fireplace,
	TvCabinet = Furniture.TvCabinet,
	Ottoman = Furniture.Ottoman,
	FloorLamp = Furniture.FloorLamp,
	PosterFrame = Furniture.PosterFrame,
	Trophy = Furniture.Trophy,
	MountedGloves = Furniture.MountedGloves,
	-- Locker Room
	RingRopes = Locker.RingRopes,
	LockerBank = Locker.LockerBank,
}

return Models
