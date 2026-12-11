--!strict
--[[
	Models/Anchors rev 4: the climb-loop anchors and the stair plan (owner: world-builder). Pure (needs only Config),
	so Shared/Layout can mirror it (Layout.Pile = Anchors.Pile, Layout.Stations = Anchors.Stations, ...) and the visual world
	and the server agree. Stair form: design/style.md "Stair form" (owner note: no broken-up flights).

	Two mirrored staircases, one per side of the machine (W: x < -67, E = W with x negated). Each is 20 wide:
	  inner lane |x| 67..77 (hugs the tower), outer lane |x| 77..87. Every tread is the owner's Gate C tread:
	  1 rise x 1.4 run (35 deg), 10 wide.
	  Low:   ONE straight flight NORTH up the outer lane from the foot (z 7, y 0) to the Low deck landing (z -49, y 40).
	  k >= 2 (one stacked module per floor gap): flight A SOUTH up the inner lane from deck landing k-1 to a turn
	         landing (half the gap), flight B NORTH up the outer lane to deck landing k. Floors 3-10 share one
	         footprint, so each module sits exactly 24 studs above the last; flights never cross or overlap.
	  Deck landing k: 20 x 12 (|x| 67..87, z -61..-49) level with deck k, plus a bridge (|x| 55..67, z -57..-49)
	         onto the deck's end in front of the tower.
	  Turn landing:   20 x 10 at the south end of each module.

	Anchors.Stairs                         lane and landing numbers (Layout.Stairs)
	Anchors.sideSign(side): number         "W" | -1 -> -1, "E" | 1 -> 1
	Anchors.flights(side?): { Flight }     every flight in order, Low first: { lane = "I" | "O", dir (z step sign),
	                                       x (lane centre), z0, y0 (the foot), rise, run, steps, floor (the floor it reaches) }
	Anchors.landings(side?): { Landing }   { x0, x1, z0, z1, y, kind = "Deck" | "Turn", floor }
	Anchors.route(side, floor) / route(floor): { Vector3 }   the walking line (inside line of each U-turn) from the
	                                       stair foot (= the Pile's north edge on W) to the deck zone edge (|x| 57)
	Anchors.walk(side, floor) / walk(floor): number   its horizontal length (contract: <= 2.1 * Y)
	Anchors.Pile { Center, Radius }  Anchors.UpgradeBooth   (rev 8: the Jump Pads and the Jacks row are gone)
	Anchors.FootX, Anchors.FootZ           the west foot (Layout's pad fallback)
	Anchors.Stations { { kind = "Run" | "Lift", pos } } x 8, ids = index (1-4 Run, 5-8 Lift; rev 8: the Jacks row is gone);
	                                       pos = the Stand's top centre; every station faces north (-Z)
	Anchors.GymRows                        the yard rows { kind, z, top, xs }    Anchors.AbilityStand: CFrame (base centre, facing the Pile)
	Anchors.Slide { Side "E", Center, Radius, Width, EntryZ, OpeningH, LipX, Entries { [1..10]: Vector3 }, UnderZ }
	Anchors.SupersizePad, Anchors.HypeMeter, Anchors.PassStand: CFrame (base centre on the ground, facing the spawn)
	Anchors.SlideExit: Vector3             the slide's step-off point by the Pile (Models/SlidePath has the path)
]]

local Shared = script.Parent.Parent
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

local Anchors = {}

local RUN = 1.4 -- run per 1 stud of rise (35 deg, the Gate C tread)
local W = 10 -- lane width
local X_TOWER = 67 -- inner edge of the stairs = the tower's outer face
local X_DIV = 77 -- the lane divider
local X_OUT = 87 -- outer edge
local Z_TOP = -49 -- the deck landings' south edge (where every flight starts or ends)
local Z_BACK = -61 -- the deck landings' north edge
local TURN_D = 10 -- turn landing depth
local INSIDE = 2.5 -- the walking line hugs the divider this far off it

Anchors.Run = RUN

Anchors.Stairs = {
	Width = W,
	Run = RUN,
	Rise = 1,
	InnerX = { X_TOWER, X_DIV }, -- |x| range of the inner lane
	OuterX = { X_DIV, X_OUT },
	XInner = X_TOWER,
	XDivider = X_DIV,
	XOuter = X_OUT,
	DeckZ0 = Z_BACK,
	DeckZ1 = Z_TOP,
	BridgeX = { 55, X_TOWER },
	BridgeZ = { -57, -49 },
	TurnDepth = TURN_D,
}

local function deckY(k: number): number
	return Config.Floors[k].Y
end

function Anchors.sideSign(side: any): number
	if side == "E" or side == 1 then
		return 1
	end
	return -1
end

local LOW_RISE = deckY(1)
local FOOT_Z = Z_TOP + LOW_RISE * RUN -- 7
Anchors.FootZ = FOOT_Z
Anchors.FootX = -(X_DIV + X_OUT) / 2 -- -82: the Low flight runs up the outer lane

-- the Ball Pile sits 2 studs south of the west foot
Anchors.Pile = { Center = Vector3.new(Anchors.FootX, 0, FOOT_Z + 2 + 8), Radius = 8 }
Anchors.UpgradeBooth = Vector3.new(-58.3, 0, 28.3) -- rev 11: the owner's layout (OwnerPivots.UpgradeBooth has its yaw)

-- turn landing north edge (where flight A ends) for the gap below floor k (k >= 2)
local function turnZ(k: number): number
	local half = (deckY(k) - deckY(k - 1)) / 2
	return Z_TOP + half * RUN
end
Anchors.turnZ = turnZ

export type Flight = {
	lane: string,
	dir: number,
	x: number,
	z0: number,
	y0: number,
	rise: number,
	run: number,
	steps: number,
	floor: number,
}

local function flight(sx: number, lane: string, dir: number, z0: number, y0: number, rise: number, floor: number): Flight
	local xc = if lane == "I" then (X_TOWER + X_DIV) / 2 else (X_DIV + X_OUT) / 2
	return {
		lane = lane,
		dir = dir,
		x = sx * xc,
		z0 = z0,
		y0 = y0,
		rise = rise,
		run = rise * RUN,
		steps = math.max(1, math.floor(rise + 0.5)),
		floor = floor,
	}
end

function Anchors.flights(side: any?): { Flight }
	local sx = Anchors.sideSign(side)
	local out: { Flight } = {}
	table.insert(out, flight(sx, "O", -1, FOOT_Z, 0, LOW_RISE, 1))
	for k = 2, Config.FloorCount do
		local y0 = deckY(k - 1)
		local half = (deckY(k) - y0) / 2
		table.insert(out, flight(sx, "I", 1, Z_TOP, y0, half, k))
		table.insert(out, flight(sx, "O", -1, turnZ(k), y0 + half, half, k))
	end
	return out
end

export type Landing = { x0: number, x1: number, z0: number, z1: number, y: number, kind: string, floor: number }

local function span(sx: number, a: number, b: number): (number, number)
	local p, q = sx * a, sx * b
	return math.min(p, q), math.max(p, q)
end

function Anchors.landings(side: any?): { Landing }
	local sx = Anchors.sideSign(side)
	local x0, x1 = span(sx, X_TOWER, X_OUT)
	local out: { Landing } = {}
	for k = 1, Config.FloorCount do
		table.insert(out, { x0 = x0, x1 = x1, z0 = Z_BACK, z1 = Z_TOP, y = deckY(k), kind = "Deck", floor = k })
	end
	for k = 2, Config.FloorCount do
		local half = (deckY(k) - deckY(k - 1)) / 2
		local z = turnZ(k)
		table.insert(out, { x0 = x0, x1 = x1, z0 = z, z1 = z + TURN_D, y = deckY(k - 1) + half, kind = "Turn", floor = k })
	end
	return out
end


-- Plaza layout rev 9 (owner 2026-12-11: "spread the upgrade and shops throughout the plaza, its all crowded in the
-- left"). WEST, on the loop (Pile -> stairs -> slide -> Pile): the Upgrade booth and the Abilities stand, either side of
-- the spawn-to-Pile walk. EAST: the skins Shop, the Pass stand and the leaderboard wall. SOUTH (the back, either side
-- of the spawn): the training yard, treadmills west and benches east. The Supersize pad stands east of centre. Nothing
-- enters the spawn's view wedge (spawn (0, 70) to the board corners (+-70, -60)) or the bins' viewing strip.

-- Training yard: 2 rows of 4 stations, 10 apart in x, every station facing north (the machine). ids 1-4 Run (west),
-- 5-8 Lift (east). pos = the top centre of the station's Stand (where the feet go); the Stand's LookVector is the facing.
local GYM_ROWS = {
	{ kind = "Run", z = 62, top = 1.0, xs = { -64, -54, -44, -34 } },
	{ kind = "Lift", z = 62, top = 0.4, xs = { 34, 44, 54, 64 } },
}
local stations: { { kind: string, pos: Vector3 } } = {}
for _, row in GYM_ROWS do
	for _, x in row.xs do
		table.insert(stations, { kind = row.kind, pos = Vector3.new(x, row.top, row.z) })
	end
end
Anchors.Stations = stations
Anchors.GymRows = GYM_ROWS

-- Abilities stand: west, south of the spawn-to-Pile walk, facing the Pile Home (the Upgrade booth faces it across the
-- walk). Base centre on the ground; the stand's front (customers' side) is its LookVector.
-- (rev 11: the Abilities stand, shops, booths and signs follow the owner's layout: see "Owner layout" at the end)
-- rev 10 plaza purchase pieces (style.md "Plaza purchase signs"; every one opens a purchase only from its prompt).
-- Pass signs in a column east of the Pass Stand; the Ticket Booth (+ its Daily Deal board on its west side) south-east
-- of the Upgrade booth beside the Pile loop; the Starter kiosk 12 east of the spawn; the Carpet sign by the east stair
-- foot; the VIP rope between the skins Shop and the leaderboard wall. All outside the spawn's view wedge.

-- the Kit skins Shop and the leaderboard wall (east), facing the spawn

-- The slide (owner note 2026-12-09; path in Models/SlidePath): a helix EAST of the east stairs. Each deck's mouth is in
-- the north half (z -61..-55) of its east deck landing's outer edge, off the stair route (flight B arrives at the
-- landing's south edge, flight A leaves from the inner lane). Entries[k] = the mouth's floor point on the landing.
local SLIDE_C = Vector3.new(101, 0, -58)
local slideEntries: { [number]: Vector3 } = {}
for k = 1, Config.FloorCount do
	slideEntries[k] = Vector3.new(X_OUT - 2.5, deckY(k), SLIDE_C.Z)
end
Anchors.Slide = {
	Side = "E",
	Center = SLIDE_C,
	Radius = 9, -- centreline
	Width = 6, -- trough floor width (the column fills radius 0..6)
	EntryZ = { SLIDE_C.Z - 3, SLIDE_C.Z + 3 }, -- the landing-edge opening (z -61..-55)
	OpeningH = 8, -- opening height above each deck
	LipX = X_OUT + 1.5, -- the step-down lip between the landing and the trough
	Entries = slideEntries,
	UnderZ = { -50, -38 }, -- where the run-out passes under the east stairs (the outer barrier starts higher there)
}
-- Supersize pad (prestige landmark): east of centre, just outside the spawn's view wedge, facing the spawn
-- Robux Pass Stand: east, beside the skins Shop, facing the spawn so it reads on join
-- Hype Meter: a free-standing 60-stud tube west of the west stairs (the tower fronts carry deck bridges at y 40),
-- facing the spawn; it balances the slide on the east side
-- rev 8 (QA-32): the GOALS board just off the west plaza edge beside the gym, facing the spawn (front = LookVector)
Anchors.GoalsBoard = CFrame.lookAt(Vector3.new(-98, 0, 64), Vector3.new(0, 0, 70))
Anchors.HypeMeter = CFrame.lookAt(Vector3.new(-97, 0, -25), Vector3.new(0, 0, 70))

-- where a rider steps off: by the Ball Pile (about 10 studs from its centre), at the Pile Home side
Anchors.SlideExit = Vector3.new(-72, 0, 15)

local function args(a: any, b: any): (number, number)
	if b == nil then
		return -1, a :: number
	end
	return Anchors.sideSign(a), b :: number
end

function Anchors.route(a: any, b: any?): { Vector3 }
	local sx, floor = args(a, b)
	local xLow = sx * (X_DIV + X_OUT) / 2
	local xA = sx * (X_DIV - INSIDE) -- inner lane, hugging the divider
	local xB = sx * (X_DIV + INSIDE) -- outer lane, hugging the divider
	local pts = {
		Vector3.new(xLow, 0, FOOT_Z + 2),
		Vector3.new(xLow, 0, FOOT_Z),
		Vector3.new(xLow, deckY(1), Z_TOP),
	}
	for k = 2, floor do
		local y0 = deckY(k - 1)
		local half = (deckY(k) - y0) / 2
		local zt = turnZ(k)
		table.insert(pts, Vector3.new(xA, y0, Z_TOP))
		table.insert(pts, Vector3.new(xA, y0 + half, zt))
		table.insert(pts, Vector3.new(xB, y0 + half, zt))
		table.insert(pts, Vector3.new(xB, deckY(k), Z_TOP))
	end
	table.insert(pts, Vector3.new(sx * 57, deckY(floor), Z_TOP - 0.5))
	return pts
end

function Anchors.walk(a: any, b: any?): number
	local pts = Anchors.route(a, b)
	local len = 0
	for i = 2, #pts do
		local p, q = pts[i - 1], pts[i]
		len += Vector2.new(q.X - p.X, q.Z - p.Z).Magnitude
	end
	return len
end

-- Owner layout (owner 2026-12-11, design/owner-ref: the owner arranged the plaza in Studio; model 132075481274623) ------
-- The owner's copy is the whole world shifted by OWNER_SHIFT (their Machine pivot (12, -154.8, -81.5) = ours (0, 0, -60)).
-- own(x, y, z, yaw) converts one of their model pivots (position + yaw in degrees) into our world.
local OWNER_SHIFT = Vector3.new(12, -154.8, -21.5)
local function own(x: number, y: number, z: number, yaw: number): CFrame
	return CFrame.new(Vector3.new(x, y, z) - OWNER_SHIFT) * CFrame.Angles(0, math.rad(yaw), 0)
end
Anchors.OwnerShift = OWNER_SHIFT
-- every model pivot World.Build sets to the owner's value (by name, the first match under workspace.World); the
-- anchors below are the same CFrames, so the server, the client and the world agree
Anchors.OwnerPivots = {
	AbilityStand = own(-4.4, -154.8, -27.6, -148),
	ShopStand = own(29.7, -152.8, -26.2, 142),
	PassStand = own(40.9, -154.8, -1.7, 90),
	UpgradeBooth = own(-46.3, -152.8, 6.8, 90),
	BoardWall = own(106, -146.1, 38.3, 90),
	StarterKiosk = own(42, -154.8, 11.5, 90),
	DealBoard = own(-18, -154.8, 1.2, -180),
	TicketBooth = own(-18, -154.8, -8, -90),
	VipRope = own(-18.5, -154.8, 10.9, -90),
	CarpetSign = own(-59.7, -154.8, -16.6, -180),
	PassSign_AllFloors = own(-73.6, -59.8, -81, 180), -- ON the Rooftop Rush deck landing (W), beside the floor sign
	PassSign_DoubleBalls = own(-83.6, -154.8, 11.2, -90),
	PassSign_DoubleTickets = own(41, -154.8, -18.5, 120),
	PassSign_JumpCoil = own(88, -154.8, 34.9, 90),
	PassSign_SpeedCoil = own(-61.6, -154.8, 34.9, -90),
	YardSign = own(-68.3, -142.2, 42.9, -90),
	YardSign_Lift = own(67.4, -142.2, 27.2, 154),
	-- unchanged by the owner (listed so the match is exact)
	BallPile = own(-70, -154.8, -4.5, 0),
	PileSign = own(-81, -143.8, -2.5, -119),
	GoalsBoard = own(-86, -154.8, 42.5, -94),
	HypeMeter = own(-85, -154.8, -46.5, -134),
	RowSign_Run = own(-14, -151.1, 40.5, -117),
	RowSign_Lift = own(38, -151.1, 40.5, 117),
}
local P = Anchors.OwnerPivots
Anchors.AbilityStand = P.AbilityStand
Anchors.ShopStand = P.ShopStand
Anchors.PassStand = P.PassStand
Anchors.BoardWall = P.BoardWall
Anchors.GoalsBoard = P.GoalsBoard
Anchors.HypeMeter = P.HypeMeter
-- the Supersize pad is a Part (the dump gives its centre): the plaza centre, facing the spawn
Anchors.SupersizePad = own(12, -154.8, -13.5, 180)
Anchors.Offers = {
	PassSigns = {
		DoubleTickets = P.PassSign_DoubleTickets,
		DoubleBalls = P.PassSign_DoubleBalls,
		SpeedCoil = P.PassSign_SpeedCoil,
		JumpCoil = P.PassSign_JumpCoil,
	},
	AllFloorsSign = P.PassSign_AllFloors,
	TicketBooth = P.TicketBooth,
	DealBoard = P.DealBoard,
	StarterKiosk = P.StarterKiosk,
	CarpetSign = P.CarpetSign,
	VipRope = P.VipRope,
}

return Anchors
