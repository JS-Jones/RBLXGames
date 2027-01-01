--!strict
--[[
	Layout: where every prop starts (gameplay engineer). Our own set, all on the one play plane: the character in a
	wooden captain's chair on the right, facing left; the fork in an umbrella stand by his knees; the table with the cake and a cup by the left wall, on the rug's far end; a lamp hangs over the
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


-- Every playable prop stands with its middle on the play plane z = Config.PlaneZ (owner decision 9).
local Config = require(script.Parent.Parent.Config)
local Z = Config.PlaneZ

-- the chair sits behind the play plane, so his arm works in front of his lap and never through it
Layout.Chair = at(Config.HipX, 0, Config.HipZ)

local RUG_TOP = 0.2 + GAP
local TABLE_X = Config.TableX
local TABLE_TOP = RUG_TOP + Config.TableTopY + GAP
local PLATE_X = TABLE_X + Config.CakeOnTable

Layout.Items = {
	{ name = "Room", cf = at(0, 0, 0) },
	{ name = "Chair", cf = Layout.Chair },
	{ name = "Rug", cf = at(Config.RugNearX - Config.RugLen / 2, GAP, Z) },
	{ name = "Table", cf = at(TABLE_X, RUG_TOP, Z) },
	{ name = "Plate", cf = at(PLATE_X, TABLE_TOP, Z) },
	{ name = "Cake", cf = at(PLATE_X, TABLE_TOP + 0.2 + GAP, Z, 20) },
	-- a cup on its saucer on the table's near side (china: a yank that topples it smashes it)
	{ name = "Saucer", cf = at(TABLE_X + Config.TableW / 2 - 0.65, TABLE_TOP, Z) },
	{ name = "Teacup", cf = at(TABLE_X + Config.TableW / 2 - 0.65, TABLE_TOP + 0.14 + GAP, Z, 30) },
	{ name = "Lamp", cf = at(-1.6, 11.0, Z) },
	-- the fork stands in an umbrella stand in front of his knees, handle up (Session holds it there until it's taken)
	{ name = "ForkStand", cf = at(Config.ForkStandX, 0, Z) },
	{ name = "Fork", cf = at(Config.ForkStandX, Config.ForkStandY + Config.ForkLen, Z) * CFrame.Angles(0, 0, math.rad(-90)) },
}

return Layout
