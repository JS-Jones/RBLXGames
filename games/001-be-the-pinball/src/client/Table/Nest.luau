--!strict
--[[
	Table/Nest: the Egg Nest sequence on the owning client (GDD Nest; design/contract.md 4.2, 8.6). Owner: WP-Table.
	The sim enters Tunnel on its own (EyeEnter); the server answers NestEnter or NestDenied.
	- NestEnter: hold the ball in state Nest, cut the camera to Anchors.NestCamera, roll the orb from NestEntry to each
	  NestEgg1..3, crack egg i at Nest.EggTimes[i] after EyeEnter or earlier on a FLIP press (>= EggMinGap apart):
	  Play("EggCrack", i), the egg's Top flies off. ExitAfterLastEgg later (and never before 1.0 s after EyeEnter):
	  Bus "NestExit", Play("NestExit"), release at Nest.ExitPos with a random ExitVelX and ExitVelY, camera back to Play.
	- NestDenied, or no answer within TUNNEL_TIMEOUT: release at the skull with a bumper kick outward.
	- Anything that pulls the ball out of Nest (GameOver, a reset) aborts cleanly. Nothing waits without a deadline:
	  the whole visit ends by HARD_TIMEOUT.

	Nest.init()
	Nest.update(dt)
	Nest.onEnter() / Nest.onDenied()
	Nest.isActive(): boolean
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local Sim = require(Shared:WaitForChild("Sim"))

local Ctx = require(script.Parent.Ctx)
local Camera = require(script.Parent.Camera)
local Input = require(script.Parent.Input)

local Nest = {}

local N = Config.Nest
local TUNNEL_TIMEOUT = 2.0
local MIN_EXIT_AFTER = 1.05 -- the server accepts NestExit >= 1.0 s after EyeEnter
local HARD_TIMEOUT = 6.0
local ROLL_HZ = 4

type EggVis = { top: BasePart?, topCF: CFrame?, crackedAt: number? }

local inited = false
local active = false
local tunnelSince: number? = nil
local t0 = 0
local cracked = { false, false, false }
local lastCrack = -math.huge
local exitAt: number? = nil
local orbPos: Vector3? = nil
local eggs: { EggVis } = {}
local rng = Random.new()

-- finds the eggs once (their original Top CFrames are kept, so a cracked egg is restored on the next visit)
local function eggVisuals()
	local known = #eggs == 3
	for _, e in eggs do
		if not e.top or e.top.Parent == nil then
			known = false
		end
	end
	if known then
		return
	end
	table.clear(eggs)
	local world = Ctx.world()
	local nest = world and world:FindFirstChild("Nest")
	for i = 1, 3 do
		local egg = nest and nest:FindFirstChild("Egg" .. i, true)
		local top = egg and egg:FindFirstChild("Top", true)
		if top and top:IsA("BasePart") then
			eggs[i] = { top = top, topCF = top.CFrame, crackedAt = nil }
		else
			eggs[i] = { top = nil, topCF = nil, crackedAt = nil }
		end
	end
end

local function restoreEggs()
	for _, e in eggs do
		if e.top and e.topCF then
			e.top.CFrame = e.topCF
			e.top.LocalTransparencyModifier = 0
		end
		e.crackedAt = nil
	end
end

local function anchorPos(name: string): Vector3?
	local a = Ctx.anchor(name)
	return if a then a.Position else nil
end

local function crack(i: number)
	if cracked[i] then
		return
	end
	cracked[i] = true
	lastCrack = os.clock()
	Ctx.play("EggCrack", i)
	local e = eggs[i]
	if e then
		e.crackedAt = lastCrack
	end
	Camera.shake(0.3, 0.2)
end

local function nextEgg(): number?
	for i = 1, 3 do
		if not cracked[i] then
			return i
		end
	end
	return nil
end

local function finish(released: boolean)
	active = false
	exitAt = nil
	orbPos = nil
	Ctx.ownOrbWorld = nil
	Camera.setDriver("Nest", nil)
	if Camera.getMode() == "Nest" then
		Camera.setMode(if Ctx.inGame then "Play" else Ctx.idleCameraMode())
	end
	if not released then
		restoreEggs()
	end
end

local function exitNest()
	local sim = Ctx.sim
	finish(true)
	if Ctx.bus then
		Ctx.bus.Fire("NestExit", {})
	end
	Ctx.play("NestExit")
	if sim.state == "Nest" then
		local vx = rng:NextNumber(N.ExitVelX[1], N.ExitVelX[2])
		Sim.release(sim, N.ExitPos.X, N.ExitPos.Y, vx, N.ExitVelY)
	end
	Camera.setMode(if Ctx.inGame then "Play" else Ctx.idleCameraMode())
end

local function kickOut()
	local sim = Ctx.sim
	if sim.state ~= "Tunnel" then
		return
	end
	local c = sim.layout.bumpers.Nest
	local dx, dy = sim.x - c.x, sim.y - c.y
	local m = math.sqrt(dx * dx + dy * dy)
	if m < 1e-3 then
		dx, dy, m = 0, -1, 1
	end
	dx, dy = dx / m, dy / m
	local d = c.r + sim.radius + 0.5
	local kick = Config.Bumper.Kick
	Sim.release(sim, c.x + dx * d, c.y + dy * d, dx * kick, dy * kick)
	tunnelSince = nil
end

function Nest.init()
	if inited then
		return
	end
	inited = true
	Input.onPress(function()
		if not active then
			return
		end
		local now = os.clock()
		if now - t0 < N.TunnelTime or now - lastCrack < N.EggMinGap then
			return
		end
		local i = nextEgg()
		if i then
			crack(i)
		end
	end)
end

function Nest.isActive(): boolean
	return active
end

function Nest.onEnter()
	local sim = Ctx.sim
	if active or sim.state ~= "Tunnel" then
		return
	end
	active = true
	t0 = tunnelSince or os.clock()
	tunnelSince = nil
	cracked = { false, false, false }
	lastCrack = -math.huge
	exitAt = nil
	Sim.hold(sim, "Nest")
	eggVisuals()
	restoreEggs()
	orbPos = anchorPos("NestEntry")
	local camPart = Ctx.anchor("NestCamera")
	local room = anchorPos("NestRoom") or Layout.toWorld(0, 380, -120)
	local camCF = if camPart then camPart.CFrame else CFrame.lookAt(room + Vector3.new(0, 18, 30), room)
	Camera.setDriver("Nest", function()
		return camCF, Config.Camera.FovDesktop
	end)
	Camera.setMode("Nest")
end

function Nest.onDenied()
	if active then
		return
	end
	kickOut()
end

function Nest.update(dt: number)
	local sim = Ctx.sim
	local now = os.clock()
	-- the tunnel waits for the server's answer, but never forever
	if sim.state == "Tunnel" and not active then
		if not tunnelSince then
			tunnelSince = now
		elseif now - (tunnelSince :: number) > TUNNEL_TIMEOUT then
			Ctx.warnOnce("nest:timeout", "no NestEnter / NestDenied; kicking the ball out")
			kickOut()
		end
	elseif sim.state ~= "Tunnel" then
		tunnelSince = nil
	end
	if not active then
		return
	end
	if sim.state ~= "Nest" then
		finish(false)
		return
	end
	local el = now - t0
	-- scheduled cracks
	for i = 1, 3 do
		if not cracked[i] and el >= N.EggTimes[i] then
			crack(i)
			break
		end
	end
	-- roll toward the next egg (or stay by the last one)
	local target: Vector3? = nil
	if el >= N.TunnelTime then
		local i = nextEgg() or 3
		target = anchorPos("NestEgg" .. i)
		if target then
			local entry = anchorPos("NestEntry") or target
			local away = entry - target
			if away.Magnitude > 1e-3 then
				target = (target :: Vector3) + away.Unit * 3
			end
		end
	end
	if target then
		if not orbPos then
			orbPos = target
		end
		local w = 1 - math.exp(-dt * ROLL_HZ * 2 * math.pi / 2)
		orbPos = (orbPos :: Vector3):Lerp(target :: Vector3, w)
	end
	Ctx.ownOrbWorld = if orbPos and el >= N.TunnelTime then (orbPos :: Vector3) + Vector3.new(0, sim.radius, 0) else nil
	-- cracked egg tops fly off
	for _, e in eggs do
		local at = e.crackedAt
		if at and e.top and e.topCF then
			local k = math.clamp((now - at) / 0.4, 0, 1)
			e.top.CFrame = (e.topCF :: CFrame) * CFrame.new(0, 4 * k, 0) * CFrame.Angles(k * 1.2, 0, k * 0.8)
			e.top.LocalTransparencyModifier = k
		end
	end
	-- exit
	if not nextEgg() and not exitAt then
		exitAt = math.max(lastCrack + N.ExitAfterLastEgg, t0 + MIN_EXIT_AFTER)
	end
	if (exitAt and now >= exitAt) or el >= HARD_TIMEOUT then
		exitNest()
	end
end

return Nest
