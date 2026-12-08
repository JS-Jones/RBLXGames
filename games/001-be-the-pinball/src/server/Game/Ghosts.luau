--!strict
-- Ghosts: invisible ghost dinos (GDD 10, 13.5; design/contract.md 5.3, 7.3). Server truth in table coordinates.
-- Rarity is never sent before a reveal (or a private LANTERN look). Lures are private to their owner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local HuntWire = require(ReplicatedStorage.Shared.HuntWire)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local Rarity = require(script.Parent.Rarity)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Ghosts = {}

export type Ghost = {
	id: number,
	species: string,
	tier: number,
	x: number,
	y: number,
	from: number, -- waypoint index we left (or are at)
	to: number, -- waypoint index we head to (== from while pausing)
	prev: number,
	pauseUntil: number,
	revealed: boolean,
	revealedAt: number,
	revealedBy: number,
	frozenUntil: number,
	fleeing: boolean,
	fadeAt: number,
	fading: boolean,
	goneAt: number,
	surge: boolean,
	owner: PState?,
	lureKind: string?,
	relocateAt: number,
	heading: number,
}

local GC = Config.Ghost
local F = HuntWire.Flag

local ghosts: { Ghost } = {}
local byId: { [number]: Ghost } = {}
local respawns: { number } = {}
local surgeSpawns: { number } = {}
local lureSchedule: { { ps: PState, kind: string, at: number } } = {}
local usedIds: { [number]: boolean } = {}
Ghosts.ambient = true -- tests may turn the ambient population off

function Ghosts.newId(): number
	for _ = 1, 1000 do
		local id = Sys.rng:NextInteger(1, 65535)
		if not usedIds[id] then
			usedIds[id] = true
			return id
		end
	end
	return 65535
end

function Ghosts.freeId(id: number)
	usedIds[id] = nil
end

-- Positions of every ball on the table right now.
local function balls(): { { ps: PState, x: number, y: number, r: number } }
	local out = {}
	for _, ps in Registry.all() do
		local s = Track.inPlay(ps)
		if s then
			table.insert(out, { ps = ps, x = s.x, y = s.y, r = Track.radius(ps) })
		end
	end
	return out
end
Ghosts.balls = balls

local function speedOf(g: Ghost): number
	local sp = Config.Species[g.species]
	if g.fleeing then
		return sp.fleeSpeed * Config.Rarity[g.tier].flee
	end
	return sp.wanderSpeed
end

