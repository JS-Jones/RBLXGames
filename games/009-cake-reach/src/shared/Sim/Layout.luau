--!strict
--[[
	Layout: where every prop starts (gameplay engineer). Our own set: the character in a wooden captain's chair on the
	right, facing left; a table with the cake far out on the left, standing on the far end of a long rug; a heavy crate
	of crockery stands toward the camera by the rug's near end; a stack of books by the chair; a lamp hangs over the gap; the very long fork lies
	on the floor beside the rug, its handle by the chair.

	Layout.Items: { { name: string, cf: CFrame, id: string? } }  in build order (things below before things on top)
	Layout.Chair: CFrame                                          the chair pivot (the rig's seat is relative to it)
	Layout.Gap: number                                            spawn gap above every surface (no spawn overlap)
]]

local Layout = {}

local GAP = 0.02
Layout.Gap = GAP

local function at(x: number, y: number, z: number, yaw: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

Layout.Chair = at(9.4, 0, 0.3)

local RUG_TOP = 0.2 + GAP
local Config = require(script.Parent.Parent.Config)
local TABLE_X = -5.8
local TABLE_TOP = RUG_TOP + Config.TableTopY + GAP
local CRATE_X = 3.6
local CRATE_TOP = 1.5 + 2 * GAP -- the crate's slat top is 1.325; 1.5 is the main body (slat sits inside it)

Layout.Items = {
	{ name = "Room", cf = at(0, 0, 0) },
	{ name = "Chair", cf = Layout.Chair },
	{ name = "Rug", cf = at(-1.9, GAP, 0.2) },
	{ name = "Table", cf = at(TABLE_X, RUG_TOP, 0.2) },
	{ name = "Plate", cf = at(TABLE_X + 0.3, TABLE_TOP, 0.25) },
	{ name = "Cake", cf = at(TABLE_X + 0.3, TABLE_TOP + 0.2 + GAP, 0.25, 20) },
	{ name = "Teapot", cf = at(5.4, GAP, 3.5, 200) },
	{ name = "Crate", cf = at(CRATE_X, GAP, 3.6) },
	{ name = "Saucer", cf = at(CRATE_X - 0.45, CRATE_TOP, 3.15) },
	{ name = "Teacup", cf = at(CRATE_X - 0.45, CRATE_TOP + 0.14 + GAP, 3.15, 30) },
	{ name = "Saucer", cf = at(CRATE_X + 0.45, CRATE_TOP, 4.05) },
	{ name = "Teacup", cf = at(CRATE_X + 0.45, CRATE_TOP + 0.14 + GAP, 4.05, -60) },
	{ name = "Teacup", cf = at(CRATE_X + 0.5, CRATE_TOP, 3.0, 120) },
	-- a stack of books by the chair, clear of the rug's path when it's pulled
	{ name = "Book", cf = at(5.2, GAP, -1.95, 4) },
	{ name = "Book", cf = at(5.25, 0.35 + 2 * GAP, -1.95, -5) },
	{ name = "Book", cf = at(5.15, 0.7 + 3 * GAP, -1.95, 8) },
	{ name = "Lamp", cf = at(-1.6, 11.0, 0.2) },
	-- the fork: on the floor on the camera side of the rug, handle end by the chair's front, tines toward the table
	-- (Mortimer reaches with his camera-side arm, so everything he must reach lies on that side or in the middle)
	{ name = "Fork", cf = at(6.4, GAP, 1.95, 183) },
}

return Layout
