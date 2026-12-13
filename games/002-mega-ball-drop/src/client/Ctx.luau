--!strict
--[[
	Ctx: shared client context for Mega Ball Drop (ui-engineer). Every client module requires this.

	Ctx.Content, Ctx.Theme, Ctx.KitTheme, Ctx.Config, Ctx.Layout, Ctx.Motion, Ctx.Wire, Ctx.CarryPose, Ctx.Formula
	Ctx.cfg("Net.RenderDelay", 0.12): number     a Config value by dotted path, with a fallback
	Ctx.lay("Pile.Center", default): any         a Layout value by dotted path, with a fallback
	Ctx.now(): number                            workspace:GetServerTimeNow()
	Ctx.on(name, fn): () -> ()                   local bus subscribe (returns disconnect)
	Ctx.emit(name, ...)                          local bus fire (synchronous)
	Ctx.remote(name): Instance?                  ReplicatedStorage.Remotes[name] (waits up to 15 s)
	Ctx.state: GameState?                        the latest GameState (GameSync / GameEvent "State")
	Ctx.reducedMotion(): boolean                 the player's Reduced Motion setting (no shake when on)
	Ctx.noHover(): boolean                       touch without a mouse, or a phone-size screen: no hover effects
	Bus names: "GE:<GameEvent name>" (payload), "State" (GameState), "Fx:<name>" (payload),
	           "DropHeld" (bool), "OpenUpgrades", "FallActive" (bool), "Resync", "TicketsArrive" (balance)
	Ctx.floors(): number                         Config.FloorCount (10)
	Ctx.floorName(k): string                     Content.Floors[k]      Ctx.ringName(k): string   Content.Rings[k]
	Ctx.gem(k): Color3                           Theme.GemAccent(k) (readable on dark backgrounds)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")

local Ctx = {}

Ctx.Shared = Shared
Ctx.Lib = Lib
Ctx.Content = require(Shared:WaitForChild("Content")) :: any
Ctx.Theme = require(Shared:WaitForChild("Theme")) :: any

local Format = require(Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Format")) :: any
Ctx.Format = Format
Ctx.KitTheme = Format.theme(Ctx.Theme)

local function optional(name: string): any
	local m = Shared:WaitForChild(name, 10)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok then
			return res
		end
		warn("[MBD] failed to load Shared." .. name .. ": " .. tostring(res))
	end
	return nil
end

Ctx.Config = optional("Config") or {}
Ctx.Layout = optional("Layout") or {}
Ctx.Motion = optional("Motion")
Ctx.Wire = optional("Wire")
Ctx.CarryPose = optional("CarryPose")
Ctx.Formula = optional("Formula")

local audio = Shared:FindFirstChild("AudioIds")
Ctx.AudioIds = if audio and audio:IsA("ModuleScript") then (select(2, pcall(require, audio)) :: any) else nil

local function path(root: any, p: string): any
	local cur = root
	for part in string.gmatch(p, "[^%.]+") do
		if type(cur) ~= "table" then
			return nil
		end
		local key: any = tonumber(part) or part
		cur = cur[key]
	end
	return cur
end

function Ctx.cfg(p: string, default: number): number
	local v = path(Ctx.Config, p)
	return if type(v) == "number" then v else default
end

function Ctx.lay(p: string, default: any): any
	local v = path(Ctx.Layout, p)
	if v == nil then
		return default
	end
	return v
end

function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

-- Bus -------------------------------------------------------------------------------------------------------------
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
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[MBD] " .. name .. " handler: " .. tostring(err))
		end
	end
end

-- Remotes ---------------------------------------------------------------------------------------------------------
local remotesFolder: Instance? = nil

function Ctx.remote(name: string): Instance?
	local folder = remotesFolder or ReplicatedStorage:WaitForChild("Remotes", 30)
	remotesFolder = folder
	if not folder then
		return nil
	end
	return folder:WaitForChild(name, 15)
end

Ctx.state = nil :: any
Ctx.objectiveFrame = nil :: any -- Hud's objective line (patch 5: Fall/Tally places itself under it on phones)
Ctx.kit = nil :: any -- the kit panels' context (App sets it: client, theme, content, fx, sound)

function Ctx.reducedMotion(): boolean
	local ok, v = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and v == true
end

-- Owner patch 4: no hover effects on touch devices (no mouse) or small screens (a phone's short side <= 500 px).
function Ctx.noHover(): boolean
	local UIS = game:GetService("UserInputService")
	if UIS.TouchEnabled and not UIS.MouseEnabled then
		return true
	end
	local cam = workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		return math.min(v.X, v.Y) <= 500
	end
	return false
end

-- Board geometry fallbacks (contract §5/§6) -------------------------------------------------------------------------
Ctx.BoardZ = Ctx.lay("Board.Z", -60) :: number
Ctx.GlassZ = Ctx.lay("Board.ZGlass", -57) :: number
Ctx.DeckTops = {} :: { number }
for i, f in (Ctx.Config.Floors or {}) :: { any } do
	Ctx.DeckTops[i] = f.Y
end
if #Ctx.DeckTops == 0 then
	Ctx.DeckTops = { 40, 71.5, 95, 119, 143, 167, 191, 215, 239, 263 }
end

function Ctx.floors(): number
	local n = Ctx.Config.FloorCount
	return if type(n) == "number" then n else #Ctx.DeckTops
end

function Ctx.floorName(k: number): string
	local list = Ctx.Content.Floors
	return if type(list) == "table" and type(list[k]) == "string" then list[k] else tostring(k)
end

function Ctx.ringName(k: number): string
	local list = Ctx.Content.Rings
	return if type(list) == "table" and type(list[k]) == "string" then list[k] else tostring(k)
end

function Ctx.gem(k: number): Color3
	local T = Ctx.Theme
	if type(T.GemAccent) == "function" then
		local ok, c = pcall(T.GemAccent, k)
		if ok and typeof(c) == "Color3" then
			return c
		end
	end
	return T.Colors.Gold
end
Ctx.DeckZ = Ctx.lay("RailZ", -53) :: number

function Ctx.deckTop(d: number): number
	local deck = Ctx.lay("Decks." .. d, nil)
	if type(deck) == "table" then
		local v = deck.Top or deck.TopY or deck.Y or deck.y
		if type(v) == "number" then
			return v
		end
	end
	return Ctx.DeckTops[d] or 40
end

function Ctx.deckZ(d: number): number
	local deck = Ctx.lay("Decks." .. d, nil)
	if type(deck) == "table" then
		local v = deck.Z or deck.z
		if type(v) == "number" then
			return v
		end
	end
	return Ctx.DeckZ
end

return Ctx
