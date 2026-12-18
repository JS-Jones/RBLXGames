--!strict
--[[
	Models: every model builder for Rock Tycoon (owner: world-builder). Contract §7 names. M1 (Phase 4A) set.

	Builder rules (studio): each returns a Model with its PrimaryPart set, parts welded to it, UNANCHORED by default
	(opts.anchored = true for static world use; anchored models skip the welds), base at y 0 when pivoted to a point.
	WORLD-SCALE models (Plot.build, Board.build, Board.ledge, Bins.*, Factory.belt, Area.edge / quarry / cave,
	Scenery.build) are built in place in world coordinates; their pivot is the world origin.

	Models.Plot      build(), railing(a, b), spawn()
	Models.Board     build(), peg(kind, slot, parent), kicker(k, parent), ledge()
	Models.Bins      build(n, values, boost), labels(n, values, boost), jackpot(value), text(v), x(i, n)
	Models.Factory   platform(), tank(level), tankPad(), furnace(level), belt(points), gate(i, mult?), autoBelt(), feeder(),
	                 chute()
	Models.Ball      build(kind), rock(tier), carryStack(n, kind), look(kind)
	Models.Mine      vein(tier, opts), setLeft(model, left, max?), stump(model), stage(left, max)
	Models.Pad       build(category, label, price), setAffordable(model, on), rebirth()
	Models.Gear      rack(), pickaxe(level), backpack(level)
	Models.Area      gate(area, text), trail(points, accent), arch(area, name), edge(), quarry(), cave(), magma(), core()
	Models.Elemental water(), fire(), lightning(), void(), build(id), bay(id)
	Models.Props     pebble() (Old Pebble + the GOALS board), boardWall()
	Models.Scenery   build(seed), pine(seed)
	Models.Elements  build(parent, slot), buildPortalExit(parent, slot), radius(el)   (002 peg types, retinted)
	Models.Mk        shared helpers (Mk.money, Mk.surface, ...)
	Animation: none of these animate themselves; the client animates (pad pulse, belt chevrons, element spins, the
	Chute hopper along MinX..MaxX, Spin attributes on the Void disc and the altar orb, Lightning ZapA/ZapB beams,
	build-in from the BuiltAt attribute).
]]

return {
	Mk = require(script.Mk),
	Plot = require(script.Plot),
	Board = require(script.Board),
	Bins = require(script.Bins),
	Factory = require(script.Factory),
	Ball = require(script.Ball),
	Mine = require(script.Mine),
	Pad = require(script.Pad),
	Gear = require(script.Gear),
	Area = require(script.Area),
	Scenery = require(script.Scenery),
	Elements = require(script.Elements),
	Elemental = require(script.Elemental),
	Props = require(script.Props),
}
