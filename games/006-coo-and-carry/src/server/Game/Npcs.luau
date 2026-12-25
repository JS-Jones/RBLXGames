--!strict
--[[
	Game/Npcs: NPC Postbirds (contract §5.8; gdd §11; decision 5). Trade only: no letters, no snatching. They buy from
	the REAL piles and sell into the REAL bubbles (Game/Market npcBuy / npcSell, the same prices and shared cap, a
	purse of their own), so no goods ever appear from nothing; crates they lose are NPC-tagged (70 %).
	Count by humans (Npc.Count: 3, 2 at 7-10, 1 at 11+). Satchel Npc.Satchel, Wings I. Each trip: pause Npc.Pause at
	the stall (FILL), fly to a town that wants the good at Npc.LowY or Npc.HighY (HighShare of trips, seeded) along
	Layout.Waypoints, sell at the chute, hop to that town's stall, repeat. Movement is kinematic on a virtual body in
	Actors (Flight speeds: MaxH x (1 - FillSlow x fill) x the ribbon, x DizzySpeed while Dizzy), so hawks, the Snatch
	and loose crates treat them exactly like players. Public attrs on the Folder workspace.Npcs.<key>: Name, Tower,
	Load, Cap, Zone, RuffledUntil, DizzyUntil.

	Npcs.Start()  Npcs.reset()  Npcs.step(now, dt)
	Npcs.list(): { Npc }   Npcs.get(key): Npc?   Npcs.stageForIntro(pos?): Npc?   (the scripted first-minute dive)
	Npc = { npc = true, fake = true, id (negative), key "n1".., name, attrs, cargo, cap, coins, plan, folder,
	        bought, sold, lost, caught (units: the ledger cargo + sold + lost == bought + caught) }
	Npcs.counts(): { bought, sold, caught }   units through the market (test 080's ledger)
	Npcs.route(a, b, y): { Vector3 }   the flight line a stall -> b chute (tests; low routes climb before Cheese Mountain)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content) :: any
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Sky = require(ReplicatedStorage.Shared.Sky)
local M = require(ReplicatedStorage.Shared.Market)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Market = require(script.Parent.Market)
local Who = require(script.Parent.Who)
local Orders = require(script.Parent.Orders)

local N = Config.Npc
local G = Config.Goods :: any

local Npcs = {}

local npcs: { any } = {}
local nextK = 0
local counts = { bought = 0, sold = 0 }
local folder: Folder? = nil

function Npcs.list(): { any }
	return npcs
end

function Npcs.get(key: string): any
	for _, n in npcs do
		if n.key == key then
			return n
		end
	end
	return nil
end

function Npcs.counts(): { [string]: number }
	return table.clone(counts)
end

local function root(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local existing = workspace:FindFirstChild("Npcs")
	if existing and existing:IsA("Folder") then
		folder = existing
		return existing
	end
	local nf = Instance.new("Folder")
	nf.Name = "Npcs"
	nf.Parent = workspace
	folder = nf
	return nf
end

local function pad(town: string, kind: string): Vector3
	local p = Sky.pads()[town .. "." .. kind]
	return p or (Sky.center(town) or Vector3.zero) + Vector3.new(0, 10, 0)
end

local function cruiseAt(x: number, z: number, y: number): number
	return math.max(y, Sky.groundY(x, z) + 40)
end

-- the plateau town (raised centre) and the ring a low Postbird must already be up at plateau + 60 by (QA Q3)
local function plateau(): (Vector3?, number)
	for _, id in Config.World.TownOrder do
		local c = Sky.center(id)
		local t = Config.World.Towns[id]
		if c and c.Y > 1 and t then
			return c, t.safe + 30
		end
	end
	return nil, 0
end

-- the route from town a's stall to town b's chute at cruise height y
local function route(a: string, b: string, y: number): { Vector3 }
	local raw = {}
	local s = pad(a, "Stall")
	table.insert(raw, Vector3.new(s.X, cruiseAt(s.X, s.Z, y), s.Z))
	local L = Sky.layout()
	local wps = L and L.Waypoints and L.Waypoints[a] and L.Waypoints[a][b]
	if type(wps) == "table" then
		for _, w in wps do
			if typeof(w) == "Vector3" then
				-- keep the Y Layout raised (the plateau rim waypoint)
				table.insert(raw, Vector3.new(w.X, math.max(w.Y, cruiseAt(w.X, w.Z, y)), w.Z))
			end
		end
	end
	local c = pad(b, "Chute")
	table.insert(raw, Vector3.new(c.X, cruiseAt(c.X, c.Z, y), c.Z))
	-- climb to plateau + 60 before the mountain's ring (and only leave it there on the way out)
	local pc, ring = plateau()
	local pts = {}
	if pc then
		local hy = pc.Y + 60
		local function d(p: Vector3): number
			return Vector3.new(p.X - pc.X, 0, p.Z - pc.Z).Magnitude
		end
		for i, p in raw do
			if i > 1 then
				local q = raw[i - 1]
				local dq, dp = d(q), d(p)
				if (dq < ring) ~= (dp < ring) and math.abs(dp - dq) > 1e-3 then
					local t = math.clamp((ring - dq) / (dp - dq), 0, 1)
					local x = q:Lerp(p, t)
					table.insert(pts, Vector3.new(x.X, math.max(hy, x.Y), x.Z))
				end
			end
			table.insert(pts, if d(p) < ring then Vector3.new(p.X, math.max(hy, p.Y), p.Z) else p)
		end
	else
		pts = raw
	end
	table.insert(pts, c + Vector3.new(0, 1, 0))
	return pts
end
Npcs.route = route -- tests (130)

local function publish(n: any)
	Who.set(n, "Tower", Cargo.encode(n.cargo))
	Who.set(n, "Load", Cargo.weight(n.cargo))
	Who.set(n, "Cap", n.cap)
end

local function buyerFor(g: string): string
	local wants = G[g].wants
	return wants[Ctx.rng("npcroute"):NextInteger(1, #wants)]
end

-- a Big Order job (gdd 11: one load of BigOrderUnits, arriving BigOrderArrive s in): at the maker's stall buy
-- the units from the REAL pile and fly to the order town (waiting so it never lands before `earliest`); elsewhere
-- fly empty-handed to the maker first. Returns true when it planned the trip.
local function jobTrip(n: any, town: string, now: number): boolean
	local j = Orders.job(n)
	if not j then
		return false
	end
	local maker = nil
	for _, g in G.Order do
		if g == j.good then
			maker = G[g].town
		end
	end
	if not maker or maker == j.town then
		return false
	end
	if town == maker and Cargo.weight(n.cargo) + G[j.good].weight > n.cap then
		return false -- no room at all: it sells its load first
	end
	local high = Ctx.rng("npcsky"):NextNumber() < N.HighShare
	local y = if high then N.HighY else N.LowY
	if town == maker then
		local k = Market.npcBuy(n, town, j.units)
		counts.bought += k
		n.bought += k
		publish(n)
		if k < 1 then
			return false
		end
		local pts = route(town, j.town, y)
		local dist = 0
		for i = 2, #pts do
			dist += (pts[i] - pts[i - 1]).Magnitude
		end
		local eta = dist / (Config.Flight.MaxH * N.Speed)
		n.plan = { state = "pause", untilT = math.max(now + N.Pause, j.earliest - eta), town = town, to = j.town, high = high, pts = pts, i = 1, job = j }
	else
		n.plan = { state = "pause", untilT = now + 1, town = town, to = maker, high = high, pts = route(town, maker, y), i = 1, fetch = true }
	end
	return true
end

-- a straight line from where the bird is to a town's pad at cruise height y
local function direct(n: any, to: Vector3, y: number): { Vector3 }
	local p = Who.pos(n) or to
	return {
		Vector3.new(p.X, cruiseAt(p.X, p.Z, y), p.Z),
		Vector3.new(to.X, cruiseAt(to.X, to.Z, y), to.Z),
		to + Vector3.new(0, 1, 0),
	}
end

-- a Big Order started while the Postbird flies: with the good aboard straight to the order chute, else to the
-- maker's chute (then its stall: jobTrip buys the load from the real pile)
local function redirect(n: any, j: any, _now: number): boolean
	local maker = G[j.good] and G[j.good].town
	if not maker then
		return false
	end
	local y = if n.plan and n.plan.high then N.HighY else N.LowY
	if Cargo.units(n.cargo, j.good) >= j.units then
		-- it already carries the load: to the order town's stall, perched there until its arrival time
		n.plan = { state = "fly", town = n.plan.town, to = j.town, high = y == N.HighY, pts = direct(n, pad(j.town, "Stall"), y), i = 1, stage = j }
	else
		-- room at the maker after selling there what it wants? Otherwise finish this trip (the next stall picks it up)
		local keep = 0
		for _, st in n.cargo do
			if not M.wanted(maker, st.g) then
				keep += G[st.g].weight * st.n
			end
		end
		if keep + G[j.good].weight > n.cap then
			return false
		end
		n.plan = { state = "fly", town = n.plan.town, to = maker, high = y == N.HighY, pts = direct(n, pad(maker, "Chute"), y), i = 1, fetch = true }
	end
	return true
end

-- at town's stall: FILL from the real pile, then plan the flight to a buyer
local function startTrip(n: any, town: string, now: number)
	if jobTrip(n, town, now) then
		return
	end
	local k = Market.npcBuy(n, town)
	counts.bought += k
	n.bought += k
	publish(n)
	local g = M.makes(town) or "Crusts"
	local to = buyerFor(g)
	local high = Ctx.rng("npcsky"):NextNumber() < N.HighShare
	n.plan = {
		state = "pause",
		untilT = now + N.Pause,
		town = town,
		to = to,
		high = high,
		pts = route(town, to, if high then N.HighY else N.LowY),
		i = 1,
	}
end

local function spawnNpc(now: number): any
	nextK += 1
	local k = nextK
	local towns = Config.World.TownOrder
	local town = towns[(k - 1) % #towns + 1]
	local names = Content.Npc.Names
	local n = {
		npc = true,
		fake = true,
		id = -100000 - k,
		key = "n" .. k,
		name = names[(k - 1) % #names + 1],
		attrs = {},
		cargo = {},
		cap = N.Satchel,
		coins = N.Coins,
		bought = 0,
		sold = 0,
		lost = 0,
		caught = 0,
		plan = nil,
		folder = nil :: Folder?,
	}
	local f = Instance.new("Folder")
	f.Name = n.key
	f.Parent = root()
	n.folder = f
	Who.set(n, "Name", n.name)
	Who.set(n, "Npc", true)
	Actors.ensure(n)
	local p = pad(town, "Stall") + Vector3.new(0, 1, 0)
	Actors.setPos(n, p)
	table.insert(npcs, n)
	startTrip(n, town, now)
	return n
end

local function despawn(i: number)
	local n = table.remove(npcs, i)
	if n then
		Actors.remove(n)
		Market.forget(n)
		if n.folder then
			n.folder:Destroy()
		end
	end
end

local function want(): number
	local humans = #Ctx.handles()
	for _, row in N.Count do
		if humans <= row.maxPlayers then
			return row.n
		end
	end
	return N.Count[#N.Count].n
end

local function fly(n: any, now: number, dt: number)
	local plan = n.plan
	local b = Actors.body(n)
	if not b then
		return
	end
	local target = plan.pts[plan.i]
	if not target then
		return
	end
	local pos = b.pos
	local d = target - pos
	local flat = Vector3.new(d.X, 0, d.Z)
	local heading = if flat.Magnitude > 0.5 then flat.Unit else b.heading
	local fill = Cargo.weight(n.cargo) / n.cap
	local air = Sky.at(pos, heading)
	local speed = Config.Flight.MaxH * N.Speed * (1 - Config.Flight.FillSlow * fill) * air.ribbon
	if (tonumber(n.attrs.DizzyUntil) or 0) > now then
		speed *= Config.Snatch.DizzySpeed
	end
	local hstep = math.min(flat.Magnitude, speed * dt)
	local vstep = math.clamp(d.Y, -N.Climb * dt, N.Climb * dt)
	local move = (if flat.Magnitude > 1e-3 then flat.Unit * hstep else Vector3.zero) + Vector3.new(0, vstep, 0)
	local nb = table.clone(b)
	nb.pos = pos + move
	nb.vel = move / math.max(dt, 1e-3)
	nb.heading = heading
	nb.grounded = false
	Actors.setBody(n, nb)
	if flat.Magnitude - hstep <= N.ArriveRadius and math.abs(d.Y - vstep) <= 3 then
		plan.i += 1
	end
end

local function stepNpc(n: any, now: number, dt: number)
	local plan = n.plan
	if not plan then
		return
	end
	if not plan.job and not plan.fetch and not plan.stage then
		local j = Orders.job(n)
		if j and plan.state == "pause" and jobTrip(n, plan.town, now) then
			j.routed = true
			return -- a Big Order started while it waited at a stall: go now
		elseif j and plan.state ~= "pause" and not j.routed then
			j.routed = true
			if redirect(n, j, now) then
				return -- mid-flight: turn for the order at once (gdd 11: one load, 60-150 s in)
			end
		end
	end
	if plan.state == "pause" then
		if now >= plan.untilT then
			plan.state = "fly"
		end
	elseif plan.state == "fly" then
		fly(n, now, dt)
		if plan.i > #plan.pts and plan.stage then
			-- perched at the order town's stall: wait, then hop onto the chute and hand in the load
			local j = plan.stage
			local s, c = pad(plan.to, "Stall"), pad(plan.to, "Chute")
			n.plan = {
				state = "pause",
				untilT = math.max(now + 2, j.earliest - 3),
				town = plan.to,
				to = plan.to,
				high = false,
				pts = { s + Vector3.new(0, 12, 0), c + Vector3.new(0, 12, 0), c + Vector3.new(0, 1, 0) },
				i = 1,
				job = j,
			}
			return
		elseif plan.i > #plan.pts then
			-- at the chute: hand in the Big Order load, sell, then hop to this town's stall and pause there
			if plan.job then
				local have = math.min(Cargo.units(n.cargo, plan.job.good), plan.job.units)
				local took = select(1, Orders.npcDeliver(n, have))
				if took > 0 then
					n.cargo = Cargo.take(n.cargo, plan.job.good, took)
					counts.sold += took
					n.sold += took
				end
				plan.job.done = true
			end
			local units = Market.npcSell(n, plan.to)
			counts.sold += units
			n.sold += units
			publish(n)
			local town = plan.to
			local s = pad(town, "Stall")
			local b = Actors.body(n)
			local from = if b then b.pos else s
			n.plan = {
				state = "hop",
				town = town,
				pts = { Vector3.new(from.X, from.Y + 12, from.Z), s + Vector3.new(0, 13, 0), s + Vector3.new(0, 1, 0) },
				i = 1,
			}
		end
	elseif plan.state == "hop" then
		fly(n, now, dt)
		if plan.i > #plan.pts then
			startTrip(n, plan.town, now)
		end
	end
	local p = Who.pos(n)
	if p then
		Who.set(n, "Zone", Sky.zone(p))
	end
end

function Npcs.step(now: number, dt: number)
	local w = if Ctx.flags.npcs then want() else 0
	while #npcs < w do
		spawnNpc(now)
	end
	while #npcs > w do
		despawn(#npcs)
	end
	for _, n in npcs do
		stepNpc(n, now, dt)
	end
end

-- the scripted first-minute dive: a Postbird with crates, 260 studs out of Crumbsby at y 200 (outside its Safe
-- Roof, above the Cloud Line), moved there only when no player is near its old spot (nobody sees it jump)
function Npcs.stageForIntro(viewer: Vector3?): any
	local best = nil
	for _, n in npcs do
		local p = Who.pos(n)
		local seen = false
		for _, h in Ctx.handles() do
			local hp = Actors.pos(h)
			if p and hp and (hp - p).Magnitude < 400 then
				seen = true
			end
		end
		if not seen then
			best = n
			break
		end
	end
	if not best then
		return nil
	end
	local n = best
	if Cargo.weight(n.cargo) <= 0 then
		local k = Market.npcBuy(n, "Crumbsby")
		counts.bought += k
		n.bought += k
		publish(n)
	end
	if Cargo.weight(n.cargo) <= 0 then
		return nil
	end
	local c = Sky.center("Crumbsby") or Vector3.new(0, 0, 850)
	local away = Vector3.new(-1, 0, -0.6).Unit
	if viewer then
		local v = Vector3.new(viewer.X - c.X, 0, viewer.Z - c.Z)
		if v.Magnitude > 10 then
			away = Vector3.new(v.Unit.Z, 0, -v.Unit.X) -- off to the viewer's side
		end
	end
	local spot = Vector3.new(c.X, 0, c.Z) + away * (Config.World.Towns.Crumbsby.safe + 40) + Vector3.new(0, Config.Sky.CloudLineY + 20, 0)
	Actors.setPos(n, spot)
	local g = (n.cargo[#n.cargo] or {}).g or "Crusts"
	local to = buyerFor(g)
	local tp = pad(to, "Chute")
	-- it crosses the viewer's view along the roof's edge first (a tangent), then heads for its buyer
	local tangent = Vector3.new(-away.Z, 0, away.X)
	local cross = spot + tangent * 220
	n.plan = {
		state = "fly",
		town = "Crumbsby",
		to = to,
		high = true,
		pts = { cross, Vector3.new(tp.X, cruiseAt(tp.X, tp.Z, spot.Y), tp.Z), tp + Vector3.new(0, 1, 0) },
		i = 1,
	}
	return n
end

function Npcs.reset()
	for i = #npcs, 1, -1 do
		despawn(i)
	end
	nextK = 0
	counts = { bought = 0, sold = 0 }
end

function Npcs.Start()
	Ctx.S.Npcs = Npcs
	root()
end

return Npcs
