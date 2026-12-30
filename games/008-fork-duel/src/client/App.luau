--!strict
--[[
	App: the game client (ui-engineer; design/contract.md). Main.client.luau only calls App.Start().
	Walking: normal Roblox movement and camera; the HUD shows the objective and your wins, free seats say SIT TO DUEL.
	Seated (Player attributes DuelTable / DuelSide): the duel camera (Cam), the controls off (no thumbstick or jump;
	the STAB button and Leave instead), Input -> DuelInput at 30/s; your fork predicted with Sim.predictFork and
	softly reconciled (Interp.own); the other fork and the cake interpolated (Interp.buffer). Leaving restores the
	camera, controls and mouse exactly.
	Every table that sends us state is drawn (TableView) and its sitters' arms hold their forks (Avatar), so
	people watching see the duel too. Feedback for every Sim / server event (App.handle).

	App.Start(): App                 the live client (remotes, RunService, the local player)
	App.new(opts): App               test seam: opts { gui: Instance, camera: Camera, viewParent: Instance,
	                                 viewport: Vector2?, touch: boolean?, send: ((seq, x, z, hold) -> ())?,
	                                 action: ((string) -> ())?, wins: (() -> number)? }
	App.seat(app, tableModel, side)  App.unseat(app)          enter / leave duel mode
	App.state(app, tableModel, snap, ack?)                     one DuelState
	App.handle(app, tableModel, ev)                            one DuelEvent
	App.frame(app, dt)               one render frame (input, prediction, views, camera, HUD)
	App.pose(app)                    arms and lean (RunService.Stepped, after the Animator)
	app.feed = { x, z, hold }?       test seam: recorded input instead of the devices
	app fields (tests): seated = { model, id, side }?, hud, cam, input, own, views, buffers, events (counts by type),
	    sent (inputs sent), slow (time scale), hints, results (shown), clock
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local DuelMath = require(script.Parent.DuelMath)
local Interp = require(script.Parent.Interp)
local Input = require(script.Parent.Input)
local Cam = require(script.Parent.Cam)
local Hud = require(script.Parent.Hud)
local Hints = require(script.Parent.Hints)
local Fx = require(script.Parent.Fx)
local Avatar = require(script.Parent.Avatar)
local TableView = require(script.Parent.TableView)
local Sound = require(script.Parent.Sound)
local Style = require(script.Parent.Style)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content: any = require(Shared:WaitForChild("Content"))
local Config: any = nil
local Sim: any = nil
pcall(function()
	Config = require(Shared:WaitForChild("Config", 5) :: any)
end)
pcall(function()
	Sim = require(Shared:WaitForChild("Duel", 5):WaitForChild("Sim", 5) :: any)
end)

local App = {}

App.SendRate = 30
App.SlowScale = 0.3
App.ResultsDelay = 1.4

export type App = { [string]: any }

local function cfgTable(): any
	return DuelMath.table(Config and Config.Table)
end

local function points(): number
	return (Config and Config.Duel and Config.Duel.PointsToWin) or 3
end

local function botDelay(): number
	return (Config and Config.Match and Config.Match.BotFillDelay) or 5
end

function App.new(opts: { [string]: any }): App
	local app: App = {
		opts = opts,
		T = cfgTable(),
		hud = Hud.new(opts.gui, { touch = opts.touch }),
		cam = Cam.new(opts.camera),
		input = Input.new(),
		fx = Fx.new(opts.viewParent),
		hints = Hints.new(),
		views = {},
		buffers = {},
		rigs = {},
		lastSeen = {},
		events = {},
		sent = 0,
		seq = 0,
		sendAcc = 0,
		clock = 0,
		slow = 1,
		slowUntil = 0,
		seated = nil,
		own = nil,
		results = false,
		lastPhase = nil,
		lastCount = nil,
		munchNod = {},
		lean = {},
		tugT = 0,
		strainT = 0,
		errors = {},
	}
	if opts.touch ~= nil then
		app.input.device = if opts.touch then "Touch" else "Keyboard"
	end
	app.hud.onLeave = function()
		App.leave(app)
	end
	app.hud.onRematch = function()
		Sound.play("Click")
		if app.opts.action then
			app.opts.action("rematch")
		end
		Hud.resultsWaiting(app.hud)
	end
	return app
end

local function tableId(model: Model): number
	local id = model:GetAttribute("TableId")
	if type(id) == "number" then
		return id
	end
	return tonumber(string.match(model.Name, "%d+") or "") or 0
end

local function origin(model: Model): CFrame
	local pp = model.PrimaryPart
	return if pp then pp.CFrame else model:GetPivot()
end

local function viewport(app: App): Vector2
	if app.opts.viewport then
		return app.opts.viewport
	end
	local c: Camera = app.cam.camera
	return c.ViewportSize
end

local function viewFor(app: App, model: Model): any
	local v = app.views[model]
	if not v then
		v = TableView.new(model, app.opts.viewParent, app.T)
		app.views[model] = v
		app.buffers[model] = Interp.buffer()
	end
	return v
end

-- seat ------------------------------------------------------------------------------------------------------------

function App.seat(app: App, model: Model, side: number)
	if app.seated and app.seated.model == model and app.seated.side == side then
		return
	end
	if app.seated then
		App.unseat(app)
	end
	local T = app.T
	app.seated = { model = model, id = tableId(model), side = side, since = app.clock }
	viewFor(app, model)
	local px, pz = 0, DuelMath.sgn(side) * (T.PivotZ - 6)
	local f = { side = side, x = px, z = pz, vx = 0, vz = 0, down = 0, hooked = false, grip = 1, stun = 0 }
	local predict = if Sim and type(Sim.predictFork) == "function" then function(fk: any, inp: any, dt: number)
		return Sim.predictFork(fk, inp, dt)
	end else nil
	app.own = Interp.own(predict, side)
	for k, v in f do
		app.own.fork[k] = v
	end
	Input.reset(app.input, px, pz)
	Cam.enter(app.cam, origin(model), T, side)
	if app.opts.bindInput then
		Input.bind(app.input, app.hud.stabButton)
	end
	if app.opts.controls then
		app.opts.controls(false)
	end
	Hud.mode(app.hud, "duel")
	Hud.hideResults(app.hud)
	app.results = false
	app.theyWant, app.theyLeft = false, false
	app.lastPhase, app.lastCount = nil, nil
	Sound.play("Sit")
	Sound.music("Duel")
end

function App.unseat(app: App)
	local s = app.seated
	if not s then
		return
	end
	app.seated = nil
	app.own = nil
	Input.unbind(app.input)
	Cam.exit(app.cam)
	if app.opts.controls then
		app.opts.controls(true)
	end
	Hud.mode(app.hud, "lobby")
	Hud.hideResults(app.hud)
	Hud.status(app.hud, nil)
	Hud.grip(app.hud, 1, false)
	app.results = false
	app.slow, app.slowUntil = 1, 0
	for _, b in app.buffers do
		Interp.timeScale(b, 1)
	end
	Sound.play("Stand")
	Sound.music("Cafe")
end

function App.leave(app: App)
	Sound.play("Click")
	local s = app.seated
	if app.opts.action then
		app.opts.action("leave")
	end
	-- the server stands us up (and forfeits a running match). The DuelTable attribute, still set for a moment, must
	-- not pull us straight back in; if the server hasn't let go after a while, the seat lets go locally.
	if s then
		app.suppress = { id = s.id, untilClock = app.clock + 3 }
	end
	App.unseat(app)
	if app.opts.standUp then
		local standUp = app.opts.standUp
		task.delay(if app.opts.standUpDelay ~= nil then app.opts.standUpDelay else 1.5, function()
			if app.seated == nil then
				standUp()
			end
		end)
	end
end

-- network ---------------------------------------------------------------------------------------------------------

function App.state(app: App, model: Model, snap: any, ack: number?)
	if typeof(model) ~= "Instance" or type(snap) ~= "table" then
		return
	end
	viewFor(app, model)
	Interp.push(app.buffers[model], snap, app.clock)
	app.lastSeen[model] = app.clock
	local s = app.seated
	if s and s.model == model and app.own and type(snap.forks) == "table" and snap.forks[s.side] then
		Interp.ownReconcile(app.own, snap.forks[s.side], ack)
	end
end

local function pick(ev: any, k: string): any
	return if type(ev) == "table" then ev[k] else nil
end

local function tipOf(app: App, model: Model, side: number): Vector3
	local v = app.views[model]
	return if v then TableView.tip(v, side) else origin(model).Position
end

local function plateOf(app: App, model: Model, side: number): Vector3
	local T = app.T
	return origin(model) * Vector3.new(0, 0.6, DuelMath.sgn(side) * (T.PlateZ + 0.8))
end

local function cakePos(app: App, model: Model): Vector3
	local v = app.views[model]
	local at = v and v.state.cakeAt or Vector3.zero
	return origin(model) * (at + Vector3.new(0, 1.2, 0))
end

function App.handle(app: App, model: Model, ev: any)
	local kind = pick(ev, "type")
	if typeof(model) ~= "Instance" or type(kind) ~= "string" then
		return
	end
	app.events[kind] = (app.events[kind] or 0) + 1
	local s = app.seated
	local mine = s ~= nil and s.model == model
	local me = if mine and s then s.side else 0
	local fx = app.fx
	local P = Content.Pops
	local side = pick(ev, "side")
	local view = app.views[model]
	if kind == "Hook" then
		local tip = tipOf(app, model, side)
		Fx.ring(fx, tip - Vector3.new(0, 1, 0), Style.side(side), 2.2, 0.35)
		Fx.burst(fx, tip, Style.Frosting, 6, 8, 0.35, { life = 0.4 })
		if mine then
			Sound.play("Thunk")
			Cam.shake(app.cam, 0.12, 0.15)
			if side == me then
				Hints.done(app.hints, "Stab")
				Fx.text(fx, tip + Vector3.new(0, 1.5, 0), P.Hook, Style.side(side), 0.8)
			end
		end
	elseif kind == "Unhook" then
		local reason = pick(ev, "reason")
		if reason == "grip" then
			local tip = tipOf(app, model, side)
			Fx.burst(fx, tip, Style.Bad, 8, 10, 0.3, { neon = true, life = 0.35 })
			if mine then
				Sound.play("Snap")
				Fx.text(fx, tip + Vector3.new(0, 1.5, 0), P.Slip, Style.Bad, 0.8)
				if side == me then
					Hud.flash(app.hud, Style.Bad, 0.25, 0.3)
				end
			end
		end
	elseif kind == "Knock" then
		local target = pick(ev, "target") or (3 - (side or 1))
		local at = tipOf(app, model, target)
		Fx.flash(fx, at, Style.Spark, 4, 0.3)
		Fx.ring(fx, at - Vector3.new(0, 1, 0), Style.Spark, 4, 0.4)
		Fx.burst(fx, at, Style.Spark, 18, 22, 0.35, { neon = true, life = 0.45, up = 0.4 })
		Fx.text(fx, at + Vector3.new(0, 2, 0), if mine and target == me then P.Knocked else P.Knock, Style.Spark, 1.1)
		if mine then
			Sound.play("Knock")
			Cam.shake(app.cam, 0.55, 0.35)
			Cam.punch(app.cam, 5, 0.25)
			Hud.flash(app.hud, Style.White, 0.35, 0.2)
		end
	elseif kind == "Tug" then
		app.tugT = app.clock + 0.3
		if mine then
			Cam.shake(app.cam, 0.14, 0.3)
			if app.clock >= app.strainT then
				app.strainT = app.clock + 0.35
				Sound.play("Strain", 0.5)
			end
		end
	elseif kind == "Slide" then
		local at = cakePos(app, model)
		Fx.burst(fx, at - Vector3.new(0, 1, 0), Style.Sponge, 5, 5, 0.25, { life = 0.35, up = 0.3 })
		if mine then
			Sound.play("Slide")
		end
	elseif kind == "Splat" then
		local T = app.T
		local x, z = pick(ev, "x"), pick(ev, "z")
		local at = cakePos(app, model)
		if type(x) == "number" and type(z) == "number" then
			at = origin(model) * Vector3.new(math.clamp(x, -T.HalfWidth, T.HalfWidth), 0.8, math.clamp(z, -T.HalfLength, T.HalfLength))
		end
		if view then
			TableView.splat(view, x, z)
		end
		Fx.burst(fx, at, Style.Frosting, 20, 18, 0.5, { life = 0.7 })
		Fx.burst(fx, at, Style.Sponge, 12, 14, 0.45, { life = 0.7, shape = "Block" })
		Fx.text(fx, at + Vector3.new(0, 2.5, 0), P.Splat, Style.Frosting, 1.3)
		if mine then
			Sound.play("Splat")
			Cam.shake(app.cam, 0.35, 0.3)
			Hud.flash(app.hud, Style.Frosting, 0.4, 0.4)
		end
	elseif kind == "Score" then
		local plate = plateOf(app, model, side)
		if view then
			TableView.munch(view, side)
		end
		app.munchNod[model] = app.munchNod[model] or {}
		app.munchNod[model][side] = app.clock + 0.9
		Fx.burst(fx, plate, Style.Sponge, 14, 9, 0.3, { life = 0.6, shape = "Block" })
		Fx.burst(fx, plate, Style.Gold, 12, 14, 0.25, { neon = true, life = 0.6 })
		Fx.text(fx, plate + Vector3.new(0, 2.5, 0), P.Point, Style.Gold, 1.3)
		Fx.text(fx, plate + Vector3.new(0, 1, 0), P.Munch, Style.side(side), 0.9)
		if mine then
			Sound.play("Munch")
			Sound.play("Point")
			if side == me then
				Hints.done(app.hints, "Pull")
				Hud.flash(app.hud, Style.Gold, 0.3, 0.4)
			else
				Hud.banner(app.hud, P.TheirCake, Style.side(side), 1.2, 1)
			end
			local sc = pick(ev, "score")
			local need = points() - 1
			if type(sc) == "table" and ((sc[1] or 0) == need or (sc[2] or 0) == need) and (sc[1] or 0) < points() and (sc[2] or 0) < points() then
				task.delay(1, function()
					if app.seated == s then
						Hud.banner(app.hud, P.MatchPoint, Style.Gold, 1.6, 1.4)
					end
				end)
			end
		end
	elseif kind == "Timeout" then
		if mine then
			Hud.banner(app.hud, if side == 0 then P.Replay else P.Timeout, Style.Warn, 1.4, 1)
		end
	elseif kind == "MatchOver" then
		if mine then
			-- the winning point in slow motion, then the results
			app.slow, app.slowUntil = App.SlowScale, app.clock + 0.9
			Cam.punch(app.cam, 8, 0.9)
			Sound.play(if side == me then "Win" else "Lose")
			app.pendingResult = { at = app.clock + App.ResultsDelay, win = side == me }
		end
	elseif kind == "Cake" then
		local at = origin(model) * Vector3.new(0, 0.3, 0)
		Fx.ring(fx, at, Style.Frosting, 2.5, 0.4)
	elseif kind == "Start" then
		if mine then
			Hud.banner(app.hud, Content.Hud.Countdown[4], Style.Gold, 1.8, 0.8)
			Sound.play("Go")
		end
	elseif kind == "Seat" then
		if mine and side ~= me then
			local n = pick(ev, "name")
			if type(n) == "string" and n ~= "" then
				Hud.banner(app.hud, string.format(P.Joined, n), Style.side(side), 1.2, 1.4)
			end
			Sound.play("Sit")
		end
	elseif kind == "Empty" then
		if mine and side ~= me then
			app.theyLeft = true
		end
	elseif kind == "Rematch" then
		if mine and side ~= me then
			app.theyWant = true
		end
	elseif kind == "Result" then
		local wins = pick(ev, "wins")
		if mine and type(wins) == "table" and type(wins[me]) == "number" then
			app.resultWins = wins[me]
		end
	end
end

-- frame -----------------------------------------------------------------------------------------------------------

local function names(model: Model): ({ string }, { boolean })
	local n = { model:GetAttribute("Name1"), model:GetAttribute("Name2") }
	local b = { model:GetAttribute("Bot1") == true, model:GetAttribute("Bot2") == true }
	local out = {}
	for i = 1, 2 do
		local v = n[i]
		local str = if type(v) == "string" then v else ""
		-- the server already marks bots in the name ("Crumbs [BOT]"): don't tag twice
		if b[i] and string.find(str, "[", 1, true) then
			b[i] = false
		end
		out[i] = str
	end
	return out, b
end

local function occupant(model: Model, side: number): Model?
	local seat = model:FindFirstChild("Seat" .. side, true)
	if seat and seat:IsA("Seat") and seat.Occupant then
		local ch = seat.Occupant.Parent
		if ch and ch:IsA("Model") then
			return ch
		end
	end
	return nil
end

local function rigOf(app: App, ch: Model?): any
	if not ch then
		return nil
	end
	local r = app.rigs[ch]
	if r == nil then
		r = Avatar.rig(ch) or false
		app.rigs[ch] = r
	end
	return if r then r else nil
end

local function wins(app: App): number
	if app.opts.wins then
		return app.opts.wins()
	end
	return 0
end

local function updateHud(app: App, sample: any)
	local s = app.seated
	local hud = app.hud
	if not s then
		Hud.wins(hud, wins(app))
		return
	end
	local latest = sample and sample.latest
	local phase = if latest then latest.phase else s.model:GetAttribute("Phase")
	local score = if latest and type(latest.score) == "table" then latest.score else { s.model:GetAttribute("Score1") or 0, s.model:GetAttribute("Score2") or 0 }
	local nm, bots = names(s.model)
	local clock = if latest then latest.clock else nil
	Hud.score(hud, { me = s.side, names = nm, bots = bots, score = score, clock = clock, phase = phase })
	-- status line
	local other = 3 - s.side
	local status: string? = nil
	if phase == "waiting" or phase == nil then
		if nm[other] == "" then
			local left = math.max(0, math.ceil(botDelay() - (app.clock - s.since)))
			status = Content.Hud.Waiting .. "  " .. string.format(Content.Hud.WaitingBot, left)
		end
	elseif phase == "play" then
		status = Hints.text(app.hints, app.input.device, Content)
	end
	Hud.status(hud, status)
	-- 3, 2, 1
	if phase == "countdown" and type(clock) == "number" then
		local n = math.ceil(clock)
		if n ~= app.lastCount and n >= 1 and n <= 3 then
			app.lastCount = n
			Hud.banner(hud, Content.Hud.Countdown[4 - n], Style.White, 1.6, 0.8)
			Sound.play("Count")
		end
	else
		app.lastCount = nil
	end
	if phase == "play" and type(clock) == "number" and clock <= 5 then
		local n = math.ceil(clock)
		if n ~= app.lastTick then
			app.lastTick = n
			Sound.play("Tick", 0.4)
		end
	end
	-- grip
	local f = app.own and app.own.fork
	Hud.grip(hud, if f then f.grip or 1 else 1, f ~= nil and f.hooked == true)
	-- results
	local pr = app.pendingResult
	if pr and app.clock >= pr.at then
		app.pendingResult = nil
		local my = score[s.side] or 0
		local their = score[other] or 0
		app.results = true
		Hud.results(hud, pr.win, my, their, app.resultWins or wins(app))
	end
	if phase == "over" and not app.results and not app.pendingResult then
		-- joined late or missed the event: show the result from the score
		local my, their = score[s.side] or 0, score[other] or 0
		app.results = true
		Hud.results(hud, my > their, my, their, wins(app))
	end
	if app.results then
		local m = s.model
		local left = m:GetAttribute("RematchLeft")
		local theyWant = app.theyWant == true or m:GetAttribute("Rematch" .. other) == true
		Hud.resultsInfo(hud, if type(left) == "number" then left else nil, theyWant, app.theyLeft == true and nm[other] == "")
	end
	if app.results and (phase == "countdown" or phase == "play" or phase == "waiting") then
		app.results = false
		app.theyWant, app.theyLeft = false, false
		Hud.hideResults(hud)
	end
	Hud.stab(hud, not app.results, app.input.hold)
	app.lastPhase = phase
end

function App.frame(app: App, dt: number)
	dt = math.clamp(dt, 0, 0.1)
	app.clock += dt
	local s = app.seated
	local vp = viewport(app)
	-- slow motion (match point): render time crawls, then catches up
	local scale = 1
	if app.clock < app.slowUntil then
		scale = app.slow
	end
	for _, b in app.buffers do
		Interp.timeScale(b, scale)
	end
	-- input and own fork
	if s and app.own then
		local camCF: CFrame = app.cam.camera.CFrame
		local localCam = origin(s.model):ToObjectSpace(camCF)
		local fd = app.feed
		if fd then
			local x, z = DuelMath.clampAim(app.T, s.side, fd.x, fd.z)
			app.input.moved += math.abs(x - app.input.x) + math.abs(z - app.input.z)
			app.input.x, app.input.z, app.input.hold = x, z, fd.hold == true
		else
			Input.step(app.input, dt, { camLocal = localCam, fov = app.cam.camera.FieldOfView, w = vp.X, h = vp.Y, T = app.T, side = s.side })
		end
		local inp = { x = app.input.x, z = app.input.z, hold = app.input.hold }
		if app.input.moved > 6 then
			Hints.done(app.hints, "Aim")
		end
		app.sendAcc += dt
		if app.sendAcc >= 1 / App.SendRate then
			app.sendAcc = math.min(app.sendAcc - 1 / App.SendRate, 1 / App.SendRate)
			app.seq += 1
			app.sent += 1
			if app.opts.send then
				app.opts.send(app.seq, inp.x, inp.z, inp.hold)
			end
		end
		local b = app.buffers[s.model]
		local newest = b and b.snaps[#b.snaps]
		Interp.ownStep(app.own, inp, dt, app.seq, if newest then newest.phase else nil)
	end
	-- views
	local mySample = nil
	for model, view in app.views do
		if not model.Parent or app.clock - (app.lastSeen[model] or 0) > 5 and not (s and s.model == model) then
			TableView.destroy(view)
			app.views[model] = nil
			app.buffers[model] = nil
			continue
		end
		local sample = Interp.sample(app.buffers[model], app.clock)
		if sample then
			local own = if s and s.model == model and app.own then { side = s.side, fork = app.own.fork } else nil
			local ok, err = pcall(TableView.render, view, sample, dt, own)
			if not ok then
				table.insert(app.errors, tostring(err))
			end
			view.sample = sample
			if s and s.model == model then
				mySample = sample
				-- match point slow motion as the winning cake nears a plate
				local sc = sample.latest.score
				local T = app.T
				if type(sc) == "table" and sample.latest.phase == "play" and app.clock >= app.slowUntil then
					local need = points() - 1
					for side = 1, 2 do
						local c = sample.cake
						if (sc[side] or 0) == need and DuelMath.sgn(side) * c.z > T.PlateZ - 1.2 then
							app.slow, app.slowUntil = 0.45, app.clock + 0.5
						end
					end
				end
			end
		end
	end
	-- camera
	if s then
		local headY: number? = nil
		local opp = occupant(s.model, 3 - s.side)
		local head = opp and opp:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			headY = math.clamp(origin(s.model):PointToObjectSpace(head.Position).Y, 0.5, 6)
		end
		Cam.step(app.cam, dt, vp.X, vp.Y, headY)
	end
	Fx.update(app.fx, dt)
	updateHud(app, mySample)
end

-- arms and lean: after the Animator (RunService.Stepped)
function App.pose(app: App)
	local posed = {}
	for model, view in app.views do
		local sample = view.sample
		if not sample then
			continue
		end
		for side = 1, 2 do
			local rig = rigOf(app, occupant(model, side))
			if not rig then
				continue
			end
			if not rig.model.Parent then
				app.rigs[rig.model] = nil
				continue
			end
			local f = sample.forks[side]
			if app.seated and app.seated.model == model and app.seated.side == side and app.own then
				f = app.own.fork
			end
			local T = app.T
			local pz = DuelMath.sgn(side) * T.PivotZ
			local ext = math.sqrt(f.x * f.x + (f.z - pz) ^ 2) / T.Reach
			local want = (ext - 0.45) * 1.6
			if f.hooked then
				want = if app.clock < app.tugT then -1 else -0.6
			end
			local key = tostring(side)
			app.lean[model] = app.lean[model] or {}
			local cur = app.lean[model][key] or 0
			cur += (want - cur) * 0.15
			app.lean[model][key] = cur
			local nodT = app.munchNod[model] and app.munchNod[model][side]
			local nod = if nodT and app.clock < nodT then math.abs(math.sin((nodT - app.clock) * 14)) else 0
			local r, l = TableView.grips(view, side, Avatar.shoulder(rig, "Right"), Avatar.shoulder(rig, "Left"))
			pcall(Avatar.pose, rig, r, l, cur, nod)
			posed[rig.model] = true
		end
	end
	-- someone stood up (or the table went out of range): hand their arms back to the animation
	for ch, rig in app.rigs do
		if rig and not posed[ch] then
			pcall(Avatar.reset, rig)
			app.rigs[ch] = nil
		end
	end
end

-- lobby: SIT TO DUEL over free seats ------------------------------------------------------------------------------

local function seatSigns(app: App, tables: Instance?)
	if not tables then
		return
	end
	for _, model in tables:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		for side = 1, 2 do
			local seat = model:FindFirstChild("Seat" .. side, true)
			if not (seat and seat:IsA("Seat")) then
				continue
			end
			local bb = seat:FindFirstChild("DuelSign") :: BillboardGui?
			if not bb then
				local b = Instance.new("BillboardGui")
				b.Name = "DuelSign"
				b.Size = UDim2.fromOffset(170, 44)
				b.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
				b.MaxDistance = 70
				b.AlwaysOnTop = false
				b.LightInfluence = 0
				local l = Instance.new("TextLabel")
				l.Name = "Text"
				l.Size = UDim2.fromScale(1, 1)
				l.BackgroundColor3 = Style.side(side)
				l.Font = Style.Font
				l.TextScaled = true
				l.TextColor3 = Style.White
				l.TextStrokeColor3 = Style.Ink
				l.TextStrokeTransparency = 0.2
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(0.5, 0)
				c.Parent = l
				local st = Instance.new("UIStroke")
				st.Color = Style.Ink
				st.Thickness = 2
				st.Parent = l
				l.Parent = b
				b.Parent = seat
				bb = b
			end
			local free = seat.Occupant == nil
			local vsBot = model:GetAttribute("Bot" .. (3 - side)) == true
			local label = (bb :: BillboardGui):FindFirstChild("Text") :: TextLabel
			label.Text = if vsBot then Content.Lobby.SeatSignBot else Content.Lobby.SeatSign
			;(bb :: BillboardGui).Enabled = free and app.seated == nil
		end
	end
end

-- live client -----------------------------------------------------------------------------------------------------

function App.Start(): App
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui")
	local folder = Instance.new("Folder")
	folder.Name = "DuelClient"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	local function remote(name: string): any
		return remotes and remotes:WaitForChild(name, 10)
	end
	local inputR, stateR, eventR, actionR = remote("DuelInput"), remote("DuelState"), remote("DuelEvent"), remote("DuelAction")
	local controls: any = nil
	pcall(function()
		local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10) :: any) :: any
		controls = pm:GetControls()
	end)
	local app = App.new({
		gui = gui,
		camera = workspace.CurrentCamera,
		viewParent = folder,
		bindInput = true,
		send = function(seq: number, x: number, z: number, hold: boolean)
			if inputR then
				inputR:FireServer(seq, x, z, hold)
			end
		end,
		action = function(a: string)
			if actionR then
				actionR:FireServer(a)
			end
		end,
		controls = function(on: boolean)
			if controls then
				pcall(function()
					if on then
						controls:Enable()
					else
						controls:Disable()
					end
				end)
			end
			UserInputService.MouseIconEnabled = true
		end,
		standUp = function()
			local ch = player.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if hum and hum.SeatPart then
				hum.Sit = false
				hum.Jump = true
			end
		end,
		wins = function(): number
			local w = player:GetAttribute("Wins")
			return if type(w) == "number" then w else 0
		end,
	})
	Sound.Start()
	Sound.music("Cafe")

	local function tablesFolder(): Instance?
		local w = workspace:FindFirstChild("World")
		return w and w:FindFirstChild("Tables")
	end
	local function modelById(id: number): Model?
		local tf = tablesFolder()
		if not tf then
			return nil
		end
		for _, m in tf:GetChildren() do
			if m:IsA("Model") and tableId(m) == id then
				return m
			end
		end
		return nil
	end
	if stateR then
		stateR.OnClientEvent:Connect(function(id: any, snap: any, ack: any)
			local m = if type(id) == "number" then modelById(id) else nil
			if m then
				App.state(app, m, snap, if type(ack) == "number" then ack else nil)
			end
		end)
	end
	if eventR then
		eventR.OnClientEvent:Connect(function(id: any, ev: any)
			local m = if type(id) == "number" then modelById(id) else nil
			if m then
				App.handle(app, m, ev)
			end
		end)
	end

	-- seated or not: the server's attributes say
	local lostSeat = 0
	local jumpOff = false
	local function checkSeat(dt: number)
		local id = player:GetAttribute("DuelTable")
		local side = player:GetAttribute("DuelSide")
		if type(id) == "number" and id > 0 and (side == 1 or side == 2) then
			local m = modelById(id)
			local sup = app.suppress
			if sup and sup.id == id and app.clock < sup.untilClock then
				m = nil
			end
			if m then
				App.seat(app, m, side :: number)
			end
		else
			app.suppress = nil
			if app.seated then
				App.unseat(app)
			end
		end
		-- no jumping out while at a table (the Leave button stands you up)
		local atTable = type(id) == "number" and id > 0
		if atTable ~= jumpOff then
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not atTable)
				jumpOff = atTable
			end
		end
		-- fail-safe: seated in duel mode but the character isn't in a seat for 1.5 s = out
		if app.seated then
			local ch = player.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if not (hum and hum.SeatPart) then
				lostSeat += dt
				if lostSeat > 1.5 then
					App.unseat(app)
				end
			else
				lostSeat = 0
			end
		else
			lostSeat = 0
		end
	end

	local signT = 0
	RunService:BindToRenderStep("ForkDuel", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		checkSeat(dt)
		App.frame(app, dt)
		signT -= dt
		if signT <= 0 then
			signT = 0.4
			seatSigns(app, tablesFolder())
		end
	end)
	RunService.Stepped:Connect(function()
		App.pose(app)
	end)
	player.CharacterAdded:Connect(function()
		app.rigs = {}
		jumpOff = false
		if app.seated then
			App.unseat(app)
		end
	end)
	Hud.intro(app.hud, 9)
	return app
end

return App
