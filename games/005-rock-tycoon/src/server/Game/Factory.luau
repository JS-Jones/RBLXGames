--!strict
--[[
	Game/Factory: the tank (FIFO rocks) and the furnace, plus the elemental producers (owner: gameplay-engineer;
	contract §2.4). The furnace only works while the belt runs (a full platform pauses it; nothing is lost).
	Factory.load(P): (loaded, kept)   pack -> tank, every rock that fits (TankLoaded { n, kept }; toasts)
	Factory.step(dt)                  10 Hz TankPad check; smelting: the oldest rock, `smelt` s, then `mold` balls
	                                  (+1 in Double Smelt) 0.4 s apart onto the belt; producers: a ball every `every` s
	Factory.current(): { tier, rich, left }?   the rock in the furnace     Factory.pending(): number (balls queued)
	Factory.onLeave(P)                the in-smelt rock -> the FRONT of the tank; queued balls -> the platform
	Factory.onPad(P)                  furnace / smelt / producer bought
	Factory.onTank(P): boolean        HRP on the tank's step pad
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Factory = {}

local cur: any = nil
local queue: { any } = {}
local prodT: { [string]: number } = {}
local acc = 0
local onPadPrev = false

function Factory.current(): any
	return cur
end

function Factory.pending(): number
	return #queue
end

function Factory.onTank(P: any): boolean
	local p = Ctx.pos(P)
	if not p then
		return false
	end
	local T = Anchors.TankPad
	local flat = Vector3.new(p.X - T.center.X, 0, p.Z - T.center.Z).Magnitude
	return flat <= Config.Tank.Reach and p.Y - T.center.Y <= Config.Tank.MaxY and p.Y - T.center.Y >= -2
end

function Factory.load(P: any): (number, number)
	local g = Ctx.data(P.h)
	if not g or #g.pack == 0 then
		return 0, 0
	end
	if P.d.tank <= 0 then
		Ctx.toast(P.h, "Mining.NoTank")
		return 0, #g.pack
	end
	local room = P.d.tank - #g.tank
	local n = math.max(0, math.min(room, #g.pack))
	for _ = 1, n do
		table.insert(g.tank, table.remove(g.pack, 1))
	end
	local kept = #g.pack
	-- one path only (QA m-2): the client toasts TankLoaded { n, kept }
	if n > 0 or kept > 0 then
		Ctx.event(P.h, "TankLoaded", { n = n, kept = kept })
	end
	if n > 0 then
		g.stats.treks = (g.stats.treks or 0) + 1
		-- the daily "trek" quest: rocks from your newest open area
		local newest = Factory.newestTiers(P)
		for i = #g.tank - n + 1, #g.tank do
			if newest[string.gsub(g.tank[i], "%*$", "")] then
				Ctx.Kit.count(P.h, "treks", 1)
				break
			end
		end
	end
	Ctx.sys.Players.publish(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
	return n, kept
end

local AREA_ORDER = { "edge", "quarry", "cave", "magma", "diamond" }

-- the rock tiers of the newest open area with veins
function Factory.newestTiers(P: any): { [string]: boolean }
	local out = {}
	for i = #AREA_ORDER, 1, -1 do
		local a = AREA_ORDER[i]
		if P.d.areas[a] then
			for _, v in Config.Areas[a].veins do
				out[v.tier] = true
			end
			return out
		end
	end
	return out
end

local function emit(P: any, kind: string, v: number)
	Ctx.sys.Belt.add(P, kind, v)
end

function Factory.step(dt: number)
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	acc += dt
	if acc >= 0.1 then
		acc = 0
		local on = Factory.onTank(P)
		-- on entry always (it toasts "no tank" / "tank full"); while standing, whenever room opens up
		if on and #g.pack > 0 and (not onPadPrev or #g.tank < P.d.tank) then
			Factory.load(P)
		end
		onPadPrev = on
	end
	local Belt = Ctx.sys.Belt
	if not P.d.furnace or not Belt.running() then
		return
	end
	local now = Ctx.now()
	while #queue > 0 and now >= queue[1].at do
		local b = table.remove(queue, 1)
		emit(P, b.kind, b.v)
	end
	if cur == nil and #g.tank > 0 then
		local t = table.remove(g.tank, 1)
		local tier = string.gsub(t, "%*$", "")
		cur = { tier = tier, rich = string.sub(t, -1) == "*", left = P.d.smelt }
		Ctx.sys.Players.publish(P)
		Ctx.saveSoon(P)
	end
	if cur then
		cur.left -= dt
		if cur.left <= 0 then
			local n = P.d.mold
			if workspace:GetAttribute("KitEventKind") == "DoubleSmelt" and workspace:GetAttribute("KitEventActive") == true then
				n += 1
			end
			local v = Formula.ballValue(cur.tier, cur.rich)
			for i = 1, n do
				table.insert(queue, { kind = cur.tier, v = v, at = now + (i - 1) * Config.Smelt.Gap })
			end
			g.stats.smelted += n
			Ctx.Kit.count(P.h, "smelted", n)
			Ctx.event(P.h, "Smelted", { kind = cur.tier, n = n })
			cur = nil
			Ctx.dirty(P)
		end
	end
	for _, id in P.d.producers do
		local E = Config.Elementals[id]
		if E then
			prodT[id] = (prodT[id] or 0) + dt
			if prodT[id] >= E.every then
				prodT[id] -= E.every
				emit(P, id, E.value)
			end
		end
	end
end

function Factory.onLeave(P: any)
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	if cur then
		table.insert(g.tank, 1, cur.tier .. (if cur.rich then "*" else ""))
		cur = nil
	end
	for _, b in queue do
		Formula.addRun(g.platform, b.kind, b.v, 1)
	end
	table.clear(queue)
end

function Factory.onPad(_P: any) end

function Factory.onJoin(_P: any)
	Factory.reset()
end

function Factory.reset()
	cur = nil
	table.clear(queue)
	table.clear(prodT)
	acc = 0
	onPadPrev = false
end

return Factory
