--!strict
--[[
	Ctx: shared client context for Rock Tycoon (ui-engineer). Every client module requires this. Forked from 002's Ctx.

	Ctx.Content, Ctx.Theme, Ctx.KitTheme, Ctx.Format, Ctx.Config, Ctx.Layout, Ctx.Motion, Ctx.Wire, Ctx.CarryPose,
	Ctx.Formula, Ctx.AudioIds, Ctx.Anchors   (shared modules are optional: a missing one is nil / {} and the client degrades)
	Ctx.cfg("Belt.Speed", 8): number       a Config value by dotted path, with a fallback
	Ctx.lay("Board.Z", 9): any             a Layout value by dotted path, with a fallback
	Ctx.now(): number                      workspace:GetServerTimeNow()
	Ctx.on(name, fn): () -> ()             local bus      Ctx.emit(name, ...)
	Ctx.remote(name): Instance?            ReplicatedStorage.Remotes[name] (waits up to 15 s)
	Ctx.send(name, ...)                    FireServer on a RemoteEvent (pcall, never yields the caller)
	Ctx.state: GameState?                  the latest GameState (GameSync / GameEvent "State")
	Ctx.text(path, params?): string?       a Content string by dotted path ("Mining.PackFull"), string.format-filled
	Ctx.ballKind(k): string                a Wire kind (Config.BallKinds index) or id -> the kind id ("stone")
	Ctx.ballLook(kind): { Color, Material, ... }   Theme.Balls entry for a kind id (Starter fallback)
	Ctx.oreLook(tier): table               Theme.Ores entry for a rock tier id ("stone" / "stone*")
	Ctx.attr(inst, name, default)          a typed attribute read (numbers / strings / booleans)
	Ctx.shopLook(attr): look?              the equipped shop item's catalog look (attr "BallTrail" / "PickSkin")
	Ctx.reducedMotion(), Ctx.noHover()
	Ctx.report(where, err)                 warn + the client error beacon (Beacon -> remote ClientError)
	Ctx.BoardZ                             ball plane z (Layout.Board.Z, 9)
	Bus: "State", "GE:<name>", "FallActive" (bool), "DropHeld" (bool), "MineHeld" (bool), "Resync"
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
		warn("[RT] failed to load Shared." .. name .. ": " .. tostring(res))
	end
	return nil
end

Ctx.Config = optional("Config") or {}
Ctx.Layout = optional("Layout") or {}
Ctx.Motion = optional("Motion")
Ctx.Wire = optional("Wire")
Ctx.CarryPose = optional("CarryPose")
Ctx.Formula = optional("Formula")
Ctx.AudioIds = optional("AudioIds")
Ctx.Anchors = optional("Anchors")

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

function Ctx.attr(inst: Instance?, name: string, default: any): any
	if not inst then
		return default
	end
	local v = inst:GetAttribute(name)
	if v == nil or type(v) ~= type(default) then
		return default
	end
	if type(v) == "string" and v == "" and default ~= "" then
		return default
	end
	return v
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
			Ctx.report(name .. " handler", err)
		end
	end
end

-- Remotes ---------------------------------------------------------------------------------------------------------
local remotesFolder: Instance? = nil
local cache: { [string]: Instance } = {}

function Ctx.remote(name: string): Instance?
	local c = cache[name]
	if c and c.Parent then
		return c
	end
	local folder = remotesFolder or ReplicatedStorage:WaitForChild("Remotes", 30)
	remotesFolder = folder
	if not folder then
		return nil
	end
	local r = folder:WaitForChild(name, 15)
	if r then
		cache[name] = r
	end
	return r
end

function Ctx.send(name: string, ...: any)
	local args = table.pack(...)
	local c = cache[name]
	if c and c:IsA("RemoteEvent") then
		pcall(function()
			(c :: RemoteEvent):FireServer(table.unpack(args, 1, args.n))
		end)
		return
	end
	task.spawn(function()
		local r = Ctx.remote(name)
		if r and r:IsA("RemoteEvent") then
			pcall(function()
				(r :: RemoteEvent):FireServer(table.unpack(args, 1, args.n))
			end)
		end
	end)
end

Ctx.state = nil :: any

-- Error beacon (M1 gate must-fix 5): every pcall failure goes to the server through Beacon (rate limited).
local Beacon = require(script.Parent.Beacon)
function Ctx.report(where: string, err: any)
	warn("[RT] " .. where .. ": " .. tostring(err))
	Beacon.report(where, err)
end
Ctx.kit = nil :: any -- the kit panels' context (App sets it)
Ctx.moneyGui = nil :: GuiObject? -- the HUD money pill (the slam's coins fly into it)

-- Content ---------------------------------------------------------------------------------------------------------
function Ctx.text(p: string, params: any?): string?
	local s = path(Ctx.Content, p)
	if type(s) ~= "string" then
		return nil
	end
	if params == nil then
		return s
	end
	local list = {}
	if type(params) ~= "table" then
		list = { params }
	elseif #params > 0 then
		list = params
	else
		for _, v in params do
			table.insert(list, v)
		end
	end
	local ok, res = pcall(string.format, s, table.unpack(list))
	return if ok then res else s
end

-- Balls and rocks -------------------------------------------------------------------------------------------------
local DEFAULT_KINDS = { "starter", "stone", "iron", "gold", "crystal", "magma", "diamond", "water", "fire", "lightning", "void" }

function Ctx.ballKind(k: any): string
	if type(k) == "string" and k ~= "" then
		return (string.gsub(string.lower(k), "%*", ""))
	end
	if type(k) == "number" then
		local list = Ctx.Config.BallKinds
		local e = type(list) == "table" and list[k]
		if type(e) == "string" then
			return e
		elseif type(e) == "table" and type(e.id) == "string" then
			return e.id
		end
		return DEFAULT_KINDS[k] or "starter"
	end
	return "starter"
end

local function cap(s: string): string
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

function Ctx.ballLook(kind: string): any
	local B = Ctx.Theme.Balls or {}
	return B[cap(Ctx.ballKind(kind))] or B.Starter or { Color = Ctx.Theme.Colors.Marble, Material = Enum.Material.Marble }
end

function Ctx.oreLook(tier: string): any
	local O = Ctx.Theme.Ores or {}
	local id = Ctx.ballKind(tier)
	return O[cap(id)] or O.Stone or { Ore = Ctx.Theme.Colors.Marble, Rock = Ctx.Theme.Colors.Cliff }
end

function Ctx.ballName(kind: string): string
	local n = Ctx.Content.Balls and Ctx.Content.Balls[Ctx.ballKind(kind)]
	return if type(n) == "string" then n else cap(Ctx.ballKind(kind))
end

function Ctx.rockName(tier: string): string
	local n = Ctx.Content.Rocks and Ctx.Content.Rocks[Ctx.ballKind(tier)]
	return if type(n) == "string" then n else cap(Ctx.ballKind(tier))
end

-- Shop cosmetics: the equipped item's catalog look for a player attribute ("BallTrail" / "PickSkin") -------------------
function Ctx.shopLook(attr: string): any
	local id = game:GetService("Players").LocalPlayer:GetAttribute(attr)
	if type(id) ~= "string" or id == "" then
		return nil
	end
	local client = Ctx.kit and Ctx.kit.client
	local cat = client and client.catalog and client.catalog()
	if type(cat) == "table" and type(cat.shop) == "table" then
		for _, it in cat.shop do
			if it.id == id then
				return if type(it.look) == "table" then it.look else {}
			end
		end
	end
	return nil
end

-- Settings --------------------------------------------------------------------------------------------------------
function Ctx.reducedMotion(): boolean
	local ok, v = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and v == true
end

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

-- World lookups ---------------------------------------------------------------------------------------------------
function Ctx.world(): Instance?
	return workspace:FindFirstChild("World")
end

function Ctx.find(pathStr: string): Instance?
	local cur: Instance? = Ctx.world()
	for part in string.gmatch(pathStr, "[^%.]+") do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(part)
	end
	return cur
end

function Ctx.posOf(inst: Instance?): Vector3?
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		return if ok then cf.Position else nil
	end
	return nil
end

-- Board geometry (contract §2.3) ------------------------------------------------------------------------------------
Ctx.BoardZ = (Ctx.lay("Board.Z", 9) :: any) :: number
Ctx.FrontZ = Ctx.BoardZ + 3.6 -- just in front of the peg tips (pop-ups and sparks)
Ctx.SpawnY = 252
Ctx.BoardHalfW = 60

return Ctx
