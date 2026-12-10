--!strict
--[[
	Game/Ctx: shared server state and helpers for the Game systems (owner: gameplay-engineer). No logic of its own,
	so the systems never require each other in a cycle; Game/init wires them through Ctx.sys.

	Ctx.Kit                     Lib.Kit.Server
	Ctx.players                 { [Handle]: P }  (P = one player's runtime record, see Players.luau)
	Ctx.order                   { P } in join order (round robin)
	Ctx.manual                  true in headless tests (no budgets, no real characters)
	Ctx.sys                     { Players, Trips, Balls, Machine, Training, Upgrades, Tutorial, Stats }
	Ctx.now(): number           Kit Clock (fake in tests)
	Ctx.data(h): table?         the saved game blob (Store data.game)
	Ctx.event(h, name, payload) GameEvent to one player     Ctx.toast(h, key, params?)  (key = a Content path,
	                            e.g. "Onboarding.BuyFirst" or "Training.DeckLocked" with params { 5 })
	Ctx.fxAll(name, payload)    Fx to everyone              Ctx.dirty(P)  (schedules a private State push)
	Ctx.err(msg)                records + warns (Ctx.errors is read by tests)
	Ctx.credit(h, amount, reason): number   EVERY game credit goes through here (QA-21): non-finite or negative
	                            amounts are refused, and the amount is clamped so the balance stays <= Pay.BalanceCap
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)

export type Handle = any

local Ctx = {}

Ctx.Kit = Kit
Ctx.players = {} :: { [any]: any }
Ctx.order = {} :: { any }
Ctx.manual = false
Ctx.sys = {} :: { [string]: any }
Ctx.errors = {} :: { string }

function Ctx.now(): number
	return Kit.Clock.now()
end

function Ctx.data(h: Handle): { [string]: any }?
	local d = Kit.Store.get(h)
	if not d then
		return nil
	end
	return d.game
end

function Ctx.event(h: Handle, name: string, payload: any)
	Kit.Net.fire(h, "GameEvent", name, payload)
end

function Ctx.toast(h: Handle, key: string, params: { any }?)
	Ctx.event(h, "Toast", { key = key, params = params })
end

function Ctx.fxAll(name: string, payload: any)
	Kit.Net.fireAll("Fx", name, payload)
end

function Ctx.dirty(p: any)
	p.stateDirty = true
end

function Ctx.err(msg: string)
	table.insert(Ctx.errors, msg)
	if #Ctx.errors > 50 then
		table.remove(Ctx.errors, 1)
	end
	warn("[Game] " .. msg)
end

function Ctx.credit(h: Handle, amount: number, reason: string): number
	local C = Kit.Currency
	local bal = C.balance(h)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return bal
	end
	local cap = require(game:GetService("ReplicatedStorage").Shared.Config).Pay.BalanceCap
	local room = cap - bal
	if room <= 0 then
		return bal
	end
	return C.credit(h, math.min(amount, room), reason)
end

function Ctx.get(h: Handle): any?
	return Ctx.players[h]
end

return Ctx
