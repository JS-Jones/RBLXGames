--!strict
--[[
	Models rev 4: every model builder for Mega Ball Drop (owner: world-builder). Names follow design/contract.md §5
	and the style.md model list. Every builder returns a Model with its PrimaryPart set, every part welded to it
	(Lib.Build.weldAll) and UNANCHORED unless opts.anchored = true. Colours and materials come from Theme.

	Machine (built in place in world space from Models/Geo = the frozen Layout):
		buildCabinet(opts?)              body, towers, trim, crown, Glass, Fountain, Signs, RingTracks
		buildPegs(opts?)                 148 Peg_<id>          buildKickers(opts?)   24 Kicker_<id>
		buildBins(opts?)                 Bin_<1..11> (+ ValueGui.Value), Dividers, BinLabels (LabelGui.Value_<i>)
		buildJackpotBin(opts?)           PrimaryPart "Cup"; pivot = the cup centre (0, 9, BoardZ)
		buildGemRing(k, opts?)           "Ring_<k>", PrimaryPart "Ring", pivot = the ring centre (0, ringY(k), BoardZ)
		buildDropRail(k, opts?)          Deck_<k>, gem Edge, tracks, end stops, guard, Barrier
		buildFloorBand(k, opts?)         the two tower-face floor boards
		buildFloorBanner(k, opts?)       FloorSign_<k>_<W|E> + (k >= 2) Lock_<k>_<W|E> (buildFloorGate: 3 Gold bars + cost sign)
		Elements.build(parent, slot)     rev 8 board elements (Models/Elements), built by buildPegs into Machine.Pegs
	Trip loop (built in place):
		buildStairs(side, opts?)         side "W" | "E" (or -1 | 1): mirrored straight switchbacks to floor 10
		buildSlide(opts?)                the pink helix east of the east stairs + run-out to the Pile (Models/SlidePath)
		buildBallPile(opts?)             at the origin; PivotTo(CFrame.new(Geo.PileCenter))
	Training yard and stands (Models/Gym; built at the origin, base y = 0, front = local -Z):
		buildTreadmill(opts?)  buildGymStation(opts?)   PrimaryPart "Stand" (the user's feet)
		buildAbilityStand(opts?)         the Kit ShopStand shape in Violet, PrimaryPart "Counter"
		buildSpeedCoil / buildJumpCoil / buildCarpet (opts { scale, anchored }), carpetBob(t), buildPassStand  (Models/Robux)
		buildSupersizePad(opts?)  buildHypeMeter(opts?)  buildGoalsBoard(opts?) (rev 8 plaza GOALS board)   the prestige pad / the 60-stud Hype tube (Fill)
	Carry (client):
		buildMegaBall(tier?, opts?)      buildCarryStack(n, tier?, opts?)    ballSize(tier)    ballColor(tier)
		Pivot = the ball's bottom. Animation: none built in; the client sways the stack (Theme.Ball.Wobble*).
	Backdrop (non-colliding):
		buildCloudDeck(seed?, opts?)  buildStars(seed?, opts?)  buildHalo(opts?)  buildSummit(opts?)   (in place; Summit = crown arch + the TOP "Beacon")
		buildMoon(opts?)  buildPlanet(seed, opts?)   (at the origin, pivot = centre)
	Scenery (built at the origin, base at y = 0):
		buildTree(seed, opts?)  buildHill(seed, opts?)  buildCloud(seed, opts?)  buildLamp(opts?)
		buildBuilding(seed, opts?)  buildWaterTower(seed, opts?)   (rev 8: the Rooftop Rush town)
	Surround (owner 2026-12-11, Models/Surround; built at the origin, base y = 0, front = local -Z):
		buildShop(seed, kind?)  buildHouse(seed)  buildPine  buildBush  buildBench  buildFlowerBed  buildFountain
		buildPicnic  buildCart(kind)  buildBin  buildSkyline(seed)
	Offers (rev 10 plaza purchase pieces, Models/Offers; front = local -Z, PrimaryPart "Face"/"Counter" holds the prompt):
		buildPassSign(key)  buildTicketBooth  buildDealBoard  buildStarterKiosk  buildCarpetSign  buildVipRope
	Geo: the shared geometry reader. Anchors: the stair plan, Pile, booth and pads (Layout mirrors it).
	Client animation hooks: Ring_<k> (Moonstone pulse, Rainbow hue: per "Segment", attribute Seg), Cabinet ChaseBulb
	(attribute Chase 1..6), the Lock_* parts (hide when unlocked), FloorSign_* (Kit NeonSign, SetLit).
]]

local Machine = require(script.Machine)
local Climb = require(script.Climb)
local Ball = require(script.Ball)
local Scenery = require(script.Scenery)
local Surround = require(script.Surround)
local Offers = require(script.Offers)
local Backdrop = require(script.Backdrop)
local Gym = require(script.Gym)
local Robux = require(script.Robux)
local Geo = require(script.Geo)
local Anchors = require(script.Anchors)
local SlidePath = require(script.SlidePath)

return {
	Geo = Geo,
	Anchors = Anchors,
	SlidePath = SlidePath,
	buildCabinet = Machine.buildCabinet,
	buildPegs = Machine.buildPegs,
	buildKickers = Machine.buildKickers,
	buildBins = Machine.buildBins,
	buildJackpotBin = Machine.buildJackpotBin,
	buildGemRing = Machine.buildGemRing,
	buildDropRail = Machine.buildDropRail,
	buildFloorBand = Machine.buildFloorBand,
	buildFloorBanner = Machine.buildFloorBanner,
	buildStairs = Climb.buildStairs,
	buildBallPile = Climb.buildBallPile,
	buildSlide = Climb.buildSlide,
	buildTreadmill = Gym.buildTreadmill,
	buildGymStation = Gym.buildGymStation,
	buildAbilityStand = Gym.buildAbilityStand,
	buildSupersizePad = Gym.buildSupersizePad,
	buildHypeMeter = Gym.buildHypeMeter,
	buildGoalsBoard = Gym.buildGoalsBoard,
	buildSpeedCoil = Robux.buildSpeedCoil,
	buildJumpCoil = Robux.buildJumpCoil,
	buildCarpet = Robux.buildCarpet,
	carpetBob = Robux.carpetBob,
	buildPassStand = Robux.buildPassStand,
	buildMegaBall = Ball.buildMegaBall,
	buildCarryStack = Ball.buildCarryStack,
	ballSize = Ball.size,
	ballColor = Ball.color,
	buildCloudDeck = Backdrop.buildCloudDeck,
	buildMoon = Backdrop.buildMoon,
	buildPlanet = Backdrop.buildPlanet,
	buildStars = Backdrop.buildStars,
	buildHalo = Backdrop.buildHalo,
	buildSummit = Backdrop.buildSummit,
	buildFloorGate = Machine.buildFloorGate,
	buildBuilding = Scenery.buildBuilding,
	buildShop = Surround.buildShop,
	buildHouse = Surround.buildHouse,
	buildPine = Surround.buildPine,
	buildBush = Surround.buildBush,
	buildBench = Surround.buildBench,
	buildFlowerBed = Surround.buildFlowerBed,
	buildFountain = Surround.buildFountain,
	buildPicnic = Surround.buildPicnic,
	buildCart = Surround.buildCart,
	buildBin = Surround.buildBin,
	buildSkyline = Surround.buildSkyline,
	buildPassSign = Offers.buildPassSign,
	buildTicketBooth = Offers.buildTicketBooth,
	buildDealBoard = Offers.buildDealBoard,
	buildStarterKiosk = Offers.buildStarterKiosk,
	buildCarpetSign = Offers.buildCarpetSign,
	buildVipRope = Offers.buildVipRope,
	buildWaterTower = Scenery.buildWaterTower,
	Elements = require(script.Elements),
	buildTree = Scenery.buildTree,
	buildHill = Scenery.buildHill,
	buildCloud = Scenery.buildCloud,
	buildLamp = Scenery.buildLamp,
}
