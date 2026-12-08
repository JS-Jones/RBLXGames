--!strict
--[[
	UI.Ctx: shared state and plumbing for every UI module (client only).

	Ctx.Player, Ctx.Client (the Client folder), Ctx.Bus (set in UI.Start)
	Ctx.on(name, fn)                     -- Bus.On, pcall-safe; returns a disconnect function
	Ctx.tableCall(method, ...): any      -- TableClient.<method>(...) in a pcall; nil if the table runtime is missing
	Ctx.hub(action, arg?): HubResult     -- YIELDS (call from a task): waits for Remotes, invokes Hub, keeps the profile fresh
	Ctx.play(kind, ...)                  -- Play remote (intents only: "LanternUse", "Input")
	Ctx.input()                          -- marks UI activity for the AFK rules (throttled Play("Input"))
	Ctx.profile, Ctx.setProfile(p), Ctx.onProfile(fn)
	Ctx.isGame1(), Ctx.gamesPlayed(), Ctx.myId(), Ctx.isMe(userId)
	Ctx.device: "Touch" | "Keyboard" | "Gamepad"; Ctx.onDevice(fn)
	Ctx.layout(), Ctx.toWorld(x, y, h?), Ctx.orbPart(userId?), Ctx.ballWorld(), Ctx.project(world)
	Ctx.serverNow(), Ctx.displayName(userId), Ctx.gameState(name)
	Ctx.emit(name, payload?), Ctx.listen(name, fn)   -- UI-internal signals ("HubShown", "PanelOpen", ...)
	Ctx.warnOnce(key, msg)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Protocol = require(Shared:WaitForChild("Protocol"))

export type ProfileView = Protocol.ProfileView
export type HubResult = Protocol.HubResult

local Ctx = {}

Ctx.Player = Players.LocalPlayer
Ctx.Client = (script.Parent :: Instance).Parent :: Instance
Ctx.Bus = nil :: any
Ctx.profile = nil :: ProfileView?
Ctx.device = "Keyboard"
Ctx.countdownBottom = 0 -- px; the round countdown block height (UI.Round keeps it current)
Ctx.hudBottom = 96 -- px below the top of the HUD screen where the HUD cluster ends (Hud keeps it current)
Ctx.promptBottom = 0 -- px; 0 = no prompt
Ctx.inGame = false
Ctx.hubVisible = false
Ctx.panelOpen = false
Ctx.lanternVisible = false

---------------------------------------------------------------------------------------------------------------------
-- Warnings (never spam)
---------------------------------------------------------------------------------------------------------------------
local warned: { [string]: number } = {}
function Ctx.warnOnce(key: string, msg: string)
	local now = os.clock()
	local last = warned[key]
	if last and now - last < 10 then
		return
	end
	warned[key] = now
	warn("[UI] " .. msg)
end

---------------------------------------------------------------------------------------------------------------------
-- Internal signals
---------------------------------------------------------------------------------------------------------------------
local listeners: { [string]: { (any) -> () } } = {}
function Ctx.listen(name: string, fn: (any) -> ()): () -> ()
	local list = listeners[name]
	if not list then
		list = {}
		listeners[name] = list
	end
	table.insert(list, fn)
	return function()
		local l = listeners[name]
		if l then
			local i = table.find(l, fn)
			if i then
				table.remove(l, i)
			end
		end
	end
end

function Ctx.emit(name: string, payload: any?)
	local list = listeners[name]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, payload)
		if not ok then
			Ctx.warnOnce("emit:" .. name, "listener for " .. name .. " failed: " .. tostring(err))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Bus
---------------------------------------------------------------------------------------------------------------------
function Ctx.on(name: string, fn: (payload: { [string]: any }) -> ()): () -> ()
	local bus = Ctx.Bus
	if not bus then
		return function() end
	end
	local ok, disconnect = pcall(bus.On, name, function(payload: any)
		local p = if type(payload) == "table" then payload else {}
		local okCall, err = pcall(fn, p)
		if not okCall then
			Ctx.warnOnce("bus:" .. name, "handler for " .. name .. " failed: " .. tostring(err))
		end
	end)
	if ok and type(disconnect) == "function" then
		return disconnect
	end
	return function() end
end

function Ctx.last(name: string): { [string]: any }?
	local bus = Ctx.Bus
	if not bus or type(bus.Last) ~= "function" then
		return nil
	end
	local ok, value = pcall(bus.Last, name)
	if ok and type(value) == "table" then
		return value
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- TableClient (optional at runtime; every call is guarded)
---------------------------------------------------------------------------------------------------------------------
local tableClient: any = nil
local tableTried = false
local function getTable(): any
	if tableClient then
		return tableClient
	end
	if tableTried then
		return nil
	end
	local mod = Ctx.Client:FindFirstChild("Table")
	if not mod then
		return nil
	end
	tableTried = true
	local ok, result = pcall(require, mod)
	if ok and type(result) == "table" then
		tableClient = result
		return result
	end
	Ctx.warnOnce("table", "TableClient unavailable: " .. tostring(result))
	return nil
end

function Ctx.tableCall(method: string, ...: any): any
	local t = getTable()
	if not t then
		return nil
	end
	local fn = t[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
	Ctx.warnOnce("tableCall:" .. method, "TableClient." .. method .. " failed: " .. tostring(result))
	return nil
end

-- The plunger read-out for the charge meter and the ratchet sound. TableClient.GetBall has no charge fields yet, so
-- this reads the runtime's sim READ-ONLY through Table/Ctx (never writes it). Prefers GetBall fields if they appear.
local tableCtx: any = nil
local tableCtxTried = false
function Ctx.plunger(): { inPlunger: boolean, charging: boolean, charge: number, window: { number }? }
	local out = { inPlunger = false, charging = false, charge = 0, window = nil :: { number }? }
	local ball = Ctx.tableCall("GetBall")
	if type(ball) == "table" then
		out.inPlunger = ball.state == "Plunger" and ball.inGame == true
		if type(ball.charging) == "boolean" and type(ball.charge) == "number" then
			out.charging = ball.charging
			out.charge = ball.charge
			out.window = if type(ball.skillWindow) == "table" then ball.skillWindow else nil
			return out
		end
	end
	if not tableCtxTried then
		tableCtxTried = true
		local mod = Ctx.Client:FindFirstChild("Table")
		local c = mod and mod:FindFirstChild("Ctx")
		if c and c:IsA("ModuleScript") then
			local ok, result = pcall(require, c)
			if ok and type(result) == "table" then
				tableCtx = result
			end
		end
	end
	local sim = tableCtx and tableCtx.sim
	if type(sim) == "table" then
		out.charging = sim.charging == true
		out.charge = if type(sim.charge) == "number" then sim.charge else 0
		local rules = sim.rules
		local win = type(rules) == "table" and rules.skillWindow
		if type(win) == "table" and type(win[1]) == "number" and type(win[2]) == "number" and (rules.skillLane or 0) > 0 then
			out.window = win
		end
	end
	return out
end

-- Hunt (optional at runtime; guarded like TableClient)
local huntClient: any = nil
local huntTried = false
function Ctx.huntCall(method: string, ...: any): any
	if not huntClient then
		if huntTried then
			return nil
		end
		huntTried = true
		local mod = Ctx.Client:FindFirstChild("Hunt")
		if not mod then
			return nil
		end
		local ok, result = pcall(require, mod)
		if not ok or type(result) ~= "table" then
			return nil
		end
		huntClient = result
	end
	local fn = huntClient[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	return if ok then result else nil
end

---------------------------------------------------------------------------------------------------------------------
-- Layout (lazy) and world helpers
---------------------------------------------------------------------------------------------------------------------
local layoutMod: any = nil
function Ctx.layout(): any
	if layoutMod then
		return layoutMod
	end
	local m = Shared:FindFirstChild("Layout")
	if not m then
		return nil
	end
	local ok, result = pcall(require, m)
	if ok then
		layoutMod = result
		return result
	end
	return nil
end

function Ctx.toWorld(x: number?, y: number?, h: number?): Vector3?
	if type(x) ~= "number" or type(y) ~= "number" then
		return nil
	end
	local L = Ctx.layout()
	if not L then
		return nil
	end
	local ok, v = pcall(L.toWorld, x, y, h)
	if ok and typeof(v) == "Vector3" then
		return v
	end
	return nil
end

function Ctx.orbPart(userId: number?): BasePart?
	local part = Ctx.tableCall("GetOrbPart", userId)
	if typeof(part) == "Instance" and part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
		return part
	end
	return nil
end

function Ctx.ballWorld(): Vector3?
	local part = Ctx.orbPart(nil)
	if part then
		return part.Position
	end
	local ball = Ctx.tableCall("GetBall")
	if type(ball) == "table" then
		return Ctx.toWorld(ball.x, ball.y, ball.radius)
	end
	return nil
end

-- viewport pixel position (IgnoreGuiInset screens), and whether it is in front of the camera
function Ctx.project(world: Vector3): (Vector2, boolean)
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector2.zero, false
	end
	local p, onScreen = cam:WorldToViewportPoint(world)
	return Vector2.new(p.X, p.Y), onScreen and p.Z > 0
end

function Ctx.serverNow(): number
	return Workspace:GetServerTimeNow()
end

---------------------------------------------------------------------------------------------------------------------
-- Players and attributes
---------------------------------------------------------------------------------------------------------------------
function Ctx.myId(): number
	return Ctx.Player.UserId
end

function Ctx.isMe(id: any): boolean
	return type(id) == "number" and id == Ctx.Player.UserId
end

-- GDD 26.11 (rev 4): the game-1 UI gating is cut. New players see the same UI as everyone (shop, Index, the
-- countdown, the Rex). Kept as a function so the callers stay simple; the first-round prompts use gamesPlayed() == 0.
function Ctx.isGame1(): boolean
	return false
end

function Ctx.isFirstRound(): boolean
	return Ctx.gamesPlayed() == 0
end

function Ctx.gamesPlayed(): number
	local g = Ctx.Player:GetAttribute("GamesPlayed")
	if type(g) == "number" then
		return g
	end
	local p = Ctx.profile
	if p and type(p.gamesPlayed) == "number" then
		return p.gamesPlayed
	end
	return 0
end

function Ctx.attr(name: string): any
	return Ctx.Player:GetAttribute(name)
end

function Ctx.displayName(userId: any): string
	if type(userId) == "number" then
		local plr = Players:GetPlayerByUserId(userId)
		if plr then
			return plr.DisplayName
		end
	end
	return "?"
end

local gameStateFolder: Instance? = nil
function Ctx.gameStateFolder(): Instance?
	if gameStateFolder and gameStateFolder.Parent then
		return gameStateFolder
	end
	gameStateFolder = ReplicatedStorage:FindFirstChild("GameState")
	return gameStateFolder
end

function Ctx.gameState(name: string): any
	local f = Ctx.gameStateFolder()
	if f then
		return f:GetAttribute(name)
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Profile
---------------------------------------------------------------------------------------------------------------------
function Ctx.setProfile(p: any)
	if type(p) ~= "table" then
		return
	end
	Ctx.profile = p :: ProfileView
	Ctx.emit("Profile", p)
end

function Ctx.onProfile(fn: (ProfileView) -> ()): () -> ()
	return Ctx.listen("Profile", fn)
end

-- GDD 26.3 (rev 4): every panel is available from the first visit; the staged unlocks are cut.
function Ctx.unlocked(_key: string): boolean
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Remotes (never block the UI thread; warn once, retry every 5 s)
---------------------------------------------------------------------------------------------------------------------
local remotes: Instance? = nil
local remotesWaiting = false
local function startRemoteWatch()
	if remotesWaiting then
		return
	end
	remotesWaiting = true
	task.spawn(function()
		local timeout = (Config.Net and Config.Net.RemotesTimeout) or 30
		local found = ReplicatedStorage:WaitForChild("Remotes", timeout)
		while not found do
			Ctx.warnOnce("remotes", "ReplicatedStorage.Remotes not found yet; retrying")
			task.wait(5)
			found = ReplicatedStorage:FindFirstChild("Remotes")
		end
		remotes = found
		Ctx.emit("RemotesReady", found)
	end)
end

local function getRemote(name: string): Instance?
	if not remotes then
		startRemoteWatch()
		return nil
	end
	return (remotes :: Instance):FindFirstChild(name)
end

function Ctx.waitRemote(name: string, timeout: number): Instance?
	local deadline = os.clock() + timeout
	startRemoteWatch()
	while os.clock() < deadline do
		local r = getRemote(name)
		if r then
			return r
		end
		task.wait(0.25)
	end
	return nil
end

function Ctx.hub(action: string, arg: any?): HubResult
	local remote = Ctx.waitRemote("Hub", 20)
	if not remote or not remote:IsA("RemoteFunction") then
		return { ok = false, reason = "Unknown" }
	end
	local ok, result = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(action, arg)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, reason = "Unknown" }
	end
	local res = result :: HubResult
	if res.profile then
		Ctx.setProfile(res.profile)
	end
	return res
end

function Ctx.play(kind: string, ...: any)
	local remote = getRemote("Play")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(kind, ...)
	end
end

local lastInputSent = 0
function Ctx.input()
	local now = os.clock()
	if now - lastInputSent < 0.6 then
		return
	end
	lastInputSent = now
	Ctx.play("Input")
end

---------------------------------------------------------------------------------------------------------------------
-- Device (Content.Input keys: Touch / Keyboard / Gamepad)
---------------------------------------------------------------------------------------------------------------------
local function deviceFor(t: Enum.UserInputType): string?
	if t == Enum.UserInputType.Touch then
		return "Touch"
	end
	local n = t.Name
	if string.sub(n, 1, 7) == "Gamepad" then
		return "Gamepad"
	end
	if t == Enum.UserInputType.Keyboard or string.sub(n, 1, 5) == "Mouse" then
		return "Keyboard"
	end
	return nil
end

function Ctx.onDevice(fn: (string) -> ()): () -> ()
	return Ctx.listen("Device", fn)
end

function Ctx.isTouch(): boolean
	return Ctx.device == "Touch"
end

function Ctx.startDevice()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		Ctx.device = "Touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		Ctx.device = "Gamepad"
	else
		Ctx.device = "Keyboard"
	end
	local initial = deviceFor(UserInputService:GetLastInputType())
	if initial then
		Ctx.device = initial
	end
	UserInputService.LastInputTypeChanged:Connect(function(t)
		local d = deviceFor(t)
		if d and d ~= Ctx.device then
			Ctx.device = d
			Ctx.emit("Device", d)
		end
	end)
end

startRemoteWatch()

return Ctx
