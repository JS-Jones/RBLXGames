--!strict
--[[
	Models: every model builder for Mega Ball Drop (owner: world-builder). Names follow design/contract.md §5 and
	the style.md model list. Every builder returns a Model with its PrimaryPart set, every part welded to it
	(Lib.Build.weldAll) and UNANCHORED unless opts.anchored = true. Colours and materials come from Theme.

	Machine (built in place in world space from Models/Geo = Layout + contract §6):
		buildCabinet(opts?)            towers, back panel, Neon trim, crown, chase bulbs, Glass, Fountain, Signs
		buildPegs(opts?)               124 Peg_<id>          buildKickers(opts?)   12 Kicker_<id>
		buildBins(opts?)               Bin_<1..11> + Dividers
		buildJackpotBin(opts?)         PrimaryPart "Cup"; pivot = the cup centre (0, 9, BoardZ)
		buildGoldRing(opts?)           PrimaryPart "Ring"; pivot = the ring centre (0, 34, BoardZ); child RingGuide
		buildDropRail(deck, opts?)     Deck_<d>, tracks, end stops, guard, DeckSign_<d>, Lock_<d> (decks 2-3)
	Trip loop (built in place):
		buildStairs(opts?)  buildSlide(opts?)  buildBallPile(opts?) (built at the origin)
	Carry (client):
		buildMegaBall(tier?, opts?)    buildCarryStack(n, tier?, opts?)    ballSize(tier)    ballColor(tier)
		Pivot = the ball's bottom. Animation: none built in; the client sways the stack (Theme.Ball.Wobble*).
	Scenery (built at the origin, base at y = 0):
		buildTree(seed, opts?)  buildHill(seed, opts?)  buildCloud(seed, opts?)  buildLamp(opts?)
	Geo: the shared geometry reader (Models.Geo.slide(d), Models.Geo.pegs(), ...).
]]

local Machine = require(script.Machine)
local Climb = require(script.Climb)
local Ball = require(script.Ball)
local Scenery = require(script.Scenery)
local Geo = require(script.Geo)

return {
	Geo = Geo,
	buildCabinet = Machine.buildCabinet,
	buildPegs = Machine.buildPegs,
	buildKickers = Machine.buildKickers,
	buildBins = Machine.buildBins,
	buildJackpotBin = Machine.buildJackpotBin,
	buildGoldRing = Machine.buildGoldRing,
	buildDropRail = Machine.buildDropRail,
	buildStairs = Climb.buildStairs,
	buildSlide = Climb.buildSlide,
	buildBallPile = Climb.buildBallPile,
	buildMegaBall = Ball.buildMegaBall,
	buildCarryStack = Ball.buildCarryStack,
	ballSize = Ball.size,
	ballColor = Ball.color,
	buildTree = Scenery.buildTree,
	buildHill = Scenery.buildHill,
	buildCloud = Scenery.buildCloud,
	buildLamp = Scenery.buildLamp,
}
