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
	Turret.ability(h, id): (ok, why?)          Barrage: StormUntil = now + StormSecs, auto-fires every 0.25 s;
	                                     EmpPulse (pigeons near the tower lose Dash), MegaShell (arms the next shot),
	                                     Lockdown (1/match: LockdownUntil shuts the Goal)
	Turret.refill()                      per-round uses (Countdown)    Turret.onGate(now)   Opening Salvo
	Turret.onPoof(h, now)                Hot Streak
	B2 workspace attrs: ZoomFov, WarnRadius, Tracers, JammerRadius, EmpLeft, MegaLeft, MegaArmed, LockdownLeft,
	SalvoLeft; read: WobbleUntil (Mind Swap: ±6° on every shot), DiscoUntil (Disco Pigeon: confetti shots)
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
local empLeft, megaLeft, lockUsed, salvoLeft = 0, 0, 0, 0
local megaArmed = false
local lastPoofAt = -math.huge
local CT = Config.Cards.Turret
Turret.ABILITIES = { "Barrage", "EmpPulse", "MegaShell", "Lockdown" }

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
	Ctx.wattr("ZoomFov", d.zoomFov)
	Ctx.wattr("WarnRadius", d.warnRadius)
	Ctx.wattr("Tracers", (d.tracers or 0) > 0)
	Ctx.wattr("JammerRadius", d.jammer or 0)
	Ctx.wattr("BountyCrumbs", d.bounty or 0)
	Ctx.wattr("LockdownLeft", if (d.lockSecs or 0) > 0 then math.max(0, 1 - lockUsed) else 0)
	Turret.publish()
end

function Turret.reset()
	Turret.applyDerived(Cards.derive("turret", {}, 1))
	aimDir = Vector3.new(0, 0, 1)
	aimAt, lastAimChange, readyAt, stormUntil, stormNext, stormLeft, radarNext = 0, Ctx.now(), 0, 0, 0, 0, 0
	stats = { shots = 0, hits = 0, poofs = 0, pops = 0 }
	empLeft, megaLeft, lockUsed, salvoLeft = 0, 0, 0, 0
	megaArmed = false
	lastPoofAt = -math.huge
	volleyN = 0
	Shells.assist = false
	for _, k in { "EmpLeft", "MegaLeft", "LockdownLeft", "SalvoLeft" } do
		Ctx.wattr(k, 0)
	end
	for _, k in { "WobbleUntil", "DiscoUntil", "LockdownUntil" } do
		Ctx.wattr(k, 0)
	end
	Ctx.wattr("MegaArmed", false)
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
	empLeft = if (d.empRange or 0) > 0 then 1 else 0
	megaLeft = d.megaUses or 0
	megaArmed = false
	Ctx.wattr("EmpLeft", empLeft)
	Ctx.wattr("MegaLeft", megaLeft)
	Ctx.wattr("MegaArmed", false)
	Turret.publish()
end

-- the gate drops: Opening Salvo makes the reload ready and the next shots reload faster
function Turret.onGate(now: number)
	salvoLeft = d.salvo or 0
	if salvoLeft > 0 then
		readyAt = now
		Ctx.wattr("TurretReadyAt", readyAt)
	end
	Ctx.wattr("SalvoLeft", salvoLeft)
end

-- Hot Streak: a poof within HotWindow s of the last one cuts the running reload
function Turret.onPoof(_h: any, now: number)
	local cut = d.hotStreak or 0
	if cut > 0 and now - lastPoofAt <= CT.HotWindow and readyAt > now then
		readyAt = math.max(now, readyAt - cut)
		Ctx.wattr("TurretReadyAt", readyAt)
		if Ctx.M.turret then
			Ctx.emit(Ctx.M.turret, "hotStreak", { cut = cut })
		end
	end
	lastPoofAt = now
end

-- the turret player's generic ability-button attrs (Barrage stays on the M1 workspace attrs)
function Turret.publish()
	local h = Ctx.M.turret
	if not h then
		return
	end
	local rows = {
		{ "EmpPulse", empLeft, if (d.empRange or 0) > 0 then 1 else 0, 0 },
		{ "MegaShell", megaLeft + (if megaArmed then 1 else 0), d.megaUses or 0, 0 },
		{ "Lockdown", if (d.lockSecs or 0) > 0 then math.max(0, 1 - lockUsed) else 0, if (d.lockSecs or 0) > 0 then 1 else 0, tonumber(workspace:GetAttribute("LockdownUntil")) or 0 },
	}
	local ids = {}
	for _, row in rows do
		local id, left, max, untilT = row[1], row[2], row[3], row[4]
		if max > 0 then
			table.insert(ids, id)
			Ctx.attr(h, "AbLeft_" .. id, if id == "MegaShell" then megaLeft else left)
			Ctx.attr(h, "AbMax_" .. id, max)
			Ctx.attr(h, "AbUntil_" .. id, untilT)
		end
	end
	Ctx.attr(h, "Abilities", table.concat(ids, ","))
