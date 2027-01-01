--!strict
--[[
	Levels: the level chain as data (gameplay engineer; gdd.md section 2, "A Week of Cake"). Same cottage, same plane,
	same physics: only the furniture moves. Level 1 is Layout.Items (the prototype room).

	Levels.List: { Level }        Level = { id, name, par, items: { { name, cf } }, sneaky: string, stamp: string }
	Levels.Count: number
	Levels.Items(n): { { name: string, cf: CFrame } }     the props of level n (clamped to 1..Count)
	Levels.Medals(n, attempt, cfg): Medals               what a win earned (Session calls it on "won")
	Medals = { served, tidy, steady, sneaky: boolean }
	attempt (Session.attempt) = { pulls, smashes, tiltMax, catches, cupGrabs, tableStartX, tableX, tableMoved }
	Sneaky rules (the detectable second way of each level):
	  1 Tuesday Tea     the fork never caught the table (the rug carried it in)
	  2 The Good China  the table came 4.5 in with nothing smashed and no cup grabbed
	  3 Tall Order      the cake reached him with the table moved less than 2 studs (speared off the stand)
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Layout)

local Levels = {}

export type Item = { name: string, cf: CFrame, opts: { [string]: any }? }
export type Level = { id: number, name: string, par: number, items: { Item }, sneaky: string, stamp: string }
export type Medals = { served: boolean, tidy: boolean, steady: boolean, sneaky: boolean }

local GAP = Layout.Gap
local Z = Config.PlaneZ
local RUG_TOP = 0.2 + GAP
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
tower(L2, 1.6, RUG_TOP)

-- Tall Order: a short rug by the wall (no help), the cake high on a wobbly glass stand instead of the plate.
local L3 = copy(Layout.Items, { Rug = true, Plate = true, Cake = true, Table = true, Saucer = true, Teacup = true })
local shortLen = 5.3
table.insert(L3, 3, { name = "Rug", cf = at(-10 + 0.2 + shortLen / 2, GAP), opts = { len = shortLen } })
table.insert(L3, 4, { name = "Table", cf = at(Config.TableX, RUG_TOP) })
local standX = Config.TableX + Config.CakeOnTable
table.insert(L3, { name = "CakeStand", cf = at(standX, TABLE_TOP) })
table.insert(L3, { name = "Cake", cf = at(standX, TABLE_TOP + Config.StandH + GAP, 20) })

Levels.List = {
	{ id = 1, name = "Tuesday Tea", par = 4, items = L1, sneaky = "rug", stamp = "The table came without the fork" },
	{ id = 2, name = "The Good China", par = 5, items = L2, sneaky = "china", stamp = "Not one cup touched" },
	{ id = 3, name = "Tall Order", par = 4, items = L3, sneaky = "spear", stamp = "Straight off the stand" },
} :: { Level }

Levels.Count = #Levels.List

function Levels.Items(n: number): { Item }
	return Levels.List[math.clamp(math.floor(n), 1, Levels.Count)].items
end

function Levels.Medals(n: number, a: any, _cfg: any): Medals
	local lv = Levels.List[math.clamp(math.floor(n), 1, Levels.Count)]
	local sneaky = false
	if lv.sneaky == "rug" then
		sneaky = a.catches == 0
	elseif lv.sneaky == "china" then
		sneaky = a.smashes == 0 and a.cupGrabs == 0 and a.tableMoved >= 4.5
	elseif lv.sneaky == "spear" then
		sneaky = math.abs(a.tableMoved) < 2
	end
	return {
		served = true,
		tidy = a.smashes == 0 and a.tiltMax < 45,
		steady = a.pulls <= lv.par,
		sneaky = sneaky,
	}
end

return Levels
