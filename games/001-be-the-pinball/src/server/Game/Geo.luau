--!strict
-- Geo (private to Game): the table geometry the server validators need, read from Shared.Layout (WP-Table, the single
-- source of truth). If Layout is missing or fails to load, it falls back to the GDD 4.3/4.4 numbers so the server
-- never breaks. Also: the ghost waypoint graph (GDD 4.4 linking rule) and small 2D helpers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

export type Box = { x0: number, x1: number, y0: number, y1: number }
export type Circle = { x: number, y: number, r: number }
export type Sling = { a: Vector2, b: Vector2, c: Vector2 }
export type Lane = { index: number, x0: number, x1: number, cx: number }
export type Pedestal = { id: string, x: number, y: number, when: string }

local Geo = {}

Geo.bounds = { x0 = -90, x1 = 106, y0 = 0, y1 = 320 } :: Box
Geo.bumpers = {
	L = { x = -34, y = 198, r = 9 },
	R = { x = 34, y = 198, r = 9 },
	Nest = { x = 0, y = 228, r = 13 },
	C = { x = 0, y = 165, r = 8 }, -- rev 4 BumperC
} :: { [string]: Circle }
-- rev 4: every Layout circle of kind "Post" (sling posts, separators, ramp posts), by id; each scores (gdd 26.10)
Geo.posts = {} :: { [string]: Circle }
Geo.slings = {
	L = { a = Vector2.new(-60, 104), b = Vector2.new(-60, 70), c = Vector2.new(-40, 58) },
	R = { a = Vector2.new(60, 104), b = Vector2.new(60, 70), c = Vector2.new(40, 58) },
} :: { [string]: Sling }
Geo.flippers = { L = Vector2.new(-31, 46), R = Vector2.new(31, 46) } :: { [string]: Vector2 }
Geo.lanes = {
	{ index = 1, x0 = -46.5, x1 = -25.5, cx = -36 },
	{ index = 2, x0 = -22.5, x1 = -1.5, cx = -12 },
	{ index = 3, x0 = 1.5, x1 = 22.5, cx = 12 },
	{ index = 4, x0 = 25.5, x1 = 46.5, cx = 36 },
} :: { Lane }
Geo.rampChannel = { x0 = -74, x1 = -58, y0 = 140, y1 = 206 } :: Box
Geo.kickback = {
	L = { x0 = -90, x1 = -77, y0 = 18, y1 = 34 },
	R = { x0 = 77, x1 = 90, y0 = 18, y1 = 34 },
} :: { [string]: Box }
Geo.eyes = {
	[1] = Vector2.new(13 * math.cos(math.rad(232)), 228 + 13 * math.sin(math.rad(232))),
	[2] = Vector2.new(13 * math.cos(math.rad(308)), 228 + 13 * math.sin(math.rad(308))),
} :: { [number]: Vector2 }
Geo.pedestals = {
	P1 = { id = "P1", x = -40, y = 130, when = "Always" },
	P2 = { id = "P2", x = 44, y = 150, when = "Always" },
	P3 = { id = "P3", x = 0, y = 120, when = "Crowd" },
	RP1 = { id = "RP1", x = -20, y = 170, when = "Rampage" },
	RP2 = { id = "RP2", x = 60, y = 236, when = "Rampage" },
	RP3 = { id = "RP3", x = -62, y = 240, when = "Rampage" },
} :: { [string]: Pedestal }
Geo.pedestalOrder = { "P1", "P2", "P3", "RP1", "RP2", "RP3" }
Geo.waypoints = {
	Vector2.new(-24, 88),
	Vector2.new(0, 96),
	Vector2.new(24, 88),
	Vector2.new(-48, 124),
	Vector2.new(-16, 124),
	Vector2.new(16, 124),
	Vector2.new(48, 124),
	Vector2.new(-36, 158),
	Vector2.new(0, 160),
	Vector2.new(36, 158),
	Vector2.new(0, 190),
	Vector2.new(66, 186),
	Vector2.new(-60, 236),
	Vector2.new(-18, 252),
	Vector2.new(18, 252),
	Vector2.new(60, 236),
	Vector2.new(-40, 224),
	Vector2.new(40, 224),
} :: { Vector2 }
Geo.rexArea = { x0 = -70, x1 = 70, y0 = 60, y1 = 260 } :: Box
Geo.plungerRest = Vector2.new(98, 14)
-- The Spine Ramp ride (GDD 4.3) leaves the playfield box (x down to -108); Layout.rampPath overrides this fallback.
Geo.rampPath = {
	Vector2.new(-66, 194),
	Vector2.new(-66, 204),
	Vector2.new(-69, 211),
	Vector2.new(-84, 226),
	Vector2.new(-104, 240),
	Vector2.new(-108, 256),
	Vector2.new(-92, 263),
	Vector2.new(-60, 257),
	Vector2.new(-52, 256),
} :: { Vector2 }
-- bounds grown to also contain the ramp path: the box for off-playfield ride states (Ramp, Tunnel, Nest, Held).
Geo.rideBounds = table.clone(Geo.bounds) :: Box
Geo.fromLayout = false

