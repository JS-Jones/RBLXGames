--!strict
--[[
	App: wires the Mega Ball Drop client (ui-engineer). Main.client.luau only calls App.Start().
	Order: sound + kit UI -> remotes (GameEvent, Fx) -> world/fall modules -> HUD -> Robux store, tools, invite,
	daily strip, GOALS board, floor buying, height map, the climb environment -> tutorial -> GameSync.
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)

-- Review F3: a module that errors while loading becomes a no-op stub (with a warning) instead of breaking App.
local function safeRequire(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok and type(res) == "table" then
			return res
		end
		warn("[MBD] " .. name .. " failed to load: " .. tostring(res))
	end
	return { Start = function() end }
end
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
local Poser = require(script.Parent.Poser)
local SupersizeFx = require(script.Parent.SupersizeFx)
local PadGlow = require(script.Parent.PadGlow)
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
local Tags = require(script.Parent.Tags)
local Guide = require(script.Parent.Guide)
local Pointer = require(script.Parent.Pointer)
local StairLock = require(script.Parent.StairLock)
local Taste = require(script.Parent.Taste)
local WorldBoards = require(script.Parent.WorldBoards)
local Environment = safeRequire("Environment")
local Elements = safeRequire("Elements")
local SpeedFeel = safeRequire("SpeedFeel")
local DeckZoom = safeRequire("DeckZoom")
local FloorBuy = safeRequire("FloorBuy")
local HeightMap = safeRequire("HeightMap")
local Goals = safeRequire("Goals")
local Promo = safeRequire("Promo")

local App = {}

-- Review F3: one failing module must never take the rest of the client down.
local function safeStart(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[MBD] " .. name .. ".Start failed: " .. tostring(err))
	end
end

-- Owner patch 4: no hover effects on touch devices or small screens. Every button in our ScreenGuis (and the kit's)
-- loses AutoButtonColor (the hover / press tint that sticks after a tap); tooltips skip MouseEnter (Tooltip).
local function stripHover()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function fix(d: Instance)
		if d:IsA("GuiButton") and d.AutoButtonColor and Ctx.noHover() then
			d.AutoButtonColor = false
		end
	end
	for _, d in pg:GetDescendants() do
		fix(d)
	end
	pg.DescendantAdded:Connect(fix)
end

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
	require(script.Parent.FallMath).formula = Ctx.Formula -- the server's ring multiplier (x2^n) when present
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

	safeStart("listen", listen)
	safeStart("Machine", Machine.Start)
	safeStart("Balls", Balls.Start)
	safeStart("Rings.setClock", function()
		Rings.setClock(Balls.renderTime)
	end)
	safeStart("Rings", Rings.Start)
	safeStart("Elements", Elements.Start)
	safeStart("Home", Home.Start)
	safeStart("Fx", Fx.Start)
	safeStart("Tally", Tally.Start)
	safeStart("Camera", Camera.Start)
	safeStart("Drop", Drop.Start)
	safeStart("Carry", Carry.Start)
	safeStart("Rail", Rail.Start)
	safeStart("Upgrades", Upgrades.Start)
	safeStart("Hud", Hud.Start)
	safeStart("Stations", Stations.Start)
	safeStart("Poser", Poser.Start)
	safeStart("SupersizeFx", SupersizeFx.Start)
	safeStart("PadGlow", PadGlow.Start)
	safeStart("Abilities", Abilities.Start)
	safeStart("Slide", Slide.Start)
	safeStart("Events", Events.Start)
	safeStart("Supersize", Supersize.Start)
	safeStart("Store", Store.Start)
	safeStart("Tools", Tools.Start)
	safeStart("Invite", Invite.Start)
	safeStart("DailyStrip", DailyStrip.Start)
	safeStart("Tags", Tags.Start)
	safeStart("Pointer", Pointer.Start) -- before Guide: the tutorial's on-screen "tap here" pointer
	safeStart("StairLock", StairLock.Start) -- owner 2026-12-17: locked stairs see-through + buy gates
	safeStart("Taste", Taste.Start) -- owner 2026-12-17: the free ride to the top after Strength 5
	safeStart("Guide", Guide.Start)
	safeStart("Goals", Goals.Start)
	safeStart("FloorBuy", FloorBuy.Start)
	safeStart("HeightMap", HeightMap.Start)
	safeStart("Environment", Environment.Start)
	safeStart("SpeedFeel", SpeedFeel.Start)
	safeStart("DeckZoom", DeckZoom.Start) -- owner patch 5: zoom out on arriving at a deck
	task.spawn(function()
		-- Kit Daily only for its challenge/coin toasts; the streak panel itself is DailyStrip (auto-opens once).
		-- Then the Biggest Drops wall.
		local okD, errD = pcall(KitDaily.Start, Ctx.kit, { autoOpen = false })
		if not okD then
			warn("[MBD] Kit Daily: " .. tostring(errD))
		end
		local okB, errB = pcall(KitBoard.Start, Ctx.kit, {
			-- owner 2026-12-14: no live Golden Hour scoreboard on the HUD (the kit merges phases over its defaults,
			-- so both phases must be switched off explicitly)
			phases = { Playing = false, Results = false },
			surface = false,
		})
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
			-- Three boards on the wall: Biggest Drops (kit Top), Highest Floor, Supersize (ReplicatedStorage.GameBoards)
			pcall(WorldBoards.Surface, face)
		end
	end)
	safeStart("Tutorial", Tutorial.Start)
	safeStart("Promo", Promo.Start)
	task.spawn(stripHover)

	Ctx.on("Resync", sync)
	sync()
	Sfx.PlayMusic("Main", { volume = 0.35 })
end

return App
