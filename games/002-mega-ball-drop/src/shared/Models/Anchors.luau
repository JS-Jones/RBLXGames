--!strict
--[[
	Models/Anchors: the climb-loop anchors and the stair plan (owner: world-builder). Pure (needs only Config), so
	Shared/Layout can mirror it (Layout.Pile = Anchors.Pile, etc.) and the visual world and the server agree.
	gdd rev 3 (QA-03): stairs at 35 deg (1 rise x 1.4 run), flights <= 40 run, 10 x 10 landings, first step <= 8 from
	the Pile's edge, slide exit <= 10 from the Pile's edge, walk <= 80 / 150 / 245 studs to Low / Mid / Top.

	The climb ("grand stair"), all on the machine's WEST side, outside the board's x range (x < -57):
	  Low: one straight run NORTH up lane E (x -67..-57) from the Pile to the Low platform: a 28-rise flight, a 10-deep
	       in-line landing, a 12-rise flight, arriving at z -49 right at the deck's west bridge.
	  Mid / Top: from each deck platform, a flight SOUTH up lane W (x -77..-67), a U-turn landing, and a flight NORTH up
	       lane E (above the lower flights) that lands on the next deck's platform. Each deck gap is exactly 2 flights.
	  Deck platforms: x -77..-55, z -57..-49 at the deck top (the stair landing + the bridge to the deck's west end).

	Anchors.Pile = { Center, Radius }   Anchors.SlideExit   Anchors.UpgradeBooth   Anchors.Stairs (lanes, footprint)
	Anchors.flights(): { Flight }       every flight in order (Low first): { lane: "E"|"W", dir: -1|1 (z step sign),
	                                    z0, y0, rise, run, steps }; z0/y0 = the flight's foot
	Anchors.landings(): { { x0, x1, z0, z1, y } }   in-line, U-turn and deck platforms
	Anchors.route(deck): { Vector3 }    the walking line from the Pile's edge to the deck zone (for QA)
	Anchors.walk(deck): number          its horizontal length
]]

local Shared = script.Parent.Parent
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

local Anchors = {}

local RUN = 1.4 -- run per 1 stud of rise (35 deg)
Anchors.Run = RUN

-- lanes (10 wide); E hugs the west tower's front, W is west of it
Anchors.Stairs = {
	XMin = -77,
	XMax = -57,
	LaneE = { x0 = -67, x1 = -57 },
	LaneW = { x0 = -77, x1 = -67 },
	PlatformZ0 = -57,
	PlatformZ1 = -49,
	PlatformX1 = -55,
	Width = 10,
}

local function deckY(d: number): number
	return Config.Decks[d].Y
end

-- Low: 28 + landing 10 + 12, arriving at z -49
local LOW_A = 28
local LANDING = 10
local zTop = Anchors.Stairs.PlatformZ1 -- -49
local lowB = deckY(1) - LOW_A
local lowFootZ = zTop + (LOW_A + lowB) * RUN + LANDING -- the foot of the Low stair (south end)
Anchors.FootZ = lowFootZ
Anchors.FootX = (Anchors.Stairs.LaneE.x0 + Anchors.Stairs.LaneE.x1) / 2 -- -62

Anchors.Pile = { Center = Vector3.new(Anchors.FootX, 0, lowFootZ + 3 + 8), Radius = 8 }
Anchors.SlideExit = Vector3.new(-46, 0, Anchors.Pile.Center.Z - 2)
Anchors.UpgradeBooth = Vector3.new(-31, 0, Anchors.Pile.Center.Z - 3)

export type Flight = { lane: string, dir: number, z0: number, y0: number, rise: number, run: number, steps: number }

local function flight(lane: string, dir: number, z0: number, y0: number, rise: number): Flight
	local steps = math.max(1, math.floor(rise + 0.5))
	return { lane = lane, dir = dir, z0 = z0, y0 = y0, rise = rise, run = rise * RUN, steps = steps }
end

function Anchors.flights(): { Flight }
	local out: { Flight } = {}
	-- Low: north (z decreasing)
	table.insert(out, flight("E", -1, lowFootZ, 0, LOW_A))
	table.insert(out, flight("E", -1, lowFootZ - LOW_A * RUN - LANDING, LOW_A, lowB))
	-- Mid and Top: south up lane W, U-turn, north up lane E
	for d = 2, 3 do
		local y0 = deckY(d - 1)
		local half = (deckY(d) - y0) / 2
		table.insert(out, flight("W", 1, zTop, y0, half))
		local uz = zTop + half * RUN + LANDING
		table.insert(out, flight("E", -1, uz, y0 + half, half))
	end
	return out
end

function Anchors.landings(): { { x0: number, x1: number, z0: number, z1: number, y: number, kind: string } }
	local S = Anchors.Stairs
	local out = {}
	-- the Low in-line landing
	local z1 = lowFootZ - LOW_A * RUN
	table.insert(out, { x0 = S.LaneE.x0, x1 = S.LaneE.x1, z0 = z1 - LANDING, z1 = z1, y = LOW_A, kind = "Rest" })
	-- U-turns
	for d = 2, 3 do
		local y0 = deckY(d - 1)
		local half = (deckY(d) - y0) / 2
		local z0 = zTop + half * RUN
		table.insert(out, { x0 = S.XMin, x1 = S.XMax, z0 = z0, z1 = z0 + LANDING, y = y0 + half, kind = "Turn" })
	end
	-- deck platforms
	for d = 1, 3 do
		table.insert(out, { x0 = S.XMin, x1 = S.PlatformX1, z0 = S.PlatformZ0, z1 = S.PlatformZ1, y = deckY(d), kind = "Deck" .. d })
	end
	return out
end

-- the walking line from the Pile's north edge to the deck zone's edge (x = -57 on the platform), corners squared
function Anchors.route(deck: number): { Vector3 }
	local xE = Anchors.FootX
	local xW = (Anchors.Stairs.LaneW.x0 + Anchors.Stairs.LaneW.x1) / 2
	local pileEdge = Anchors.Pile.Center - Vector3.new(0, 0, Anchors.Pile.Radius)
	local pts = { pileEdge, Vector3.new(xE, 0, lowFootZ), Vector3.new(xE, deckY(1), zTop) }
	for d = 2, deck do
		local y0 = deckY(d - 1)
		local half = (deckY(d) - y0) / 2
		local zU = zTop + half * RUN
		table.insert(pts, Vector3.new(xW, y0, zTop))
		table.insert(pts, Vector3.new(xW, y0 + half, zU))
		table.insert(pts, Vector3.new(xW, y0 + half, zU + LANDING / 2))
		table.insert(pts, Vector3.new(xE, y0 + half, zU + LANDING / 2))
		table.insert(pts, Vector3.new(xE, y0 + half, zU))
		table.insert(pts, Vector3.new(xE, deckY(d), zTop))
	end
	table.insert(pts, Vector3.new(-57, deckY(deck), zTop))
	return pts
end

function Anchors.walk(deck: number): number
	local pts = Anchors.route(deck)
	local len = 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		len += Vector2.new(b.X - a.X, b.Z - a.Z).Magnitude
	end
	return len
end

return Anchors
