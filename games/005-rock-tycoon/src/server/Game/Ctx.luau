--!strict
--[[
	Game/Ctx: shared server state and helpers (owner: gameplay-engineer; contract §5). No logic of its own, so systems
	never require each other in a cycle; Game/init wires them through Ctx.sys.

	Ctx.Kit, Ctx.Config, Ctx.Formula, Ctx.Layout, Ctx.Anchors, Ctx.Content
	Ctx.players { [Handle]: P }    Ctx.owner: P?   (the one player who owns the plot; solo servers)
	Ctx.manual                     true in headless tests (no budgets, no characters)
	Ctx.sys                        { Players, Pads, Mining, Factory, Belt, Carry, Balls, Board, SafetyNet, Guide, Goals, Stats }
	Ctx.now(): number              Kit Clock (fake in tests)
	Ctx.data(h): table?            data.game
	Ctx.event(h, name, payload)    GameEvent to the owner    Ctx.toast(h, key, params?)  (key = a Content path)
	Ctx.dirty(P)                   a coalesced State push (<= Config.State.MaxPerSec)
	Ctx.saveSoon(P)                a coalesced save (Players flushes >= Config.Save.Every s apart)
	Ctx.credit(h, amount, reason): number   EVERY game credit (finite, >= 0, balance <= Config.Pay.BalanceCap)
	Ctx.world(fn, ...): any        calls ServerScriptService.Server.World[fn](...) under pcall when the world exists; a
	                               MISSING function is an error (Ctx.errors), so it can't hide (QA B-1)
	Ctx.ws(name, value)            a workspace attribute     Ctx.attr(P, name, value)   a player attribute (Kit Handles)
	Ctx.err(msg)                   records + warns (Ctx.errors for tests)
	Ctx.pos(P): Vector3?           the HRP position (fakes: P.vpos)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Ctx = {}

Ctx.Kit = Kit
Ctx.Config = require(Shared:WaitForChild("Config")) :: any
Ctx.Formula = require(Shared:WaitForChild("Formula")) :: any
Ctx.Layout = require(Shared:WaitForChild("Layout")) :: any
Ctx.Anchors = require(Shared:WaitForChild("Anchors")) :: any
Ctx.Content = require(Shared:WaitForChild("Content")) :: any
Ctx.players = {} :: { [any]: any }
Ctx.owner = nil :: any
Ctx.manual = false
Ctx.sys = {} :: { [string]: any }
Ctx.errors = {} :: { string }
Ctx.worldModule = nil :: any
Ctx.missing = {} :: { [string]: boolean }

function Ctx.now(): number
	return Kit.Clock.now()
end

function Ctx.data(h: any): { [string]: any }?
	local d = Kit.Store.get(h)
	return d and d.game
end

function Ctx.event(h: any, name: string, payload: any)
	Kit.Net.fire(h, "GameEvent", name, payload)
end

function Ctx.toast(h: any, key: string, params: { any }?)
	Ctx.event(h, "Toast", { key = key, params = params })
end

function Ctx.dirty(P: any)
	if P then
		P.stateDirty = true
	end
end

function Ctx.saveSoon(P: any)
	if P then
		P.saveDirty = true
	end
end

function Ctx.err(msg: string)
	table.insert(Ctx.errors, msg)
	if #Ctx.errors > 50 then
		table.remove(Ctx.errors, 1)
	end
	warn("[RT] " .. msg)
end

function Ctx.credit(h: any, amount: number, reason: string): number
	local C = Kit.Currency
	local bal = C.balance(h)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return bal
	end
	local room = Ctx.Config.Pay.BalanceCap - bal
	if room <= 0 then
		return bal
	end
	return C.credit(h, math.min(amount, room), reason)
end

function Ctx.world(fn: string, ...: any): any
	local W = Ctx.worldModule
	if W == nil then
		local server = script.Parent.Parent
		local m = server:FindFirstChild("World")
		if m and m:IsA("ModuleScript") then
			local ok, res = pcall(require, m)
			W = if ok then res else false
		else
			W = false
		end
		Ctx.worldModule = W
	end
	if not W then
		return nil -- no world in this place (pure tests)
	end
	if type(W[fn]) ~= "function" then
		-- QA B-1: a missing World function must be loud (Ctx.errors fails the tests), never silently skipped
		if not Ctx.missing[fn] then
			Ctx.missing[fn] = true
			Ctx.err("World." .. fn .. " is missing")
		end
		return nil
	end
	local ok, res = pcall(W[fn], ...)
	if not ok then
		Ctx.err("World." .. fn .. ": " .. tostring(res))
		return nil
	end
	return res
end

function Ctx.ws(name: string, value: any)
	if workspace:GetAttribute(name) ~= value then
		workspace:SetAttribute(name, value)
	end
end

function Ctx.attr(P: any, name: string, value: any)
	if P.h.attrs[name] ~= value then
		Kit.Handles.setAttr(P.h, name, value)
	end
end

function Ctx.pos(P: any): Vector3?
	if P.h.fake then
		return P.vpos
	end
	local pl = P.h.player
	local char = pl and pl.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

return Ctx
