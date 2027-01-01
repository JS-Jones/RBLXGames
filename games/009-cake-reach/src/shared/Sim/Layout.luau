--!strict
--[[
	Layout: where every prop starts (gameplay engineer). Our own set, all on the one play plane: the character in a
	wooden captain's chair on the right, facing left; the fork lying on the floor in front of and under him; a crate with
	a cup and a book on the rug; the table with the cake by the left wall, on the rug's far end; a lamp hangs over the
	gap.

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

-- Every playable prop stands with its middle on the play plane z = Config.PlaneZ (owner decision 9).
local Config = require(script.Parent.Parent.Config)
local Z = Config.PlaneZ
local RUG_TOP = 0.2 + GAP
local TABLE_X = Config.TableX
local TABLE_TOP = RUG_TOP + Config.TableTopY + GAP
local PLATE_X = TABLE_X + Config.CakeOnTable
local CRATE_X = Config.CrateX
local CRATE_TOP = RUG_TOP + 1.5 + 2 * GAP -- the crate's slat top is 1.325; 1.5 is the main body (slat sits inside it)

Layout.Items = {
	{ name = "Room", cf = at(0, 0, 0) },
	{ name = "Chair", cf = Layout.Chair },
	{ name = "Rug", cf = at(Config.RugNearX - Config.RugLen / 2, GAP, Z) },
	{ name = "Table", cf = at(TABLE_X, RUG_TOP, Z) },
	{ name = "Plate", cf = at(PLATE_X, TABLE_TOP, Z) },
	{ name = "Cake", cf = at(PLATE_X, TABLE_TOP + 0.2 + GAP, Z, 20) },
	-- a crate of china standing on the rug between him and the table (it rides along when the rug is pulled)
	{ name = "Crate", cf = at(CRATE_X, RUG_TOP, Z) },
	{ name = "Saucer", cf = at(CRATE_X - 0.55, CRATE_TOP, Z) },
	{ name = "Teacup", cf = at(CRATE_X - 0.55, CRATE_TOP + 0.14 + GAP, Z, 30) },
	{ name = "Book", cf = at(CRATE_X + 0.55, CRATE_TOP, Z, 0) },
	{ name = "Lamp", cf = at(-1.6, 11.0, Z) },
	-- the fork lies on the floor along the plane, its handle under the chair, its tines toward the table just short
	-- of the rug (the rug slides through it while it lies there; see Session)
	{ name = "Fork", cf = at(Config.ForkRestX, GAP, Z, 180) },
}

return Layout
