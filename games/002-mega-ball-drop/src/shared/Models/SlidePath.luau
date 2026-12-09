--!strict
--[[
	Models/SlidePath rev 4: the ONE shared slide every deck rides (owner: world-builder). Pure (needs Config and
	Models/Anchors only), so Shared/Layout, the server and the client can all follow it, and the visual trough
	(Models/Climb.buildSlide) is built from the same points. Owner note 2026-12-09: the slide is back, scaled to 10 floors.

	The slide: a pink helix round a violet column EAST of the east stairs (centre Anchors.Slide.Center = (101, -58),
	centreline radius 9, trough 6 wide). Every deck enters it at the helix's WEST point (x 92, z -58) through an
	opening in the north half of its east deck landing's outer edge (Anchors.Slide.Entries[k]). Each deck gap is a whole
	turn, so every entry meets the same spiral: 10 -> 2 are 1 turn each, Low -> ground is 1.75 turns, ending at the
	SOUTH point (101, -49) heading west. Then a flat ground run-out west along z -44 (under the east stairs and in front
	of the machine, clear of the bins' viewing strip), south along x -63 (east of the west tower and Jump Pad W0), and a
	short hook west to the exit by the Ball Pile (Anchors.SlideExit, about 10 studs from the Pile centre, at Pile Home).
	Angles increase counter-clockwise seen from above (x = cos, z = sin): west -> north -> east -> south.

	SlidePath.Center, .Radius (9), .Width (6), .Step (pi/8), .Turns { [k]: turns from deck k down to the level below }
	SlidePath.Exit: Vector3                  ground point where a rider steps off (= Anchors.SlideExit)
	SlidePath.trough(): { Vector3 }          the shared trough FLOOR-TOP polyline, deck 10's west point -> the exit end
	SlidePath.entryIndex(k): number          index in trough() of deck k's west point
	SlidePath.build(riderHeight = 3): { { Vector3 } }   per deck k (1..10): the rider's HRP points: the mouth on the
	                                         landing, the lip, then trough() from entryIndex(k), then the exit;
	                                         every point is the floor top + riderHeight (the exit: ground + riderHeight)
	SlidePath.length(k): number              that path's length in studs (for ride timing)
]]

local Shared = script.Parent.Parent
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local Anchors = require(script.Parent.Anchors)

local SlidePath = {}

local S = Anchors.Slide
SlidePath.Center = S.Center
SlidePath.Radius = S.Radius
SlidePath.Width = S.Width
SlidePath.Step = math.pi / 8
SlidePath.Exit = Anchors.SlideExit
SlidePath.BottomY = 0.6 -- floor top at the helix's south end
SlidePath.RunY = 0.4 -- floor top of the ground run-out

local N = Config.FloorCount
local turns: { number } = { 1.75 }
for k = 2, N do
	turns[k] = 1
end
SlidePath.Turns = turns

-- the ground run-out after the helix's south point (floor tops)
local RUN_OUT = {
	Vector3.new(91, 0.4, -44.5),
	Vector3.new(-57, 0.4, -44),
	Vector3.new(-63, 0.4, -38),
	Vector3.new(-63, 0.4, 5),
	Vector3.new(-66.5, 0.4, 10.5),
}

local function entryLevel(k: number): number
	return Config.Floors[k].Y - 1 -- the trough floor sits 1 stud below the deck landing at the mouth
end

local troughPts: { Vector3 }? = nil
local entryIdx: { [number]: number } = {}

function SlidePath.trough(): { Vector3 }
	if troughPts then
		return troughPts
	end
	local c, r, step = S.Center, S.Radius, SlidePath.Step
	local pts: { Vector3 } = {}
	local a = math.pi
	for k = N, 1, -1 do
		local y0 = entryLevel(k)
		local y1 = if k > 1 then entryLevel(k - 1) else SlidePath.BottomY
		local span = turns[k] * 2 * math.pi
		local n = math.floor(span / step + 0.5)
		entryIdx[k] = #pts + 1
		for s = 0, n - 1 do
			local f = s / n
			local ang = a + span * f
			table.insert(pts, Vector3.new(c.X + math.cos(ang) * r, y0 + (y1 - y0) * f, c.Z + math.sin(ang) * r))
		end
		a += span
	end
	-- the helix end: the south point, heading west
	table.insert(pts, Vector3.new(c.X + math.cos(a) * r, SlidePath.BottomY, c.Z + math.sin(a) * r))
	for _, p in RUN_OUT do
		table.insert(pts, p)
	end
	troughPts = pts
	return pts
end

function SlidePath.entryIndex(k: number): number
	SlidePath.trough()
	return entryIdx[k]
end

function SlidePath.build(riderHeight: number?): { { Vector3 } }
	local rh = riderHeight or 3
	local pts = SlidePath.trough()
	local up = Vector3.new(0, rh, 0)
	local out: { { Vector3 } } = {}
	for k = 1, N do
		local mouth: Vector3 = S.Entries[k]
		local path: { Vector3 } = {
			mouth + up,
			Vector3.new(S.LipX, Config.Floors[k].Y - 0.5, mouth.Z) + up,
		}
		for i = entryIdx[k], #pts do
			table.insert(path, pts[i] + up)
		end
		table.insert(path, SlidePath.Exit + up)
		out[k] = path
	end
	return out
end

function SlidePath.length(k: number): number
	local path = SlidePath.build()[k]
	local len = 0
	for i = 2, #path do
		len += (path[i] - path[i - 1]).Magnitude
	end
	return len
end

return SlidePath
