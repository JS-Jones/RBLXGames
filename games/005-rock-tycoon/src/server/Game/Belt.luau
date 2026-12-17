--!strict
--[[
	Game/Belt: the conveyor in belt time, the multiplier gates and the hand-off to the platform (owner: gameplay-engineer;
	contract §2.4). No physics: one belt time tau advances only while the belt runs (workspace BeltTauAt, BeltSince,
	BeltRunning; clients use Motion.beltTau / beltS / beltPos).
	Belt.add(P, kind, v)          a ball enters at s = 0 (GameEvent BeltAdd { id, kind, tau, v })
	Belt.items(): { Item }        Item = { id, kind, v, tauE, gate (next gate slot) }
	Belt.running(): boolean       Belt.tau(): number    Belt.count(): number
	Belt.step(dt)                 gates multiply a ball as it crosses an OWNED gate (BeltGate { id, gate, v }); at the end a
	                              ball joins the platform (BeltTake { ids }); a full platform stops the belt (and so the
	                              furnace) until there is room
	Belt.onLeave(P)               every belt ball -> the platform at its current value
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Belt = {}

local items: { any } = {}
local tauAt = 0
local since = 0
local running = true
local nextId = 0

local function publish()
	Ctx.ws("BeltTauAt", tauAt)
	Ctx.ws("BeltSince", since)
	Ctx.ws("BeltRunning", running)
end

function Belt.tau(): number
	if running then
		return tauAt + math.max(0, Ctx.now() - since)
	end
	return tauAt
end

local function setRunning(on: boolean)
	if on == running then
		return
	end
	tauAt = Belt.tau()
	since = Ctx.now()
	running = on
	publish()
end

function Belt.running(): boolean
	return running
end

function Belt.items(): { any }
	return items
end

function Belt.count(): number
	return #items
end

function Belt.add(P: any, kind: string, v: number)
	nextId += 1
	local it = { id = nextId, kind = kind, v = v, tauE = Belt.tau(), gate = 1 }
	table.insert(items, it)
	Ctx.event(P.h, "BeltAdd", { id = it.id, kind = kind, tau = it.tauE, v = v })
end

function Belt.step(_dt: number)
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	local cap = P.d.platform
	if not running then
		if Formula.runsCount(g.platform) < cap then
			setRunning(true)
		else
			return
		end
	end
	local tau = Belt.tau()
	local L = Anchors.BeltLength
	local GS = Anchors.GateS
	local taken = {}
	local i = 1
	while i <= #items do
		local it = items[i]
		local s = math.clamp(Config.Belt.Speed * (tau - it.tauE), 0, L)
		while it.gate <= #GS and s >= GS[it.gate] do
			local mult = P.d.gates[it.gate]
			if mult then
				it.v *= mult
				Ctx.event(P.h, "BeltGate", { id = it.id, gate = it.gate, v = it.v })
			end
			it.gate += 1
		end
		if s >= L then
			if Formula.runsCount(g.platform) < cap then
				Formula.addRun(g.platform, it.kind, it.v, 1)
				table.insert(taken, it.id)
				table.remove(items, i)
				continue
			end
			setRunning(false)
			Ctx.toast(P.h, "Mining.PlatformFull")
			break
		end
		i += 1
	end
	if #taken > 0 then
		Ctx.event(P.h, "BeltTake", { ids = taken })
		Ctx.sys.Players.publish(P)
		Ctx.saveSoon(P)
		Ctx.dirty(P)
	end
end

function Belt.onLeave(P: any)
	local g = Ctx.data(P.h)
	if g then
		for _, it in items do
			Formula.addRun(g.platform, it.kind, it.v, 1)
		end
	end
	table.clear(items)
end

function Belt.onJoin(_P: any)
	Belt.reset()
end

function Belt.reset()
	table.clear(items)
	tauAt = 0
	since = Ctx.now()
	running = true
	publish()
end

return Belt
