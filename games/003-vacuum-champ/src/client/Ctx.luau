--!strict
--[[
	Ctx: shared client state for Escape the Vacuum Champ (ui-engineer). Every client module reads through it.
	Nothing here yields at require time except the Shared/Lib folders (always present).

	Ctx.Content, Ctx.Theme, Ctx.KitTheme           text, look, the kit-merged theme
	Ctx.Config, Ctx.Rules, Ctx.AudioIds            optional shared modules (nil until the owners add them)
	Ctx.models(): table?                           Shared.Models (world-builder), waited for once, then cached
	Ctx.kit                                        the kit UI context { client, theme, content, fx, sound } (App fills it)
	Ctx.on(name, fn): () -> ()   Ctx.emit(name, ...)      a tiny client event bus ("GE:<kind>", "Tip", ...)
	Ctx.remote(name): Instance?                    ReplicatedStorage.Remotes[name] (waits once, up to 20 s)
	Ctx.fire(name, ...)                            FireServer when that remote exists (intents only)
	Ctx.now(), Ctx.phase(), Ctx.inRound(), Ctx.binned(), Ctx.out(), Ctx.free()
	Ctx.den(): Model?   Ctx.root(): BasePart?      workspace.World.Den and its NozzleRoot
	Ctx.cfg(key, default)                          a Config value by key or dotted path (or the default)
	Ctx.sound(name, opts?)                         Sfx.Play, silent-safe
	Ctx.reducedMotion(): boolean
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
		warn("[VC] Shared." .. name .. " failed to load: " .. tostring(res))
	end
	return nil
end

Ctx.Shared = Shared
Ctx.Lib = Lib
Ctx.Content = require(Shared:WaitForChild("Content")) :: any
Ctx.Theme = require(Shared:WaitForChild("Theme")) :: any
Ctx.ImageIds = optional("ImageIds", 5)
Ctx.Config = optional("Config", 5)
Ctx.Rules = optional("Rules", 2)
Ctx.AudioIds = optional("AudioIds", 2)

local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
local Format = require(KitUI:WaitForChild("Format")) :: any
Ctx.Format = Format
Ctx.KitTheme = Format.theme(Ctx.Theme)

Ctx.player = Players.LocalPlayer
Ctx.kit = {} :: Map
-- the client-drawn Nozzle (NozzleView fills it every frame): smoothed floor CFrame + world latch position
Ctx.nozzle = nil :: { cf: CFrame, latch: Vector3?, floorHead: Vector3? }?

local warned: { [string]: boolean } = {}
-- warn once per key (per-frame loops must never spam the output)
function Ctx.warnOnce(key: string, msg: any)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[VC] " .. key .. ": " .. tostring(msg))
end

local modelsCache: any = nil
local modelsTried = false
function Ctx.models(): any
	if modelsCache or modelsTried then
		return modelsCache
	end
	modelsTried = true
	local inst = Shared:WaitForChild("Models", 15)
	if inst and inst:IsA("ModuleScript") then
		modelsCache = optional("Models")
	elseif inst then
		-- a Folder of builders: the Nozzle module returns { Nozzle, BinLatch, NozzleRig }
		local nz = inst:WaitForChild("Nozzle", 10)
		if nz and nz:IsA("ModuleScript") then
			local ok, res = pcall(require, nz)
			if ok and type(res) == "table" then
				modelsCache = res
			else
				warn("[VC] Shared.Models.Nozzle failed to load: " .. tostring(res))
			end
		end
	end
	return modelsCache
end

-- event bus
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
		task.spawn(fn, ...)
	end
end

-- remotes (the server creates them through Kit Net)
local remotesFolder: Instance? = nil
local remoteCache: { [string]: Instance } = {}
function Ctx.remote(name: string): Instance?
	local hit = remoteCache[name]
	if hit and hit.Parent then
		return hit
	end
	if not remotesFolder then
		remotesFolder = ReplicatedStorage:WaitForChild("Remotes", 20)
	end
	local folder = remotesFolder
	if not folder then
		return nil
	end
	local r = folder:FindFirstChild(name) or folder:WaitForChild(name, 5)
	if r then
		remoteCache[name] = r
	end
	return r
end

function Ctx.fire(name: string, ...: any)
	local args = table.pack(...)
	task.spawn(function()
		local r = Ctx.remote(name)
		if r and r:IsA("RemoteEvent") then
			pcall(function()
				(r :: RemoteEvent):FireServer(table.unpack(args, 1, args.n))
			end)
		elseif r and r:IsA("UnreliableRemoteEvent") then
			pcall(function()
				(r :: UnreliableRemoteEvent):FireServer(table.unpack(args, 1, args.n))
			end)
		end
	end)
end

function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

function Ctx.phase(): string
	local p = workspace:GetAttribute("KitPhase")
	return if type(p) == "string" then p else "Lobby"
end

function Ctx.attr(name: string): any
	return Ctx.player:GetAttribute(name)
end

function Ctx.inRound(): boolean
	return Ctx.player:GetAttribute("KitInRound") == true and Ctx.phase() == "Playing"
end

function Ctx.binned(): boolean
	return Ctx.player:GetAttribute("Binned") == true
end

function Ctx.out(): boolean
	return Ctx.player:GetAttribute("KitOut") == true or Ctx.player:GetAttribute("Out") == true
end

-- in the round, not binned, not out: the free controls show
function Ctx.free(): boolean
	return Ctx.inRound() and not Ctx.binned() and not Ctx.out()
end

function Ctx.world(): Instance?
	return workspace:FindFirstChild("World")
end

function Ctx.den(): Instance?
	local w = Ctx.world()
	return w and w:FindFirstChild("Den")
end

function Ctx.root(): BasePart?
	local den = Ctx.den()
	local r = den and den:FindFirstChild("NozzleRoot")
	return if r and r:IsA("BasePart") then r else nil
end

-- a Config value by key or dotted path ("Shove.Cooldown"), else the default
function Ctx.cfg(key: string, default: any): any
	local node: any = Ctx.Config
	for part in string.gmatch(key, "[^%.]+") do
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
	local h = ch and ch:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

function Ctx.humanoid(): Humanoid?
	local ch = Ctx.player.Character
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

local Sfx: any = nil
Ctx.SfxModule = nil :: any
-- Hud.setObjective (set by App; Fx calls it without requiring Hud)
Ctx.setObjective = nil :: ((string?) -> ())?
function Ctx.setSfx(s: any)
	Sfx = s
	Ctx.SfxModule = s
end

function Ctx.sound(name: string, opts: Map?)
	if Sfx then
		pcall(Sfx.Play, name, opts or { volume = 0.5 })
	end
end

function Ctx.reducedMotion(): boolean
	local ok, v = pcall(function()
		return (game:GetService("GuiService") :: any).ReducedMotionEnabled
	end)
	return ok and v == true
end

-- the size this player is now ("Normal" | "Small" | "Tiny")
function Ctx.size(): string
	local s = Ctx.player:GetAttribute("Size")
	return if s == "Small" or s == "Tiny" then s else "Normal"
end

return Ctx
