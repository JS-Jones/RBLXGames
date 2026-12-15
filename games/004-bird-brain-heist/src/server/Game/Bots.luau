--!strict
--[[
	Game/Bots: headless bots on virtual Flight bodies (contract §10). Seeded, deterministic per seed. Pigeon bots fly
	with the same Shared/Flight rules as players; the turret bot fires through the real remote path (Net.handle).

	Bots.set(h, policy)       pigeon: "still" | "straight" | "route" | "even"; turret: "aimer" | "human" | "touch"
	Bots.step(dt)             every bot (Game.tick calls it first)      Bots.reset(seed?)
	Policies: straight = centre line at y 20; route = a seeded lane (x -80 / 0 / 80) low at y 14 with cover hops;
	even = route + a 50 % sideways DASH 0.25 s after a shell spawns within 120; aimer = 150 ms reaction, 80-110 % lead,
	+-1.5 deg noise, nearest exposed flying pigeon within 170 (line of sight vs World.Solid), true intercept = the
	CEILING check; human (Balance v2 tuning target) = 0.3 s reaction, 0.4 s re-target, lead 70-115 %, +-2.5 deg
	(touch: +-4 deg) noise (Config.Bots.Human).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)

local Bots = {}

type Bot = {
	h: any,
	policy: string,
	lane: number,
	y: number,
	dashAt: number?,
	side: number,
	target: any?,
	seenAt: number,
	lead: number,
	lastShell: number,
}

local bots: { [number]: Bot } = {}
local rng = Random.new(1)

function Bots.reset(seed: number?)
	table.clear(bots)
	rng = Random.new(seed or 1)
end

function Bots.set(h: any, policy: string)
	local lanes = { -80, 0, 80 }
	bots[h.id] = {
		h = h,
		policy = policy,
		lane = if policy == "straight" then 0 else lanes[rng:NextInteger(1, 3)],
		y = if policy == "straight" then 20 else 14,
		dashAt = nil,
		side = if rng:NextNumber() < 0.5 then -1 else 1,
		target = nil,
		seenAt = 0,
		lead = 1,
		lastShell = 0,
	}
end

local function zoneFor(h: any, pos: Vector3, now: number): Flight.Zone?
	local s = h.attrs.PigeonState
	local A = Ctx.anchors
	if s == "nest" then
		return { kind = "sealed", center = A.startCenter, radius = A.nestRadius }
	elseif s == "crossed" then
		return { kind = "goal", center = A.goalCenter, radius = A.nestRadius }
	elseif s == "fly" and now >= Ctx.M.safeUntil and (pos - A.startCenter).Magnitude < A.nestRadius then
		return { kind = "pushOut", center = A.startCenter, radius = A.nestRadius }
	end
	return nil
end

local function stepPigeon(b: Bot, dt: number, now: number)
	local h = b.h
	local s = h.attrs.PigeonState
	if s ~= "nest" and s ~= "fly" and s ~= "crossed" and s ~= "free" then
		return
	end
	local body = Actors.body(h)
	if not body then
		return
	end
	local A = Ctx.anchors
	local pos = body.pos
	local move = Vector3.zero
	local flap = pos.Y < b.y
	if s == "fly" and b.policy ~= "still" then
		local goal = A.goalCenter + Vector3.new(0, 6, 0)
		local x = b.lane
		-- converge on the goal over the last 120 studs
		local toGoalZ = pos.Z - goal.Z
		if toGoalZ < 120 then
			x = goal.X
		end
		local tgt = Vector3.new(x, 0, goal.Z)
		local flat = Rules.flat(tgt - pos)
		if math.abs(pos.X - x) < 4 or toGoalZ < 120 then
			flat = Rules.flat(goal - pos)
		end
		move = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
		if toGoalZ < 40 then
			flap = pos.Y < goal.Y
		end
		if b.policy == "even" then
			-- dodge shells aimed at ME (gate #1): any new shell whose line passes within DodgeRange of this bot
			for _, sh in Ctx.S.Shells.since(b.lastShell) do
				b.lastShell = math.max(b.lastShell, sh.id)
				local far = sh.o + sh.d * 400
				if Rules.segDist(sh.o, far, pos) <= Config.Bots.DodgeRange and rng:NextNumber() < 0.5 then
					b.dashAt = now + 0.25
					b.side = -b.side
				end
			end
		end
	elseif s == "crossed" then
		move = Vector3.zero
	end
	local m = Flight.live(function(k: string): any
		return h.attrs[k]
	end, function(k: string): any
		return workspace:GetAttribute(k)
	end, now, pos)
	local input = { move = move, flap = flap, flapPressed = false }
	if b.dashAt and now >= b.dashAt then
		b.dashAt = nil
		local side = Vector3.new(move.Z, 0, -move.X) * b.side
		local dir = (move + side).Unit
		local ok = Kit.Net.handle(h, "Dash", dir)
		if ok then
			body = Flight.dash(body, { move = dir, flap = false, flapPressed = false }, m)
		end
	end
	local bounds = { min = Config.Field.Min, max = Config.Field.Max }
	local sub = math.max(1, math.ceil(dt / 0.1))
	for _ = 1, sub do
		body = Flight.step(body, input, m, dt / sub, zoneFor(h, body.pos, now), bounds, Config.Flight.RootSize / 2)
	end
	Actors.setBody(h, body)
end

-- the true intercept now lives in Shared/Rules (the phone turret's auto-lead uses it too)
function Bots.intercept(pivot: Vector3, p: Vector3, v: Vector3, speed: number): Vector3
	return Rules.intercept(pivot, p, v, speed)
end

local function exposed(from: Vector3, to: Vector3): boolean
	local hit = workspace:Raycast(from, to - from, Ctx.solidParams())
	return hit == nil
end

local function stepAimer(b: Bot, now: number)
	local h = b.h
	if Ctx.M.turret ~= h then
		return
	end
	local P = Ctx.S.Pigeons
	local T = Ctx.S.Turret
	local pivot = Ctx.anchors.pivot
	local best, bestD = nil, math.huge
	for _, x in Ctx.handles() do
		if P.state(x) == "fly" then
			local p = Actors.pos(x)
			if p then
				local d = (p - pivot).Magnitude
				if d < bestD and d < 170 and exposed(pivot, p) then -- waits for a fair shot (duel band 80-160)
					best, bestD = x, d
				end
			end
		end
	end
	local human = b.policy ~= "aimer"
	local H = Config.Bots.Human
	if best ~= b.target then
		-- a human needs its reaction time for the first target, then a re-target delay to swap
		b.seenAt = now + (if not human then 0 elseif b.target == nil then 0 else H.Retarget - H.Reaction)
		b.target = best
		b.lead = if human then rng:NextNumber(H.LeadMin, H.LeadMax) else rng:NextNumber(0.9, 1.05)
	end
	-- keep the aim moving (and the AFK clock happy)
	local aimDir = Vector3.new(math.sin(now * 0.7), -0.2, math.cos(now * 0.7)).Unit
	if best then
		local p = Actors.pos(best) :: Vector3
		local v3 = Actors.vel(best)
		local speed = tonumber(workspace:GetAttribute("BallSpeed")) or Config.Shell.Speed
		local dir = Bots.intercept(pivot, p, Vector3.new(v3.X, 0, v3.Z) * b.lead, speed)
		local n = if b.policy == "touch" then H.TouchNoise elseif human then H.Noise else Config.Bots.PerfectNoise
		local noise = CFrame.Angles(math.rad(rng:NextNumber(-n, n)), math.rad(rng:NextNumber(-n, n)), 0)
		aimDir = (noise:VectorToWorldSpace(dir)).Unit
	end
	Kit.Net.handle(h, "TurretAim", aimDir, false)
	local react = if human then H.Reaction else 0.15
	if best and now - b.seenAt >= react and now >= T.readyAt() then
		if human then
			b.lead = rng:NextNumber(H.LeadMin, H.LeadMax) -- a new misjudged lead each shot
		end
		Kit.Net.handle(h, "TurretFire", aimDir)
		if T.derived().stormSecs > 0 and (tonumber(workspace:GetAttribute("StormLeft")) or 0) > 0 then
			Kit.Net.handle(h, "TurretAbility", "Barrage")
		end
	end
end

local TURRET_PICKS = { "FasterReload", "DoubleShot", "BiggerShells", "FasterShot" }

-- bots only pick cards they can use (gate #5d): pigeons take passives / Second Chance, the turret a human priority
local function pickFor(b: Bot, offer: { string }): string
	local Cards = require(ReplicatedStorage.Shared.Cards) :: any
	if b.policy == "aimer" or b.policy == "human" or b.policy == "touch" then
		for _, id in TURRET_PICKS do
			if table.find(offer, id) then
				return id
			end
		end
		local passive = {}
		for _, id in offer do
			if Cards.Defs[id] and Cards.Defs[id].kind ~= "ability" then
				table.insert(passive, id)
			end
		end
		return if #passive > 0 then passive[rng:NextInteger(1, #passive)] else offer[rng:NextInteger(1, #offer)]
	end
	local usable = {}
	for _, id in offer do
		local d = Cards.Defs[id]
		if d and d.kind ~= "ability" then
			table.insert(usable, id)
		end
	end
	return if #usable > 0 then usable[rng:NextInteger(1, #usable)] else offer[rng:NextInteger(1, #offer)]
end

local function isTurretBot(b: Bot): boolean
	return b.policy == "aimer" or b.policy == "human" or b.policy == "touch"
end

-- gate #1: a fixed order (pigeons by id, then the turret) so every pigeon moves before the aimer looks
function Bots.step(dt: number)
	local now = Ctx.now()
	local list = {}
	for _, b in bots do
		if b.h.present then
			table.insert(list, b)
		end
	end
	table.sort(list, function(x, y)
		local tx, ty = isTurretBot(x), isTurretBot(y)
		if tx ~= ty then
			return not tx
		end
		return x.h.id < y.h.id
	end)
	for _, b in list do
		if Ctx.M.phase == "Draft" then
			local D = Ctx.S.Draft
			local offer = D.offer(b.h)
			if #offer > 0 then
				Kit.Net.handle(b.h, "DraftPick", pickFor(b, offer))
			end
		end
		if isTurretBot(b) then
			stepAimer(b, now)
		else
			stepPigeon(b, dt, now)
		end
	end
end

function Bots.has(h: any): boolean
	return bots[h.id] ~= nil
end

return Bots
