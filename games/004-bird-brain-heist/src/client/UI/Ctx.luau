--!strict
--[[
	Ctx: shared client state for Don't Shoot the Pigeons! (ui-engineer). Every UI/* and View/* module reads through it.
	Nothing yields at require time except the Shared / Lib folders and Content / Theme (always present). Optional shared
	modules (Config, Rules, Cards, AudioIds, ImageIds) load under pcall: a missing or broken one gives nil and callers
	fall back to the contract defaults.

	Ctx.Content, Ctx.Theme, Ctx.KitTheme, Ctx.Format      text, look, kit-merged theme, kit Format
	Ctx.Config, Ctx.Rules, Ctx.Cards, Ctx.AudioIds        optional shared modules (nil if missing / failing)
	Ctx.kit                                               the kit UI ctx { client, theme, content, fx, sound }
	Ctx.on(name, fn): () -> ()   Ctx.emit(name, ...)      a tiny client bus. GameEvent kinds arrive as "GE:<kind>"
	Ctx.remote(name): Instance?  Ctx.fire(name, ...)      ReplicatedStorage.Remotes (intents only)
	Ctx.control(name): any?                               a Control/* module (gameplay-engineer) if present, else nil
	Ctx.now()  Ctx.phase() (MatchPhase, "" outside a match)  Ctx.kitPhase()  Ctx.round()  Ctx.attr(name)  Ctx.wattr(name)
	Ctx.isTurret(): boolean   Ctx.state(): string (PigeonState)   Ctx.inMatch(): boolean
	Ctx.cfg(path, default)    a Config value by dotted path ("Turret.Cooldown")
	Ctx.sound(name, opts?)    Sfx.Play, silent-safe       Ctx.touch(): boolean   Ctx.keyboard(): boolean
	Ctx.hrp(): BasePart?      Ctx.pivot(): Vector3        (World.Tower.Pivot, falls back to (0, 40, 0))
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")

local Ctx = {}

type Map = { [string]: any }

local function optional(name: string, wait: number?): any
	local inst = Shared:FindFirstChild(name)
	if not inst and wait then
		inst = Shared:WaitForChild(name, wait)
	end
	if inst and inst:IsA("ModuleScript") then
		local ok, res = pcall(require, inst)
		if ok then
			return res
		end
		warn("[DSP] Shared." .. name .. " failed to load: " .. tostring(res))
	end
	return nil
end

Ctx.Shared = Shared
Ctx.Lib = Lib
Ctx.Content = require(Shared:WaitForChild("Content")) :: any
Ctx.Theme = require(Shared:WaitForChild("Theme")) :: any
Ctx.Config = optional("Config", 5)
Ctx.Rules = optional("Rules", 2)
Ctx.Cards = optional("Cards", 2)
Ctx.AudioIds = optional("AudioIds", 2)
Ctx.ImageIds = optional("ImageIds", 1)

local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
local Format = require(KitUI:WaitForChild("Format")) :: any
Ctx.Format = Format
Ctx.KitTheme = Format.theme(Ctx.Theme)

Ctx.player = Players.LocalPlayer
Ctx.kit = {} :: Map

local warned: { [string]: boolean } = {}
-- warn once per key (per-frame loops must never spam the output)
function Ctx.warnOnce(key: string, msg: any)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[DSP] " .. key .. ": " .. tostring(msg))
end

-- bus ------------------------------------------------------------------------------------------------------------------
local listeners: { [string]: { (...any) -> () } } = {}

function Ctx.on(name: string, fn: (...any) -> ()): () -> ()
	local list = listeners[name]
	if not list then
		list = {}
		listeners[name] = list
	end
	table.insert(list, fn)
	return function()
		local l = listeners[name]
		local i = l and table.find(l, fn)
		if l and i then
			table.remove(l, i)
		end
	end
end

function Ctx.emit(name: string, ...: any)
	local list = listeners[name]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		task.spawn(function(...)
			local ok, err = pcall(fn, ...)
			if not ok then
				Ctx.warnOnce("bus " .. name, err)
			end
		end, ...)
	end
end

-- remotes --------------------------------------------------------------------------------------------------------------
local remotesFolder: Instance? = nil
local function remotes(): Instance?
	if remotesFolder and remotesFolder.Parent then
		return remotesFolder
	end
	remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	return remotesFolder
end

function Ctx.remote(name: string): Instance?
	local f = remotes()
	return f and f:FindFirstChild(name)
end

function Ctx.fire(name: string, ...: any)
	local r = Ctx.remote(name)
	if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
		(r :: any):FireServer(...)
	end
end

-- GameEvent -> "GE:<kind>" (data is always a table)
local function hookGameEvent()
	task.spawn(function()
		local f = ReplicatedStorage:WaitForChild("Remotes", 60)
		local r = f and f:WaitForChild("GameEvent", 60)
		if r and r:IsA("RemoteEvent") then
			r.OnClientEvent:Connect(function(kind: any, data: any)
				if type(kind) ~= "string" then
					return
				end
				Ctx.emit("GE:" .. kind, if type(data) == "table" then data else {})
			end)
		end
	end)
end
hookGameEvent()

-- Control/* (gameplay-engineer): looked up lazily, never required to exist
local controlCache: { [string]: any } = {}
function Ctx.control(name: string): any
	local cached = controlCache[name]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local client = script.Parent.Parent
	local folder = client:FindFirstChild("Control")
	local m = folder and folder:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok and type(res) == "table" then
			controlCache[name] = res
			return res
		end
	end
	-- not there (yet): try again later, but not every frame
	task.delay(5, function()
		if controlCache[name] == false then
			controlCache[name] = nil
		end
	end)
	controlCache[name] = false
	return nil
end

-- state ----------------------------------------------------------------------------------------------------------------
function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

function Ctx.wattr(name: string): any
	return workspace:GetAttribute(name)
end

function Ctx.attr(name: string): any
	return Ctx.player:GetAttribute(name)
end

function Ctx.kitPhase(): string
	local p = workspace:GetAttribute("KitPhase")
	return if type(p) == "string" then p else "Lobby"
end

function Ctx.phase(): string
	local p = workspace:GetAttribute("MatchPhase")
	if type(p) ~= "string" or Ctx.kitPhase() ~= "Playing" then
		return ""
	end
	return p
end

function Ctx.round(): number
	return tonumber(workspace:GetAttribute("MatchRound")) or 0
end

function Ctx.state(): string
	local s = Ctx.attr("PigeonState")
	return if type(s) == "string" then s else "free"
end

function Ctx.isTurret(): boolean
	if Ctx.attr("Role") == "turret" or Ctx.state() == "turret" then
		return true
	end
	local tp = tonumber(workspace:GetAttribute("TurretPlayer")) or 0
	return tp ~= 0 and tp == Ctx.player.UserId and Ctx.kitPhase() == "Playing"
end

function Ctx.inMatch(): boolean
	return Ctx.phase() ~= ""
end

function Ctx.cfg(path: string, default: any): any
	local node: any = Ctx.Config
	for part in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" then
			return default
		end
		node = node[part]
	end
	if node == nil then
		return default
	end
	return node
end

function Ctx.hrp(): BasePart?
	local ch = Ctx.player.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local pivotPart: BasePart? = nil
function Ctx.pivot(): Vector3
	local p = pivotPart
	if p and p.Parent then
		return p.Position
	end
	local world = workspace:FindFirstChild("World")
	local tower = world and world:FindFirstChild("Tower")
	local pv = tower and tower:FindFirstChild("Pivot")
	if pv and pv:IsA("BasePart") then
		pivotPart = pv
		return pv.Position
	end
	return Vector3.new(0, Ctx.Theme.Turret.Tower.SightY or 40, 0)
end

-- input kind -----------------------------------------------------------------------------------------------------------
function Ctx.touch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Ctx.keyboard(): boolean
	return UserInputService.KeyboardEnabled
end

-- sound (silent until AudioIds has ids) ------------------------------------------------------------------------------------
local Sfx: any = nil
function Ctx.setSfx(s: any)
	Sfx = s
end

function Ctx.sound(name: string, opts: Map?)
	if not Sfx then
		return
	end
	pcall(Sfx.Play, name, opts)
end

return Ctx
