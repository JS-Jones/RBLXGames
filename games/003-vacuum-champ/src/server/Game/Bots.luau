--!strict
--[[
	Game/Bots: headless bot players for fakes (contract 8, adv. 12). Bots move their virtual position at WalkSpeed,
	blocked by the same Solid geometry (a ray at body height, so only Small/Tiny bots pass under skirts), and react
	to tells after a seeded 0.35-0.7 s delay.

	Bots.set(h, policy)   policies: "idle" | "flee" | "crank" | "lure" | "rescue" | "popcorn" | "mixed" | "novice"
	Bots.step(dt)         Bots.moveVirtual(a, delta)   Bots.reset()
	mixed: roles by join order (1st crank -> lure, 2nd rescue, others flee); novice: random roles every 10 s,
	25% wrong-way dodges, no rescue coordination.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Bots = {}

type Bot = { policy: string, role: string, react: number, roleUntil: number, wrong: boolean, goal: Vector3?, goalUntil: number, dodgeFor: number }
local bots: { [number]: Bot } = {}
local rng = Random.new(11)

function Bots.reset(seed: number?)
	table.clear(bots)
	rng = Random.new(seed or 11)
end

function Bots.set(h: any, policy: string)
	bots[h.id] = {
		policy = policy,
		role = policy,
		react = rng:NextNumber(0.35, 0.7),
		roleUntil = 0,
		wrong = false,
		goal = nil,
		goalUntil = 0,
		dodgeFor = 0,
	}
	local a = Ctx.S.Actors.get(h)
	if a then
		a.policy = policy
	end
end

function Bots.moveVirtual(a: any, delta: Vector3)
	local p = a.virtual
	if not p then
		return
	end
	local d = Vector3.new(delta.X, 0, delta.Z)
	local len = d.Magnitude
	if len < 1e-4 then
		return
	end
	local h = math.min(((Config.Heights :: any)[a.size] or 5) * 0.8, 4.5)
	local from = Vector3.new(p.X, Ctx.floorY + h, p.Z)
	local hit = workspace:Raycast(from, d.Unit * (len + 1), Ctx.solidParams())
	local step = d
	if hit then
		local free = math.max(0, (hit.Position - from).Magnitude - 1)
		step = d.Unit * math.min(len, free)
	end
	local np = Vector3.new(p.X + step.X, Ctx.floorY, p.Z + step.Z)
	if Ctx.S.Nav.inBounds(np) then
		a.virtual = np
		if step.Magnitude > 1e-3 then
			a.look = step.Unit
		end
	end
end

local function goTo(a: any, goal: Vector3, dt: number)
	local p = a.virtual :: Vector3
	local d = Rules.flat(goal - p)
	if d.Magnitude < 0.3 then
		return
	end
	local step = d.Unit * math.min(Config.WalkSpeed * dt, d.Magnitude)
	local before = p
	Bots.moveVirtual(a, step)
	local moved = Rules.flat((a.virtual :: Vector3) - before).Magnitude
	if moved < step.Magnitude * 0.3 then
		-- blocked: slide sideways
		local side = Vector3.new(-d.Unit.Z, 0, d.Unit.X) * (if rng:NextNumber() < 0.5 then 1 else -1)
		Bots.moveVirtual(a, side * Config.WalkSpeed * dt)
	end
end

local function nozzlePos(): Vector3
	return Ctx.S.Nozzle.cf().Position
end

-- a flee spot: a nav node far from him and not too far from us
local function fleeGoal(a: any, b: Bot): Vector3
	local now = Ctx.now()
	if b.goal and now < b.goalUntil then
		return b.goal
	end
	local p = a.virtual :: Vector3
	local nz = nozzlePos()
	local Nav = Ctx.S.Nav
	local best, bs = p, -math.huge
	for i = 1, Nav.count() do
		local q = Nav.node(i)
		local s = Rules.flat(q - nz).Magnitude - 0.6 * Rules.flat(q - p).Magnitude + rng:NextNumber(0, 6)
		if s > bs then
			best, bs = q, s
		end
	end
	b.goal = best
	b.goalUntil = now + 2
	return best
end

local function dodge(a: any, b: Bot, dt: number): boolean
	local s = Ctx.S.Nozzle.state()
	if s ~= "WINDUP" and s ~= "ATTACK" then
		b.dodgeFor = 0
		return false
	end
	local _name, at = Ctx.S.Nozzle.windupInfo()
	local now = Ctx.now()
	if now - at < b.react then
		return false
	end
	local p = a.virtual :: Vector3
	local cf = Ctx.S.Nozzle.cf()
	local rel = Rules.flat(p - cf.Position)
	if rel.Magnitude > 30 then
		return false
	end
	if b.dodgeFor == 0 then
		b.dodgeFor = now
		b.wrong = b.policy == "novice" and rng:NextNumber() < 0.25
	end
	local side = cf.RightVector * (if cf.RightVector:Dot(rel) >= 0 then 1 else -1)
	local away = if rel.Magnitude > 0.1 then rel.Unit else side
	local dir = (side + away).Unit
	if b.wrong then
		dir = -away
	end
	Bots.moveVirtual(a, dir * Config.WalkSpeed * dt)
	return true
end

local function roleFor(a: any, b: Bot, index: number): string
	if b.policy == "mixed" then
		if index == 1 then
			return "crank"
		elseif index == 2 then
			return "rescue"
		end
		return "flee"
	elseif b.policy == "novice" then
		local now = Ctx.now()
		if now >= b.roleUntil then
			local roles = { "flee", "popcorn", "crank", "flee" }
			b.role = roles[rng:NextInteger(1, #roles)]
			b.roleUntil = now + 10
		end
		return b.role
	end
	local _ = a
	return b.policy
end

local function armedGlove(): number?
	for _, id in Ctx.S.Gloves.list() do
		if Ctx.S.Gloves.state(id) == "armed" then
			return id
		end
	end
	return nil
end

local function idleGlove(a: any): number?
	for _, id in Ctx.S.Gloves.list() do
		if Ctx.S.Gloves.state(id) == "idle" then
			local g = Ctx.anchor("Gloves")
			local m = g and g:FindFirstChild("Glove" .. id)
			local gate = m and m:GetAttribute("Gate")
			if Rules.fits(a.size, if type(gate) == "string" then gate else "") then
				return id
			end
		end
	end
	return nil
end

function Bots.step(dt: number)
	local A = Ctx.S.Actors
	local index = 0
	for _, a in A.all() do
		local b = bots[a.h.id]
		if b and a.h.fake then
			index += 1
			local wasHolding = a.holding
			a.holding = false
			if A.isFree(a) and a.virtual and not Ctx.S.Ragdoll.isDown(a) and b.policy ~= "idle" then
				local role = roleFor(a, b, index)
				local p = a.virtual :: Vector3
				local nz = nozzlePos()
				local near = Rules.flat(p - nz).Magnitude
				if not dodge(a, b, dt) then
					local armed = armedGlove()
					if (role == "crank" or role == "lure") and armed then
						role = "lure"
					end
					if role == "crank" then
						local id = idleGlove(a)
						local cp = id and Ctx.S.Gloves.crankPos(id)
						if cp and (near > 9 or Ctx.S.Nozzle.state() == "GASSED") then
							if Rules.flat(cp - p).Magnitude > 2.5 then
								goTo(a, cp, dt)
							else
								a.holding = true
								a.ctx = "crank"
							end
						else
							goTo(a, fleeGoal(a, b), dt)
						end
					elseif role == "lure" and armed then
						local z = Ctx.S.Gloves.zoneCenter(armed) :: Vector3
						local beyond = z + Rules.flat(z - nz).Unit * 9
						if near < 7 then
							goTo(a, fleeGoal(a, b), dt)
						else
							goTo(a, Vector3.new(beyond.X, Ctx.floorY, beyond.Z), dt)
						end
					elseif role == "rescue" and Ctx.S.Bin.count() > 0 then
						local s = Ctx.S.Nozzle.state()
						local latch = Ctx.S.Bin.latchPos()
						if s == "GASSED" or s == "KNOCKED_DOWN" or s == "BELL" or Rules.flat(latch - p).Magnitude < 9 then
							if Ctx.S.Bin.nearLatch(a) then
								a.holding = true
								a.ctx = "rescue"
							else
								goTo(a, latch, dt)
							end
						else
							goTo(a, fleeGoal(a, b), dt)
						end
					elseif role == "popcorn" then
						local live = Ctx.S.Popcorn.live()
						local spots = Ctx.anchor("PopcornSpots")
						local sp = live[1] and spots and spots:FindFirstChild(live[1])
						if sp and sp:IsA("BasePart") and near > 12 then
							goTo(a, Vector3.new(sp.Position.X, Ctx.floorY, sp.Position.Z), dt)
						else
							goTo(a, fleeGoal(a, b), dt)
						end
					elseif near < 35 then
						goTo(a, fleeGoal(a, b), dt)
					end
				end
			end
			if a.holding and not wasHolding then
				a.holdSince = Ctx.now()
			end
		end
	end
end

return Bots
