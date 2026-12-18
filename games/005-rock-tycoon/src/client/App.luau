--!strict
--[[
	App: wires the Rock Tycoon client (ui-engineer). Main.client.luau only calls App.Start(). Forked from 002's App.
	Order: sound + kit UI -> GameEvent listener -> world/fall modules -> HUD -> guide + tutorial -> GameSync -> music.
	Every module is required and started under pcall: one failing module never takes the rest down.
	GameEvent "State" (coalesced by the server, <= 4/s) and GameSync both land in Ctx.state + bus "State";
	every GameEvent is re-emitted on the bus as "GE:<name>".
]]

local Ctx = require(script.Parent.Ctx)

local function safeRequire(path: { string }): any
	local cur: Instance? = script.Parent
	for _, n in path do
		cur = cur and cur:FindFirstChild(n)
	end
	if cur and cur:IsA("ModuleScript") then
		local ok, res = pcall(require, cur)
		if ok and type(res) == "table" then
			return res
		end
		Ctx.report(table.concat(path, ".") .. " load", res)
	end
	return { Start = function() end }
end

local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local Sfx = require(Ctx.Lib:WaitForChild("Sfx")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
local KitClient: any = {} -- Kit.UI.Client, required in Start

local MODULES = {
	{ "Balls", { "Fall", "Balls" } },
	{ "Elements", { "Elements" } },
	{ "Fx", { "Fall", "Fx" } },
	{ "Tally", { "Fall", "Tally" } },
	{ "Camera", { "Fall", "Camera" } },
	{ "Drop", { "Fall", "Drop" } },
	{ "Carry", { "Carry" } },
	{ "Hud", { "Hud" } },
	{ "Zones", { "Zones" } },
	{ "Events", { "Events" } },
	{ "Panels", { "Panels" } },
	{ "Actions", { "Actions" } },
	{ "WorldFx", { "WorldFx" } },
	{ "Backpack", { "Backpack" } },
	{ "Mining", { "Mining" } },
	{ "Belt", { "Belt" } },
	{ "Platform", { "Platform" } },
	{ "Ledge", { "Ledge" } },
	{ "Pads", { "Pads" } },
	{ "Banner", { "Banner" } },
	{ "Pointer", { "Pointer" } },
	{ "Guide", { "Guide" } },
	{ "Tutorial", { "Tutorial" } },
}

local App = {}

local function safeStart(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.report(name .. ".Start", err)
	end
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
		else
			warn("[RT] Remotes.GameEvent not found")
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
	pcall(Tooltip.init, Ctx.KitTheme)
	local clientMod = KitUI:FindFirstChild("Client")
	if clientMod and clientMod:IsA("ModuleScript") then
		local ok, kc = pcall(require, clientMod)
		if ok and type(kc) == "table" then
			KitClient = kc
		end
	end
	Ctx.kit = { client = KitClient, theme = Ctx.KitTheme, fx = Feedback, sound = kitCtx.sound }
	if type(KitClient.Start) == "function" then
		task.spawn(function()
			pcall(KitClient.Start)
		end)
	end

	safeStart("listen", listen)
	for _, m in MODULES do
		local mod = safeRequire(m[2])
		safeStart(m[1], mod.Start)
	end

	Ctx.on("Resync", sync)
	sync()
	-- a character respawn (falls, resets) re-syncs the state the HUD shows
	game:GetService("Players").LocalPlayer.CharacterAdded:Connect(function()
		task.delay(1, sync)
	end)
	Sfx.PlayMusic("Main", { volume = 0.35 })
end

return App
