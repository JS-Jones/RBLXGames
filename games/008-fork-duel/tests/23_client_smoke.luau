--!strict
-- 23_client_smoke (ui-engineer): the REAL client modules on a headless server, driven by the real Sim and Bot.
-- A full scripted match: App seated at Table1 side 1 (its input is a bot's, fed through App's own input path and
-- sent with seq numbers), the sim's snapshots and events recorded and fed back like the remotes would, every frame
-- rendered (forks, cake, rings, Fx, camera, HUD) and the arms posed on an R15 and an R6 rig. Checks: no errors, every
-- phase seen, the predicted fork tracks the server's, the HUD score / timer / grip / hints follow the match, the
-- results card with Rematch, and a watcher (not seated) draws the same table.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local LogService = game:GetService("LogService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local World = require(game.ServerScriptService.Server.World) :: any
local Sim = require(RS.Shared.Duel.Sim) :: any
local Bot = require(RS.Shared.Duel.Bot) :: any
local Content = require(RS.Shared.Content) :: any
local App = require(Client.App) :: any
local Avatar = require(Client.Avatar) :: any
local TableView = require(Client.TableView) :: any
local Style = require(Client.Style) :: any

local errors: { string } = {}
LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
	if kind == Enum.MessageType.MessageError then
		table.insert(errors, msg)
	end
end)

World.Build()
local tables = workspace.World.Tables
local model = tables.Table1 :: Model

local function newApp(seatedTouch: boolean?): (any, any)
	local holder = Instance.new("Folder")
	holder.Name = "TestClient"
	holder.Parent = workspace
	local gui = Instance.new("Folder")
	gui.Parent = holder
	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	cam.Parent = holder
	local log = { sent = {}, actions = {}, controls = {} }
	local app = App.new({
		gui = gui,
		camera = cam,
		viewParent = holder,
		viewport = Vector2.new(844, 390),
		touch = seatedTouch == true,
		send = function(seq, x, z, hold)
			log.last = { seq = seq, x = x, z = z, hold = hold }
			table.insert(log.sent, seq)
		end,
		action = function(a)
			table.insert(log.actions, a)
		end,
		controls = function(on)
			table.insert(log.controls, on)
		end,
		wins = function()
			return 4
		end,
	})
	return app, log
end

local function rig(kind: Enum.HumanoidRigType, name: string): Model?
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), kind)
	end)
	if ok and m and (m:FindFirstChild("RightShoulder", true) or m:FindFirstChild("Right Shoulder", true)) then
		m.Name = name
		return m
	end
	if kind == Enum.HumanoidRigType.R15 then
		-- a headless server can't load R15 body parts: the bots' part-built R15 rig has the same joints
		local BotBody = require(game.ServerScriptService.Server.Game.BotBody) :: any
		local b = BotBody.build(name, 3)
		return b
	end
	return nil
end

test("23 Avatar: R15 and R6 arms reach for the fork grip and the body leans", function()
	local tried = 0
	for _, which in { "R15", "R6", "BotR15" } do
		local kind = if which == "R6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
		local m = if which == "BotR15" then (require(game.ServerScriptService.Server.Game.BotBody) :: any).build("Bot", 3) else rig(kind, "Rig" .. which)
		if not m then
			print("23: no " .. kind.Name .. " rig from a description on this server; using BotBody for R15 only")
			continue
		end
		tried += 1
		m.Parent = workspace
		m:PivotTo(CFrame.new(0, 50, 0))
		-- Motor6D rigs pose anchored; AnimationConstraint rigs (newer avatars) need physics: hold only the root
		local constraints = m:FindFirstChildWhichIsA("AnimationConstraint", true) ~= nil
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = (not constraints) or d.Name == "HumanoidRootPart"
			end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = true
		end
		print("23 " .. which .. " joints: " .. (if constraints then "AnimationConstraint" else "Motor6D"))
		local r = Avatar.rig(m)
		expect(r ~= nil and r.kind == kind.Name, which .. ": rig found")
		-- the grip: in front of the right shoulder, the way the seated duellist reaches for the fork
		local arm = r.arms.Right
		local jm = arm.motor
		local J = jm.Part0.CFrame * jm.C0
		local front = (r.root :: BasePart).CFrame
		local target = J.Position + front.LookVector * 1.6 + front.UpVector * 0.2
		local want = (target - J.Position).Unit
		local restWorld = J:VectorToWorldSpace(arm.rest)
		local before = math.deg(math.acos(math.clamp(restWorld:Dot(want), -1, 1)))
		Avatar.pose(r, target, target - front.RightVector * 1.2, 0.8, 0.5)
		if constraints then
			-- a headless server doesn't run the Animator on this rig, so the engine IK can't be watched moving here:
			-- check that it is set up on the right chain and aimed at the grip (the motion is a real-player check)
			local ik = r.ik and r.ik.Right
			expect(ik ~= nil and ik.ik.Enabled and ik.ik.EndEffector == m:FindFirstChild("RightHand") and (ik.target.Position - target).Magnitude < 1e-3,
				which .. ": IKControl on the arm, aimed at the grip")
		else
			-- the joint rotation we wrote points the arm (joint -> hand) straight at the grip
			local posed = J:VectorToWorldSpace(jm.inst.Transform:VectorToWorldSpace(arm.rest))
			local after = math.deg(math.acos(math.clamp(posed:Dot(want), -1, 1)))
			print(string.format("23 %s: arm %.1f deg -> %.1f deg off the grip", which, before, after))
			expect(before > 20 and after < 2, which .. string.format(": the arm turns to the grip (%.1f -> %.1f deg)", before, after))
			local lean = (r.lean :: any).inst.Transform
			expect(lean ~= CFrame.identity, which .. ": the body leans")
		end
		expect(r.lean ~= nil and r.neck ~= nil, kind.Name .. ": lean and nod joints found")
		Avatar.reset(r)
		expect(r.ik == nil, which .. ": reset removes our IK")
		m:Destroy()
	end
	expect(tried >= 1, "at least one avatar rig was built")
end)

