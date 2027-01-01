--!strict
--[[
	Levels: the level chain as data (gameplay engineer; design/story.md: one lazy day). Same cottage, same plane,
	same physics: only the furniture moves. Level 1 is Layout.Items (the prototype room).

	Levels.List: { Level }        Level = { id, name, par, items: { { name, cf } }, sneaky: string, stamp: string, goal: string?, shimmy: boolean?, act: string?, opts: {}? }
	Levels.Count: number
	Levels.Items(n): { { name: string, cf: CFrame } }     the props of level n (clamped to 1..Count)
	Levels.Medals(n, attempt, cfg): Medals               what a win earned (Session calls it on "won")
	Medals = { served, tidy, steady, sneaky: boolean }
	attempt (Session.attempt) = { pulls (effort: "huffs"), smashes, spills, falls, wobbles, tiltMax, thrown, lazy, ... }
	Levels.Find(name): number
	act / opts   the scene's own model (Sim/Acts/<act>.luau) and its numbers
	The True Lazy way of each level (Medals.sneaky), by Level.sneaky:
	  nowobble    the table never came fast enough to make the cake wobble
	  upright     the whole way to the telephone without tipping over
	  fewthrows   no more throws than socks (the tiny one doesn't count against you twice)
	  allcaught   the first parcels thrown were all caught
	  lazy        the act says so (attempt.lazy; each act's file says how)
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Layout)

local Levels = {}

export type Item = { name: string, cf: CFrame, opts: { [string]: any }? }
export type Level = { id: number, name: string, par: number, items: { Item }, sneaky: string, stamp: string, goal: string?, shimmy: boolean?, act: string?, opts: any }
export type Medals = { served: boolean, tidy: boolean, steady: boolean, sneaky: boolean }

local GAP = Layout.Gap
local Z = Config.PlaneZ
local RUG_TOP = GAP -- the floor: no carpet (owner)
local TABLE_TOP = RUG_TOP + Config.TableTopY + GAP

local function at(x: number, y: number, yaw: number?): CFrame
	return CFrame.new(x, y, Z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local function copy(items: { Item }, drop: { [string]: boolean }?): { Item }
	local out = {}
	for _, it in items do
		if not (drop and drop[it.name]) then
			table.insert(out, { name = it.name, cf = it.cf, opts = (it :: any).opts })
		end
	end
	return out
end

local L1 = copy(Layout.Items)

-- Ring Ring: the telephone hangs on the far right wall. He shimmies his whole chair there, past what lies on the floor.
-- The table stands where the cake left it, so this scene carries straight on from the last one.
local LP = copy(Layout.Items, { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
table.insert(LP, { name = "Table", cf = at(-1.2, RUG_TOP) })
table.insert(LP, { name = "Plate", cf = at(-2.2, TABLE_TOP) })
table.insert(LP, { name = "PhoneHook", cf = at(Config.PhoneX, Config.PhoneY) })
table.insert(LP, { name = "Handset", cf = at(Config.PhoneX - 0.1, Config.PhoneY - 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)) })
-- on the way: a book, then the cat. need = how far the chair must be tipped to step over it (degrees)
Levels.Blocks = { { x = 14.5, need = 12, name = "Book" }, { x = 21, need = 17, name = "Cat" } }
for _, b in Levels.Blocks do
	table.insert(LP, { name = b.name, cf = at(b.x, GAP) })
end


-- Just him in his chair: what most acts start from.
local BARE = { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Lamp = true, Fork = true, ForkStand = true }
local function bare(): { Item }
	return copy(Layout.Items, BARE)
end

-- Laundry Basketball: the socks wait on a stool, the basket is across the room.
Levels.StoolX = 3.0
local LS = bare()
-- (Sim/Stage has the same places: the socks land there)
table.insert(LS, { name = "Stool", cf = at(Levels.StoolX, 0) })
table.insert(LS, { name = "LinenBasket", cf = at(Config.TubX, 0) })
for i, v in { Vector2.new(-0.41, 0), Vector2.new(0.41, 0), Vector2.new(-0.41, 0.6), Vector2.new(0.41, 0.6) } do
	table.insert(LS, { name = "Sock", cf = at(Levels.StoolX + v.X, 2.2 + GAP + v.Y), opts = { variant = i } })
end
table.insert(LS, { name = "TinySock", cf = at(Levels.StoolX, 2.2 + GAP + 1.25) })

-- Let the Light In: only the lamp, hanging in the way of the far curtain's cord.
local LL = copy(Layout.Items, { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Fork = true, ForkStand = true })

-- Up the Bunting: the fork, and a stool with the loops on it.
local LB = copy(Layout.Items, { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Lamp = true })
local STOOL_B = -3.2
table.insert(LB, { name = "Stool", cf = at(STOOL_B, 0) })

local LAZY = "lazy"

Levels.List = {
	{ id = 1, name = "Cake Too Far", par = 5, items = L1, sneaky = "nowobble", stamp = "The cake never wobbled" },
	{ id = 2, name = "Ring Ring Ring", par = 24, items = LP, sneaky = "upright", stamp = "Never fell over", goal = "ear", shimmy = true },
	{ id = 3, name = "Special Delivery", par = 5, items = bare(), sneaky = "allcaught", stamp = "Never dropped a parcel", goal = "catch" },
	{ id = 4, name = "Full Blast", par = 7, items = bare(), sneaky = LAZY, stamp = "Two puffs a stop", goal = "act", act = "Ride", opts = {
		from = Config.ChairStop, stops = { 16.5, Config.HipX }, slack = 1.0, hold = 0.7, left = 4.6, right = 28,
	} },
	{ id = 5, name = "Laundry Basketball", par = 6, items = LS, sneaky = "fewthrows", stamp = "Four socks, four throws", goal = "toss" },
	{ id = 6, name = "Biscuit Tidies Up", par = 8, items = bare(), sneaky = LAZY, stamp = "Hardly moved a finger", goal = "act", act = "Laser", opts = {
		goalX = 1.5, box = true, nap = 3, lazy = 90, photo = Vector3.new(-1.2, 5.65, -4.5), catX = 0.2,
		toys = {
			{ kind = "Toy", variant = 1, x = -1.3, half = 0.5, drag = 4, round = true },
			{ kind = "Toy", variant = 2, x = -3.3, half = 0.5, drag = 26, heavy = 2.5 },
			{ kind = "Toy", variant = 3, x = -5.2, half = 0.5, drag = 9 },
			{ kind = "Toy", variant = 4, x = -7.0, half = 0.5, drag = 4, round = true },
		},
	} },
	{ id = 7, name = "Let the Light In", par = 8, items = LL, sneaky = LAZY, stamp = "Hooked both first time", goal = "act", act = "Line", opts = {
		drapes = true, decoys = { { x = -1.6, y = 6.8, r = 0.95 } },
		targets = { { kind = "cord", x = -0.3, y = 5.0, r = 0.8, drape = 2 }, { kind = "cord", x = -6.1, y = 5.8, r = 0.72, drape = 1 } },
	} },
	{ id = 8, name = "The Washing Line", par = 10, items = bare(), sneaky = LAZY, stamp = "Two casts, two baskets", goal = "act", act = "Line", opts = {
		gusts = true,
		targets = { { kind = "hamper", x = -3.0, y = 8.0, r = 0.85, swing = 2.6, period = 5 }, { kind = "hamper", x = -4.0, y = 8.0, r = 0.75, swing = 3.6, period = 4.2 } },
	} },
	{ id = 9, name = "Up the Bunting", par = 4, items = LB, sneaky = LAZY, stamp = "Not one dropped", goal = "act", act = "Bunting", opts = {
		nails = { { x = 3.4, y = 8.9 }, { x = -0.6, y = 8.7 }, { x = -4.6, y = 7.7 } }, stool = { x = STOOL_B, y = 2.3 }, text = "HAPPYBIRTHDAY*",
	} },
	{ id = 10, name = "Tea Train", par = 6, items = bare(), sneaky = LAZY, stamp = "Not a drop spilled", goal = "act", act = "Tray", opts = {
		need = 5, shelfY = 9.2, drops = { 1.5, -1.8, 3.6, 0.2, 4.6, -2.2, 2.6 },
	} },
	{ id = 11, name = "Yuzu's Nap", par = 8, items = bare(), sneaky = LAZY, stamp = "She never stirred", goal = "act", act = "Nudge", opts = {
		from = 7.6, at = 1.2, mat = -5.0, slack = 1.0,
	} },
	{ id = 12, name = "Down Comes Dolores's Present", par = 6, items = bare(), sneaky = LAZY, stamp = "Never yanked once", goal = "act", act = "Rope", opts = {
		x = 2.5, top = 11.4, len = 2.2, down = 6.6, every = 4.6,
	} },
	{ id = 13, name = "Bartleby's Crown", par = 9, items = bare(), sneaky = LAZY, stamp = "Hardly moved a finger, again", goal = "act", act = "Laser", opts = {
		goalX = 1.6, nap = 2.1, lazy = 110, catX = 0.4, sofa = { x0 = -7.2, x1 = -2.4 }, tempt = 3,
		toys = {
			{ kind = "Crown", x = -5.4, half = 0.5, drag = 12 },
			{ kind = "Pouffe", x = -0.4, half = 0.85, drag = 30, heavy = 4 },
			{ kind = "Toy", variant = 4, x = 1.0, half = 0.5, drag = 3.5, round = true },
		},
	} },
	{ id = 14, name = "Lights Down", par = 6, items = bare(), sneaky = LAZY, stamp = "One cork each", goal = "act", act = "Cork", opts = {
		switches = { { x = 1.3, y = 8.9, r = 0.85 }, { x = -8.9, y = 6.2, r = 0.8 }, { x = -9.2, y = 1.2, r = 0.8 } },
		books = { x = -2.4, n = 6, gap = 1.12 }, cat = { x0 = -1.2, x1 = 3.2 },
	} },
	{ id = 15, name = "Many Happy Returns", par = 20, items = bare(), sneaky = LAZY, stamp = "Every candle, all the way", goal = "act", act = "Carry", opts = {
		from = 7.6, to = 25, puff = 15.8, feet = { { x = 13.4, need = 11 }, { x = 18.2, need = 12 }, { x = 23.0, need = 12.8 } },
		friends = { { who = "Prudence", x = 9.2 }, { who = "Pip", x = 13.6 }, { who = "Yuzu", x = 18.2 }, { who = "Bartleby", x = 23.0 }, { who = "Dolores", x = 28 } },
	} },
} :: { Level }

Levels.Visit = bare() -- a friend at home

Levels.Count = #Levels.List

-- A level's number by its name (tests and the Studio check).
function Levels.Find(name: string): number
	for i, lv in Levels.List do
		if lv.name == name then
			return i
		end
	end
	return 1
end

function Levels.Items(n: number): { Item }
	return Levels.List[math.clamp(math.floor(n), 1, Levels.Count)].items
end

function Levels.Medals(n: number, a: any, _cfg: any): Medals
	local lv = Levels.List[math.clamp(math.floor(n), 1, Levels.Count)]
	local sneaky = false
	if lv.sneaky == "nowobble" then
		sneaky = a.wobbles == 0
	elseif lv.sneaky == "upright" then
		sneaky = a.falls == 0
	elseif lv.sneaky == "fewthrows" then
		sneaky = a.pulls <= Config.TossCount
	elseif lv.sneaky == "allcaught" then
		sneaky = a.thrown <= Config.CatchCount
	elseif lv.sneaky == LAZY then
		sneaky = a.lazy == true
	end
	return {
		served = true,
		tidy = a.smashes == 0 and a.tiltMax < 45 and a.spills == 0 and a.falls == 0,
		steady = a.pulls <= lv.par,
		sneaky = sneaky,
	}
end

return Levels
