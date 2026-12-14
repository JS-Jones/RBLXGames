--!strict
--[[
	Game/Turret: the human turret (contract §6.2). One server object; workspace attrs replicate it (TurretPlayer,
	TurretYaw, TurretPitch, TurretReadyAt, TurretSplatUntil, StormUntil, StormLeft, RadarPingAt + the derived stats
	TurretCooldown, BallRadius, BallSpeed, Splash, Shots, RadarEvery, StormSecs). The shot-ready lights use
	Models.Turret.setLight(World.Tower, "ready" | "reload" | "fire"); posing the model is TurretView's job (attrs).

	Turret.seat(h) / Turret.unseat()     the turret's root anchored at World.Tower.Cab
	Turret.applyDerived(d)               Cards.derive("turret") values -> attrs
	Turret.aim(h, dir, assist): (ok, why?)     the TurretAim remote (15 Hz from the client)
	Turret.fire(h, dir): (ok, why?)            the TurretFire remote: turret, Crossing, cooldown - 0.05, unit dir
	Turret.ability(h, id): (ok, why?)          Barrage: StormUntil = now + StormSecs, auto-fires every 0.25 s
	Turret.refill()                      per-round uses (Countdown)
	Turret.step(now)                     Barrage auto-fire, Radar Ping, lights, AFK clock
	Turret.idleFor(now): number          seconds since the aim VALUE last changed
	Turret.stat(key) / Turret.stats()    { shots, hits, poofs, pops }      Turret.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Cards = require(ReplicatedStorage.Shared.Cards)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Shells = require(script.Parent.Shells)

local Turret = {}

local d: { [string]: number } = Cards.derive("turret", {}, 1)
local aimDir = Vector3.new(0, 0, 1)
local aimAt = 0
local lastAimChange = 0
local readyAt = 0
local stormUntil = 0
local stormNext = 0
local stormLeft = 0
local radarNext = 0
local light = ""
local stats = { shots = 0, hits = 0, poofs = 0, pops = 0 }
local volleyN = 0

local function setLight(state: string)
	if light == state then
		return
	end
	light = state
	local tower = Ctx.world and Ctx.world:FindFirstChild("Tower")
	local models = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mod = models and models:FindFirstChild("Turret")
	if tower and mod and mod:IsA("ModuleScript") then
		pcall(function()
			(require(mod) :: any).setLight(tower, state)
		end)
	end
end

function Turret.stat(key: string)
	(stats :: any)[key] += 1
end

function Turret.stats(): { [string]: number }
	return table.clone(stats)
end

function Turret.derived(): { [string]: number }
	return d
end

function Turret.readyAt(): number
	return readyAt
end

function Turret.applyDerived(nd: { [string]: number })
	d = nd
	Ctx.wattr("TurretCooldown", d.cooldown)
	Ctx.wattr("BallRadius", d.radius)
	Ctx.wattr("BallSpeed", d.speed)
	Ctx.wattr("Splash", d.splash)
	Ctx.wattr("Shots", d.shots)
	Ctx.wattr("RadarEvery", d.radarEvery)
	Ctx.wattr("StormSecs", d.stormSecs)
end

function Turret.reset()
	Turret.applyDerived(Cards.derive("turret", {}, 1))
	aimDir = Vector3.new(0, 0, 1)
	aimAt, lastAimChange, readyAt, stormUntil, stormNext, stormLeft, radarNext = 0, Ctx.now(), 0, 0, 0, 0, 0
	stats = { shots = 0, hits = 0, poofs = 0, pops = 0 }
	Shells.assist = false
	Ctx.wattr("TurretReadyAt", 0)
	Ctx.wattr("TurretSplatUntil", 0)
	Ctx.wattr("StormUntil", 0)
	Ctx.wattr("StormLeft", 0)
	Ctx.wattr("RadarPingAt", 0)
	setLight("reload")
end

function Turret.seat(h: any)
	Ctx.attr(h, "Role", "turret")
	Ctx.attr(h, "PigeonState", "turret")
	Ctx.wattr("TurretPlayer", h.id)
	local cab = Ctx.world and Ctx.world:FindFirstChild("Tower")
	local cabPart = cab and cab:FindFirstChild("Cab")
	local pos = if cabPart and cabPart:IsA("BasePart") then cabPart.Position else Ctx.anchors.pivot - Vector3.new(0, 6, 0)
	Actors.setPos(h, pos)
	local root = Actors.root(h)
	if root then
		root.Anchored = true
	end
	lastAimChange = Ctx.now()
end

function Turret.unseat()
	Ctx.wattr("TurretPlayer", 0)
	setLight("reload")
end

function Turret.refill()
	stormLeft = if d.stormSecs > 0 then 1 else 0
	Ctx.wattr("StormLeft", stormLeft)
end

local function isTurret(h: any): boolean
	return Ctx.M.active and Ctx.M.turret == h
end

local function quant(x: number): number
	local q = Config.Turret.AimQuant
	return math.floor(x / q + 0.5) * q
end

function Turret.aim(h: any, dir: Vector3, assist: boolean): (boolean, string?)
	if not isTurret(h) then
		return false, "role"
	end
	if not Rules.unit(dir) then
		return false, "bad"
	end
	local now = Ctx.now()
	aimDir = dir.Unit
	aimAt = now
	Shells.assist = assist == true
	local yaw = quant(math.deg(math.atan2(-aimDir.X, -aimDir.Z)))
	local pitch = quant(math.deg(math.asin(math.clamp(aimDir.Y, -1, 1))))
	if workspace:GetAttribute("TurretYaw") ~= yaw or workspace:GetAttribute("TurretPitch") ~= pitch then
		Ctx.wattr("TurretYaw", yaw)
		Ctx.wattr("TurretPitch", pitch)
		lastAimChange = now
	end
	return true, nil
end

local function volley(dir: Vector3)
	volleyN += 1
	local origin = Ctx.anchors.pivot
	for _, v in Rules.volley(dir, d.shots, Config.Turret.VolleySpread) do
		Shells.spawn(origin + v * Config.Turret.Barrel, v, { speed = d.speed, r = d.radius, splash = d.splash, volley = volleyN })
	end
	stats.shots += 1
	setLight("fire")
end

function Turret.fire(h: any, dir: Vector3): (boolean, string?)
	if not isTurret(h) then
		return false, "role"
	end
	if Ctx.M.phase ~= "Crossing" then
		return false, "phase"
	end
	if not Rules.unit(dir) then
		return false, "bad"
	end
	local now = Ctx.now()
	if now < stormUntil then
		return false, "storm"
	end
	if now < readyAt - Config.Turret.FireSlack then
		return false, "cooldown"
	end
	readyAt = now + d.cooldown
	Ctx.wattr("TurretReadyAt", readyAt)
	aimDir = dir.Unit
	lastAimChange = now
	volley(aimDir)
	return true, nil
end

function Turret.ability(h: any, id: string): (boolean, string?)
	if not isTurret(h) then
		return false, "role"
	end
	if Ctx.M.phase ~= "Crossing" then
		return false, "phase"
	end
	if id ~= "Barrage" or stormLeft <= 0 or d.stormSecs <= 0 then
		return false, "none"
	end
	local now = Ctx.now()
	stormLeft -= 1
	stormUntil = now + d.stormSecs
	stormNext = now
	lastAimChange = now
	Ctx.wattr("StormLeft", stormLeft)
	Ctx.wattr("StormUntil", stormUntil)
	return true, nil
end

function Turret.idleFor(now: number): number
	return now - lastAimChange
end

function Turret.touch(now: number)
	lastAimChange = now
end

function Turret.step(now: number)
	if not Ctx.M.active then
		return
	end
	if Ctx.M.phase == "Crossing" then
		-- Barrage: auto-fire along the last aim while aim packets keep coming (stale aim > 0.3 s pauses it)
		if now < stormUntil and now >= stormNext then
			stormNext = now + Config.Turret.StormEvery
			if now - aimAt <= 0.3 or Ctx.M.turret.fake then
				volley(aimDir)
			end
		end
		if d.radarEvery > 0 and now >= radarNext then
			radarNext = now + d.radarEvery
			Ctx.wattr("RadarPingAt", now)
			Ctx.emitAll("radar")
		end
		setLight(if now >= readyAt then "ready" elseif now < readyAt - d.cooldown + 0.2 then "fire" else "reload")
	else
		radarNext = now + (if d.radarEvery > 0 then d.radarEvery else 0)
		setLight("reload")
	end
end

return Turret
