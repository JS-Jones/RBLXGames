--!strict
--[[
	Game/Rebirth: Kit Prestige's game side (owner: gameplay-engineer; GDD §8, contract §2.10, §6).
	Cost $1T x 3^n (spend-all), Cash x2^n forever (Prestige curve "pow"). The altar (pad id "rebirth", shown once the
	Elemental Altar `area5` is owned) never buys on a step: stepping on it sends GameEvent RebirthCard (the preview);
	only KitAction Prestige(true) (the card's confirm) rebirths.
	Rebirth.reset(h, d)      inside Kit's Store.update: pads, veins (every vein refills), pack, tank, platform (the 3
	                         starters), lifetime -> defaults; lastRun = runSecs, runSecs = 0. Kept: stats, tutorial, total, richLeft, autoDrop (the AUTO
	                         choice: an Auto Carry holder's belt comes back as it was), Kit keys (Rebirths, shop, goals,
	                         daily, best).
	Rebirth.busy(h): string? "locked" (no Elemental Altar), "busy" (a pour or a fall in flight), nil = allowed
	Rebirth.after(h, level)  Hooks "Prestige": the runtime reset (belt, furnace, carry, drops, mining), World.resetPads,
	                         veins, board + best lane, pads, attributes, State; toast via the kit's Prestige KitEvent
	Rebirth.card(P)          GameEvent RebirthCard (Kit Prestige.preview + locked + F7 thisRun / lastRun (s) /
	                         lastRunText for Content.Rebirth.LastRun)
	Rebirth.fmt(secs): string "1h 58m"
]]

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config

local Rebirth = {}

function Rebirth.reset(_h: any, d: any)
	local g = d.game
	g.pads = {}
	g.veins = {}
	g.pack = {}
	g.tank = {}
	g.platform = { { k = "starter", v = Config.Starter.Value, n = Config.Starter.Count } }
	g.lifetime = 0
	g.lastRun = g.runSecs or 0
	g.runSecs = 0
end

function Rebirth.busy(h: any): string?
	local P = Ctx.players[h]
	local g = Ctx.data(h)
	if not (P and g) then
		return "loading"
	end
	if not g.pads.area5 then
		return "locked"
	end
	if P.drop or P.adrop or P.pouring then
		return "busy"
	end
	return nil
end

-- "1h 58m" / "42m" / "35s"
function Rebirth.fmt(secs: number): string
	local s = math.max(0, math.floor(secs))
	local hh, mm = s // 3600, (s % 3600) // 60
	if hh > 0 then
		return ("%dh %02dm"):format(hh, mm)
	elseif mm > 0 then
		return ("%dm"):format(mm)
	end
	return ("%ds"):format(s)
end

function Rebirth.card(P: any)
	local v = Kit.Prestige.preview(P.h)
	v.locked = Rebirth.busy(P.h) == "locked"
	-- F7: Content.Rebirth.LastRun ("Last run: %s") with lastRunText; thisRun = this run so far (s)
	local g = Ctx.data(P.h)
	local last = g and g.lastRun or 0
	v.thisRun = g and g.runSecs or 0
	v.lastRun = if last > 0 then last else nil
	v.lastRunText = if last > 0 then Rebirth.fmt(last) else nil
	if v.locked then
		v.reasonKey = "Rebirth.Locked" -- Content.Rebirth.Locked (the KitAction reason uses Content.Kit.Reasons.locked)
		Ctx.toast(P.h, "Rebirth.Locked")
	end
	Ctx.event(P.h, "RebirthCard", v)
end

function Rebirth.after(h: any, level: number)
	local P = Ctx.players[h]
	if not P then
		return
	end
	local S = Ctx.sys
	S.Mining.stop(P)
	S.Balls.clear(P)
	table.clear(P.carry)
	S.Factory.reset()
	S.Belt.reset()
	Ctx.world("resetPads")
	S.Players.rederive(P)
	S.Mining.onJoin(P)
	S.Board.apply(P, false)
	S.Pads.refresh(P) -- removes every shown pad of the old run (and the altar), shows the opening's
	S.Players.publish(P) -- AutoDrop = owns the belt (pad or Auto Carry pass) and the kept AUTO choice
	Ctx.event(h, "Rebirth", { level = level, mult = Kit.Prestige.mult(h) })
	Ctx.saveSoon(P)
	Ctx.dirty(P)
end

return Rebirth
