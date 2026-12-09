--!strict
--[[
	Game/Supersize: prestige (owner: gameplay-engineer; contract §1.11, gdd §10).
	Supersize.request(P, confirm): { ok, reason?, level?, cost, keeps, resets, bonus }   the Supersize remote
		false = preview. true: loaded, not carrying, on no deck / station / slide / jump, balance >= 50M x 5^S. Spends the
		WHOLE balance, resets the 4 upgrades to 1 and Strength to { 1, 0 }; S += 1. Keeps Speed, Jump, floors, visited
		flags, shop, abilities, Best and the streak. Bonus 1 + 0.5 S on Tickets (Formula.mult) and training XP.
		Reasons: "loading" "busy" "carrying" "funds". Attributes Supersize, BallTier = min(S, MaxTier); Fx Supersize.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Supersize = {}

local KEEPS = { "speed", "jump", "floors", "shop", "abilities", "best", "streak" }
local RESETS = { "tickets", "upgrades", "strength" }

function Supersize.request(p: any, confirm: boolean): { [string]: any }
	local d = Ctx.data(p.h)
	local K = Ctx.Kit
	if not p.ready or not d then
		return { ok = false, reason = "loading", cost = 0, keeps = KEEPS, resets = RESETS }
	end
	local S = d.supersize or 0
	local cost = Formula.supersizeCost(S)
	local out = { ok = true, cost = cost, keeps = KEEPS, resets = RESETS, level = S, bonus = Formula.bonus(S + 1) }
	if not confirm then
		return out
	end
	if p.carry > 0 then
		out.ok, out.reason = false, "carrying"
		return out
	end
	if p.deck > 0 or (p.station or 0) > 0 or (p.slideDeck or 0) > 0 or p.jumpT0 ~= nil then
		out.ok, out.reason = false, "busy"
		return out
	end
	local balance = K.Currency.balance(p.h)
	if balance < cost or not K.Currency.spend(p.h, balance) then
		out.ok, out.reason = false, "funds"
		return out
	end
	for _, id in Config.Upgrades.Order do
		d.upgrades[id] = 1
	end
	d.strength = { level = 1, xp = 0 }
	d.supersize = S + 1
	out.level = d.supersize
	Ctx.sys.Players.setAttr(p, "Supersize", d.supersize)
	Ctx.sys.Players.setAttr(p, "BallTier", math.min(d.supersize, Config.Supersize.MaxTier))
	Ctx.fxAll("Supersize", { userId = p.h.id, name = p.h.name, level = d.supersize })
	Ctx.sys.Boards.update(p)
	Ctx.dirty(p)
	return out
end

return Supersize