-- one scripted match; returns the record. stop(phase, sim) -> true ends early.
local function play(app: any, log: any, seed: number, watcher: any?, stop: ((any) -> boolean)?): any
	local sim = Sim.new(nil, seed)
	local b1 = Bot.new(Bot.params(0.8), seed)
	local b2 = Bot.new(Bot.params(0.5), seed + 1)
	local rec = { snaps = 0, phases = {}, events = {}, maxErr = 0, errN = 0, errSum = 0, steps = 0, over = false, winner = 0, dotsOk = true }
	-- a couple of frames waiting first (the bot countdown)
	for _ = 1, 30 do
		App.state(app, model, Sim.snapshot(sim), nil)
		App.frame(app, 1 / 60)
	end
	rec.waitingText = app.hud.statusLabel.Text
	Sim.start(sim)
	local overFrames = 0
	for step = 1, 60 * 240 do
		rec.steps = step
		local x1, z1, h1 = Bot.think(b1, sim, 1)
		local x2, z2, h2 = Bot.think(b2, sim, 2)
		app.feed = { x = x1, z = z1, hold = h1 }
		App.frame(app, 1 / 60)
		App.pose(app)
		local l = log.last
		if l then
			Sim.setInput(sim, 1, l.x, l.z, l.hold)
		end
		Sim.setInput(sim, 2, x2, z2, h2)
		Sim.step(sim)
		for _, ev in Sim.takeEvents(sim) do
			rec.events[ev.type] = (rec.events[ev.type] or 0) + 1
			App.handle(app, model, ev)
			if watcher then
				App.handle(watcher, model, ev)
			end
			if ev.type == "MatchOver" then
				rec.winner = ev.side
			end
		end
		rec.phases[sim.phase] = true
		if step % 2 == 0 then
			local snap = Sim.snapshot(sim)
			rec.snaps += 1
			App.state(app, model, snap, l and l.seq)
			if watcher then
				App.state(watcher, model, snap, nil)
				App.frame(watcher, 1 / 30)
			end
		end
		-- the predicted fork vs the server's (unhooked, in play)
		local f = sim.forks[1]
		if sim.phase == "play" and not f.hooked and app.own then
			local e = math.sqrt((app.own.fork.x - f.x) ^ 2 + (app.own.fork.z - f.z) ^ 2)
			rec.maxErr = math.max(rec.maxErr, e)
			rec.errSum += e
			rec.errN += 1
		end
		if step % 30 == 0 and sim.phase == "play" then
			-- the HUD's dots show the score
			local on = 0
			for _, d in app.hud.dots[1] do
				if d.BackgroundColor3 == Style.side(1) then
					on += 1
				end
			end
			if on ~= sim.score[1] then
				rec.dotsOk = false
			end
			rec.timerText = app.hud.timer.Text
		end
		if stop and stop(sim) then
			rec.sim = sim
			return rec
		end
		if sim.phase == "over" then
			overFrames += 1
			if overFrames > 150 then
				rec.over = true
				break
			end
		end
	end
	rec.sim = sim
	return rec
end

