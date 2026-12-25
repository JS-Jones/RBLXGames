--!strict
--[[
	Shared/Sky: where the air is special (contract §4.2). PURE apart from reading Shared/Layout (data) when it exists;
	without Layout it falls back to the GDD centres in Config.World, so flight works on a flat stub.

	Sky.layout(): table?                  Shared.Layout (world-builder) or nil
	Sky.center(id): Vector3?              a town (or "Roost") centre: Layout.Towns[id].center, else Config.World
	Sky.safeAt(pos): string?              the Safe Roof the point is inside (horizontal radius, any height): town id or "Roost"
	Sky.isHigh(pos): boolean              above the Cloud Line
	Sky.zone(pos): "safe" | "high" | "low"
	Sky.ribbons(): { Lane }               the 20 tailwind lanes (10 town pairs x one each way), cached
		Lane = { id, from, to, a, b (flat ends of the covered middle), dir (flat unit a -> b), right (flat unit), len,
		         y0, y1, width }
	Sky.lane(pos, heading): (Lane?, number)   the lane the bird is riding (inside AND heading along it) + lateral offset
	Sky.at(pos, heading): Air             Air = { ribbon (1 or RibbonMult), pull: Vector3 (lateral, studs/s),
	                                              lane: Lane?, high, safe: string?, lift (thermal, studs/s) }
	Sky.thermals(): { Vector3 }           the sunflower-patch bases (Layout.Thermals; decision 47)
	Sky.thermalAt(pos): number            Sky.ThermalLift inside a column (Thermal radius, below ThermalTop), else 0
	Sky.crumbs(): { Trail }               one crumb trail per town pair on its LOW waypoint line (decision 47), cached:
		Trail = { id ("A-B"), pts: { Vector3 } (Crumbs.PerTrail), min, max (AABB) }; crumb id = trail index x 100 + i
	Sky.bounds(): { min: Vector3, max: Vector3 }   the soft world box (Flight.Bounds, ceiling)
	Sky.groundY(x, z): number             Layout.groundY, else 0 (Rindleford's plateau 230 inside its roof)
	Sky.isSea(pos): boolean               Layout.isSea, else x > Config.World.SeaX and y <= SeaLevel + 1.5
	Sky.pads(): { [string]: Vector3 }     every perch pad (Towns[t].stall/chute/board, Roost.counter/board), cached
	Sky.spawn(): CFrame                   the intro start (Layout.Intro.start, facing the basket's front) or Windy Hill
	Sky.reset()                           drops the caches (tests that swap Layout)
]]
local Config = require(script.Parent.Config)

export type Lane = {
	id: string,
	from: string,
	to: string,
	a: Vector3,
	b: Vector3,
	dir: Vector3,
	right: Vector3,
	len: number,
	y0: number,
	y1: number,
	width: number,
}
export type Air = { ribbon: number, pull: Vector3, lane: Lane?, high: boolean, safe: string?, lift: number }

local S = Config.Sky
local W = Config.World

local Sky = {}

local layoutCache: any = false
local lanes: { Lane }? = nil
local pads: { [string]: Vector3 }? = nil
local trails: { any }? = nil

function Sky.layout(): any
	if layoutCache == false then
		layoutCache = nil
		local mod = script.Parent:FindFirstChild("Layout")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(require, mod)
			if ok and type(res) == "table" then
				layoutCache = res
			end
		end
	end
	return layoutCache
end

function Sky.reset()
	layoutCache = false
	lanes = nil
	pads = nil
	trails = nil
end

local function vec(v: any): Vector3?
	if typeof(v) == "Vector3" then
		return v
	elseif typeof(v) == "CFrame" then
		return v.Position
	end
	return nil
end

function Sky.center(id: string): Vector3?
	local L = Sky.layout()
	if L then
		if id == "Roost" then
			local c = L.Roost and vec(L.Roost.center)
			if c then
				return c
			end
		else
			local t = L.Towns and L.Towns[id]
			local c = t and vec(t.center)
			if c then
				return c
			end
		end
	end
	if id == "Roost" then
		return W.Roost.center
	end
	local t = W.Towns[id]
	return t and t.center
end

local function safeRadius(id: string): number
	if id == "Roost" then
		return W.Roost.safe
	end
	local t = W.Towns[id]
	return if t then t.safe else 0
end

function Sky.safeAt(pos: Vector3): string?
	for _, id in W.TownOrder do
		local c = Sky.center(id)
		if c then
			local dx, dz = pos.X - c.X, pos.Z - c.Z
			local r = safeRadius(id)
			if dx * dx + dz * dz <= r * r then
				return id
			end
		end
	end
	local c = Sky.center("Roost")
	if c then
		local dx, dz = pos.X - c.X, pos.Z - c.Z
		if dx * dx + dz * dz <= W.Roost.safe * W.Roost.safe then
			return "Roost"
		end
	end
	return nil
end

function Sky.isHigh(pos: Vector3): boolean
	return pos.Y > S.CloudLineY
end

function Sky.zone(pos: Vector3): string
	if Sky.safeAt(pos) then
		return "safe"
	end
	return if Sky.isHigh(pos) then "high" else "low"
end

local function flatUnit(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else Vector3.new(0, 0, -1)
end

function Sky.ribbons(): { Lane }
	local cached = lanes
	if cached then
		return cached
	end
	local out: { Lane } = {}
	local order = W.TownOrder
	local trim = (1 - S.RibbonCover) / 2
	for i = 1, #order do
		for j = i + 1, #order do
			local ca, cb = Sky.center(order[i]), Sky.center(order[j])
			if ca and cb then
				for _, pair in { { order[i], order[j], ca, cb }, { order[j], order[i], cb, ca } } do
					local pa, pb = Vector3.new(pair[3].X, 0, pair[3].Z), Vector3.new(pair[4].X, 0, pair[4].Z)
					local dir = flatUnit(pb - pa)
					local right = dir:Cross(Vector3.yAxis)
					local off = right * (S.RibbonGap / 2)
					local full = (pb - pa).Magnitude
					-- the plateau town (raised centre): end the lane clear of Cheese Mountain's rim and houses (QA Q2)
					local ta = if pair[3].Y > 1 then math.max(full * trim, S.RibbonPlateauClear or 0) else full * trim
					local tb = if pair[4].Y > 1 then math.max(full * trim, S.RibbonPlateauClear or 0) else full * trim
					local a = pa + dir * ta + off
					local b = pb - dir * tb + off
					table.insert(out, {
						id = pair[1] .. "-" .. pair[2],
						from = pair[1],
						to = pair[2],
						a = a,
						b = b,
						dir = dir,
						right = right,
						len = (b - a).Magnitude,
						y0 = S.RibbonY[1],
						y1 = S.RibbonY[2],
						width = S.RibbonWidth,
					})
				end
			end
		end
	end
	lanes = out
	return out
end

function Sky.lane(pos: Vector3, heading: Vector3): (Lane?, number)
	if pos.Y < S.RibbonY[1] or pos.Y > S.RibbonY[2] then
		return nil, 0
	end
	local h = flatUnit(heading)
	for _, l in Sky.ribbons() do
		if h:Dot(l.dir) >= S.RibbonAlign then
			local rel = Vector3.new(pos.X - l.a.X, 0, pos.Z - l.a.Z)
			local along = rel:Dot(l.dir)
			if along >= 0 and along <= l.len then
				local lat = rel:Dot(l.right)
				if math.abs(lat) <= l.width / 2 then
					return l, lat
				end
			end
		end
	end
	return nil, 0
end

function Sky.at(pos: Vector3, heading: Vector3): Air
	local l, lat = Sky.lane(pos, heading)
	local pull = Vector3.zero
	if l then
		pull = -l.right * math.clamp(lat / math.max(1, l.width / 2), -1, 1) * S.RibbonPull
	end
	return {
		ribbon = if l then S.RibbonMult else 1,
		pull = pull,
		lane = l,
		high = Sky.isHigh(pos),
		safe = Sky.safeAt(pos),
		lift = Sky.thermalAt(pos),
	}
end

function Sky.thermals(): { Vector3 }
	local L = Sky.layout()
	local th = L and L.Thermals
	return if type(th) == "table" then th else {}
end

function Sky.thermalAt(pos: Vector3): number
	if pos.Y >= S.ThermalTop then
		return 0
	end
	local r2 = S.ThermalRadius * S.ThermalRadius
	for _, p in Sky.thermals() do
		local dx, dz = pos.X - p.X, pos.Z - p.Z
		if dx * dx + dz * dz <= r2 and pos.Y >= p.Y - 5 then
			return S.ThermalLift
		end
	end
	return 0
end

-- a point at fraction f along a polyline
local function along(pts: { Vector3 }, f: number): Vector3
	local total = 0
	for i = 2, #pts do
		total += (pts[i] - pts[i - 1]).Magnitude
	end
	local want = total * f
	for i = 2, #pts do
		local seg = (pts[i] - pts[i - 1]).Magnitude
		if want <= seg or i == #pts then
			return pts[i - 1]:Lerp(pts[i], if seg > 0 then math.clamp(want / seg, 0, 1) else 0)
		end
		want -= seg
	end
	return pts[1]
end

function Sky.crumbs(): { any }
	local cached = trails
	if cached then
		return cached
	end
	local C = Config.Crumbs
	local out = {}
	local L = Sky.layout()
	local wp = L and L.Waypoints
	local order = W.TownOrder
	for i = 1, #order do
		for j = i + 1, #order do
			local a, b = order[i], order[j]
			local line = wp and wp[a] and wp[a][b]
			if type(line) ~= "table" or #line < 2 then
				local ca, cb = Sky.center(a), Sky.center(b)
				line = if ca and cb then { ca + Vector3.new(0, C.FallbackY, 0), cb + Vector3.new(0, C.FallbackY, 0) } else nil
			end
			if line then
				local pts = {}
				local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
				for k = 1, C.PerTrail do
					local f = C.From + (C.To - C.From) * (k - 1) / math.max(1, C.PerTrail - 1)
					local p = along(line, f)
					local y = math.min(math.max(p.Y, Sky.groundY(p.X, p.Z) + C.MinClear), S.CloudLineY - 20)
					p = Vector3.new(p.X, y, p.Z)
					table.insert(pts, p)
					mn, mx = mn:Min(p), mx:Max(p)
				end
				table.insert(out, { id = a .. "-" .. b, pts = pts, min = mn, max = mx })
			end
		end
	end
	trails = out
	return out
end

function Sky.bounds(): { min: Vector3, max: Vector3 }
	local b = Config.Flight.Bounds
	return { min = Vector3.new(-b, -math.huge, -b), max = Vector3.new(b, Config.Flight.Ceiling, b) }
end

function Sky.groundY(x: number, z: number): number
	local L = Sky.layout()
	if L and type(L.groundY) == "function" then
		local ok, y = pcall(L.groundY, x, z)
		if ok and type(y) == "number" and y == y then
			return y
		end
	end
	local r = W.Towns.Rindleford
	local dx, dz = x - r.center.X, z - r.center.Z
	if dx * dx + dz * dz <= r.safe * r.safe then
		return r.center.Y
	end
	return 0
end

function Sky.isSea(pos: Vector3): boolean
	local L = Sky.layout()
	if L and type(L.isSea) == "function" then
		local ok, res = pcall(L.isSea, pos)
		if ok and type(res) == "boolean" then
			return res
		end
	end
	return pos.X > W.SeaX and pos.Y <= W.SeaLevel + 1.5
end

function Sky.pads(): { [string]: Vector3 }
	local cached = pads
	if cached then
		return cached
	end
	local out: { [string]: Vector3 } = {}
	local L = Sky.layout()
	if L then
		for id, t in (L.Towns or {}) :: { [string]: any } do
			for _, k in { "stall", "chute", "board" } do
				local p = vec(t[k])
				if p then
					out[id .. "." .. string.upper(string.sub(k, 1, 1)) .. string.sub(k, 2)] = p
				end
			end
		end
		if L.Roost then
			local c, b = vec(L.Roost.counter), vec(L.Roost.board)
			if c then
				out["Roost.Counter"] = c
			end
			if b then
				out["Roost.Board"] = b
			end
		end
	end
	pads = out
	return out
end

function Sky.spawn(): CFrame
	local L = Sky.layout()
	local intro = L and L.Intro
	local b = intro and intro.basket
	local start = intro and intro.start
	if typeof(b) == "CFrame" then
		if typeof(start) == "Vector3" then
			return CFrame.lookAt(start, start + Vector3.new(b.LookVector.X, 0, b.LookVector.Z))
		end
		return b
	elseif typeof(start) == "Vector3" then
		return CFrame.new(start)
	end
	local w = W.WindyHill
	local crumbsby = W.Towns.Crumbsby.center
	return CFrame.lookAt(w, Vector3.new(crumbsby.X, w.Y, crumbsby.Z))
end

return Sky
