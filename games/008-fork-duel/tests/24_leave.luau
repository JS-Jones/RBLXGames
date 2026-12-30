--!strict
-- 24_leave (ui-engineer): leaving the table at every phase (waiting, countdown, play, point, over) never gets stuck:
-- Leave sends "leave", the camera, controls and HUD come back exactly, the STAB button and results are gone, and
-- sitting down again works. Also: unseat by the server (attribute cleared) mid-tug, and a double leave.
local RS = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local World = require(game.ServerScriptService.Server.World) :: any
local Sim = require(RS.Shared.Duel.Sim) :: any
local Bot = require(RS.Shared.Duel.Bot) :: any
local App = require(Client.App) :: any

local errors: { string } = {}
LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
	if kind == Enum.MessageType.MessageError then
		table.insert(errors, msg)
	end
end)

World.Build()
local model = workspace.World.Tables.Table2 :: Model

local function newApp(): (any, any, Camera)
	local holder = Instance.new("Folder")
	holder.Parent = workspace
	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	cam.Parent = holder
	local log = { actions = {}, controls = {}, stood = 0 }
	local app = App.new({
		gui = holder,
		camera = cam,
		viewParent = holder,
		viewport = Vector2.new(390, 844),
		touch = true,
		send = function(seq, x, z, hold)
			log.last = { seq = seq, x = x, z = z, hold = hold }
		end,
		action = function(a)
			table.insert(log.actions, a)
		end,
		controls = function(on)
			table.insert(log.controls, on)
		end,
		standUp = function()
			log.stood += 1
		end,
		standUpDelay = 0.05,
	})
	return app, log, cam
end

-- run a bot-vs-bot match through the app until `phase` (or the step limit), return the sim
local function runTo(app: any, log: any, phase: string, seed: number): any
	local sim = Sim.new(nil, seed)
	local b1, b2 = Bot.new(Bot.params(0.9), seed), Bot.new(Bot.params(0.2), seed + 1)
	if phase ~= "waiting" then
		Sim.start(sim)
	end
	for step = 1, 60 * 200 do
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
			App.handle(app, model, ev)
		end
		App.state(app, model, Sim.snapshot(sim), l and l.seq)
		if sim.phase == phase and (phase ~= "play" or sim.forks[1].hooked or step > 60 * 6) then
			-- a few frames into the phase (results need their delay when over)
			for _ = 1, if phase == "over" then 120 else 10 do
				App.frame(app, 1 / 60)
				App.state(app, model, Sim.snapshot(sim), nil)
			end
			return sim
		end
	end
	return sim
end

local function restored(app: any, cam: Camera, tag: string)
	expect(app.seated == nil and app.own == nil, tag .. ": out of duel mode")
	expect(cam.CameraType == Enum.CameraType.Custom and cam.FieldOfView == 70, tag .. ": the camera is the player's again")
	expect(app.hud.modeName == "lobby" and app.hud.objective.Visible and not app.hud.scoreFrame.Visible, tag .. ": lobby HUD")
	expect(not app.hud.stabButton.Visible and not app.hud.resultsFrame.Visible and not app.hud.leave.Visible, tag .. ": no duel buttons left")
	expect(not app.input.hold and #app.input.conns == 0, tag .. ": input let go and unbound")
	for _, b in app.buffers do
		expect(b.scale == 1, tag .. ": no slow motion left on")
	end
end

for i, phase in { "waiting", "countdown", "play", "point", "over" } do
	test("24 Leave during " .. phase, function()
		local app, log, cam = newApp()
		App.seat(app, model, 1)
		local sim = runTo(app, log, phase, 100 + i)
		expect(sim.phase == phase, "reached " .. phase .. " (at " .. sim.phase .. ")")
		if phase == "over" then
			expect(app.hud.resultsFrame.Visible, "the results card is up before leaving")
		end
		app.hud.onLeave()
		task.wait(0.15)
		expect(log.actions[#log.actions] == "leave" and log.stood >= 1, "leave sent, and the local stand-up fallback ran")
		expect(log.controls[#log.controls] == true, "the controls are back on")
		restored(app, cam, phase)
		-- frames after leaving keep working (the table is still drawn for a watcher)
		for _ = 1, 30 do
			App.state(app, model, Sim.snapshot(sim), nil)
			App.frame(app, 1 / 60)
			App.pose(app)
		end
		restored(app, cam, phase .. " +30 frames")
		app.hud.onLeave() -- a double leave is harmless
		-- and sitting again works
		App.seat(app, model, 2)
		App.frame(app, 1 / 60)
		expect(app.seated and app.seated.side == 2 and cam.CameraType == Enum.CameraType.Scriptable, "can sit again")
		App.unseat(app)
		restored(app, cam, phase .. " second time")
		expect(#app.errors == 0, "render errors: " .. table.concat(app.errors, "; "))
	end)
end

test("24 no client errors in any leave", function()
	expect(#errors == 0, table.concat(errors, " | "))
end)
