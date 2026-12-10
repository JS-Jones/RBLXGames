--!strict
--[[
	Fall/Camera: the Fall Cam (GDD §10). Driven by YOUR balls only.

	Camera.Start()
	Camera.begin(deck, railX)       ease (0.35 s) from the current camera to the front of the board
	Camera.finish()                 hand the camera back to the player
	Camera.punch(deltaFov)          FOV punch (combo rung), decays
	Camera.hold(focus: Vector3?, seconds)   hold still (jackpot freeze) or look at a point (near miss on the cup)
	Camera.setPouring(on)           pour FOV (78) vs fall FOV (70)
	Camera.active(): boolean
	Camera.trackRail(x?)            the player's live rail x while pouring (they keep sliding: the framing follows them)
	Camera.include(point: () -> Vector3?, seconds)   widen the framing to also hold a moving point (the cup dash)

	Framing: your live balls' bounding box + 12 studs, the camera weighted 50% toward a gold ball,
	FOV 70 -> 55 as the median ball nears the bins, and a 4-stud dolly when the lead ball is below y 20.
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
local focusY = 60
local dist = 80
local fov = 70
local fovPunch = 0
local dolly = 0
local pouring = false
local holdUntil = 0
local holdFocus: Vector3? = nil
local heldCF: CFrame? = nil
local spawnY = 42.5
local railX = 0
local releasing = false

local PAD = 12
local extraPoint: (() -> Vector3?)? = nil
local extraUntil = 0

function Camera.include(point: () -> Vector3?, seconds: number)
	extraPoint = point
	extraUntil = os.clock() + seconds
end

function Camera.active(): boolean
	return active
end

function Camera.setPouring(on: boolean)
	pouring = on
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

function Camera.trackRail(x: number?)
	if x then
		railX = x
	end
end

function Camera.begin(deck: number, x: number)
	spawnY = Ctx.deckTop(deck) + 2.5
	railX = x
	if active then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	active = true
	releasing = false
	blend = 0
	startCF = cam.CFrame
	startFov = cam.FieldOfView
	focusX = x
	focusY = spawnY - 15
	dist = 70
	fov = Theme.Fall.Pour.Fov or 78
	dolly = 0
	cam.CameraType = Enum.CameraType.Scriptable
end

function Camera.finish()
	if not active then
		return
	end
	active = false
	releasing = true
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
	end
	releasing = false
end

local function step(dt: number)
	if not active then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or releasing then
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	blend = math.min(1, blend + dt / 0.35)
	fovPunch = FallMath.damp(fovPunch, 0, 6, dt)

	local own = Balls.own()
	local tx, ty = railX, spawnY - 15
	local halfW, halfH = 18, 22
	local targetFov = if pouring then (Theme.Fall.Pour.Fov or 78) else 70
	local lead = math.huge
	if #own > 0 then
		local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
		local ys = {}
		local gold: any = nil
		for _, b in own do
			minX = math.min(minX, b.x)
			maxX = math.max(maxX, b.x)
			minY = math.min(minY, b.y)
			maxY = math.max(maxY, b.y)
			table.insert(ys, b.y)
			if b.golden then
				gold = b
			end
		end
		if pouring then
			-- you keep sliding while releasing: keep your release point in the shot too
			minX = math.min(minX, railX)
			maxX = math.max(maxX, railX)
			maxY = math.max(maxY, spawnY)
		end
		lead = minY
		tx = (minX + maxX) / 2
		ty = (minY + maxY) / 2
		halfW = (maxX - minX) / 2 + PAD
		halfH = (maxY - minY) / 2 + PAD
		if gold then
			tx = FallMath.lerp(tx, gold.x, 0.5)
			ty = FallMath.lerp(ty, gold.y, 0.5)
		end
		-- The cup dash: keep the racing cup and the ball in one shot.
		local ep = extraPoint
		if ep and os.clock() < extraUntil then
			local okP, p = pcall(ep)
			if okP and typeof(p) == "Vector3" then
				minX = math.min(minX, p.X)
				maxX = math.max(maxX, p.X)
				minY = math.min(minY, p.Y)
				maxY = math.max(maxY, p.Y)
				tx = (minX + maxX) / 2
				ty = (minY + maxY) / 2
				halfW = (maxX - minX) / 2 + PAD
				halfH = (maxY - minY) / 2 + PAD
			end
		end
		table.sort(ys)
		local median = ys[(#ys + 1) // 2]
		if not pouring then
			-- 70 -> 55 as the median ball nears the bins (y 40 -> 10)
			local k = math.clamp((40 - median) / 30, 0, 1)
			targetFov = FallMath.lerp(70, 55, k)
		end
	end
	-- Keep the bins in frame near the end, and never look below the floor.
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

	local rate = if now < holdUntil then 3 else 5
	focusX = FallMath.damp(focusX, tx, rate, dt)
	focusY = FallMath.damp(focusY, ty, rate, dt)
	fov = FallMath.damp(fov, targetFov, 4, dt)
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 0 then vp.X / vp.Y else 1.78
	local want = math.clamp(FallMath.fitDistance(halfW, halfH, fov, aspect), 28, 150) - dolly
	dist = FallMath.damp(dist, want, 4, dt)

	local z = Ctx.BoardZ
	local eye = Vector3.new(focusX, focusY + 3, z + dist)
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
end

function Camera.Start()
	RunService:BindToRenderStep("MBDFallCam", Enum.RenderPriority.Camera.Value - 1, step)
end

return Camera
