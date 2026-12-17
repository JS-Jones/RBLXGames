--!strict
--[[
	Fall/Camera (Rock Tycoon, forked from 002's Fall Cam): driven by your balls, tuned for a 250-stud cliff.

	Camera.Start()
	Camera.begin(x)                 ease (0.35 s) from the player's camera to the front of the cliff at the ledge
	Camera.finish()                 hand the camera back to the player
	Camera.punch(deltaFov)          FOV punch (combo rung), decays
	Camera.hold(focus: Vector3?, seconds)   hold still (the x100 freeze) or look at a point
	Camera.setPouring(on)           pour framing (keeps your release point in shot)
	Camera.setPlunge(on)            Plunge: follow the lead ball tightly, wider FOV, look ahead below it
	Camera.trackX(x?)               the player's live ledge x while pouring (sweeps)
	Camera.active(): boolean

	Framing: the LEAD CLUSTER (the lowest ball up to 70 studs above it; FallMath.frameWindow) + 12 studs, so a pour
	spread over the whole 250-stud cliff never zooms out to specks. 002's FOV 70 -> 55 near the bins and a 4-stud
	dolly on the last rows are kept; the bins come into frame once the lead is below y 45. Plunge: FOV 80, focus 18
	studs below the lead (you see where it's heading), damping 10/s so a 100 stud/s fall never outruns the frame.
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)
local Balls = require(script.Parent.Balls)

local Theme = Ctx.Theme

local Camera = {}

local active = false
local blend = 0
local startCF: CFrame? = nil
local startFov = 70
local focusX = 0
local focusY = 230
local dist = 80
local fov = 70
local fovPunch = 0
local dolly = 0
local pouring = false
local plunge = false
local holdUntil = 0
local holdFocus: Vector3? = nil
local heldCF: CFrame? = nil
local ledgeX = 0
local lastCF: CFrame? = nil

local PAD = 12
local WINDOW = 70
local POUR_FOV = (Theme.Fall and Theme.Fall.Pour and Theme.Fall.Pour.Fov) or 78
local PLUNGE_FOV = 80

function Camera.active(): boolean
	return active
end

function Camera.setPouring(on: boolean)
	pouring = on
end

function Camera.setPlunge(on: boolean)
	plunge = on
end

function Camera.punch(d: number)
	if Ctx.reducedMotion() then
		return
	end
	fovPunch = math.min(fovPunch, d)
end

function Camera.hold(focus: Vector3?, seconds: number)
	holdUntil = os.clock() + seconds
	holdFocus = focus
	heldCF = nil
end

function Camera.trackX(x: number?)
	if x then
		ledgeX = math.clamp(x, -56, 56)
	end
end

function Camera.begin(x: number)
	ledgeX = math.clamp(x, -56, 56)
	if active then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	active = true
	blend = 0
	startCF = cam.CFrame
	startFov = cam.FieldOfView
	focusX = ledgeX
	focusY = Ctx.SpawnY - 18
	dist = 70
	fov = POUR_FOV
	dolly = 0
	plunge = false
	cam.CameraType = Enum.CameraType.Scriptable
end

function Camera.finish()
	if not active then
		return
	end
	active = false
	plunge = false
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
	end
end

local function step(dt: number)
	if not active then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	blend = math.min(1, blend + dt / 0.35)
	fovPunch = FallMath.damp(fovPunch, 0, 6, dt)

	local own = Balls.own()
	local tx, ty = ledgeX, Ctx.SpawnY - 18
	local halfW, halfH = 22, 24
	local targetFov = if pouring then POUR_FOV else 70
	local lead = math.huge
	if #own > 0 then
		local ys = {}
		for _, b in own do
			table.insert(ys, b.y)
		end
		local lo, hi = FallMath.frameWindow(ys, WINDOW)
		local minX, maxX = math.huge, -math.huge
		local leadBall: any = nil
		for _, b in own do
			if b.y <= hi + 0.01 then
				minX = math.min(minX, b.x)
				maxX = math.max(maxX, b.x)
			end
			if b.y <= lo + 0.01 then
				leadBall = b
			end
		end
		lead = lo
		local minY, maxY = lo, hi
		if pouring and lo > Ctx.SpawnY - WINDOW then
			-- still at the top: keep your release point in the shot too
			minX = math.min(minX, ledgeX)
			maxX = math.max(maxX, ledgeX)
			maxY = math.max(maxY, Ctx.SpawnY)
		end
		if lo < 45 then
			minY = 0 -- the bins come into frame
			minX = math.min(minX, -30)
			maxX = math.max(maxX, 30)
		end
		tx = (minX + maxX) / 2
		ty = (minY + maxY) / 2
		halfW = (maxX - minX) / 2 + PAD
		halfH = (maxY - minY) / 2 + PAD
		if plunge and leadBall and lo >= 45 then
			-- Plunge: ride the lead ball down, looking a little ahead of it
			tx = FallMath.lerp(tx, leadBall.x, 0.6)
			ty = leadBall.y - 18
			halfW = math.max(halfW, 26)
			halfH = math.max(30, math.min(halfH, 45))
			targetFov = PLUNGE_FOV
		elseif not pouring then
			table.sort(ys)
			local median = ys[(#ys + 1) // 2]
			local k = math.clamp((45 - median) / 35, 0, 1)
			targetFov = FallMath.lerp(70, 55, k)
		end
	end
	ty = math.max(ty, halfH * 0.5 + 2)
	local lastRows = lead < 20
	dolly = FallMath.damp(dolly, if lastRows then 4 else 0, 1 / 0.15, dt)

	local now = os.clock()
	if now < holdUntil then
		local hf = holdFocus
		if hf then
			tx = FallMath.lerp(focusX, hf.X, 0.5)
			ty = FallMath.lerp(focusY, hf.Y, 0.5)
		else
			if not heldCF then
				heldCF = cam.CFrame
			end
			cam.CFrame = heldCF :: CFrame
			return
		end
	end

	local rate = if now < holdUntil then 3 elseif plunge then 10 else 5
	focusX = FallMath.damp(focusX, tx, rate, dt)
	focusY = FallMath.damp(focusY, ty, rate, dt)
	fov = FallMath.damp(fov, targetFov, 4, dt)
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 0 then vp.X / vp.Y else 1.78
	local want = math.clamp(FallMath.fitDistance(halfW, halfH, fov, aspect), 30, 170) - dolly
	dist = FallMath.damp(dist, want, if plunge then 6 else 4, dt)

	local z = Ctx.BoardZ
	local eye = Vector3.new(focusX, focusY + 4, z + dist)
	local cf = CFrame.lookAt(eye, Vector3.new(focusX, focusY, z))
	local finalFov = fov + fovPunch
	local s = startCF
	if blend < 1 and s then
		local e = 1 - (1 - blend) * (1 - blend)
		cf = s:Lerp(cf, e)
		finalFov = FallMath.lerp(startFov, finalFov, e)
	end
	cam.CFrame = cf
	cam.FieldOfView = finalFov
	lastCF = cf
end

function Camera.lastCFrame(): CFrame?
	return lastCF
end

function Camera.Start()
	RunService:BindToRenderStep("RTFallCam", Enum.RenderPriority.Camera.Value - 1, step)
end

return Camera
