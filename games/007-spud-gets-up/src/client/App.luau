--!strict
--[[
	App: the game client (ui-engineer; design/contract.md 3-6). Wires Input -> Loop (the sim, synced to the server's
	authority) -> Avatar / Zones / Fx / Cam and the story screens (Flow: intro, hints, roots out, WIGGLE; Turn; Summit;
	Notes; HeightHud; Settings). Main.client.luau only calls App.Start().

	Boot: phase Loading -> the loading fixture digest (Sim.fixtureDigest) -> GameSync (retried while the server says
	loading) -> App.begin(sync): the sim built with House.course(gen) + House.simOpts(sync) (the server builds the same),
	the server's checkpoint adopted bit for bit, settings and seen hints applied, the "Back" toast. With no GameSync
	(no server package, or no answer in time) the client plays locally ("stub": nothing verified, all else works).
	GameEvents (contract 4 "Final shapes"): Phase, Restart (snap: Loop.resync(.., true); a new generation's sim first),
	Zone, NewBest, StartLine, Summit, Casual, Cake. The turn and the summit are sim rules (our own sim's Freeze / Thaw).

	App.Start(opts?): App     opts { parent, gui, camera, studio, bindRender (true), net (true; false = no remotes),
	                          boot (true), syncTimeout (20) }
	App.begin(app, sync?)     start play from a GameSync answer (nil = local)
	App.newGen(app, gen, cp?, epoch?)   a new generation (Restart after Planting, or the local stub)
	App.frame(app, dt)        one client frame
	App.feed(app, ax?, ay?, hold?)   test seam: recorded input instead of the devices (nil ax = devices again)
	App.handle(app, ev)       one sim event -> feedback
	App.event(app, kind, data)   one GameEvent (tests drive stubs through Net.emit, the same path)
	App.jump(app, id?)        the TunePanel's obstacle jump (nil = the house start)
	app fields: loop, course, house, gen, phase, serverPhase, height, best, eaten, avatar, fx, cam, settings,
	            hintsSeen, events (counts by kind), frames, pulse(), faceFor(name, s), newGen(gen, cp?, epoch?), started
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
local Avatar = require(script.Parent.Avatar)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local TunePanel = require(script.Parent.TunePanel)
local Net = require(script.Parent.Net)
local Sound = require(script.Parent.Sound)
local FlowMath = require(script.Parent.FlowMath)
local Flow = require(script.Parent.Flow)
local Turn = require(script.Parent.Turn)
local Summit = require(script.Parent.Summit)
local Notes = require(script.Parent.Notes)
local HeightHud = require(script.Parent.HeightHud)
local Settings = require(script.Parent.Settings)
local Zones = require(script.Parent.Zones)
local Pad = require(script.Parent.Pad)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fork = Shared:WaitForChild("Fork")
local Sim: any = require(Fork:WaitForChild("Sim"))
local Course: any = require(Fork:WaitForChild("Course"))
local House: any = require(Fork:WaitForChild("House"))
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local App = {}

export type App = { [string]: any }

local C = Theme.Colors
local rnd = Random.new()

local function controlsText(device: string): string
	local function h(key: string): string
		local v = Content.Hints[key]
		return if type(v) == "table" then (v[device] or v.Keyboard) else tostring(v)
	end
	local parts = { h("Aim"), h("Hold") }
	if device == "Keyboard" then
		table.insert(parts, Content.Controls.FreeCursor or ("M: " .. Content.Controls.Menu))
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

function App.handle(app: App, ev: any)
	local kind = ev.kind
	app.events[kind] = (app.events[kind] or 0) + 1
	local fx = app.fx
	local sim = app.loop.sim
	if kind == "Plant" then
		Avatar.flash(app.avatar)
		Sound.play("Thunk")
		Fx.burst(fx, ev.x, ev.y, surfaceColor(app, ev.poly), 6, 9, 0.28, { up = 4 })
		app.wobble = 0.07 -- the tines bite: a quick bend and spring back
		app.wobbleT = 0
	elseif kind == "Unplant" then
		if ev.reason ~= "release" then
			Sound.play("Rip")
			local col = if ev.reason == "rot" then C.RotGrey else surfaceColor(app, sim.digPoly ~= 0 and sim.digPoly or nil)
			Fx.burst(fx, ev.x, ev.y, col, 10, 11, 0.34, { up = 5, life = 0.7 })
			Fx.burst(fx, ev.x, ev.y, C.White, 4, 6, 0.22, { up = 3, life = 0.4 })
			app.wobble = 0.14
			app.wobbleT = 0
			app.faceFor("Slipping", 0.6)
		end
	elseif kind == "Slip" then
		if app.t - (app.lastSlip or -1) > 0.08 then
			app.lastSlip = app.t
			Sound.play("Squeak", 0.4)
			local vx, vy = sim.tvx or 0, sim.tvy or 0
			local l = math.sqrt(vx * vx + vy * vy)
			local dx, dy = if l > 0.5 then vx / l else 1, if l > 0.5 then vy / l else 0
			Fx.streak(fx, ev.x - dx * 1.4, ev.y - dy * 1.4, ev.x, ev.y, C.White, 0.5)
			Fx.burst(fx, ev.x, ev.y, C.SlipIce, 4, 6, 0.18, { up = 2, life = 0.35 })
			app.faceFor("Slipping", 0.5)
			Flow.eventHint(app, "Materials")
		end
	elseif kind == "Creak" then
		Sound.play("Creak")
		app.creakT = 0.45
		app.creakAmp = 0.05 + math.max(0, (ev.load or 0.7) - 0.7) * 0.4
		Flow.eventHint(app, "Creak")
	elseif kind == "Crumble" then
		Fx.burst(fx, ev.x, ev.y, C.RotGrey, 6, 4, 0.3, { up = 1, gravity = 10, life = 1 })
		app.creakT, app.creakAmp = 0.6, 0.08
	elseif kind == "Land" then
		local t = sim.t
		local k = math.clamp(((ev.speed or 0) - t.LandMinSpeed) / math.max(t.ChairSpeedCap - t.LandMinSpeed, 1), 0, 1)
		local z = Theme.Zones[math.max(1, Zones.camZone)] or Theme.Zones[1]
		local dust = z.Wall:Lerp(z.Shadow, 0.35)
		Fx.ring(fx, ev.x, ev.y, dust, 1.5 + 5 * k, 0.45 + 0.3 * k)
		Fx.burst(fx, ev.x, ev.y, dust, 3 + math.floor(12 * k), 5 + 10 * k, 0.3 + 0.2 * k, { up = 3 + 6 * k, life = 0.6 })
		app.dip = -(0.12 + 0.55 * k)
		local fall = (app.apexY or app.rs.chairY) - app.rs.chairY
		Sound.play(if fall >= Theme.Camera.LandShake.MinFall then "LandBig" else "Land", 0.3 + 0.5 * k)
		if fall >= Theme.Camera.LandShake.MinFall then
			Cam.shake(app.cam, Theme.Camera.LandShake.Amplitude, Theme.Camera.LandShake.Time)
		end
		if fall >= Theme.Spud.Squash.MinFall then
			app.faceFor("Landing", Theme.Spud.PoutTime)
			Fx.text(fx, app.rs.chairX, app.rs.chairY + 3.5, string.format(Content.Hud.Lost, math.floor(fall + 0.5)), C.NoteCream, Theme.UI.TextSizes.Body)
		end
		app.apexY = app.rs.chairY
	elseif kind == "CakeEaten" then
		local m = Avatar.cakeModel(app.avatar, ev.cake)
		local mx, my = mouth(app)
		if m then
			m:SetAttribute("Animating", true)
			table.insert(app.anims, { model = m, from = m:GetPivot(), tx = mx, ty = my, t = 0, dur = 0.25 })
		end
		app.lastEatT = app.t
		Sound.play("Chomp")
		app.faceFor("Eating", 1.1)
		Fx.burst(fx, mx, my, Theme.Cake.Frosting, 12, 9, 0.24, { up = 5, life = 0.7 })
		Fx.burst(fx, mx, my, Theme.Cake.Sponge, 6, 7, 0.2, { up = 4, life = 0.6 })
		Fx.text(fx, mx, my + 2.5, Content.Prologue.Eat, Theme.Cake.Frosting, Theme.UI.TextSizes.Title)
		Hud.flash(Theme.Cake.Frosting, 0.82, 0.35)
		app.dip = -0.2
	elseif kind == "CakeDropped" then
		local c = app.rs.cakes[ev.cake]
		if c then
			Sound.play("Splat")
			Fx.splat(fx, c.x, c.y - 0.45, Theme.Cake.Frosting, 2.4)
			Fx.burst(fx, c.x, c.y, Theme.Cake.Frosting, 10, 8, 0.26, { up = 4 })
		end
	elseif kind == "CakeRespawn" then
		local c = app.rs.cakes[ev.cake]
		if c then
			Sound.play("Plop")
			Fx.burst(fx, c.x, c.y + 0.5, C.White, 6, 5, 0.18, { up = 3, life = 0.5 })
			Fx.text(fx, c.x, c.y + 2, Content.Prologue.CakeBack, C.NoteCream, Theme.UI.TextSizes.Small)
		end
	elseif kind == "RootsOut" then
		Flow.rootsOut(app)
	elseif kind == "Freeze" then
		if ev.why == "turn" then
			Turn.begin(app)
		elseif ev.why == "summit" then
			Summit.begin(app)
		end
	elseif kind == "Thaw" then
		if ev.why == "turn" then
			local t = (sim.stepN - (sim.frozenAt or sim.stepN)) * sim.t.Step
			Turn.finish(app, t < (sim.t.TurnLength or 11) - 0.05)
			app.turnSeen = true
		elseif ev.why == "summit" then
			Summit.thawed(app)
		end
	end
end

---------------------------------------------------------------- the frame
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
	m.Parent = app.world
	app.marker = m
end

local function placeMarker(app: App, x: number, y: number, dug: boolean, held: boolean, visible: boolean)
	local s = if held then 0.85 else 1
	for _, p in { app.markerRing, app.markerDot } do
		local part = p :: Part
		local z = part:GetAttribute("Z") :: number
		part.CFrame = CFrame.new(Plane.point(x, y, z)) * CFrame.Angles(0, math.pi / 2, 0)
		local base = if part.Name == "Ring" then 1.1 else 0.8
		part.Size = Vector3.new(0.06, base * s, base * s)
		part.LocalTransparencyModifier = if visible then 0 else 1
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

local function countCakes(rs: any): (number, number)
	local live, eaten = 0, 0
	for _, c in rs.cakes do
		if c.state == 1 then
			eaten += 1
		else
			live += 1
		end
	end
	return live, eaten
end

function App.frame(app: App, dt: number)
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	dt = math.min(dt, 0.25)
	app.t += dt
	app.frames += 1
	local L = app.loop
	-- input (held still during the intro card, the rejoin settle and open menus; a one-block pulse for SKIP / STAY)
	Input.uiOpen = Settings.isOpen() or TunePanel.isOpen()
	local ax, ay = Input.update()
	local hold = Input.hold() or Input.pressed
	if app.fed then
		ax, ay, hold = app.fed[1], app.fed[2], app.fed[3]
	end
	local locked = app.inputLock or app.t < (app.settleUntil or 0) or Input.uiOpen
	if locked then
		ax, ay, hold = app.heldX or ax, app.heldY or ay, false
		Input.setAim(ax, ay)
	else
		app.heldX, app.heldY = ax, ay
	end
	if app.pulseLeft > 0 then
		hold = true
	end
	app.aimX, app.aimY = ax, ay
	if math.abs(ax - (app.lastAimX or ax)) + math.abs(ay - (app.lastAimY or ay)) > 0.01 or hold then
		app.idle = 0
	else
		app.idle += dt
	end
	app.lastAimX, app.lastAimY = ax, ay
	-- simulate (never while loading or planting: the server refuses segments then)
	if app.started and app.phase ~= "Loading" and app.phase ~= "Planting" then
		Loop.setInput(L, ax, ay, hold)
		local b0 = L.blocks
		Loop.advance(L, dt)
		if L.blocks > b0 then
			Input.pressed = false
			app.pulseLeft = 0
		end
		Loop.drain(L, os.clock(), Net.segment)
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
	-- phase, cakes, height
	local live, eaten = countCakes(rs)
	app.eaten = eaten
	if app.started then
		app.phase = if Summit.state == "planting" then "Planting" else FlowMath.phase(app.serverPhase, sim.frozen or 0, live)
	end
	app.height = FlowMath.height(rs.chairY, sim.t.RestHeight)
	if (app.phase == "Climb" or app.phase == "Summit") and app.height > app.best then
		app.best = app.height
		if Net.stub and app.height >= (app.lastBestToast or 0) + 25 then
			app.lastBestToast = app.height
			HeightHud.newBest(app, app.height)
		end
	end
	if Net.stub and app.phase == "Climb" then
		local z = Course.zoneAt(rs.chairY)
		if z >= 1 and not app.zonesSeen[z] then
			app.zonesSeen[z] = true
			HeightHud.zone(app, z)
		end
	end
	-- air time, the fall apex, the camera state
	local touching = sim.chairTouch == 1
	if touching or rs.dug then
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
	-- visual-only offsets on the rig: creak shake, landing dip, tine sink and bend, the turn's lift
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
	app.liftNow += ((app.lift or 0) - app.liftNow) * (1 - math.exp(-dt / 0.25))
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
	Avatar.update(app.avatar, rs, { shake = shake, dip = app.dip + app.liftNow, sink = app.sink, wobble = wob })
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
	for i = #app.anims, 1, -1 do
		local a = app.anims[i]
		a.t += dt
		local k = math.clamp(a.t / a.dur, 0, 1)
		local m: Model = a.model
		if m.Parent then
			m:PivotTo(a.from:Lerp(CFrame.new(Plane.point(a.tx, a.ty, -1)), k * k))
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
	local cax, cay = InputMap.clamp(ax, ay, sim.t.ReachMax)
	placeMarker(app, rs.chairX + cax, rs.chairY + cay, rs.dug, hold, not locked and app.phase ~= "Turn")
	if app.camera ~= false then
		Cam.update(app.cam, dt, mode, rs.chairX, rs.chairY, rs.tipX, rs.tipY, app.camera)
	end
	Zones.update(app)
	Fx.update(app.fx, dt)
	if app.gui then
		for _, m in { Flow, Turn, Summit, Notes, HeightHud } :: { any } do
			local ok, err = pcall(m.update, app, dt)
			if not ok then
				app.errors = (app.errors or 0) + 1
				if app.errors <= 5 then
					warn("[App] update: " .. tostring(err))
				end
			end
		end
	end
	-- the always-on chips
	local device = Input.device
	if device ~= app.device then
		app.device = device
		Hud.setControls(controlsText(device))
	end
	Hud.setHoldVisible(device == "Touch" and app.phase ~= "Turn")
	Hud.setHoldPressed(device == "Touch" and Input.hold())
	local status = if not app.started then "verified" else Loop.status(L)
	if status ~= app.status then
		app.status = status
		local text: string? = nil
		if status == "unverified" and not Net.stub then
			text = Content.Hud.Unverified
		elseif status == "casual" then
			text = Content.System.Casual or Content.Hud.Unverified
		end
		Hud.setStatus(text)
	end
end

---------------------------------------------------------------- starting play
local function toSet(v: any): { [string]: boolean }
	local out = {}
	if type(v) == "table" then
		for k, x in v do
			if type(k) == "number" and type(x) == "string" then
				out[x] = true
			elseif type(k) == "string" and x then
				out[k] = true
			end
		end
	end
	return out
end

local function newLoop(app: App, gen: number, st: any, cp: any?, epoch: any?): any
	local course = House.course(gen)
	app.course = course
	local L = Loop.new(course, House.simOpts(st or {}))
	local adopted = cp ~= nil and Loop.adopt(L, cp, epoch)
	L.canVerify = adopted and Net.has("ForkSegment")
	app.loop = L
	return L
end

local function resetView(app: App)
	local sim = app.loop.sim
	app.cam.st = CamMath.new(app.cam.cfg, sim.cx, sim.cy)
	Cam.setOverride(app.cam, nil)
	Input.setAim(sim.dx, sim.dy)
	app.heldX, app.heldY = sim.dx, sim.dy
	app.apexY = sim.cy
	app.zonesSeen = {}
	Notes.rebuild(app)
end

function App.begin(app: App, sync: any?)
	local gen = if sync and type(sync.gen) == "number" then sync.gen else 0
	app.gen = gen
	local L = newLoop(app, gen, sync, sync and sync.cp, sync and sync.epoch)
	if sync and sync.casual then
		L.casual = true
	end
	app.serverPhase = if sync and type(sync.phase) == "string" then sync.phase else nil
	app.best = if sync and type(sync.bestHeight) == "number" then math.floor(sync.bestHeight) else 0
	Settings.fromServer(app, sync and sync.settings)
	Settings.apply(app)
	app.hintsSeen = toSet(sync and sync.hintsSeen)
	app.turnSeen = L.sim.turnSeen == 1
	resetView(app)
	app.started = true
	local rs = Sim.render(L.sim)
	app.rs = rs
	local live, eaten = countCakes(rs)
	app.phase = FlowMath.phase(app.serverPhase, L.sim.frozen or 0, live)
	-- a rejoin inside a frozen sim (no Freeze event comes): play the scene from the sim's own clock
	if (L.sim.frozen or 0) == 1 then
		Turn.begin(app)
	elseif (L.sim.frozen or 0) == 2 then
		Summit.begin(app)
	end
	if app.phase == "Turn" or app.phase == "Summit" then
		app.introDone = true
	elseif app.phase == "Prologue" and eaten == 0 and gen == 0 and L.sim.pinned == 1 then
		Flow.intro(app)
	elseif app.phase == "Prologue" then
		app.introDone = true
		Sound.music("Prologue", { fade = 2 })
	else
		app.introDone = true
		Sound.music("Climb", { fade = 2 })
	end
	if sync and type(sync.back) == "number" then
		app.settleUntil = app.t + 1
		Hud.toast(string.format(Content.Intro.WelcomeBack, math.floor(sync.back)), 3)
	end
end

function App.newGen(app: App, gen: number, cp: any?, epoch: any?)
	app.gen = gen
	newLoop(app, gen, { free = false, cakesEaten = {}, turnSeen = app.turnSeen, turnDone = false }, cp, epoch)
	app.serverPhase = if Net.stub then nil else "Prologue"
	resetView(app)
	Summit.reset(app)
	app.introDone = true
	Sound.music("Prologue", { fade = 2 })
end

function App.event(app: App, kind: string, d: any)
	if kind == "Phase" then
		if type(d.phase) == "string" then
			app.serverPhase = d.phase
			if d.phase == "Planting" then
				Summit.planting(app)
			end
		end
	elseif kind == "Zone" then
		if type(d.n) == "number" and d.first ~= false then
			HeightHud.zone(app, d.n)
		end
	elseif kind == "NewBest" then
		if type(d.m) == "number" then
			app.best = math.max(app.best, math.floor(d.m))
			HeightHud.newBest(app, math.floor(d.m))
		end
	elseif kind == "Summit" then
		Summit.time(app, d)
	elseif kind == "Restart" then
		if type(d.cp) ~= "table" then
			return
		end
		local gen = if type(d.gen) == "number" then d.gen else app.gen
		if gen ~= app.gen or #d.cp ~= Sim.checkpointSize(app.loop.sim) then
			-- a new generation: build its sim first (a different cake count), then take the server's state
			App.newGen(app, gen, d.cp, d.epoch)
		else
			local L = app.loop
			if not Loop.resync(L, d.cp, d.block, d.epoch, true) then
				Loop.adopt(L, d.cp, d.epoch)
			end
			resetView(app)
			if Summit.state ~= "off" then
				Summit.reset(app)
			end
		end
		if d.why == "wiggle" then
			Hud.toast(Content.System.Wiggled, 2)
		end
	elseif kind == "Casual" then
		app.loop.casual = true
		Hud.toast(Content.System.Casual or Content.Hud.Unverified, 4)
	end
end

function App.jump(app: App, id: string?)
	-- the Studio TunePanel's jumps on the house course: nil = the hearth start of a fresh prologue; a prologue
	-- obstacle = its cakes already eaten (its `eaten` list), pinned only if it says so; a zone obstacle = the climb
	-- (every cake eaten, the turn done), so the HUD, notes and phases match real play there
	local base = House.course(app.gen or 0)
	local course, ob = base, nil
	if id then
		local ok, c, o = pcall(Course.start, base, id)
		if ok then
			course, ob = c, o
		end
	end
	local st: { [string]: any }
	if ob == nil then
		st = { free = false, cakesEaten = {}, turnSeen = app.turnSeen, turnDone = false }
	elseif ob.file == "prologue" or type(ob.eaten) == "table" then
		local eaten = {}
		for _, i in (if type(ob.eaten) == "table" then ob.eaten else {}) do
			if type(i) == "number" and i >= 1 and i <= #(course.cakes or {}) then
				table.insert(eaten, i) -- a later generation's kitchen has fewer cakes
			end
		end
		st = { free = ob.mode ~= "pinned", cakesEaten = eaten, turnSeen = app.turnSeen, turnDone = false }
	else
		local all = {}
		for i = 1, #(course.cakes or {}) do
			table.insert(all, i)
		end
		st = { free = true, cakesEaten = all, turnSeen = true, turnDone = true }
	end
	if Turn.active then
		Turn.finish(app, true)
	end
	Loop.restart(app.loop, course, House.simOpts(st))
	app.course = course
	app.serverPhase = nil
	if Summit.state ~= "off" then
		Summit.reset(app)
	end
	resetView(app)
end

local function boot(app: App, opts: { [string]: any })
	-- the loading fixture: 10 s of scripted sim; a device that computes differently goes casual (contract 5)
	local okD, digest = pcall(Sim.fixtureDigest, Course.get("test"), 600)
	app.digest = if okD then digest else 0
	local sync = nil
	if opts.net ~= false then
		local t0 = os.clock()
		while not Net.ready() and os.clock() - t0 < 5 do
			task.wait(0.1)
		end
		-- the server answers { loading = true } (or nothing) until the profile is ready: ask again, at most 1/s
		while Net.has("GameSync") and os.clock() - t0 < (opts.syncTimeout or 20) do
			local a = Net.sync(app.digest, 12)
			if type(a) == "table" and type(a.cp) == "table" then
				sync = a
				break
			end
			task.wait(1.2)
		end
	end
	App.begin(app, sync)
end

function App.Start(opts: { [string]: any }?): App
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
	if o.net ~= false then
		task.spawn(Net.Start)
	end
	Sound.Start()
	applyLighting()
	local parent = o.parent or workspace
	local old = parent:FindFirstChild("SpudView")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "SpudView"
	world.Parent = parent
	local app: App = {
		house = Course.house(),
		zoneLines = Course.zoneLines(),
		world = world,
		t = 0,
		frames = 0,
		idle = 0,
		airTime = 0,
		fallTime = 0,
		hangHold = 0,
		creakT = 0,
		creakAmp = 0,
		dip = 0,
		lift = 0,
		liftNow = 0,
		sink = 0,
		wobble = 0,
		wobbleT = 0,
		pulseLeft = 0,
		anims = {},
		events = {},
		mode = "rest",
		phase = "Loading",
		gen = 0,
		height = 0,
		best = 0,
		eaten = 0,
		started = false,
		settings = table.clone(Settings.Defaults),
		hintsSeen = {},
		zonesSeen = {},
		camera = o.camera,
	}
	app.faceFor = function(name: string, time: number)
		app.faceOverride, app.faceUntil = name, app.t + time
	end
	app.pulse = function()
		app.pulseLeft = 1
	end
	app.newGen = function(gen: number, cp: any?, epoch: any?) -- for Summit's local planting (it can't require App)
		App.newGen(app, gen, cp, epoch)
	end
	app.resetClimb = function()
		if not Net.stub and Net.has("ResetClimb") then
			Net.fire("ResetClimb", "confirm") -- the server places the chair and sends Restart
			return
		end
		local sim = app.loop.sim
		local x, y, c, s = House.place(app.course, nil)
		Sim.place(sim, x, y, c, s)
		resetView(app)
	end
	-- the provisional sim (shown while loading)
	newLoop(app, 0, { free = false })
	app.loop.canVerify = false
	app.cam = Cam.new(CamMath.config(Theme, app.loop.sim.t), app.course.chair.x, app.course.chair.y)
	app.hearthX = app.course.chair.x
	local minX = math.huge
	for _, p in app.course.polys do
		for k = 1, #p.verts, 2 do
			minX = math.min(minX, p.verts[k])
		end
	end
	app.cellarX = minX + 2
	Zones.Start(app)
	app.avatar = Avatar.new(world)
	app.fx = Fx.new(world)
	marker(app)
	Input.Start({
		reach = function()
			local t = app.loop.sim.t
			return t.ReachMin, t.ReachMax
		end,
	})
	app.rs = Sim.render(app.loop.sim)
	Input.setAim(app.loop.sim.dx, app.loop.sim.dy)
	if gui then
		local screen = Hud.Start({
			parent = gui,
			input = Input,
			studio = studio,
			onTune = function()
				TunePanel.toggle()
			end,
			onMenu = function()
				Settings.toggle(app)
			end,
		})
		app.gui = screen
		HeightHud.Start(app)
		Settings.Start(app)
		Notes.Start(app)
		Flow.Start(app)
		Turn.Start(app)
		Summit.Start(app)
		Pad.Start(app)
		local ids = {}
		for _, ob in app.course.obstacles or {} do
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
	-- GameEvents (and local stubs through the same hub)
	for _, kind in { "Phase", "Zone", "NewBest", "StartLine", "Summit", "Restart", "Casual", "Cake" } do
		Net.on(kind, function(d)
			App.event(app, kind, d)
		end)
	end
	Net.onState(function(v)
		Loop.verdict(app.loop, v)
	end)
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
	if o.boot ~= false then
		task.spawn(boot, app, o)
	end
	return app
end

return App
