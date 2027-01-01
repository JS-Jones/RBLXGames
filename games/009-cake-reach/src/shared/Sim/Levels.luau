--!strict
--[[
	Levels: the level chain as data (gameplay engineer; gdd.md section 2, "A Week of Cake"). Same cottage, same plane,
	same physics: only the furniture moves. Level 1 is Layout.Items (the prototype room).

	Levels.List: { Level }        Level = { id, name, par, items: { { name, cf } }, sneaky: string, stamp: string, gusts: boolean?, who: string?, goal: string?, shimmy: boolean? }
	Levels.Count: number
	Levels.Items(n): { { name: string, cf: CFrame } }     the props of level n (clamped to 1..Count)
	Levels.Medals(n, attempt, cfg): Medals               what a win earned (Session calls it on "won")
	Medals = { served, tidy, steady, sneaky: boolean }
	attempt (Session.attempt) = { pulls, smashes, tiltMax, catches, cupGrabs, spears, catPokes, trips, gusts, tableStartX, tableX, tableMoved }
	Levels.Find(name): number
	Sneaky rules (the detectable second way of each level), by Level.sneaky:
	  nowobble    the table never came fast enough to make the cake wobble
	  upright     the whole way to the telephone without tipping over
	  china       the table came 4.5 in with nothing smashed and no cup grabbed
	  spear       the cake reached him with the table moved less than 2 studs
	  onepull     served in one pull (or none)
	  skewer      the cake was speared (no table: a "pull" is picking up the fork)
	  letlie      the cat was never poked
	  firsttrain  served on the train's first arrival
	  calm        served before the third gust
	  quick       the telephone answered by its sixth ring
	  quiet       the kettle switched off with no china broken
	  threetoss   three fruits, three throws
	  allcaught   the first parcels thrown were all caught
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Layout)

local Levels = {}

export type Item = { name: string, cf: CFrame, opts: { [string]: any }? }
export type Level = { id: number, name: string, par: number, items: { Item }, sneaky: string, stamp: string }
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

-- A tower of three cups on saucers standing on the rug at x.
local function tower(items: { Item }, x: number, y0: number)
	local y = y0
	for i = 1, 3 do
		table.insert(items, { name = "Saucer", cf = at(x, y) })
		table.insert(items, { name = "Teacup", cf = at(x, y + 0.14 + GAP, 40 * i) })
		y += 0.14 + GAP + 0.62 + GAP
	end
end

local L1 = copy(Layout.Items)

local L2 = copy(Layout.Items)
tower(L2, 0.2, RUG_TOP) -- near enough that the hand can lift the top cups off (gdd: lift them away first)
tower(L2, 1.5, RUG_TOP)

-- Tall Order: a short rug by the wall (no help), the cake high on a wobbly glass stand instead of the plate.
local L3 = copy(Layout.Items, { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
table.insert(L3, 4, { name = "Table", cf = at(Config.TableX, RUG_TOP) })
local standX = Config.TableX - 0.4 -- nearer the table's middle than the plate: three pulls bring it within the hand's reach
table.insert(L3, { name = "CakeStand", cf = at(standX, TABLE_TOP) })
table.insert(L3, { name = "Cake", cf = at(standX, TABLE_TOP + Config.StandH + GAP, 20) })

-- On Castors: bare boards, and the table on four brass wheels. It keeps rolling after every pull.
local FLOOR_TOP = GAP
local ON_FLOOR = RUG_TOP - FLOOR_TOP
local L4 = {}
for _, it in copy(Layout.Items, { Rug = true }) do
	local onTable = it.name == "Table" or it.name == "Plate" or it.name == "Cake" or it.name == "Saucer" or it.name == "Teacup"
	if onTable then
		it.cf -= Vector3.new(0, ON_FLOOR, 0)
	end
	if it.name == "Table" then
		it.opts = { castors = true }
	end
	table.insert(L4, it)
end

-- Hanging Basket: no table at all. The cake in a tray on a rope: give it a push and take the cake as it swings in.
local NO_TABLE = { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Lamp = true }
local L5 = copy(Layout.Items, NO_TABLE)
local basketX, basketY = -2.0, 3.6
table.insert(L5, { name = "Basket", cf = at(basketX, basketY) })
table.insert(L5, { name = "Cake", cf = at(basketX, basketY + 0.2 + GAP) })

-- Sunday Best: the nervous cake stand on the rolling table, and a tower of the good china in its way.
local L6 = copy(Layout.Items, { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
local floorTable = FLOOR_TOP + Config.TableTopY + GAP
table.insert(L6, { name = "Table", cf = at(Config.TableX, FLOOR_TOP), opts = { castors = true } })
table.insert(L6, { name = "CakeStand", cf = at(standX, floorTable) })
table.insert(L6, { name = "Cake", cf = at(standX, floorTable + Config.StandH + GAP, 20) })
tower(L6, 1.3, FLOOR_TOP)

-- Biscuit: the cat asleep on the rug, right in front of the low rail. Poke it and it hops along, still asleep.
local L7 = copy(Layout.Items)
local CAT_X = Config.TableX + Config.TableW / 2 + 2.1
table.insert(L7, { name = "Cat", cf = at(CAT_X, RUG_TOP) })

-- The Birthday Express: no table. The cake rides to and fro on a toy train.
local L8 = copy(Layout.Items, NO_TABLE)
table.insert(L8, { name = "Train", cf = at(Config.TrainFar, GAP) })
table.insert(L8, { name = "Cake", cf = at(Config.TrainFar, GAP + 0.7 + GAP) })

-- The Open Window: level 4's rolling table, and a draught that rolls it back to the wall.
local L9 = {}
for _, it in L4 do
	table.insert(L9, { name = it.name, cf = it.cf, opts = it.opts })
end

-- Many Happy Returns: the stand, the castors, the draught and the cat.
local L10 = copy(Layout.Items, { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
table.insert(L10, { name = "Table", cf = at(Config.TableX, FLOOR_TOP), opts = { castors = true } })
table.insert(L10, { name = "CakeStand", cf = at(standX, floorTable) })
table.insert(L10, { name = "Cake", cf = at(standX, floorTable + Config.StandH + GAP, 20) })
table.insert(L10, { name = "Cat", cf = at(CAT_X, FLOOR_TOP) })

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

-- Whistle Stop: Prudence's kettle screams on the table. Poke its switch with the tines.
local KETTLE_TABLE = -5.4
local LK = copy(Layout.Items, { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
table.insert(LK, { name = "Table", cf = at(KETTLE_TABLE, RUG_TOP) })
table.insert(LK, { name = "Kettle", cf = at(KETTLE_TABLE - 1.25, TABLE_TOP) })
for _, x in { 0.65, 1.75 } do -- two cups guard the switch
	table.insert(LK, { name = "Saucer", cf = at(KETTLE_TABLE + x, TABLE_TOP) })
	table.insert(LK, { name = "Teacup", cf = at(KETTLE_TABLE + x, TABLE_TOP + 0.14 + GAP, 30) })
end

-- Catch!: Pip throws parcels across the room. No fork, no table: just the hand.
local LC = copy(Layout.Items, { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Lamp = true, Fork = true, ForkStand = true })

-- Shut It: throw the books at the open window.
Levels.StoolX = 3.0
local LW = copy(LC)
table.insert(LW, { name = "Stool", cf = at(Levels.StoolX, 0) })
table.insert(LW, { name = "Sash", cf = at(-9.7, 6.6) })
for n = 0, 2 do
	table.insert(LW, { name = "Book", cf = at(Levels.StoolX, 2.2 + GAP + n * (0.35 + GAP), 8 * n) })
end

-- Knock Knock: pull the door bell's ring down with the fork.
local LB = copy(Layout.Items, { Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true, Lamp = true })
table.insert(LB, { name = "BellRing", cf = at(-1.3, 5.3) })

-- Bath Time: toss Yuzu's citrus into her footbath.
local LT = copy(LC)
table.insert(LT, { name = "Stool", cf = at(Levels.StoolX, 0) })
table.insert(LT, { name = "Tub", cf = at(Config.TubX, 0) })
for _, v in { Vector2.new(-0.42, 0), Vector2.new(0.42, 0), Vector2.new(0, 0.72) } do -- a little pile
	table.insert(LT, { name = "Citrus", cf = at(Levels.StoolX + v.X, 2.2 + GAP + v.Y) })
end

-- In story order (design/story.md). who = this scene is played as that character, at their house; goal = "ear" for the
-- telephone (otherwise the cake goes to the mouth).
Levels.List = {
	{ id = 1, name = "Tuesday Tea", par = 5, items = L1, sneaky = "nowobble", stamp = "The cake never wobbled" },
	{ id = 2, name = "Ring Ring", par = 3, items = LP, sneaky = "upright", stamp = "Never fell over", goal = "ear", shimmy = true },
	{ id = 3, name = "The Good China", par = 5, items = L2, sneaky = "china", stamp = "Not one cup touched", who = "Prudence" },
	{ id = 4, name = "Whistle Stop", par = 1, items = LK, sneaky = "quiet", stamp = "Both cups still standing", who = "Prudence", goal = "switch" },
	{ id = 5, name = "Biscuit", par = 4, items = L7, sneaky = "letlie", stamp = "Let him lie", who = "Prudence" },
	{ id = 6, name = "Knock Knock", par = 1, items = LB, sneaky = "quick", stamp = "Before the sixth knock", goal = "bell" },
	{ id = 7, name = "The Birthday Express", par = 2, items = L8, sneaky = "firsttrain", stamp = "Caught the first train" },
	{ id = 8, name = "Catch!", par = 4, items = LC, sneaky = "allcaught", stamp = "Never dropped a parcel", goal = "catch" },
	{ id = 9, name = "On Castors", par = 3, items = L4, sneaky = "onepull", stamp = "One good tug" },
	{ id = 10, name = "The Open Window", par = 4, items = L9, sneaky = "calm", stamp = "Before the weather turned", gusts = true },
	{ id = 11, name = "Shut It", par = 3, items = LW, sneaky = "onepull", stamp = "First throw", goal = "throw", gusts = true },
	{ id = 12, name = "Hanging Basket", par = 2, items = L5, sneaky = "skewer", stamp = "Skewered in mid-air", who = "Yuzu" },
	{ id = 13, name = "Bath Time", par = 4, items = LT, sneaky = "threetoss", stamp = "Three for three", who = "Yuzu", goal = "toss" },
	{ id = 14, name = "Tall Order", par = 4, items = L3, sneaky = "spear", stamp = "Straight off the stand" },
	{ id = 15, name = "Sunday Best", par = 4, items = L6, sneaky = "china", stamp = "Nobody noticed a thing" },
	{ id = 16, name = "Many Happy Returns", par = 5, items = L10, sneaky = "letlie", stamp = "Let him lie, again", gusts = true },
} :: { Level }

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
	elseif lv.sneaky == "china" then
		sneaky = a.smashes == 0 and a.cupGrabs == 0 and a.tableMoved >= 4.5
	elseif lv.sneaky == "spear" then
		sneaky = math.abs(a.tableMoved) < 2
	elseif lv.sneaky == "onepull" then
		sneaky = a.pulls <= 1
	elseif lv.sneaky == "skewer" then
		sneaky = a.spears > 0
	elseif lv.sneaky == "letlie" then
		sneaky = a.catPokes == 0
	elseif lv.sneaky == "firsttrain" then
		sneaky = a.trips <= 1
	elseif lv.sneaky == "calm" then
		sneaky = a.gusts <= 2
	elseif lv.sneaky == "quick" then
		sneaky = a.rings <= 6
	elseif lv.sneaky == "upright" then
		sneaky = a.falls == 0
	elseif lv.sneaky == "quiet" then
		sneaky = a.smashes == 0
	elseif lv.sneaky == "threetoss" then
		sneaky = a.pulls <= Config.TossCount
	elseif lv.sneaky == "allcaught" then
		sneaky = a.thrown <= Config.CatchCount
	end
	return {
		served = true,
		tidy = a.smashes == 0 and a.tiltMax < 45,
		steady = a.pulls <= lv.par,
		sneaky = sneaky,
	}
end

return Levels
