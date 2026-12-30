--!strict
-- 25_full_stack (ui-engineer): the real client App against the real server Game (manual mode, a stand-in player):
-- sit at Table3 -> "waiting" with the bot countdown -> a bot sits -> 3-2-1 -> a whole match (our input from a bot
-- brain, sent through App's own input path to Game.HandleInput with seq numbers; the server's own snapshots and
-- events fed back exactly as the remotes deliver them) -> results -> Rematch -> the bot accepts -> a new countdown
-- -> Leave -> the server stands us up and the client is back in the lobby. No errors anywhere.
local RS = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Game = require(game.ServerScriptService.Server.Game) :: any
local Bot = require(RS.Shared.Duel.Bot) :: any
local Content = require(RS.Shared.Content) :: any
local App = require(Client.App) :: any
local T = Game.Test

local errors: { string } = {}
LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
	if kind == Enum.MessageType.MessageError then
		table.insert(errors, msg)
	end
end)

Game.Start({ manual = true })
local TABLE = 3
local model = workspace.World.Tables["Table" .. TABLE] :: Model

test("25 one complete match against a bot, through the real server, to Rematch and Leave", function()
	local p = T.fake("Tester25")
	local holder = Instance.new("Folder")
	holder.Parent = workspace
	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	cam.Parent = holder
	local inputsOk, inputsSent = 0, 0
	local app = App.new({
		gui = holder,
		camera = cam,
		viewParent = holder,
		viewport = Vector2.new(1366, 768),
		touch = false,
		send = function(seq, x, z, hold)
			inputsSent += 1
			if T.input(p, seq, x, z, hold) then
				inputsOk += 1
			end
		end,
		action = function(a)
			T.action(p, a)
		end,
		wins = function()
			local w = p:GetAttribute("Wins")
			return if type(w) == "number" then w else 0
		end,
	})
	local ctl = T.ctl(TABLE)
	local brain = Bot.new(Bot.params(0.9), 25)
	local seen = { phases = {}, events = {}, status = {} }

	-- one 1/60 frame of the whole stack; the client follows the server's DuelTable attribute like App.Start does
	local function frame()
		local id = p:GetAttribute("DuelTable")
		if type(id) == "number" and id == TABLE and not app.seated then
			App.seat(app, model, p:GetAttribute("DuelSide"))
		elseif (id == 0 or id == nil) and app.seated then
			App.unseat(app)
		end
		local side = p:GetAttribute("DuelSide")
		if app.seated and (side == 1 or side == 2) then
			local x, z, hold = Bot.think(brain, ctl.sim, side)
			app.feed = { x = x, z = z, hold = hold }
		end
		App.frame(app, 1 / 60)
		App.pose(app)
		T.advance(1 / 60)
		for _, m in T.sent do
			if m.tableId == TABLE then
				if m.kind == "state" then
					local s = ctl.sides[side]
					App.state(app, model, m.payload, if s then s.seq else nil)
				elseif m.kind == "event" then
					seen.events[m.payload.type] = (seen.events[m.payload.type] or 0) + 1
					App.handle(app, model, m.payload)
				end
			end
		end
		T.clearSent()
		seen.phases[ctl.sim.phase] = true
		local st = app.hud.statusLabel.Text
		if st ~= "" then
			seen.status[st] = true
		end
	end
	local function runUntil(cond: () -> boolean, seconds: number): boolean
		for _ = 1, math.floor(seconds * 60) do
			if cond() then
				return true
			end
			frame()
		end
		return cond()
	end

	expect(T.sit(p, TABLE, 1), "the server seats us")
	frame()
	expect(app.seated and app.seated.side == 1 and cam.CameraType == Enum.CameraType.Scriptable, "the client switched to duel mode")
	runUntil(function()
		return false
	end, 1)
	local waiting = app.hud.statusLabel.Text
	expect(string.find(waiting, Content.Hud.Waiting, 1, true) ~= nil and string.find(waiting, "4", 1, true) ~= nil, "waiting, bot in 4: " .. waiting)
	expect(runUntil(function()
		return ctl.sides[2] ~= nil
	end, 8), "a bot sat down opposite")
	expect(runUntil(function()
		return ctl.sim.phase == "play"
	end, 6), "the countdown ran into play")
	expect(runUntil(function()
		return app.results
	end, 240), "the match ended with the results card")
	print(string.format("25: score %d-%d, events %s, inputs %d sent / %d accepted", ctl.sim.score[1], ctl.sim.score[2],
		game:GetService("HttpService"):JSONEncode(seen.events), inputsSent, inputsOk))
	expect(inputsOk >= inputsSent * 0.95, "the server accepted our inputs")
	expect((seen.events.Result or 0) == 1 and (seen.events.MatchOver or 0) == 1, "MatchOver and Result arrived")
	expect(app.hud.resultsFrame.Visible, "results visible")
	local win = ctl.sim.score[1] > ctl.sim.score[2]
	expect(app.hud.resultTitle.Text == (if win then Content.Results.Win else Content.Results.Lose), "title " .. app.hud.resultTitle.Text)
	expect(string.find(app.hud.resultWins.Text, tostring(p:GetAttribute("Wins") or 0), 1, true) ~= nil, "wins line " .. app.hud.resultWins.Text)
	-- rematch: the bot accepts after its beat, a new countdown, the card goes away
	runUntil(function()
		return false
	end, 0.5)
	expect(string.find(app.hud.rematch.Text, Content.Results.Rematch, 1, true) ~= nil, "Rematch button with its countdown: " .. app.hud.rematch.Text)
	app.hud.onRematch()
	expect(runUntil(function()
		return ctl.sim.phase == "countdown"
	end, 5), "the rematch started")
	runUntil(function()
		return false
	end, 0.2)
	expect(not app.hud.resultsFrame.Visible and app.seated ~= nil, "results gone, still seated for the rematch")
	runUntil(function()
		return ctl.sim.phase == "play"
	end, 5)
	runUntil(function()
		return false
	end, 2)
	-- leave mid-match: the server stands us up (forfeit) and the client is back in the lobby
	app.hud.onLeave()
	expect(app.seated == nil and cam.CameraType == Enum.CameraType.Custom, "out at once")
	runUntil(function()
		return false
	end, 0.5)
	expect(p:GetAttribute("DuelTable") == 0, "the server let us go")
	expect(app.seated == nil and app.hud.modeName == "lobby", "still in the lobby (not pulled back in)")
	expect(#app.errors == 0, "render errors: " .. table.concat(app.errors, "; "))
	expect(#errors == 0, "errors: " .. table.concat(errors, " | "))
end)
