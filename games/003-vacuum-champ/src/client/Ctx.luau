--!strict
--[[
	Ctx: shared client state for Knock Out the Vacuum (ui-engineer). Every client module reads through it.
	Nothing yields at require time except the Shared / Lib folders and Content / Theme (always present).
	Optional shared modules (Config, Rules, BossRig, Models, AudioIds, ImageIds) load under pcall: a missing or broken
	one gives nil and the caller falls back.

	Ctx.Content, Ctx.Theme, Ctx.KitTheme, Ctx.Format       text, look, kit-merged theme, kit Format
	Ctx.Config, Ctx.Rules, Ctx.BossRig, Ctx.AudioIds       optional shared modules (nil if missing / failing)
	Ctx.models(): table?                                   Shared.Models (world-builder), waited for once, cached
	Ctx.kit                                                the kit UI ctx { client, theme, content, fx, sound, hudScreen }
	Ctx.on(name, fn): () -> ()   Ctx.emit(name, ...)       a tiny client event bus ("GE:<kind>", "Hit", "Shot", ...)
	Ctx.remote(name): Instance?  Ctx.fire(name, ...)       ReplicatedStorage.Remotes (intents only)
	Ctx.now()                    server time               Ctx.viewTime(): number   V = now - Config.Shots.ViewDelay
	Ctx.phase(), Ctx.playing(), Ctx.attr(name), Ctx.koUntil(), Ctx.kod(), Ctx.bagged(), Ctx.ragdolled(),
	Ctx.inCorner(), Ctx.rookie(), Ctx.canFire(): boolean
	Ctx.den(), Ctx.bossRoot(), Ctx.bossAttr(name), Ctx.hrp(), Ctx.humanoid()
	Ctx.guns(): { Gun }   Ctx.gun(tier): Gun?   Ctx.maxTier(): number   Ctx.gunName(tier): string
	Ctx.cfg(path, default)       a Config value by dotted path
	Ctx.sound(name, opts?)       Sfx.Play, silent-safe          Ctx.reducedMotion(): boolean
	Ctx.boss                     filled by BossView every frame: { pivot, state, attack, boxes, binCF, front }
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
		warn("[KOV] Shared." .. name .. " failed to load: " .. tostring(res))
	end
	return nil
end

Ctx.Shared = Shared
Ctx.Lib = Lib
Ctx.Content = require(Shared:WaitForChild("Content")) :: any
Ctx.Theme = require(Shared:WaitForChild("Theme")) :: any
Ctx.ImageIds = optional("ImageIds", 3)
Ctx.Config = optional("Config", 5)
Ctx.Rules = optional("Rules", 3)
Ctx.BossRig = optional("BossRig", 3)
Ctx.AudioIds = optional("AudioIds", 2)

local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
local Format = require(KitUI:WaitForChild("Format")) :: any
Ctx.Format = Format
Ctx.KitTheme = Format.theme(Ctx.Theme)

Ctx.player = Players.LocalPlayer
Ctx.kit = {} :: Map
Ctx.boss = nil :: Map?

local warned: { [string]: boolean } = {}
-- warn once per key (per-frame loops must never spam the output)
function Ctx.warnOnce(key: string, msg: any)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[KOV] " .. key .. ": " .. tostring(msg))
end

local modelsCache: any = nil
local modelsTried = false
function Ctx.models(): any
	if modelsCache or modelsTried then
		return modelsCache
	end
	modelsTried = true
	modelsCache = optional("Models", 15)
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

-- fire without yielding when the remote is cached (the Shot path runs every frame)
function Ctx.fire(name: string, ...: any)
	local r = remoteCache[name]
	if r and r.Parent then
		pcall(function(...)
			if r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent") then
				(r :: any):FireServer(...)
			end
		end, ...)
		return
	end
	local args = table.pack(...)
	task.spawn(function()
		local rr = Ctx.remote(name)
		if rr then
			pcall(function()
				if rr:IsA("RemoteEvent") or rr:IsA("UnreliableRemoteEvent") then
					(rr :: any):FireServer(table.unpack(args, 1, args.n))
				end
			end)
		end
	end)
end

function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

-- a Config value by key or dotted path ("Shots.ViewDelay"), else the default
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

-- the boss is drawn (and shot at) at V = serverNow - ViewDelay (contract §5.1, advisor #2 item 1)
function Ctx.viewTime(): number
	return Ctx.now() - (tonumber(Ctx.cfg("Shots.ViewDelay", 0.1)) or 0.1)
end

function Ctx.phase(): string
	local p = workspace:GetAttribute("KitPhase")
	return if type(p) == "string" then p else "Lobby"
end

function Ctx.playing(): boolean
	return Ctx.phase() == "Playing"
end

function Ctx.attr(name: string): any
	return Ctx.player:GetAttribute(name)
end

local function timeAttr(v: any): boolean
	if v == true then
		return true
	end
	local t = tonumber(v)
	return t ~= nil and t > Ctx.now()
end

function Ctx.koUntil(): number
	return tonumber(Ctx.player:GetAttribute("KOUntil")) or 0
end

function Ctx.kod(): boolean
	return Ctx.koUntil() > Ctx.now()
end

function Ctx.bagged(): boolean
	return Ctx.player:GetAttribute("Bagged") == true
end

function Ctx.ragdolled(): boolean
	return timeAttr(Ctx.player:GetAttribute("Ragdoll"))
end

function Ctx.inCorner(): boolean
	return Ctx.player:GetAttribute("InCorner") == true
end

-- the rookie window (GDD §5.1 rev 5): the server sets `Rookie` (end time; `Grace` in contract v2 §6.4)
function Ctx.rookie(): boolean
	return timeAttr(Ctx.player:GetAttribute("Rookie")) or timeAttr(Ctx.player:GetAttribute("Grace"))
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

function Ctx.world(): Instance?
	return workspace:FindFirstChild("World")
end

function Ctx.den(): Instance?
	local w = Ctx.world()
	return w and w:FindFirstChild("Den")
end

function Ctx.bossRoot(): BasePart?
	local den = Ctx.den()
	local r = den and den:FindFirstChild("BossRoot")
	return if r and r:IsA("BasePart") then r else nil
end

function Ctx.bossAttr(name: string): any
	local r = Ctx.bossRoot()
	return r and r:GetAttribute(name)
end

-- guns: Rules.gun(tier) (contract §3.1) or Config.Guns
function Ctx.guns(): { Map }
	local list = Ctx.cfg("Guns", nil)
	return if type(list) == "table" then list else {}
end

function Ctx.gun(tier: number): Map?
	local R = Ctx.Rules
	if R and type(R.gun) == "function" then
		local ok, g = pcall(R.gun, tier)
		if ok and type(g) == "table" then
			return g
		end
	end
	local g = Ctx.guns()[tier]
	return if type(g) == "table" then g else nil
end

-- the highest tier the server sells in this build (M1: 3)
function Ctx.maxTier(): number
	local n = #Ctx.guns()
	if Ctx.cfg("M1", false) == true then
		return math.min(n, tonumber(Ctx.cfg("M1Guns", 3)) or 3)
	end
	return n
end

local GUN_KEYS = {
	"PopPistol",
	"JabRevolver",
	"ComboSmg",
	"KnockdownPump",
	"SouthpawRifle",
	"StraightRight",
	"BellRinger",
	"UppercutLauncher",
	"Flurry",
	"TitleBeltCannon",
}
Ctx.GunKeys = GUN_KEYS

function Ctx.gunText(tier: number): Map
	local key = GUN_KEYS[tier]
	local t = key and Ctx.Content.Guns[key]
	return if type(t) == "table" then t else { Name = string.format(Ctx.Content.Guns.Tier, tier), Desc = "" }
end

function Ctx.gunName(tier: number): string
	return Ctx.gunText(tier).Name
end

function Ctx.gunTier(): number
	return math.max(1, tonumber(Ctx.player:GetAttribute("GunTier")) or 1)
end

function Ctx.gunsOwned(): number
	return math.max(1, tonumber(Ctx.player:GetAttribute("GunsOwned")) or 1)
end

function Ctx.coins(): number
	return tonumber(Ctx.player:GetAttribute("KitCoins")) or 0
end

-- may this client fire right now (the server re-checks every Shot)
function Ctx.canFire(): boolean
	if not Ctx.playing() or Ctx.kod() or Ctx.bagged() or Ctx.ragdolled() or Ctx.inCorner() then
		return false
	end
	local hum = Ctx.humanoid()
	if not hum or hum.Health <= 0 then
		return false
	end
	local st = Ctx.bossAttr("BossState")
	return st ~= "KO"
end

local Sfx: any = nil
Ctx.setObjective = nil :: ((string?) -> ())?
function Ctx.setSfx(s: any)
	Sfx = s
end

function Ctx.sound(name: string, opts: Map?)
	if Sfx then
		pcall(Sfx.Play, name, opts or { volume = 0.5 })
	end
end

function Ctx.fx(): any
	return Ctx.kit.fx
end

function Ctx.toast(text: string, kind: string?)
	local f = Ctx.kit.fx
	if f then
		pcall(f.toast, text, kind or "info")
	end
end

function Ctx.shake(a: number, s: number)
	local f = Ctx.kit.fx
	if f and not Ctx.reducedMotion() then
		pcall(f.shake, a, s)
	end
end

function Ctx.flash(color: Color3, s: number)
	local f = Ctx.kit.fx
	if f then
		pcall(f.flash, color, s)
	end
end

function Ctx.reducedMotion(): boolean
	local ok, v = pcall(function()
		return (game:GetService("GuiService") :: any).ReducedMotionEnabled
	end)
	return ok and v == true
end

function Ctx.touch(): boolean
	local UIS = game:GetService("UserInputService")
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

return Ctx
