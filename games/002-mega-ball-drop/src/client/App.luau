--!strict
--[[
	App: wires the Mega Ball Drop client (ui-engineer). Main.client.luau only calls App.Start().
	Order: sound + kit UI -> remotes (GameEvent, Fx) -> world/fall modules -> HUD -> Robux store, tools, invite,
	daily strip, GOALS board, floor buying, height map, the climb environment -> tutorial -> GameSync.
]]

local Ctx = require(script.Parent.Ctx)
local Content = Ctx.Content
local Kit = Ctx.Lib:WaitForChild("Kit")
local KitUI = Kit:WaitForChild("UI")
local Sfx = require(Ctx.Lib:WaitForChild("Sfx")) :: any
local KitClient = require(KitUI:WaitForChild("Client")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any

local Machine = require(script.Parent.Machine)
local Rings = require(script.Parent.Rings)
local Home = require(script.Parent.Home)
local Stations = require(script.Parent.Stations)
local Abilities = require(script.Parent.Abilities)
local Slide = require(script.Parent.Slide)
local Events = require(script.Parent.Events)
local Supersize = require(script.Parent.Supersize)
local KitDaily = require(KitUI:WaitForChild("Daily")) :: any
local KitBoard = require(KitUI:WaitForChild("Leaderboard")) :: any
local Format = require(KitUI:WaitForChild("Format")) :: any
local Balls = require(script.Parent.Fall.Balls)
local Fx = require(script.Parent.Fall.Fx)
local Tally = require(script.Parent.Fall.Tally)
local Camera = require(script.Parent.Fall.Camera)
local Drop = require(script.Parent.Fall.Drop)
local Carry = require(script.Parent.Carry)
local Rail = require(script.Parent.Rail)
local Upgrades = require(script.Parent.Upgrades)
local Hud = require(script.Parent.Hud)
local Tutorial = require(script.Parent.Tutorial)
local Store = require(script.Parent.Store)
local Tools = require(script.Parent.Tools)
local Invite = require(script.Parent.Invite)
local DailyStrip = require(script.Parent.DailyStrip)
local Environment = require(script.Parent.Environment)
local Elements = require(script.Parent.Elements)
local SpeedFeel = require(script.Parent.SpeedFeel)
local FloorBuy = require(script.Parent.FloorBuy)
local HeightMap = require(script.Parent.HeightMap)
local Goals = require(script.Parent.Goals)

local App = {}

local function setState(s: any)
	if type(s) == "table" then
		Ctx.state = s
		Ctx.emit("State", s)
	end
end

local syncing = false
local lastSync = 0
local function sync()
	if syncing or os.clock() - lastSync < 0.6 then
		return
	end
	syncing = true
	lastSync = os.clock()
	task.spawn(function()
		local remote = Ctx.remote("GameSync")
		if remote and remote:IsA("RemoteFunction") then
			for _ = 1, 10 do
				local ok, res = pcall(function()
					return (remote :: RemoteFunction):InvokeServer()
				end)
				if ok and type(res) == "table" then
					setState(res)
					break
				end
				task.wait(1.5)
			end
		end
		syncing = false
	end)
end

local function listen()
	task.spawn(function()
		local ge = Ctx.remote("GameEvent")
		if ge and ge:IsA("RemoteEvent") then
			ge.OnClientEvent:Connect(function(name: any, payload: any)
				if type(name) ~= "string" then
					return
				end
				if name == "State" then
					setState(payload)
				end
				Ctx.emit("GE:" .. name, payload)
			end)
		end
	end)
	task.spawn(function()
		local fx = Ctx.remote("Fx")
		if fx and fx:IsA("RemoteEvent") then
			fx.OnClientEvent:Connect(function(name: any, payload: any)
				if type(name) == "string" then
					Ctx.emit("Fx:" .. name, payload)
				end
			end)
		end
	end)
end

function App.Start()
	Sfx.Init(if type(Ctx.AudioIds) == "table" then Ctx.AudioIds else {})
	local kitCtx = {
		theme = Ctx.KitTheme,
		sound = function(name: string)
			Sfx.Play(name, { volume = 0.5 })
		end,
	}
	Widgets.init(kitCtx)
	Feedback.Start(kitCtx, { shake = not Ctx.reducedMotion() })
	-- The kit panels' context (Shop, Daily, Leaderboard): Kit words + this game's challenge texts.
	local words = table.clone(Content.Kit)
	words.Challenges = Content.Challenges
	Ctx.kit = {
		client = KitClient,
		theme = Ctx.KitTheme,
		content = Format.content(words),
		fx = Feedback,
		sound = kitCtx.sound,
		hudScreen = Widgets.screen("MBDKitHud", 5, false),
	}
	task.spawn(function()
		pcall(KitClient.Start)
	end)

	listen()
	Machine.Start()
	Balls.Start()
	Rings.setClock(Balls.renderTime)
	Rings.Start()
	Elements.Start()
	Home.Start()
	Fx.Start()
	Tally.Start()
	Camera.Start()
	Drop.Start()
	Carry.Start()
	Rail.Start()
	Upgrades.Start()
	Hud.Start()
	Stations.Start()
	Abilities.Start()
	Slide.Start()
	Events.Start()
	Supersize.Start()
	Store.Start()
	Tools.Start()
	Invite.Start()
	DailyStrip.Start()
	Goals.Start()
	FloorBuy.Start()
	HeightMap.Start()
	Environment.Start()
	SpeedFeel.Start()
	task.spawn(function()
		-- Kit Daily only for its challenge/coin toasts; the streak panel itself is DailyStrip (auto-opens once).
		-- Then the Biggest Drops wall.
		local okD, errD = pcall(KitDaily.Start, Ctx.kit, { autoOpen = false })
		if not okD then
			warn("[MBD] Kit Daily: " .. tostring(errD))
		end
		local okB, errB = pcall(KitBoard.Start, Ctx.kit, { phases = {}, surface = false })
		if not okB then
			warn("[MBD] Kit Leaderboard: " .. tostring(errB))
			return
		end
		local world = workspace:WaitForChild("World", 60)
		local face = world and world:FindFirstChild("BoardFace", true)
		if not face then
			local lobby = world and world:WaitForChild("KitLobby", 30)
			face = lobby and lobby:FindFirstChild("BoardFace", true)
		end
		if face and face:IsA("BasePart") then
			pcall(KitBoard.Surface, face, { source = "Top", rows = 10, title = Content.Signs.BoardTitle })
		end
	end)
	Tutorial.Start()

	Ctx.on("Resync", sync)
	sync()
	Sfx.PlayMusic("Main", { volume = 0.35 })
end

return App
