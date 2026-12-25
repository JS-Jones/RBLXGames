--!strict
--[[
	UI/Ctx: shared client helpers for UI/* and View/* (ui-engineer). Every module requires this instead of reaching
	into services itself, so a missing remote or a missing Control module never errors.

	Ctx.Theme, Ctx.Content, Ctx.Config, Ctx.Shared, Ctx.Lib
	Ctx.layout(): table?                Shared.Layout (world-builder data; never world instances: streaming)
	Ctx.control(name): table?           Control.<name> (Pilot, Input, Cam, Buttons) when it loaded, else nil
	Ctx.now(): number                   workspace:GetServerTimeNow()
	Ctx.attr(key, player?): any         a player attribute (LocalPlayer by default)
	Ctx.num(key, default, player?)      a numeric player attribute (NaN-safe)
	Ctx.str(key, player?): string       a string attribute, "" when missing (a "" attr is NOT truthy: learnings 002)
	Ctx.wattr(key): any                 a workspace attribute
	Ctx.on(kind, fn): () -> ()          GameEvent of that kind (server -> client); fn(data)
	Ctx.emit(kind, data)                a local event for other client modules (same hub as Ctx.on)
	Ctx.warnOnce(key, err)              one warn per key per session
	Ctx.fmt(template, params)           Kit Content.format ({key} templates)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = {}

Ctx.Shared = ReplicatedStorage:WaitForChild("Shared")
Ctx.Lib = ReplicatedStorage:WaitForChild("Lib")
Ctx.Theme = require(Ctx.Shared:WaitForChild("Theme") :: any) :: any
Ctx.Content = require(Ctx.Shared:WaitForChild("Content") :: any) :: any
Ctx.Config = require(Ctx.Shared:WaitForChild("Config") :: any) :: any
-- Theme.Colors has no White token (the palette has P.White): every client module uses Colors.White, so fill it in
-- here until the art-director adds it (REQUEST sent). Without it, any white UI or effect errors on assignment.
if Ctx.Theme.Colors and Ctx.Theme.Colors.White == nil then
	Ctx.Theme.Colors.White = Color3.fromRGB(255, 255, 255)
end

type Map = { [string]: any }

local layoutMod: any = false
function Ctx.layout(): any
	if layoutMod == false then
		layoutMod = nil
		local m = Ctx.Shared:FindFirstChild("Layout")
		if m and m:IsA("ModuleScript") then
			local ok, res = pcall(require, m)
			if ok and type(res) == "table" then
				layoutMod = res
			end
		end
	end
	return layoutMod
end

local controlMod: any = false
function Ctx.control(name: string): any
	if controlMod == false then
		local ctl = script.Parent.Parent:FindFirstChild("Control")
		if ctl and ctl:IsA("ModuleScript") then
			local ok, res = pcall(require, ctl)
			controlMod = if ok and type(res) == "table" then res else nil
		else
			return nil -- not built yet; retry next call
		end
	end
	local c = controlMod
	return if type(c) == "table" then c[name] else nil
end

function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

function Ctx.attr(key: string, p: Player?): any
	local pl = p or Players.LocalPlayer
	return pl and pl:GetAttribute(key)
end

function Ctx.num(key: string, default: number, p: Player?): number
	local v = Ctx.attr(key, p)
	return if type(v) == "number" and v == v then v else default
end

function Ctx.str(key: string, p: Player?): string
	local v = Ctx.attr(key, p)
	return if type(v) == "string" then v else ""
end

function Ctx.wattr(key: string): any
	return workspace:GetAttribute(key)
end

local warned: { [string]: boolean } = {}
function Ctx.warnOnce(key: string, err: any)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CooCarry] " .. key .. ": " .. tostring(err))
end

-- the event hub: server GameEvents + local events share one listener table
local listeners: { [string]: { (any) -> () } } = {}
local hooked = false

function Ctx.emit(kind: string, data: any)
	local list = listeners[kind]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, data)
		if not ok then
			Ctx.warnOnce("on:" .. kind, err)
		end
	end
end

local function hook()
	if hooked then
		return
	end
	hooked = true
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		local ev = remotes and remotes:WaitForChild("GameEvent", 60)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(kind: any, data: any)
				if type(kind) == "string" then
					Ctx.emit(kind, if type(data) == "table" then data else {})
				end
			end)
		end
	end)
end

function Ctx.on(kind: string, fn: (any) -> ()): () -> ()
	hook()
	local list = listeners[kind]
	if not list then
		list = {}
		listeners[kind] = list
	end
	table.insert(list, fn)
	return function()
		local l = listeners[kind]
		local i = l and table.find(l, fn)
		if l and i then
			table.remove(l, i)
		end
	end
end

local formatter: any = false
function Ctx.fmt(template: string, params: Map?): string
	if formatter == false then
		formatter = nil
		local ok, m = pcall(function()
			return require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("Shared"):WaitForChild("Content") :: any)
		end)
		if ok and type(m) == "table" and type(m.format) == "function" then
			formatter = m.format
		end
	end
	if formatter then
		local ok, s = pcall(formatter, template, params or {})
		if ok and type(s) == "string" then
			return s
		end
	end
	return (string.gsub(template, "{(%w+)}", function(k)
		local v = params and params[k]
		return if v ~= nil then tostring(v) else ""
	end))
end

return Ctx
