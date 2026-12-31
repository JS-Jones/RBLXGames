--!strict
--[[
	Layout: where every prop starts (gameplay engineer). Our own set: the character in a barrel chair on the right,
	facing left; a tea trolley with the cake far out on the left, standing on the far end of a long rug; a heavy crate
	of crockery stands toward the camera by the rug's near end; books by the chair and by the crate; a lamp hangs over the gap; the very long fork lies
	along the back wall, half hidden behind the chair.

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
local TROLLEY_X = -4.2
local TROLLEY_TOP = RUG_TOP + 3.0 + GAP
local CRATE_X = 3.6
local CRATE_TOP = 1.5 + 2 * GAP -- the crate's slat top is 1.325; 1.5 is the main body (slat sits inside it)

Layout.Items = {
	{ name = "Room", cf = at(0, 0, 0) },
	{ name = "Chair", cf = Layout.Chair },
	{ name = "Rug", cf = at(-2.4, GAP, 0.2) },
	{ name = "Trolley", cf = at(TROLLEY_X, RUG_TOP, 0.2) },
	{ name = "Plate", cf = at(TROLLEY_X - 0.2, TROLLEY_TOP, 0.25) },
	{ name = "Cake", cf = at(TROLLEY_X - 0.2, TROLLEY_TOP + 0.2 + GAP, 0.25, 20) },
	{ name = "Teapot", cf = at(TROLLEY_X + 0.5, RUG_TOP + 1.1 + GAP, 0.2) },
	{ name = "Crate", cf = at(CRATE_X, GAP, 3.6) },
	{ name = "Saucer", cf = at(CRATE_X - 0.45, CRATE_TOP, 3.15) },
	{ name = "Teacup", cf = at(CRATE_X - 0.45, CRATE_TOP + 0.14 + GAP, 3.15, 30) },
	{ name = "Saucer", cf = at(CRATE_X + 0.45, CRATE_TOP, 4.05) },
	{ name = "Teacup", cf = at(CRATE_X + 0.45, CRATE_TOP + 0.14 + GAP, 4.05, -60) },
	{ name = "Teacup", cf = at(CRATE_X + 0.5, CRATE_TOP, 3.0, 120) },
	{ name = "Book", cf = at(6.0, GAP, -1.9, 15) },
	{ name = "Book", cf = at(6.1, 0.35 + 2 * GAP, -1.9, -10) },
	{ name = "Book", cf = at(1.2, GAP, 3.4, 70) },
	{ name = "Lamp", cf = at(-1.6, 11.0, 0.2) },
	-- the fork: handle end behind the chair, tines toward the trolley, against the back wall
	{ name = "Fork", cf = at(10.8, GAP, -3.0, 180) },
}

return Layout