local function num(v: any, d: number): number
	return if type(v) == "number" then v else d
end

local function readBox(b: any, d: Box): Box
	if type(b) ~= "table" then
		return d
	end
	return { x0 = num(b.x0, d.x0), x1 = num(b.x1, d.x1), y0 = num(b.y0, d.y0), y1 = num(b.y1, d.y1) }
end

local function readCircle(c: any, d: Circle): Circle
	if type(c) ~= "table" then
		return d
	end
	return { x = num(c.x, d.x), y = num(c.y, d.y), r = num(c.r, d.r) }
end

local function load()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild("Layout")
	if not (mod and mod:IsA("ModuleScript")) then
		return
	end
	local ok, Layout = pcall(require, mod)
	if not ok or type(Layout) ~= "table" or type((Layout :: any).Default) ~= "table" then
		warn("[Game.Geo] Layout failed to load; using the GDD fallback geometry:", Layout)
		return
	end
	local L = (Layout :: any).Default
	local ok2, err = pcall(function()
		Geo.bounds = readBox(L.bounds, Geo.bounds)
		if type(L.bumpers) == "table" then
			for _, k in { "L", "R", "Nest", "C" } do
				Geo.bumpers[k] = readCircle(L.bumpers[k], Geo.bumpers[k])
			end
		end
		if type(L.slings) == "table" then
			for _, k in { "L", "R" } do
				local s = L.slings[k]
				if type(s) == "table" and typeof(s.a) == "Vector2" and typeof(s.b) == "Vector2" and typeof(s.c) == "Vector2" then
					Geo.slings[k] = { a = s.a, b = s.b, c = s.c }
				end
			end
		end
		if type(L.flippers) == "table" then
			for _, k in { "L", "R" } do
				local f = L.flippers[k]
				if type(f) == "table" and type(f.px) == "number" and type(f.py) == "number" then
					Geo.flippers[k] = Vector2.new(f.px, f.py)
				end
			end
		end
		if type(L.lanes) == "table" and #L.lanes == 4 then
			local lanes = {}
			for i, ln in L.lanes do
				lanes[i] = { index = num(ln.index, i), x0 = num(ln.x0, Geo.lanes[i].x0), x1 = num(ln.x1, Geo.lanes[i].x1), cx = num(ln.cx, Geo.lanes[i].cx) }
			end
			table.sort(lanes, function(a, b)
				return a.index < b.index
			end)
			Geo.lanes = lanes
		end
		Geo.rampChannel = readBox(L.rampChannel, Geo.rampChannel)
		if type(L.kickback) == "table" then
			Geo.kickback.L = readBox(L.kickback.L, Geo.kickback.L)
			Geo.kickback.R = readBox(L.kickback.R, Geo.kickback.R)
		end
		if type(L.eyes) == "table" then
			for i, e in L.eyes do
				if type(e) == "table" and type(e.x) == "number" and type(e.y) == "number" then
					Geo.eyes[num(e.index, i)] = Vector2.new(e.x, e.y)
				end
			end
		end
		if type(L.pedestals) == "table" then
			for id, p in L.pedestals do
				if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
					local key = if type(p.id) == "string" then p.id else tostring(id)
					local old = Geo.pedestals[key]
					Geo.pedestals[key] = { id = key, x = p.x, y = p.y, when = if type(p.when) == "string" then p.when elseif old then old.when else "Always" }
				end
			end
		end
		if type(L.waypoints) == "table" and #L.waypoints >= 2 then
			local wps = {}
			for i, w in L.waypoints do
				if typeof(w) == "Vector2" then
					wps[i] = w
				end
			end
			if #wps == #L.waypoints then
				Geo.waypoints = wps
			end
		end
		Geo.rexArea = readBox(L.rexArea, Geo.rexArea)
		if type(L.circles) == "table" then
			for _, c in L.circles do
				if type(c) == "table" and c.kind == "Post" and type(c.id) == "string" then
					Geo.posts[c.id] = readCircle(c, { x = 0, y = 0, r = 2 })
				end
			end
		end
		if typeof(L.plungerRest) == "Vector2" then
			Geo.plungerRest = L.plungerRest
		end
		if type(L.rampPath) == "table" and #L.rampPath >= 2 then
			local pts = {}
			for _, v in L.rampPath do
				if typeof(v) == "Vector3" or typeof(v) == "Vector2" then
					table.insert(pts, Vector2.new(v.X, v.Y))
				end
			end
			if #pts == #L.rampPath then
				Geo.rampPath = pts
			end
		end
	end)
	if ok2 then
		Geo.fromLayout = true
	else
		warn("[Game.Geo] Layout has an unexpected shape; using the GDD fallback for the rest:", err)
	end
