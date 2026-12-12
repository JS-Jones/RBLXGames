--!strict
--[[
	Game/Nozzle/Nav: the hand-placed node graph, reachability, steering casts and snaps (contract 7, adv. 4-5).
	No PathfindingService: live play runs the same graph code the tests run.

	Nav.load(folder)                       nodes N01.. (Parts) with attr Links "N02,N07" and Patrol (int); all-pairs
	                                       next-hop precomputed (Floyd-Warshall, <= 60 nodes)
	Nav.count(): number   Nav.node(i): Vector3   Nav.patrol(): { number }  (node indices in Patrol order)
	Nav.clear(a, b): boolean               a body-sized spherecast (r 4.5 at y floor + 4.6) finds nothing in Solid
	Nav.lineClear(a, b, y?): boolean       a thin ray at y (default floor + 2)
	Nav.nearest(p, visible?): number?      nearest node (optionally with a clear body cast from p)
	Nav.nearestToward(p, toward, minLinks): number?   a HOP landing: >= minLinks links from p's nearest node
	Nav.reachable(p): boolean              not in a gap AND a node within ReachNode has a clear ray to p
	Nav.waypoint(from, to, avoid?): Vector3   the next point to steer at (direct, or the next graph hop)
	Nav.steer(cf, goal, speed, dt, turnRate): (CFrame, blocked, hit)   hit = something is ahead (sliding or blocked)
	Nav.overlaps(cf): boolean              the body sphere overlaps Solid (spherecasts ignore parts they start in)
	Nav.inBounds(p): boolean
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Parent.Ctx)

local N = Config.Nozzle

local Nav = {}

local nodes: { Vector3 } = {}
local names: { [string]: number } = {}
local links: { { number } } = {}
local nextHop: { { number } } = {}
local hops: { { number } } = {}
local patrolOrder: { number } = {}

function Nav.load(folder: Instance?)
	table.clear(nodes)
	table.clear(names)
	table.clear(links)
	table.clear(nextHop)
	table.clear(hops)
	table.clear(patrolOrder)
	if not folder then
		return
	end
	local parts = {}
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") then
			table.insert(parts, c)
		end
	end
	table.sort(parts, function(x, y)
		return x.Name < y.Name
	end)
	local patrol = {}
	for i, p in parts do
		nodes[i] = Vector3.new(p.Position.X, Ctx.floorY, p.Position.Z)
		names[p.Name] = i
		links[i] = {}
		local pr = p:GetAttribute("Patrol")
		if type(pr) == "number" then
			table.insert(patrol, { i = i, o = pr })
		end
	end
	for i, p in parts do
		local s = p:GetAttribute("Links")
		if type(s) == "string" then
			for name in string.gmatch(s, "[^,%s]+") do
				local j = names[name]
				if j and j ~= i then
					if not table.find(links[i], j) then
						table.insert(links[i], j)
					end
					if not table.find(links[j], i) then
						table.insert(links[j], i)
					end
				end
			end
		end
	end
	table.sort(patrol, function(x, y)
		return x.o < y.o
	end)
	for _, e in patrol do
		table.insert(patrolOrder, e.i)
	end
	if #patrolOrder == 0 then
		for i = 1, #nodes do
			table.insert(patrolOrder, i)
		end
	end
	-- all-pairs shortest paths (distance-weighted) and hop counts
	local n = #nodes
	local dist: { { number } } = {}
	for i = 1, n do
		dist[i] = {}
		nextHop[i] = {}
		hops[i] = {}
		for j = 1, n do
			dist[i][j] = if i == j then 0 else math.huge
			nextHop[i][j] = if i == j then i else 0
			hops[i][j] = if i == j then 0 else math.huge
		end
		for _, j in links[i] do
			dist[i][j] = (nodes[i] - nodes[j]).Magnitude
			nextHop[i][j] = j
			hops[i][j] = 1
		end
	end
	for k = 1, n do
		for i = 1, n do
			local dik = dist[i][k]
			if dik < math.huge then
				for j = 1, n do
					local d = dik + dist[k][j]
					if d < dist[i][j] then
						dist[i][j] = d
						nextHop[i][j] = nextHop[i][k]
					end
					local hk = hops[i][k] + hops[k][j]
					if hk < hops[i][j] then
						hops[i][j] = hk
					end
				end
			end
		end
	end
end

function Nav.count(): number
	return #nodes
end

function Nav.node(i: number): Vector3
	return nodes[i]
end

function Nav.patrol(): { number }
	return patrolOrder
end

function Nav.links(i: number): { number }
	return links[i] or {}
end

function Nav.hopsBetween(i: number, j: number): number
	return hops[i] and hops[i][j] or math.huge
end

local function bodyY(): number
	return Ctx.floorY + N.CastHeight
end

function Nav.clear(a: Vector3, b: Vector3): boolean
	local from = Vector3.new(a.X, bodyY(), a.Z)
	local to = Vector3.new(b.X, bodyY(), b.Z)
	local d = to - from
	if d.Magnitude < 0.05 then
		return true
	end
	local hit = workspace:Spherecast(from, N.CastRadius, d, Ctx.solidParams())
	return hit == nil
end

function Nav.lineClear(a: Vector3, b: Vector3, y: number?): boolean
	local yy = y or (Ctx.floorY + 2)
	local from = Vector3.new(a.X, yy, a.Z)
	local to = Vector3.new(b.X, yy, b.Z)
	local d = to - from
	if d.Magnitude < 0.05 then
		return true
	end
	return workspace:Raycast(from, d, Ctx.solidParams()) == nil
end

function Nav.nearest(p: Vector3, visible: boolean?): number?
	local best: number? = nil
	local bd = math.huge
	for i, q in nodes do
		local d = Rules.flat(q - p).Magnitude
		if d < bd and (not visible or Nav.clear(p, q)) then
			bd = d
			best = i
		end
	end
	if best == nil and visible then
		return Nav.nearest(p, false)
	end
	return best
end

function Nav.nearestToward(p: Vector3, toward: Vector3, minLinks: number): number?
	local cur = Nav.nearest(p, false)
	local best: number? = nil
	local bd = math.huge
	for i, q in nodes do
		if cur == nil or Nav.hopsBetween(cur, i) >= minLinks then
			local d = Rules.flat(q - toward).Magnitude
			local hopFar = Rules.flat(q - p).Magnitude
			if d < bd and hopFar <= 45 then
				bd = d
				best = i
			end
		end
	end
	return best or cur
end

function Nav.reachable(p: Vector3): boolean
	if Ctx.S.Doors and Ctx.S.Doors.inGap(p) then
		return false
	end
	for _, q in nodes do
		if Rules.flat(q - p).Magnitude <= N.ReachNode and Nav.lineClear(q, p) then
			return true
		end
	end
	return false
end

function Nav.waypoint(from: Vector3, to: Vector3): Vector3
	if Nav.clear(from, to) then
		return to
	end
	local c = Nav.nearest(from, true)
	local g = Nav.nearest(to, false)
	if not c or not g then
		return to
	end
	if c == g then
		if Rules.flat(nodes[c] - from).Magnitude > N.NodeArrive then
			return nodes[c]
		end
		return to
	end
	local nx = nextHop[c][g]
	if nx == nil or nx == 0 then
		return nodes[c]
	end
	if Nav.clear(from, nodes[nx]) then
		return nodes[nx]
	end
	return nodes[c]
end

local function castAhead(cf: CFrame, dir: Vector3, len: number): RaycastResult?
	local origin = cf.Position + Rules.flat(cf.LookVector) * N.CastForward
	origin = Vector3.new(origin.X, bodyY(), origin.Z)
	return workspace:Spherecast(origin, N.CastRadius, dir * len, Ctx.solidParams())
end

function Nav.steer(cf: CFrame, goal: Vector3, speed: number, dt: number, turnRate: number): (CFrame, boolean, boolean)
	local turned = Rules.yawToward(cf, goal, turnRate * dt)
	local want = Rules.flat(goal - cf.Position)
	local dist = want.Magnitude
	if dist < 0.2 or speed <= 0 then
		return turned, false, false
	end
	local dir = want.Unit
	local facing = Rules.flat(turned.LookVector).Unit:Dot(dir)
	local sp = speed * (if facing > 0.5 then 1 else 0.35)
	local stepLen = math.min(sp * dt, dist)
	local look = N.LookAhead + sp * dt
	local hit = castAhead(turned, dir, look)
	if hit then
		local nrm = Rules.flat(hit.Normal)
		if nrm.Magnitude > 1e-3 then
			nrm = nrm.Unit
			local tangent = dir - nrm * dir:Dot(nrm)
			if tangent.Magnitude > 0.1 then
				tangent = tangent.Unit
				if not castAhead(turned, tangent, look) then
					return turned + tangent * stepLen * 0.8, false, true
				end
			end
		end
		return turned, true, true
	end
	return turned + dir * stepLen, false, false
end

function Nav.overlaps(cf: CFrame): boolean
	local c = Vector3.new(cf.Position.X, bodyY(), cf.Position.Z) + Rules.flat(cf.LookVector) * N.CastForward
	local parts = workspace:GetPartBoundsInRadius(c, N.CastRadius * 0.9, Ctx.solidOverlap())
	return #parts > 0
end

function Nav.inBounds(p: Vector3): boolean
	local b = Ctx.anchor("Bounds")
	if not b or not b:IsA("BasePart") then
		return true
	end
	local rel = b.CFrame:PointToObjectSpace(p)
	local h = b.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Z) <= h.Z
end

return Nav