test("23 a full scripted match through the real client: no errors, every phase, prediction, HUD, results", function()
	local app, log = newApp(true)
	local watcher = newApp(false)
	App.seat(app, model, 1)
	expect(app.seated and app.seated.side == 1, "seated")
	expect(log.controls[1] == false, "the movement controls are turned off while seated")
	expect(app.hud.stabButton.Visible, "touch: the STAB button shows")
	local rec = play(app, log, 4242, watcher)
	print(string.format("23 match: %d steps, %d snapshots, winner %d, score %d-%d, prediction error max %.2f avg %.3f, events %s",
		rec.steps, rec.snaps, rec.winner, rec.sim.score[1], rec.sim.score[2], rec.maxErr, rec.errSum / math.max(rec.errN, 1),
		game:GetService("HttpService"):JSONEncode(rec.events)))
	expect(string.find(rec.waitingText, Content.Hud.Waiting, 1, true) ~= nil, "waiting text with the bot countdown: " .. rec.waitingText)
	expect(rec.over and rec.winner ~= 0, "the match finished")
	for _, ph in { "countdown", "play", "point", "over" } do
		expect(rec.phases[ph], "phase seen: " .. ph)
	end
	expect((rec.events.Hook or 0) > 0 and (rec.events.Score or 0) >= 3, "hooks and scores happened")
	expect(rec.maxErr < 1.5, string.format("the predicted fork stays within 1.5 studs of the server's (max %.2f)", rec.maxErr))
	expect(#log.sent > 100 and #log.sent < rec.steps / 1.5, "inputs sent at ~30/s: " .. #log.sent)
	expect(rec.dotsOk, "the score dots matched the score")
	-- results
	expect(app.results and app.hud.resultsFrame.Visible, "the results card is up")
	local win = rec.winner == 1
	expect(app.hud.resultTitle.Text == (if win then Content.Results.Win else Content.Results.Lose), "the right title: " .. app.hud.resultTitle.Text)
	expect(app.hud.resultScore.Text == string.format(Content.Results.Score, rec.sim.score[1], rec.sim.score[2]), "the score line")
	expect(not app.hud.stabButton.Visible, "no STAB button over the results")
	app.hud.onRematch()
	expect(log.actions[#log.actions] == "rematch" and app.hud.rematch.Text == Content.Results.WaitingRematch, "Rematch sends and waits")
	-- the rematch starts: the card goes away
	local sim = rec.sim
	Sim.start(sim)
	for _ = 1, 20 do
		Sim.step(sim)
		App.state(app, model, Sim.snapshot(sim), nil)
		App.frame(app, 1 / 60)
	end
	expect(not app.hud.resultsFrame.Visible and not app.results, "the results card hides when the rematch counts down")
	-- hints: done once, never again
	expect(app.hints.seen.Aim and app.hints.seen.Stab, "the aim and stab hints were completed")
	-- views drew the table, for the player and the watcher
	local v = app.views[model]
	expect(v and v.cake and v.forks[1].Parent and v.forks[2].Parent, "forks and cake drawn")
	local wv = watcher.views[model]
	expect(wv and wv.cake ~= nil, "the watcher draws the same table")
	expect(#app.errors == 0, "render errors: " .. table.concat(app.errors, "; "))
	expect(#errors == 0, "client errors: " .. table.concat(errors, " | "))
	App.unseat(app)
end)

test("23 the drawn fork's tip follows the predicted fork and the camera looks down the table", function()
	local app, log = newApp(false)
	App.seat(app, model, 2)
	local sim = Sim.new(nil, 7)
	Sim.start(sim)
	for _ = 1, 60 * 5 do
		app.feed = { x = 2, z = 3, hold = false }
		App.frame(app, 1 / 60)
		local l = log.last
		if l then
			Sim.setInput(sim, 2, l.x, l.z, l.hold)
		end
		Sim.step(sim)
		Sim.takeEvents(sim)
		App.state(app, model, Sim.snapshot(sim), l and l.seq)
	end
	local v = app.views[model]
	local tip = TableView.tip(v, 2)
	local localTip = model.PrimaryPart.CFrame:PointToObjectSpace(tip)
	expect(math.abs(localTip.X - 2) < 0.3 and math.abs(localTip.Z - 3) < 0.3, string.format("tip at (%.2f, %.2f)", localTip.X, localTip.Z))
	local cam: Camera = app.cam.camera
	local camLocal = model.PrimaryPart.CFrame:ToObjectSpace(cam.CFrame)
	expect(camLocal.Position.Z > 12 and camLocal.LookVector.Z < -0.5, "side 2's camera sits behind +z and looks towards -z")
	App.unseat(app)
	expect(cam.CameraType == Enum.CameraType.Custom and cam.FieldOfView == 70, "camera restored")
end)
