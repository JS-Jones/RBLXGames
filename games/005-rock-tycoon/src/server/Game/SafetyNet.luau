--!strict
--[[
	Game/SafetyNet: the LAST-RESORT refill (owner: gameplay-engineer; contract §2.8; owner rule). Every Every s, it fires
	only when ALL hold: pack, tank, belt, platform and carry empty; no rock in the furnace and no queued ball; no pour
	or drop in flight; no open vein you can mine; no elemental producer; no visible pad you can afford; Cooldown s since
	the last. Then 3 Starter balls land on the platform (toast SafetyNet.Toast, stats.nets += 1).
	SafetyNet.check(P): boolean   SafetyNet.needed(P): (boolean, reason?)   SafetyNet.step(dt)
]]

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local SafetyNet = {}

local acc = 0
local lastAt = -math.huge

function SafetyNet.needed(P: any): (boolean, string?)
	local g = Ctx.data(P.h)
	if not g then
		return false, "loading"
	end
	if #g.pack > 0 or #g.tank > 0 then
		return false, "rocks"
	end
	if Formula.runsCount(g.platform) > 0 or Formula.runsCount(P.carry) > 0 then
		return false, "balls"
	end
	local S = Ctx.sys
	if S.Belt.count() > 0 or S.Factory.current() ~= nil or S.Factory.pending() > 0 then
		return false, "factory"
	end
	if P.drop ~= nil or P.adrop ~= nil then
		return false, "drop"
	end
	if #P.d.producers > 0 then
		return false, "producer"
	end
	for area, open in P.d.areas do
		if open then
			for _, e in (Anchors.Veins[area] or {}) do
				local spec = S.Mining.spec(e.id)
				if spec and S.Mining.left(e.id) > 0 and Formula.canMine(spec.tier, P.d.pickaxe) then
					return false, "veins"
				end
			end
		end
	end
	local bal = Kit.Currency.balance(P.h)
	for _, id in S.Pads.visible(P) do
		if Config.PadById[id].price <= bal then
			return false, "afford"
		end
	end
	if Ctx.now() - lastAt < Config.SafetyNet.Cooldown then
		return false, "cooldown"
	end
	return true, nil
end

function SafetyNet.check(P: any): boolean
	local need = SafetyNet.needed(P)
	if not need then
		return false
	end
	local g = Ctx.data(P.h)
	if not g then
		return false
	end
	lastAt = Ctx.now()
	Formula.addRun(g.platform, "starter", Config.Starter.Value, Config.Starter.Count)
	g.stats.nets += 1
	Ctx.event(P.h, "SafetyNet", { n = Config.Starter.Count }) -- the client toasts it (one path, QA m-2)
	Ctx.sys.Players.publish(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
	return true
end

function SafetyNet.step(dt: number)
	acc += dt
	if acc < Config.SafetyNet.Every then
		return
	end
	acc = 0
	local P = Ctx.owner
	if P and P.ready then
		SafetyNet.check(P)
	end
end

function SafetyNet.reset()
	acc = 0
	lastAt = -math.huge
end

return SafetyNet