local function pickWander(g: Ghost): number
	local adj = Geo.adjacency[g.from]
	if not adj or #adj == 0 then
		return g.from
	end
	if #adj == 1 then
		return adj[1]
	end
	local choices = {}
	for _, n in adj do
		if n ~= g.prev then
			table.insert(choices, n)
		end
	end
	if #choices == 0 then
		return adj[1]
	end
	return choices[Sys.rng:NextInteger(1, #choices)]
end

local function nearestBallDist(x: number, y: number, list: { { ps: PState, x: number, y: number, r: number } }): number
	local best = math.huge
	for _, b in list do
		local d = math.sqrt((b.x - x) ^ 2 + (b.y - y) ^ 2)
		if d < best then
			best = d
		end
	end
	return best
end

local function pickFlee(g: Ghost, list): number
	local adj = Geo.adjacency[g.from]
	if not adj or #adj == 0 then
		return g.from
	end
	local best, bestD = adj[1], -1
	for _, n in adj do
		local w = Geo.waypoints[n]
		local d = nearestBallDist(w.X, w.Y, list)
		if d > bestD then
			best, bestD = n, d
		end
	end
	return best
end

local function spawnWaypoint(minDist: number, maxDist: number?, around: Vector2?): number
	local list = balls()
	local candidates = {}
	local farthest, farD = 1, -1
	for i, w in Geo.waypoints do
		local d
		if around then
			d = (w - around).Magnitude
		else
			d = nearestBallDist(w.X, w.Y, list)
		end
		if d >= minDist and (maxDist == nil or d <= maxDist) then
			table.insert(candidates, i)
		end
		if d > farD and (maxDist == nil or d <= maxDist or around == nil) then
			farthest, farD = i, d
		end
	end
	if #candidates > 0 then
		return candidates[Sys.rng:NextInteger(1, #candidates)]
	end
	return farthest
end

function Ghosts.spawn(opts: {
	species: string?,
	tier: number?,
	waypoint: number?,
	x: number?,
	y: number?,
	owner: PState?,
	minTier: number?,
	surge: boolean?,
	lureKind: string?,
}): number
	local now = Clock.now()
	local wp = opts.waypoint or spawnWaypoint(GC.SpawnMinDist)
	local x, y
	if opts.x and opts.y then
		x, y = opts.x, opts.y
		wp = Geo.nearestWaypoint(x, y)
	else
		local w = Geo.waypoints[wp]
		x, y = w.X, w.Y
	end
	local g: Ghost = {
		id = Ghosts.newId(),
		species = opts.species or Rarity.rollSpecies(Sys.rng),
		tier = opts.tier or Rarity.roll(Sys.rng, opts.minTier),
		x = x,
		y = y,
		from = wp,
		to = wp,
		prev = 0,
		pauseUntil = now + Sys.rng:NextNumber(GC.PauseMin, GC.PauseMax),
		revealed = false,
		revealedAt = 0,
		revealedBy = 0,
		frozenUntil = 0,
		fleeing = false,
		fadeAt = math.huge,
		fading = false,
		goneAt = math.huge,
		surge = opts.surge == true,
		owner = opts.owner,
		lureKind = opts.lureKind,
		relocateAt = math.huge,
		heading = 0,
	}
	table.insert(ghosts, g)
	byId[g.id] = g
	-- rev 4: a Legendary+ spawn gets a HUD callout (the Lure's only to its owner; shared ones to in-round players)
	if g.tier >= GC.BeaconMinTier then
		if g.owner then
			Net.send(g.owner, "GhostCallout", { tier = g.tier, private = true })
		else
			Net.broadcast("GhostCallout", { tier = g.tier, private = false }, function(p)
				return p.attrs.InRound == true
			end)
		end
	end
	return g.id
end

function Ghosts.get(id: number): Ghost?
	return byId[id]
end

function Ghosts.list(): { Ghost }
	return ghosts
end

function Ghosts.targetCount(): number
	local n = Registry.nonAfkCount()
	return math.min(GC.MaxCount, GC.BaseCount + math.floor(n / 2) * GC.PerTwoPlayers)
end

-- rev 4 (gdd 26.4/26.7 + Producer ruling): Ghost Sense widens this player's tint range (85) and reveal range (40).
local function senses(ps: PState): boolean
	local run = ps.run
	return run ~= nil and run.ability == "ab_ghostsense"
end

function Ghosts.revealRangeOf(ps: PState): number
	return if senses(ps) then Config.Abilities.GhostSenseRevealRange else GC.RevealRange
end

function Ghosts.tintRangeOf(ps: PState): number
	return if senses(ps) then Config.Abilities.GhostSenseTintRange else GC.TintRange
end

local function visibleTo(g: Ghost, ps: PState): boolean
	return g.owner == nil or g.owner == ps
end

local function remove(g: Ghost, reason: string, by: PState?)
	local idx = table.find(ghosts, g)
	if not idx then
		return
	end
	table.remove(ghosts, idx)
	byId[g.id] = nil
	Ghosts.freeId(g.id)
	local payload = { id = g.id, reason = reason, by = if by then by.id else nil }
	if g.owner then
		Net.send(g.owner, "GhostGone", payload)
	else
		Net.broadcast("GhostGone", payload)
		if not g.surge then
			table.insert(respawns, Clock.now() + GC.RespawnDelay)
		end
	end
end

-- Reveal for everyone (or only the Lure's owner). Each viewer gets their witness level.
function Ghosts.reveal(id: number, by: PState?): boolean
	local g = byId[id]
	if not g or g.revealed then
		return false
	end
	local now = Clock.now()
	g.revealed = true
	g.revealedAt = now
	g.revealedBy = if by then by.id else 0
	g.frozenUntil = now + GC.RevealFreeze
	g.fleeing = false
	g.fadeAt = now + GC.FadeAfterReveal
	for _, ps in Registry.all() do
		if visibleTo(g, ps) then
			local witness = "none"
			local s = Track.inPlay(ps)
			if s then
				local d = math.sqrt((s.x - g.x) ^ 2 + (s.y - g.y) ^ 2) - Track.radius(ps)
				if d <= GC.RevealRange then
					witness = "full"
				elseif d <= GC.WitnessLiteRange then
					witness = "lite"
				end
			end
			Net.send(ps, "GhostReveal", {
				id = g.id,
				species = g.species,
				tier = g.tier,
				by = g.revealedBy,
				x = g.x,
				y = g.y,
				witness = witness,
				private = g.owner ~= nil,
			})
		end
	end
	return true
end

function Ghosts.tryRevealRequest(ps: PState, id: number, x: number, y: number, _t: number): (boolean, string?)
	if ps.revealRequested[id] then
		return false, "Once"
	end
	-- The once-per-ghost flag is spent only by a request that passes (QA-02): a lagging early "Far" keeps it.
	local g = byId[id]
	if not g or not visibleTo(g, ps) then
		return false, "Unknown"
	end
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	if g.revealed then
		ps.revealRequested[id] = true
		return true, nil
	end
	local d = math.sqrt((x - g.x) ^ 2 + (y - g.y) ^ 2) - Track.claimRadius(ps)
	if d > Ghosts.revealRangeOf(ps) + Config.Validation.PosSlack then
		return false, "Far"
	end
	ps.revealRequested[id] = true
	Ghosts.reveal(id, ps)
	return true, nil
end

function Ghosts.tryCatch(ps: PState, id: number, x: number, y: number, _t: number): (boolean, string?)
	local g = byId[id]
	if not g or not visibleTo(g, ps) then
		return false, "Unknown"
	end
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	if not g.revealed then
		return false, "Hidden"
	end
	local body = Config.Species[g.species].bodyRadius
	local d = math.sqrt((x - g.x) ^ 2 + (y - g.y) ^ 2)
	if d > Track.claimRadius(ps) + body + Config.Validation.PosSlack then
		return false, "Far"
	end
	Ghosts.creditCatch(ps, g.species, g.tier, g.x, g.y, g.owner == nil, id)
	if g.owner then
		g.owner.data.lurePending = ""
	end
	remove(g, "Catch", ps)
	return true, nil
end

-- Points, Fossils, Index, reactions, the catcher's event, assists and the Golden/Shadow banner.
function Ghosts.creditCatch(ps: PState, species: string, tier: number, gx: number, gy: number, withAssists: boolean, id: number?, private: boolean?)
	local run = ps.run
	if not run then
		return
	end
	local tierDef = Config.Rarity[tier]
	local base = tierDef.points * Config.Species[species].pointsMult
	local points = Score.add(ps, base, "Catch", { x = gx, y = gy })
	local res = Sys.Collection.credit(ps, species, tier, "Catch")
	run.catches += 1
	run.catchFossils += res.fossils
	run.reactionFossils += Sys.Collection.reactionFossils(res.reactions)
	Net.send(ps, "GhostCatch", { id = id or 0, species = species, tier = tier, points = points, fossils = res.fossils, private = private })
	if withAssists then
		for _, other in Registry.all() do
			if other ~= ps and other.run then
				local s = Track.inPlay(other)
				if s then
					local d = math.sqrt((s.x - gx) ^ 2 + (s.y - gy) ^ 2) - Track.radius(other)
					if d <= GC.AssistRange then
						local orun = other.run :: Registry.GameRun
						local ares = Sys.Collection.credit(other, species, tier, "Assist")
						orun.assists += 1
						orun.assistFossils += ares.fossils
						orun.reactionFossils += Sys.Collection.reactionFossils(ares.reactions)
						Net.send(other, "Assist", { id = id or 0, species = species, tier = tier, fossils = ares.fossils, by = ps.id })
					end
				end
			end
		end
		if tier >= 6 then
			Net.broadcastNotGame1("ServerBanner", {
				kind = if tier == 7 then "Shadow" else "Golden",
				playerName = ps.name,
				species = species,
			})
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Lures (private bad-luck ghosts)
---------------------------------------------------------------------------------------------------------------------
local function lureOf(ps: PState): Ghost?
	for _, g in ghosts do
		if g.owner == ps then
			return g
		end
	end
	return nil
end

local LURE_RANK = { [""] = 0, Rare = 1, Epic = 2, Legendary = 3 }

local function spawnLure(ps: PState, kind: string)
	if lureOf(ps) then
		return
	end
	local s = Track.latest(ps)
	local around = if s then Vector2.new(s.x, s.y) else Vector2.new(0, 60)
	local wp = spawnWaypoint(Config.Pity.LureMinDist, Config.Pity.LureMaxDist, around)
	Ghosts.spawn({ owner = ps, minTier = Rarity.lureMinTier(kind), waypoint = wp, lureKind = kind })
	Net.send(ps, "LureSpawn", { kind = kind })
end

-- A Lure was earned: spawn it now if a game is running, else keep it for the next game.
function Ghosts.grantLure(ps: PState, kind: string)
	local data = ps.data
	if (LURE_RANK[kind] or 0) > (LURE_RANK[data.lurePending] or 0) or data.lurePending == "" then
		if lureOf(ps) == nil then
			data.lurePending = kind
		end
	end
	if ps.run and ps.run.state ~= "Over" and lureOf(ps) == nil then
		spawnLure(ps, kind)
	end
end

function Ghosts.onFirstLaunch(ps: PState)
	local kind = ps.data.lurePending
	if type(kind) == "string" and kind ~= "" and lureOf(ps) == nil then
		-- rev 4: the first round's Rare Lure comes FirstLureDelay s after the first launch (gdd 26.11)
		local first = ps.run ~= nil and ps.run.game1
		local delay = if kind == "Rare" and first then Config.Onboarding.FirstLureDelay
			elseif kind == "Rare" then Config.Pity.RareLureDelay
			else 3
		table.insert(lureSchedule, { ps = ps, kind = kind, at = Clock.now() + delay })
	end
end

function Ghosts.onGameEnd(ps: PState)
	local g = lureOf(ps)
	if g then
		local idx = table.find(ghosts, g)
		if idx then
			table.remove(ghosts, idx)
		end
		byId[g.id] = nil
		Ghosts.freeId(g.id)
	end
	for i = #lureSchedule, 1, -1 do
		if lureSchedule[i].ps == ps then
			table.remove(lureSchedule, i)
		end
	end
end

function Ghosts.onLeave(ps: PState)
	Ghosts.onGameEnd(ps)
end

---------------------------------------------------------------------------------------------------------------------
-- Surge
---------------------------------------------------------------------------------------------------------------------
function Ghosts.surge(on: boolean)
	local now = Clock.now()
	if on then
		for i = 1, GC.SurgeExtra do
			table.insert(surgeSpawns, now + (i - 1) / GC.SurgeExtra)
		end
	else
		table.clear(surgeSpawns)
		for _, g in ghosts do
			if g.surge and not g.revealed and not g.fading then
				g.fading = true
				g.goneAt = now + GC.FadeTime
				Net.broadcast("GhostFade", { id = g.id })
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Step
---------------------------------------------------------------------------------------------------------------------
local function move(g: Ghost, dt: number, now: number, list)
	if now < g.frozenUntil or g.fading then
		return
	end
	if g.revealed and not g.fleeing then
		g.fleeing = true
		Net.broadcast("GhostFlee", { id = g.id }, function(ps)
			return visibleTo(g, ps)
		end)
		-- Head for whichever end of the current edge is farther from the nearest ball.
		local a, b = Geo.waypoints[g.from], Geo.waypoints[g.to]
		if nearestBallDist(a.X, a.Y, list) > nearestBallDist(b.X, b.Y, list) then
			g.from, g.to = g.to, g.from
		end
		g.pauseUntil = 0
	end
	if g.to == g.from then
		if now < g.pauseUntil then
			return
		end
		local nxt = if g.fleeing then pickFlee(g, list) else pickWander(g)
		g.prev = g.from
		g.to = nxt
		if nxt == g.from then
			g.pauseUntil = now + GC.PauseMax
			return
		end
	end
	local target = Geo.waypoints[g.to]
	local dx, dy = target.X - g.x, target.Y - g.y
	local dist = math.sqrt(dx * dx + dy * dy)
	local stepLen = speedOf(g) * dt
	if dist > 1e-3 then
		g.heading = math.atan2(dy, dx)
	end
	if dist <= stepLen then
		g.x, g.y = target.X, target.Y
		g.from = g.to
		g.pauseUntil = if g.fleeing then now else now + Sys.rng:NextNumber(GC.PauseMin, GC.PauseMax)
	else
		g.x += dx / dist * stepLen
		g.y += dy / dist * stepLen
	end
end

function Ghosts.step(dt: number)
	local now = Clock.now()
	local list = balls()
	-- Population.
	if Ghosts.ambient then
		local alive = 0
		for _, g in ghosts do
			if g.owner == nil and not g.surge then
				alive += 1
			end
		end
		local target = Ghosts.targetCount()
		for i = #respawns, 1, -1 do
			if now >= respawns[i] then
				table.remove(respawns, i)
				if alive < target then
					Ghosts.spawn({})
					alive += 1
				end
			end
		end
		while alive + #respawns < target do
			Ghosts.spawn({})
			alive += 1
		end
		for i = #surgeSpawns, 1, -1 do
			if now >= surgeSpawns[i] then
				table.remove(surgeSpawns, i)
				Ghosts.spawn({ surge = true })
			end
		end
	end
	for i = #lureSchedule, 1, -1 do
		local e = lureSchedule[i]
		if now >= e.at then
			table.remove(lureSchedule, i)
			if e.ps.run and not e.ps.removed then
				spawnLure(e.ps, e.kind)
			end
		end
	end
	for _, g in table.clone(ghosts) do
		-- Fades.
		if g.fading then
			if now >= g.goneAt then
				remove(g, if g.surge and not g.revealed then "Surge" else "Fade", nil)
			end
			continue
		end
		if g.revealed and now >= g.fadeAt then
			if g.owner then
				-- A Lure never expires: it re-hides and relocates 6 s later.
				g.revealed = false
				g.fleeing = false
				g.fadeAt = math.huge
				g.relocateAt = now + Config.Pity.LureRelocate
				g.owner.revealRequested[g.id] = nil
				Net.send(g.owner, "GhostFade", { id = g.id })
			else
				g.fading = true
				g.goneAt = now + GC.FadeTime
				Net.broadcast("GhostFade", { id = g.id })
			end
			continue
		end
		if g.owner and now >= g.relocateAt then
			g.relocateAt = math.huge
			local s = Track.latest(g.owner)
			local around = if s then Vector2.new(s.x, s.y) else Vector2.new(0, 60)
			local wp = spawnWaypoint(Config.Pity.LureMinDist, Config.Pity.LureMaxDist, around)
			local w = Geo.waypoints[wp]
			g.x, g.y, g.from, g.to = w.X, w.Y, wp, wp
		end
		move(g, dt, now, list)
		-- Server-side reveals from the ball tracks.
		if not g.revealed then
			for _, b in list do
				if visibleTo(g, b.ps) then
					local d = math.sqrt((b.x - g.x) ^ 2 + (b.y - g.y) ^ 2) - b.r
					if d <= Ghosts.revealRangeOf(b.ps) then
						Ghosts.reveal(g.id, b.ps)
						break
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Per-viewer frames
---------------------------------------------------------------------------------------------------------------------
local SPECIES_CODE: { [string]: number } = {}
for i, name in Config.SpeciesOrder do
	SPECIES_CODE[name] = i
end

function Ghosts.samplesFor(ps: PState): { HuntWire.GhostSample }
	local now = Clock.now()
	local out: { HuntWire.GhostSample } = {}
	local lantern = now < ps.lanternUntil
	local own = Track.latest(ps)
	-- rev 4 (gdd 26.7) stream rule: tier is sent if tier >= 3 (any range), once revealed, inside this viewer's tint
	-- range (+ PosSlack), or by LANTERN. Species only once revealed or by LANTERN. The Warm flag is cut.
	local tintRange = Ghosts.tintRangeOf(ps) + Config.Validation.PosSlack
	local ownR = if own then Track.radius(ps) else 0
	for _, g in ghosts do
		if visibleTo(g, ps) then
			local flags = 0
			if g.revealed then
				flags += F.Revealed
			end
			if g.fleeing then
				flags += F.Fleeing
			end
			if g.fading then
				flags += F.Fading
			end
			if g.owner then
				flags += F.Private
			end
			if g.revealed and now < g.frozenUntil then
				flags += F.Frozen
			end
			local known = g.revealed
			if not known and lantern and own then
				known = math.sqrt((own.x - g.x) ^ 2 + (own.y - g.y) ^ 2) <= Config.Lantern.Radius
			end
			local showTier = known or g.tier >= GC.TierAnyRangeMin
			if not showTier and own then
				showTier = math.sqrt((own.x - g.x) ^ 2 + (own.y - g.y) ^ 2) - ownR <= tintRange
			end
			table.insert(out, {
				id = g.id,
				x = g.x,
				y = g.y,
				flags = flags,
				tier = if showTier then g.tier else 0,
				species = if known then SPECIES_CODE[g.species] or 0 else 0,
			})
		end
	end
	if Sys.Rex then
		local r = Sys.Rex.sampleFor(ps)
		if r then
			table.insert(out, r)
		end
	end
	return out
end

function Ghosts.frameFor(ps: PState): buffer
	return HuntWire.encode(Clock.now(), Ghosts.samplesFor(ps))
end

-- The LANTERN look: ghosts (and the Rex) within range of the ball, with their tiers.
function Ghosts.lanternList(ps: PState): { { [string]: any } }
	local out = {}
	local s = Track.latest(ps)
	if not s then
		return out
	end
	for _, g in ghosts do
		if visibleTo(g, ps) and math.sqrt((s.x - g.x) ^ 2 + (s.y - g.y) ^ 2) <= Config.Lantern.Radius then
			table.insert(out, { id = g.id, x = g.x, y = g.y, species = g.species, tier = g.tier, rex = false })
		end
	end
	if Sys.Rex then
		local rs = Sys.Rex.state()
		if rs.alive and math.sqrt((s.x - rs.x) ^ 2 + (s.y - rs.y) ^ 2) <= Config.Lantern.Radius then
			table.insert(out, { id = rs.id, x = rs.x, y = rs.y, rex = true })
		end
	end
	return out
end

function Ghosts.clear()
	table.clear(ghosts)
	table.clear(byId)
	table.clear(respawns)
	table.clear(surgeSpawns)
	table.clear(lureSchedule)
	table.clear(usedIds)
end

return Ghosts
