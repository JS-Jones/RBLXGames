--!strict
--[[
	TableClient: the table runtime on each client (design/contract.md 4.2). Owner: gameplay-engineer (WP-Table).
	It owns the local ball sim, input, the camera, every orb and avatar (own and remote), the flipper/prop visuals,
	the Reporter (sim events -> Bus + Play remote, BallReport), the Ramp ride, the Egg Nest sequence and the intro.

	TableClient.Start()
	TableClient.GetBall(): { x, y, vx, vy, radius, state, inGame, charging, charge (0..1), skillWindow { lo, hi }? }
	TableClient.GetRemoteBall(userId): { x, y, radius, state }?      -- interpolated at view time
	TableClient.GetOrbPart(userId?): BasePart?                       -- the orb's Shell (own orb if nil)
	TableClient.OnFrame(fn(dt)): () -> ()                            -- after the sim step, before the camera
	TableClient.SetTimeScale(scale, seconds?)                        -- slow motion; nil seconds = until reset
	TableClient.GetViewTime(): number                                -- server time - Net.InterpDelay, slow-motion aware
	TableClient.SetAttractor(x, y, range, accel) / ClearAttractor()
	TableClient.SetCameraMode("Intro" | "Hub" | "Play" | "Nest" | "Ramp")
	TableClient.Shake(amplitude, seconds) / Punch(fovDeg, seconds) / SetRumble(c)
	TableClient.IsTouch(): boolean
	TableClient.SetInputEnabled(enabled)

	Frame order (one BindToRenderStep at Camera priority): input (event-driven flips happen before this, in the
	InputBegan handlers: the same-frame flip) -> Sim.advance -> Reporter -> own orb, avatar, companions, flippers,
	props -> remote orbs -> OnFrame subscribers -> camera. Every stage is pcall-wrapped; errors warn at most once per
	10 s per stage. Nothing here yields without a timeout.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local Sim = require(Shared:WaitForChild("Sim"))
local Wire = require(Shared:WaitForChild("Wire"))

local Bus = require(script.Parent.Bus)
local Ctx = require(script.Ctx)
local Input = require(script.Input)
local TouchControls = require(script.TouchControls)
local Camera = require(script.Camera)
local Orbs = require(script.Orbs)
local Flippers = require(script.Flippers)
local Props = require(script.Props)
local Reporter = require(script.Reporter)
local Nest = require(script.Nest)
local Intro = require(script.Intro)

local TableClient = {}

local started = false
local frameFns: { (number) -> () } = {}

local function stage(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.warnOnce("stage:" .. name, "Table stage " .. name .. " failed: " .. tostring(err))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Server events -> the sim (contract 6.4 "Effect on the owning client")
---------------------------------------------------------------------------------------------------------------------
local function isMe(userId: any): boolean
	return type(userId) == "number" and userId == Ctx.player.UserId
end

local function num(v: any, default: number): number
	if type(v) == "number" and v == v then
		return v
	end
	return default
end

local function applyBallRules(p: { [string]: any })
	local P = Config.Plunger
	local lane = num(p.litLane, 0)
	local win = p.skillWindow
	local rules: { [string]: any } = {
		skillLane = lane,
		skillWindow = if type(win) == "table" and type(win[1]) == "number" and type(win[2]) == "number"
			then { win[1], win[2] }
			else nil,
		skillSpeed = if lane > 0 then P.SkillSpeed[lane] else nil,
		chargeTime = num(p.chargeTime, P.ChargeTime),
		perfectWindow = num(p.perfectWindow, Config.Flipper.PerfectWindow),
	}
	Sim.setRules(Ctx.sim, rules)
	Ctx.skillLane = lane
end

local function connectServerEvents()
	local sim = Ctx.sim
	Bus.On("GameStart", function(p)
		Ctx.inGame = true
		Ctx.game1 = p.game1 == true
		Ctx.perfectStreak = 0
		Ctx.laneLit = { false, false, false, false }
		Ctx.multiplier = 1
		Sim.setRules(sim, { kickbackL = false, kickbackR = false, kickbackUnlimited = false, nestOpen = true })
		Sim.setRadius(sim, Config.Ball.Radius)
		Intro.stop()
		Camera.setMode("Play")
	end)
	Bus.On("BallReady", function(p)
		applyBallRules(p)
		Ctx.lastBallReady = p
		Ctx.ballSaveSecs = num(p.ballSave, Config.Game.BallSave)
		Ctx.ballSaveUsed = false
		Ctx.drainAt = nil
		Ctx.inGame = true
		if sim.state == "Draining" then
			Sim.setVerdict(sim, "Next")
		else
			Sim.placeInPlunger(sim, 0)
		end
		Camera.setMode("Play")
	end)
	Bus.On("BallSave", function()
		Ctx.ballSaveUsed = true
		Ctx.drainAt = nil
		if sim.state == "Draining" then
			Sim.setVerdict(sim, "Save")
		end
	end)
	Bus.On("GameOver", function()
		Ctx.drainAt = nil
		Ctx.inGame = false
		if sim.state == "Draining" then
			Sim.setVerdict(sim, "Over")
		else
			Sim.reset(sim)
		end
		local token = {}
		Ctx.overToken = token
		task.delay(Config.Game.GameOverDelay + Config.Game.GameOverCardTime, function()
			if Ctx.overToken == token and not Ctx.inGame then
				Camera.setMode("Hub")
			end
		end)
	end)
	Bus.On("GameState", function(p)
		Ctx.drainAt = nil
		if p.inGame ~= true then
			Ctx.inGame = false
			if sim.state ~= "Off" then
				Sim.reset(sim)
			end
			if not Intro.isPlaying() then
				Camera.setMode("Hub")
			end
			return
		end
		Ctx.inGame = true
		if type(p.lit) == "table" then
			for i = 1, 4 do
				Ctx.laneLit[i] = p.lit[i] == true
			end
		end
		Ctx.multiplier = num(p.multiplier, Ctx.multiplier)
		if type(p.litLane) == "number" then
			Ctx.skillLane = p.litLane
		end
		if type(p.kickback) == "boolean" then
			Sim.setRules(sim, { kickbackL = p.kickback, kickbackR = p.kickback })
		end
		if p.size == "Mega" then
			Sim.setRadius(sim, Config.Ball.MegaGiantRadius)
		elseif p.size == "Giant" then
			-- a MegaGrow ball (8.8) reports "Giant" too until the server sends "Mega": never shrink it here
			if not Sim.isGiant(sim) then
				Sim.setRadius(sim, Config.Ball.GiantRadius)
			end
		elseif p.size == "Shrink" then
			Sim.setRadius(sim, Config.Ball.ShrinkRadius)
		elseif p.size == "Normal" then
			Sim.setRadius(sim, Config.Ball.Radius)
		end
		if (p.state == "Plunger" and sim.state ~= "Plunger") or sim.state == "Off" or sim.state == "Draining" then
			Sim.placeInPlunger(sim, 0)
		elseif p.state == "Play" and sim.state == "Held" then
			-- the server no longer holds us (a missed GulpSpit / RexRescue): drop out where we are
			Sim.release(sim, sim.x, sim.y, 0, 0)
		end
		Camera.setMode("Play")
	end)
	Bus.On("KickbackArmed", function(p)
		local armed = p.armed == true
		Sim.setRules(sim, { kickbackL = armed, kickbackR = armed, kickbackUnlimited = p.unlimited == true })
		Ctx.kickbackArmed = armed
		Ctx.kickbackSilent = p.silent == true
	end)
	Bus.On("LaneState", function(p)
		if type(p.lit) == "table" then
			for i = 1, 4 do
				Ctx.laneLit[i] = p.lit[i] == true
			end
		end
		Ctx.multiplier = num(p.multiplier, Ctx.multiplier)
	end)
	Bus.On("Gulp", function(p)
		-- QA-10: the server holds the ball whatever our latency says (a just-launched ball, a Ramp entry); only a ball
		-- that is gone (Off, Draining) or inside the Nest sequence (Tunnel, Nest) ignores it
		local st = sim.state
		if isMe(p.victim) and st ~= "Off" and st ~= "Draining" and st ~= "Tunnel" and st ~= "Nest" then
			Sim.hold(sim, "Held", num(p.x, sim.x), num(p.y, sim.y))
		end
	end)
	local function releaseFrom(p: { [string]: any })
		if sim.state == "Held" then
			Sim.release(sim, num(p.x, sim.x), num(p.y, sim.y), num(p.vx, 0), num(p.vy, 0))
		end
	end
	Bus.On("GulpSpit", function(p)
		if isMe(p.victim) then
			releaseFrom(p)
		end
	end)
	Bus.On("RexRescue", function(p)
		if isMe(p.rescued) then
			releaseFrom(p)
		end
	end)
	Bus.On("Impulse", function(p)
		local mode = if p.mode == "set" then "set" else "add"
		Sim.impulse(sim, num(p.vx, 0), num(p.vy, 0), mode)
	end)
	local B = Config.Ball
	Bus.On("PotionGrow", function(p)
		if isMe(p.player) then
			Sim.setRadius(sim, B.GiantRadius)
		end
	end)
	Bus.On("PotionMegaGrow", function(p)
		if isMe(p.player) then
			Sim.setRadius(sim, B.MegaGiantRadius)
		end
	end)
	Bus.On("PotionShrink", function(p)
		if isMe(p.player) then
			Sim.setRadius(sim, B.ShrinkRadius)
		end
	end)
	Bus.On("SizeEnd", function(p)
		if isMe(p.player) then
			Sim.setRadius(sim, B.Radius)
		end
	end)
	Bus.On("BallReset", function()
		if Ctx.inGame then
			Sim.placeInPlunger(sim, 0)
		end
	end)
	Bus.On("NestEnter", function()
		Nest.onEnter()
	end)
	Bus.On("NestDenied", function()
		Nest.onDenied()
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Per-frame game-flow duties: plunger idle, the verdict timeout, the slow-motion clock
---------------------------------------------------------------------------------------------------------------------
local idlePrompted = false
local function flowUpdate(dt: number)
	local sim = Ctx.sim
	local P = Config.Plunger
	-- plunger idle (GDD 8.2): 8 s prompt; 20 s auto-launch only if there was input in the last 90 s
	if sim.state == "Plunger" and Ctx.inGame and sim.t >= sim.inputLockedUntil and not sim.charging then
		Ctx.plungerIdle += dt
		if Ctx.plungerIdle >= P.IdlePromptTime and not idlePrompted then
			idlePrompted = true
			Bus.Fire("PlungerIdle", {})
			TouchControls.pulse(P.AutoLaunchTime - P.IdlePromptTime)
		end
		if Ctx.plungerIdle >= P.AutoLaunchTime and os.clock() - Ctx.lastInputAt <= P.AutoLaunchRecentInput then
			Ctx.plungerIdle = 0
			Sim.launch(sim, P.AutoLaunchCharge, true)
		end
	else
		Ctx.plungerIdle = 0
		idlePrompted = false
	end
	-- verdict timeout: no BallSave / BallReady / GameOver after a Drain -> Resync (repeats every timeout)
	if sim.state == "Draining" then
		local at = Ctx.drainAt
		if at and os.clock() - at >= Config.Game.VerdictTimeout then
			Ctx.drainAt = os.clock()
			Ctx.play("Resync")
		end
	end
	-- QA-09 held timeout: no GulpSpit / RexRescue Rex.GulpHold + 3 s into a hold -> Resync (repeats every 3 s)
	if sim.state == "Held" then
		local since = Ctx.heldAt
		if not since then
			Ctx.heldAt = os.clock()
		elseif os.clock() - since >= Config.Rex.GulpHold + 3 then
			Ctx.heldAt = os.clock() - Config.Rex.GulpHold
			Ctx.play("Resync")
		end
	else
		Ctx.heldAt = nil
	end
	-- the slow-motion lag of the view clock decays back to real time at 0.5 s per s
	if Ctx.timeScale < 1 then
		Ctx.viewLag += dt * (1 - Ctx.timeScale)
	elseif Ctx.viewLag > 0 then
		Ctx.viewLag = math.max(0, Ctx.viewLag - dt * 0.5)
	end
	if Ctx.timeScaleUntil and os.clock() >= Ctx.timeScaleUntil then
		Ctx.timeScaleUntil = nil
		Ctx.timeScale = 1
	end
end

local function frame(dt: number)
	if dt <= 0 or dt ~= dt then
		return
	end
	dt = math.min(dt, 0.1)
	local frameServerNow = Ctx.serverNow()
	stage("input", function()
		Input.update(dt)
	end)
	stage("sim", function()
		Sim.advance(Ctx.sim, dt * Ctx.timeScale)
	end)
	stage("reporter", function()
		Reporter.process(Sim.takeEvents(Ctx.sim), frameServerNow)
		Reporter.update(dt)
	end)
	stage("flow", function()
		flowUpdate(dt)
	end)
	stage("nest", function()
		Nest.update(dt)
	end)
	stage("ownOrb", function()
		Orbs.updateOwn(dt)
	end)
	stage("flippers", function()
		Flippers.update(dt)
	end)
	stage("props", function()
		Props.update(dt)
	end)
	stage("touch", function()
		TouchControls.update(dt)
	end)
	stage("remoteOrbs", function()
		Orbs.updateRemote(dt)
	end)
	for _, fn in table.clone(frameFns) do
		local ok, err = pcall(fn, dt)
		if not ok then
			Ctx.warnOnce("onframe", "OnFrame subscriber failed: " .. tostring(err))
		end
	end
	stage("camera", function()
		Camera.update(dt)
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Join sequence (contract 8.1 / 8.2)
---------------------------------------------------------------------------------------------------------------------
local function requestPlay()
	for _ = 1, 15 do
		if Ctx.inGame then
			return
		end
		local hub = Ctx.remote("Hub", 10)
		if hub and hub:IsA("RemoteFunction") then
			local ok, res = pcall(function()
				return (hub :: RemoteFunction):InvokeServer("Play")
			end)
			if ok and type(res) == "table" and (res.ok == true or res.reason == "InGame") then
				return
			end
		end
		task.wait(1)
	end
	Ctx.warnOnce("play", "Hub(Play) did not start a game; showing the hub")
	if not Ctx.inGame then
		Camera.setMode("Hub")
		Bus.Fire("ShowHub", {})
	end
end

local function joinSequence()
	local player = Ctx.player
	local deadline = os.clock() + 15
	while player:GetAttribute("DataReady") ~= true and os.clock() < deadline do
		task.wait(0.2)
	end
	if Ctx.inGame then
		return
	end
	local gamesPlayed = player:GetAttribute("GamesPlayed")
	local game1 = player:GetAttribute("Game1") == true or gamesPlayed == 0 or gamesPlayed == nil
	if game1 then
		Intro.play("First", function()
			if not Ctx.inGame then
				Camera.setMode("Play")
				task.spawn(requestPlay)
			end
		end)
	else
		Intro.play("Return", function()
			if not Ctx.inGame then
				Camera.setMode("Hub")
				Bus.Fire("ShowHub", {})
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------------------------------------------------
function TableClient.Start()
	if started then
		return
	end
	started = true
	Ctx.setup(Bus)
	-- client-local FX folders
	local fx = Workspace:FindFirstChild("ClientFX")
	if not fx then
		fx = Instance.new("Folder")
		fx.Name = "ClientFX"
		fx.Parent = Workspace
	end
	for _, name in { "Orbs", "Avatars", "Ghosts", "Prints", "Flasks", "Fx" } do
		if not (fx :: Instance):FindFirstChild(name) then
			local f = Instance.new("Folder")
			f.Name = name
			f.Parent = fx
		end
	end
	Ctx.fx = fx :: Folder
	-- one pcall'd stage per module, so one failing module never stops the others
	stage("init:Input", Input.init)
	stage("init:TouchControls", TouchControls.init)
	stage("init:Camera", Camera.init)
	stage("init:Orbs", Orbs.init)
	stage("init:Flippers", Flippers.init)
	stage("init:Props", Props.init)
	stage("init:Reporter", Reporter.init)
	stage("init:Nest", Nest.init)
	stage("init:Intro", Intro.init)
	connectServerEvents()
	RunService:BindToRenderStep("BTP_Table", Enum.RenderPriority.Camera.Value, frame)
	task.spawn(joinSequence)
end

function TableClient.GetBall(): { [string]: any }
	local s = Ctx.sim
	return {
		x = s.x,
		y = s.y,
		vx = s.vx,
		vy = s.vy,
		radius = s.radius,
		state = s.state,
		inGame = Ctx.inGame,
		charging = s.charging,
		charge = s.charge,
		skillWindow = if s.rules.skillWindow then { s.rules.skillWindow[1], s.rules.skillWindow[2] } else nil,
	}
end

function TableClient.GetRemoteBall(userId: number): { [string]: any }?
	return Orbs.getRemoteBall(userId)
end

function TableClient.GetOrbPart(userId: number?): BasePart?
	return Orbs.getOrbPart(userId)
end

function TableClient.OnFrame(fn: (number) -> ()): () -> ()
	table.insert(frameFns, fn)
	return function()
		local i = table.find(frameFns, fn)
		if i then
			table.remove(frameFns, i)
		end
	end
end

function TableClient.SetTimeScale(scale: number, seconds: number?)
	if type(scale) ~= "number" or scale ~= scale then
		return
	end
	Ctx.timeScale = math.clamp(scale, 0.05, 2)
	if type(seconds) == "number" and seconds > 0 then
		Ctx.timeScaleUntil = os.clock() + seconds
	else
		Ctx.timeScaleUntil = nil
	end
end

function TableClient.GetViewTime(): number
	return Ctx.serverNow() - Config.Net.InterpDelay - Ctx.viewLag
end

function TableClient.SetAttractor(x: number, y: number, range: number, accel: number)
	Sim.setAttractor(Ctx.sim, x, y, range, accel)
end

function TableClient.ClearAttractor()
	Sim.clearAttractor(Ctx.sim)
end

function TableClient.SetCameraMode(mode: string)
	Camera.setMode(mode)
end

function TableClient.Shake(amplitude: number, seconds: number)
	Camera.shake(amplitude, seconds)
end

function TableClient.Punch(fovDeg: number, seconds: number)
	Camera.punch(fovDeg, seconds)
end

function TableClient.SetRumble(c: number)
	Camera.setRumble(c)
end

function TableClient.IsTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function TableClient.SetInputEnabled(enabled: boolean)
	Ctx.inputEnabled = enabled == true
	if not Ctx.inputEnabled then
		Input.releaseAll()
	end
	TouchControls.setEnabled(Ctx.inputEnabled)
end

-- read-only access for sibling modules (Hunt reads the sim through GetBall; this is for diagnostics only)
TableClient._wire = Wire
TableClient._layout = Layout
TableClient._players = Players

return TableClient