end

local function wobble(dir: Vector3, now: number): Vector3
	local untilT = tonumber(workspace:GetAttribute("WobbleUntil")) or 0
	if now >= untilT then
		return dir
	end
	local deg = Config.Cards.Pigeon.MindSwapDeg
	local yaw = math.rad((Ctx.rng:NextNumber() * 2 - 1) * deg)
	local pitch = math.rad((Ctx.rng:NextNumber() * 2 - 1) * deg)
	local right = Vector3.new(0, 1, 0):Cross(dir)
	local cf = CFrame.fromAxisAngle(Vector3.new(0, 1, 0), yaw)
	if right.Magnitude > 1e-3 then
		cf = CFrame.fromAxisAngle(right.Unit, pitch) * cf
	end
	return cf:VectorToWorldSpace(dir).Unit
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

local function volley(dir: Vector3, mega: boolean?)
	volleyN += 1
	local now = Ctx.now()
	dir = wobble(dir, now)
	local origin = Ctx.anchors.pivot
	local confetti = now < (tonumber(workspace:GetAttribute("DiscoUntil")) or 0)
	local net = (d.netSecs or 0) > 0 and volleyN % CT.NetEvery == 0
	local opts = {
		speed = d.speed,
		r = d.radius,
		splash = d.splash,
		volley = volleyN,
		pierce = d.pierce,
		bounces = d.ricochet,
		homing = d.homing,
		flak = d.flak,
		wind = d.wind,
		paint = d.paintSecs,
		net = if net then d.netSecs else nil,
		confetti = confetti,
		advance = if Ctx.M.turret then Actors.lag(Ctx.M.turret) else 0,
	}
	local dirs = Rules.volley(dir, d.shots, Config.Turret.VolleySpread)
	if mega then
		opts.speed = CT.MegaSpeed
		opts.r = CT.MegaRadius
		opts.mega = true
		dirs = { dir }
		Ctx.emitAll("mega", {})
	elseif net then
		opts.r = math.max(d.radius, CT.NetRadius)
	end
	for _, v in dirs do
		Shells.spawn(origin + v * Config.Turret.Barrel, v, opts)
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
	local cd = d.cooldown
	if salvoLeft > 0 then
		salvoLeft -= 1
		cd *= CT.SalvoMult
		Ctx.wattr("SalvoLeft", salvoLeft)
	end
	readyAt = now + cd
	Ctx.wattr("TurretReadyAt", readyAt)
	aimDir = dir.Unit
	lastAimChange = now
	local mega = megaArmed
	if mega then
		megaArmed = false
		Ctx.wattr("MegaArmed", false)
		Turret.publish()
	end
	volley(aimDir, mega)
	return true, nil
end

function Turret.ability(h: any, id: string): (boolean, string?)
	if not isTurret(h) then
		return false, "role"
	end
	if Ctx.M.phase ~= "Crossing" then
		return false, "phase"
	end
	local now = Ctx.now()
	if id == "EmpPulse" then
		if empLeft <= 0 or (d.empRange or 0) <= 0 then
			return false, "none"
		end
		empLeft -= 1
		Ctx.wattr("EmpLeft", empLeft)
		local n = Ctx.S.Pigeons.emp(Ctx.anchors.pivot, d.empRange, CT.EmpSecs)
		Ctx.emitAll("emp", { range = d.empRange, n = n, untilT = now + CT.EmpSecs })
		Turret.publish()
		lastAimChange = now
		return true, nil
	elseif id == "MegaShell" then
		if megaLeft <= 0 or megaArmed then
			return false, "none"
		end
		megaLeft -= 1
		megaArmed = true
		Ctx.wattr("MegaLeft", megaLeft)
		Ctx.wattr("MegaArmed", true)
		Turret.publish()
		lastAimChange = now
		return true, nil
	elseif id == "Lockdown" then
		if (d.lockSecs or 0) <= 0 or lockUsed >= 1 then
			return false, "none"
		end
		lockUsed += 1
		Ctx.wattr("LockdownLeft", 0)
		Ctx.wattr("LockdownUntil", now + d.lockSecs)
		Ctx.emitAll("lockdown", { untilT = now + d.lockSecs })
		Turret.publish()
		lastAimChange = now
		return true, nil
	end
	if id ~= "Barrage" or stormLeft <= 0 or d.stormSecs <= 0 then
		return false, "none"
	end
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