end
load()

-- rideBounds = bounds plus the bounding box of the ramp path (Catmull-Rom stays within a few studs of its points;
-- callers add their own pad).
do
	local b = Geo.bounds
	local r = { x0 = b.x0, x1 = b.x1, y0 = b.y0, y1 = b.y1 }
	for _, p in Geo.rampPath do
		r.x0 = math.min(r.x0, p.X)
		r.x1 = math.max(r.x1, p.X)
		r.y0 = math.min(r.y0, p.Y)
		r.y1 = math.max(r.y1, p.Y)
	end
	Geo.rideBounds = r
end

-- Distance from point p to segment ab.
function Geo.segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	return (p - (a + ab * t)).Magnitude
end

function Geo.inBox(x: number, y: number, b: Box, pad: number?): boolean
	local s = pad or 0
	return x >= b.x0 - s and x <= b.x1 + s and y >= b.y0 - s and y <= b.y1 + s
end

function Geo.inBounds(x: number, y: number, pad: number?): boolean
	return Geo.inBox(x, y, Geo.bounds, pad)
end

-- Bounds for ride states (Ramp, Tunnel, Nest, Held): the playfield box widened to contain the ramp path.
function Geo.inRideBounds(x: number, y: number, pad: number?): boolean
	return Geo.inBox(x, y, Geo.rideBounds, pad)
end

-- GDD 4.4: link two waypoints if they're <= LinkDist apart and the line stays more than r + 4 from every bumper.
local function computeEdges(linkDist: number): { { number } }
	local wps = Geo.waypoints
	local adj: { { number } } = {}
	for i = 1, #wps do
		adj[i] = {}
	end
	for i = 1, #wps do
		for j = i + 1, #wps do
			local a, b = wps[i], wps[j]
			if (a - b).Magnitude <= linkDist then
				local clear = true
				for _, c in Geo.bumpers do
					if Geo.segDist(Vector2.new(c.x, c.y), a, b) <= c.r + 4 then
						clear = false
						break
					end
				end
				if clear then
					table.insert(adj[i], j)
					table.insert(adj[j], i)
				end
			end
		end
	end
	return adj
end
Geo.adjacency = computeEdges(Config.Ghost.WaypointLinkDist)

-- minY (optional): only waypoints at or above it count (falls back to all of them if none qualifies).
function Geo.nearestWaypoint(x: number, y: number, minY: number?): number
	local best, bestD = 1, math.huge
	local p = Vector2.new(x, y)
	local floor = minY or -math.huge
	local any = false
	for _, w in Geo.waypoints do
		if w.Y >= floor then
			any = true
			break
		end
	end
	if not any then
		floor = -math.huge
	end
	for i, w in Geo.waypoints do
		local d = (w - p).Magnitude
		if w.Y >= floor and d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

return Geo
