--!strict
--[[
	App: the M0 fork feel-test client (ui-engineer). Wires Input -> Loop (the sim + Verify) -> Avatar / CourseView /
	Fx / Cam / Hud, every frame. Main.client.luau only calls App.Start().

	App.Start(opts?): App     opts { parent: Instance? (world folder parent, default workspace), gui: Instance?
	                          (default PlayerGui), camera: Camera?, studio: boolean?, remotes: boolean? (default true),
	                          bindRender: boolean? (default true) }
	App.frame(app, dt)        one client frame (tests call it directly with recorded input via App.feed)
	App.feed(app, ax, ay, hold)   test seam: overrides the device input for the next frames (nil ax = devices again)
	App.handle(app, ev)       one sim event -> feedback (exposed for tests)
	App.jump(app, id?)        the TunePanel's obstacle jump (nil = the course start)
	app = { loop, course, avatar, fx, cam, mode, face, events (counts by kind), frames }
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")

local Plane = require(script.Parent.Plane)
local Loop = require(script.Parent.Loop)
local Input = require(script.Parent.Input)
local InputMap = require(script.Parent.InputMap)
local CamMath = require(script.Parent.CamMath)
local Cam = require(script.Parent.Cam)
local CourseView = require(script.Parent.CourseView)
local Avatar = require(script.Parent.Avatar)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local TunePanel = require(script.Parent.TunePanel)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fork = Shared:WaitForChild("Fork")
local Sim: any = require(Fork:WaitForChild("Sim"))
local Course: any = require(Fork:WaitForChild("Course"))
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local App = {}

export type App = { [string]: any }

-- what to try near each obstacle of the test course (Content.Hints keys)
App.TryFor = { cake = "Drag", table = "Hold", flat = "Hold", ledge = "Hook", glass = "Materials", chimney = "Pogo", overhang = "Fling",
	c1 = "Drag", c2 = "Hold", c3 = "Hook", c4 = "Fling", c5 = "Hook", ["1-1"] = "Materials", ["1-2"] = "Pogo", ["1-7"] = "Fling", ["2-2"] = "Pogo", ["2-4"] = "Fling" }
App.CourseName = "test" -- PREVIEW: Main.client sets "preview"

local C = Theme.Colors
local rnd = Random.new()

local function hint(key: string, device: string): string
	local h = Content.Hints[key]
	if type(h) == "table" then
		return h[device] or h.Keyboard or ""
	end
	return if type(h) == "string" then h else ""
end

local function controlsText(device: string): string
	local parts = { hint("Aim", device), hint("Hold", device) }
	if device == "Keyboard" then
		local free = Content.Controls.FreeCursor
		table.insert(parts, if type(free) == "string" then free else "M: " .. Content.Controls.Menu)
	end
	return table.concat(parts, "   ·   ")
end

---------------------------------------------------------------- lighting and the default avatar
local function applyLighting()
	local P = Theme.Lighting.Base
	pcall(function()
		for k, v in P.Lighting do
			(Lighting :: any)[k] = v
		end
		local function child(cls: string, props: { [string]: any })
			local inst = Lighting:FindFirstChildOfClass(cls :: any) or Instance.new(cls :: any)
			for k, v in props do
				(inst :: any)[k] = v
			end
			inst.Parent = Lighting
		end
		child("Atmosphere", P.Atmosphere)
		child("ColorCorrectionEffect", P.ColorCorrection)
		child("BloomEffect", P.Bloom)
	end)
end

local function hideCharacter(char: Model?)
	if not char then
		return
	end
	local function hide(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 1
		end
	end
	for _, d in char:GetDescendants() do
		hide(d)
	end
	char.DescendantAdded:Connect(hide)
end

---------------------------------------------------------------- feedback
local function surfaceColor(app: App, poly: number?): Color3
	local p = poly and app.course.polys[poly]
	if p then
		local S = Theme.Surfaces[p.class or "grip"]
		local lip = S and S.Lip
		if typeof(lip) == "Color3" then
			return lip
		end
	end
	return C.GripHoney
end

local function mouth(app: App): (number, number)
	local sim = app.loop.sim
	local rs = app.rs
	local mx, my = sim.t.MouthX or 1, sim.t.MouthY or 0.5
	return rs.chairX + mx * rs.chairCos - my * rs.chairSin, rs.chairY + mx * rs.chairSin + my * rs.chairCos
end

local function faceFor(app: App, name: string, time: number)
	app.faceOverride, app.faceUntil = name, app.t + time
end

function App.handle(app: App, ev: any)
	local kind = ev.kind
	app.events[kind] = (app.events[kind] or 0) + 1
	local fx = app.fx
	local sim = app.loop.sim
	if kind == "Plant" then
		Avatar.flash(app.avatar)
		Fx.burst(fx, ev.x, ev.y, surfaceColor(app, ev.poly), 6, 9, 0.28, { up = 4 })
		app.wobble = 0.07 -- the tines bite: a quick bend and spring back
		app.wobbleT = 0
	elseif kind == "Unplant" then
		if ev.reason ~= "release" then
			-- the rip: a puff of chips where the tines tore out, and the fork springs
			local col = if ev.reason == "rot" then C.RotGrey else surfaceColor(app, sim.digPoly ~= 0 and sim.digPoly or nil)
			Fx.burst(fx, ev.x, ev.y, col, 10, 11, 0.34, { up = 5, life = 0.7 })
			Fx.burst(fx, ev.x, ev.y, C.White, 4, 6, 0.22, { up = 3, life = 0.4 })
			app.wobble = 0.14
			app.wobbleT = 0
			faceFor(app, "Slipping", 0.6)
		end
	elseif kind == "Slip" then
		if app.t - (app.lastSlip or -1) > 0.08 then
			app.lastSlip = app.t
			local vx, vy = sim.tvx or 0, sim.tvy or 0
			local l = math.sqrt(vx * vx + vy * vy)
			local dx, dy = if l > 0.5 then vx / l else 1, if l > 0.5 then vy / l else 0
			Fx.streak(fx, ev.x - dx * 1.4, ev.y - dy * 1.4, ev.x, ev.y, C.White, 0.5)
			Fx.burst(fx, ev.x, ev.y, C.SlipIce, 4, 6, 0.18, { up = 2, life = 0.35 })
			faceFor(app, "Slipping", 0.5)
			app.tryOverride, app.tryUntil = "Materials", app.t + 3
		end
	elseif kind == "Creak" then
		app.creakT = 0.45
		app.creakAmp = 0.05 + math.max(0, (ev.load or 0.7) - 0.7) * 0.4
		app.tryOverride, app.tryUntil = "Creak", app.t + 3
	elseif kind == "Crumble" then
		Fx.burst(fx, ev.x, ev.y, C.RotGrey, 6, 4, 0.3, { up = 1, gravity = 10, life = 1 })
		app.creakT, app.creakAmp = 0.6, 0.08
	elseif kind == "Land" then
		local t = sim.t
		local k = math.clamp(((ev.speed or 0) - t.LandMinSpeed) / math.max(t.ChairSpeedCap - t.LandMinSpeed, 1), 0, 1)
		local dust = Theme.Zones[1].Wall:Lerp(Theme.Zones[1].Shadow, 0.35)
		Fx.ring(fx, ev.x, ev.y, dust, 1.5 + 5 * k, 0.45 + 0.3 * k)
		Fx.burst(fx, ev.x, ev.y, dust, 3 + math.floor(12 * k), 5 + 10 * k, 0.3 + 0.2 * k, { up = 3 + 6 * k, life = 0.6 })
		app.dip = -(0.12 + 0.55 * k)
		local fall = (app.apexY or app.rs.chairY) - app.rs.chairY
		if fall >= Theme.Camera.LandShake.MinFall then
			Cam.shake(app.cam, Theme.Camera.LandShake.Amplitude, Theme.Camera.LandShake.Time)
		end
		if fall >= Theme.Spud.Squash.MinFall then
			faceFor(app, "Landing", Theme.Spud.PoutTime)
			Fx.text(fx, app.rs.chairX, app.rs.chairY + 3.5, string.format(Content.Hud.Lost, math.floor(fall + 0.5)), C.NoteCream, Theme.UI.TextSizes.Body)
		end
		app.apexY = app.rs.chairY
	elseif kind == "CakeEaten" then
		local i = ev.cake
		local m = Avatar.cakeModel(app.avatar, i)
		local mx, my = mouth(app)
		if m then
			m:SetAttribute("Animating", true)
			table.insert(app.anims, { model = m, from = m:GetPivot(), tx = mx, ty = my, t = 0, dur = 0.25 })
		end
		faceFor(app, "Eating", 1.1)
		Fx.burst(fx, mx, my, Theme.Cake.Frosting, 12, 9, 0.24, { up = 5, life = 0.7 })
		Fx.burst(fx, mx, my, Theme.Cake.Sponge, 6, 7, 0.2, { up = 4, life = 0.6 })
		Fx.text(fx, mx, my + 2.5, Content.Prologue.Eat, Theme.Cake.Frosting, Theme.UI.TextSizes.Title)
		Hud.flash(Theme.Cake.Frosting, 0.82, 0.35)
		app.dip = -0.2
	elseif kind == "CakeDropped" then
		local c = app.rs.cakes[ev.cake]
		if c then
			Fx.splat(fx, c.x, c.y - 0.45, Theme.Cake.Frosting, 2.4)
			Fx.burst(fx, c.x, c.y, Theme.Cake.Frosting, 10, 8, 0.26, { up = 4 })
		end
	elseif kind == "CakeRespawn" then
		local c = app.rs.cakes[ev.cake]
		if c then
			Fx.burst(fx, c.x, c.y + 0.5, C.White, 6, 5, 0.18, { up = 3, life = 0.5 })
			Fx.text(fx, c.x, c.y + 2, Content.Prologue.CakeBack, C.NoteCream, Theme.UI.TextSizes.Small)
		end
	end
end

---------------------------------------------------------------- the frame
local function nearestObstacle(app: App, x: number, y: number): string?
	local best, bd = nil, math.huge
	for _, o in app.course.obstacles or {} do
		local d = (o.chair.x - x) ^ 2 + (o.chair.y - y) ^ 2
		if d < bd then
			best, bd = o.id, d
		end
	end
	return best
end

local function chooseFace(app: App): string
	if app.faceOverride and app.t < app.faceUntil then
		return app.faceOverride
	end
	if app.fallTime >= Theme.Spud.FallingDeadpanAfter then
		return "Deadpan"
	elseif app.fallTime >= 0.4 then
		return "Falling"
	end
	local rs = app.rs
	if rs.dug and (rs.load or 0) > 0.4 then
		return "Straining"
	end
	for _, c in rs.cakes do
		if c.state == 0 and (c.x - rs.chairX) ^ 2 + (c.y - rs.chairY) ^ 2 < Theme.Spud.CakeSeeRange ^ 2 then
			return "Cake"
		end
	end
	if app.idle > 3 then
		return "Bored"
	end
	return "Determined"
end

local function marker(app: App)
	local folder = app.world
	local m = Instance.new("Model")
	m.Name = "AimMarker"
	local function disc(name: string, d: number, color: Color3, z: number, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Size = Vector3.new(0.06, d, d)
		p.Color = color
		p.Transparency = transparency
		p:SetAttribute("Z", z)
		p.Parent = m
		return p
	end
	app.markerRing = disc("Ring", 1.1, C.Ink, -3.3, 0.15)
	app.markerDot = disc("Dot", 0.8, C.White, -3.36, 0.1)
	m.Parent = folder
	app.marker = m
end

local function placeMarker(app: App, x: number, y: number, dug: boolean, held: boolean)
	local s = if held then 0.85 else 1
	for _, p in { app.markerRing, app.markerDot } do
		local part = p :: Part
		local z = part:GetAttribute("Z") :: number
		part.CFrame = CFrame.new(Plane.point(x, y, z)) * CFrame.Angles(0, math.pi / 2, 0)
		local base = if part.Name == "Ring" then 1.1 else 0.8
		part.Size = Vector3.new(0.06, base * s, base * s)
	end
	app.markerDot.Color = if dug then C.GripHoney else C.White
end

function App.feed(app: App, ax: number?, ay: number?, hold: boolean?)
	if ax == nil then
		app.fed = nil
	else
		app.fed = { ax, ay or 0, hold == true }
	end
end

function App.frame(app: App, dt: number)
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	dt = math.min(dt, 0.25)
	app.t += dt
	app.frames += 1
	local L = app.loop
	-- input
	Input.uiOpen = Hud.settingsOpen() or TunePanel.isOpen()
	local ax, ay = Input.update()
	local hold = Input.hold() or Input.pressed
	if app.fed then
		ax, ay, hold = app.fed[1], app.fed[2], app.fed[3]
	end
	app.aimX, app.aimY = ax, ay
	if math.abs(ax - (app.lastAimX or ax)) + math.abs(ay - (app.lastAimY or ay)) > 0.01 or hold then
		app.idle = 0
	else
		app.idle += dt
	end
	app.lastAimX, app.lastAimY = ax, ay
	-- simulate
	Loop.setInput(L, ax, ay, hold)
	local b0 = L.blocks
	Loop.advance(L, dt)
	if L.blocks > b0 then
		Input.pressed = false
	end
	if app.segRemote then
		local remote = app.segRemote :: RemoteEvent
		Loop.drain(L, os.clock(), function(sb, xs, ys, hs, cp)
			remote:FireServer(sb, xs, ys, hs, cp)
		end)
	end
	local sim = L.sim
	local rs = Sim.render(sim)
	app.rs = rs
	for _, ev in Sim.takeEvents(sim) do
		local ok, err = pcall(App.handle, app, ev)
		if not ok then
			warn("[App] feedback " .. tostring(ev.kind) .. ": " .. tostring(err))
		end
	end
	-- air time, the fall apex, the camera state
	local touching = sim.chairTouch == 1
	if touching or rs.dug then
		-- a fall is measured from the last touch or dig
		app.airTime = 0
		app.apexY = rs.chairY
	else
		app.airTime += dt
		app.apexY = math.max(app.apexY or rs.chairY, rs.chairY)
	end
	local falling = app.airTime > 0.25 and (sim.cvy or 0) < -6
	app.fallTime = if falling then app.fallTime + dt else 0
	local mode = "rest"
	if falling then
		mode = "fall"
	elseif rs.dug and not touching then
		mode = "hang"
		app.hangHold = 0.5
	elseif app.hangHold > 0 then
		app.hangHold -= dt
		mode = "hang"
	end
	app.mode = mode
	-- visual-only offsets on the rig: creak shake, landing dip, tine sink and bend
	local shake = Vector3.zero
	local creakAt = sim.t.DigCreakAt or 0.7
	local amp = 0
	if app.creakT > 0 then
		app.creakT -= dt
		amp = app.creakAmp
	end
	if rs.dug and (rs.load or 0) >= creakAt then
		amp = math.max(amp, 0.03 + ((rs.load or 0) - creakAt) * 0.25)
	end
	if amp > 0 then
		shake = Vector3.new(rnd:NextNumber(-amp, amp), rnd:NextNumber(-amp, amp), 0)
	end
	app.dip += (0 - app.dip) * (1 - math.exp(-dt / 0.06))
	local sinkGoal = if rs.dug then 0.3 else 0
	app.sink += (sinkGoal - app.sink) * (1 - math.exp(-dt / 0.05))
	local wob = 0
	if app.wobble > 0 then
		app.wobbleT += dt
		wob = app.wobble * math.exp(-app.wobbleT / 0.08) * math.sin(app.wobbleT * 55)
		if app.wobbleT > 0.4 then
			app.wobble = 0
		end
	end
	Avatar.update(app.avatar, rs, { shake = shake, dip = app.dip, sink = app.sink, wobble = wob })
	-- face and eyes
	local face = chooseFace(app)
	if face ~= app.face then
		app.face = face
		Avatar.face(app.avatar, face)
	end
	local tdx, tdy = rs.tipX - rs.chairX, rs.tipY - rs.chairY
	if app.t - (app.lastLook or 0) > 0.1 then
		app.lastLook = app.t
		Avatar.look(app.avatar, Vector3.new(-tdx, tdy, -3))
	end
	-- cake eat animations: into the mouth, shrinking
	for i = #app.anims, 1, -1 do
		local a = app.anims[i]
		a.t += dt
		local k = math.clamp(a.t / a.dur, 0, 1)
		local m: Model = a.model
		if m.Parent then
			local target = CFrame.new(Plane.point(a.tx, a.ty, -1))
			m:PivotTo(a.from:Lerp(target, k * k))
			if k >= 1 then
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 1
					end
				end
				m:SetAttribute("Animating", nil)
				table.remove(app.anims, i)
			end
		else
			table.remove(app.anims, i)
		end
	end
	-- the aim marker: where the player is pointing (the clamped aim offset from the pivot)
	local cax, cay = InputMap.clamp(ax, ay, sim.t.ReachMax)
	placeMarker(app, rs.chairX + cax, rs.chairY + cay, rs.dug, hold)
	-- camera
	if app.camera ~= false then
		Cam.update(app.cam, dt, mode, rs.chairX, rs.chairY, rs.tipX, rs.tipY, app.camera)
	end
	Fx.update(app.fx, dt)
	-- the HUD: what to try, the controls, verification
	local key = if app.tryOverride and app.t < app.tryUntil then app.tryOverride else nil
	if not key then
		local ob = nearestObstacle(app, rs.chairX, rs.chairY)
		key = (ob and App.TryFor[ob]) or "Hold"
	end
	local device = Input.device
	Hud.setTry(hint(key :: string, device))
	if device ~= app.device then
		app.device = device
		Hud.setControls(controlsText(device))
		Hud.setHoldVisible(device == "Touch")
	end
	Hud.setHoldPressed(device == "Touch" and Input.hold())
	local status = Loop.status(L)
	if status ~= app.status then
		app.status = status
		Hud.setStatus(if status == "verified" then nil else Content.Hud.Unverified)
	end
end

function App.jump(app: App, id: string?)
	local base = Course.get(App.CourseName)
	local course, mode = base, nil
	if id then
		local c, o = Course.start(base, id)
		course, mode = c, o.mode
	end
	Loop.restart(app.loop, course, { mode = mode })
	app.course = course
	Input.setAim(course.aim.x, course.aim.y)
	app.apexY = course.chair.y
	app.cam.st = CamMath.new(app.cam.cfg, course.chair.x, course.chair.y)
end

local function connectRemotes(app: App)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		if not remotes then
			warn("[App] no Remotes folder: this run stays local (unverified)")
			app.loop.canVerify = false
			return
		end
		local seg = remotes:WaitForChild("ForkSegment", 15)
		local state = remotes:WaitForChild("ForkState", 15)
		if seg and seg:IsA("RemoteEvent") then
			app.segRemote = seg
		else
			app.loop.canVerify = false
		end
		if state and state:IsA("RemoteEvent") then
			state.OnClientEvent:Connect(function(v)
				local ok, err = pcall(Loop.verdict, app.loop, v)
				if not ok then
					warn("[App] verdict: " .. tostring(err))
				end
			end)
		end
	end)
end

function App.Start(opts: { parent: Instance?, gui: Instance?, camera: Camera?, studio: boolean?, remotes: boolean?, bindRender: boolean? }?): App
	local o = opts or {}
	local lp = Players.LocalPlayer
	local studio = if o.studio ~= nil then o.studio else RunService:IsStudio()
	local gui: Instance? = o.gui or (lp and lp:WaitForChild("PlayerGui", 10))
	pcall(function()
		if not RunService:IsClient() then
			return
		end
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	if lp then
		hideCharacter(lp.Character)
		lp.CharacterAdded:Connect(hideCharacter)
	end
	applyLighting()
	-- music and ambience through Lib.Sfx: silent until the audio-composer's AudioIds module exists
	pcall(function()
		local ids = Shared:FindFirstChild("AudioIds")
		if ids and ids:IsA("ModuleScript") then
			local Sfx: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Sfx") :: any)
			Sfx.Init(require(ids) :: any)
			Sfx.PlayMusic("Main", { volume = 0.35, fade = 2 })
		end
	end)
	local course = Course.get(App.CourseName)
	local parent = o.parent or workspace
	local old = parent:FindFirstChild("SpudView")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "SpudView"
	world.Parent = parent
	local loop = Loop.new(course)
	local cfg = CamMath.config(Theme, loop.sim.t)
	local app: App = {
		loop = loop,
		course = course,
		world = world,
		t = 0,
		frames = 0,
		idle = 0,
		airTime = 0,
		fallTime = 0,
		hangHold = 0,
		apexY = course.chair.y,
		creakT = 0,
		creakAmp = 0,
		dip = 0,
		sink = 0,
		wobble = 0,
		wobbleT = 0,
		anims = {},
		events = {},
		mode = "rest",
		face = nil,
		device = nil,
		status = nil,
		camera = o.camera,
		cam = Cam.new(cfg, course.chair.x, course.chair.y),
	}
	CourseView.build(course, world)
	app.avatar = Avatar.new(world)
	app.fx = Fx.new(world)
	marker(app)
	Input.Start({
		reach = function()
			local t = app.loop.sim.t
			return t.ReachMin, t.ReachMax
		end,
	})
	Input.setAim(course.aim.x, course.aim.y)
	app.rs = Sim.render(loop.sim)
	if gui then
		local screen = Hud.Start({
			parent = gui,
			input = Input,
			studio = studio,
			onTune = function()
				TunePanel.toggle()
			end,
		})
		local ids = {}
		for _, ob in course.obstacles or {} do
			table.insert(ids, ob.id)
		end
		TunePanel.Start({
			parent = screen,
			studio = studio,
			obstacles = ids,
			onPatch = function(patch)
				Loop.tune(app.loop, patch)
			end,
			onJump = function(id)
				App.jump(app, id)
			end,
		})
	end
	if o.remotes ~= false then
		connectRemotes(app)
	end
	if o.bindRender ~= false then
		RunService:BindToRenderStep("SpudFork", Enum.RenderPriority.Camera.Value + 1, function(dt)
			local ok, err = pcall(App.frame, app, dt)
			if not ok then
				app.errors = (app.errors or 0) + 1
				if app.errors <= 3 then
					warn("[App] frame: " .. tostring(err))
				end
			end
		end)
	end
	return app
end

return App
