--!strict
--[[
	Game/Abilities: the 5 Ticket abilities, Kit Shop items of kind "ability" (owner: gameplay-engineer; contract §1.9,
	gdd §9). Kit owns price, ownership, equip and cooldown; Abilities.use is the Shop's onAbility (false = refused, no
	cooldown spent).
	| id                | effect                                                        | refused                |
	| ability_ringslow  | server-wide warp (Game.warp: rings + cup at 40% for 20 s)      | "active" (one running) |
	| ability_hypespark | Events.spark (+25% of the Hype target)                         | "fever"                |
	| ability_luckycup  | P.lucky = 3 drops with jackpot x2 (attribute Lucky)            | "charged"              |
	| ability_ballburst | P.burst: the next pick-up carries x2                           | "pending"              |
	| ability_megasplit | P.split: the next drop doubles each ball's w per hit (<= x64)   | "pending"              |
	Abilities.items(): { Item }    Abilities.use(h, item): boolean    Abilities.onPickUp(P, n): n
	Ring Slow / Hype Spark announce to everyone: Fx RingSlow { userId, name, from, until } / HypeSpark { userId, name }.
	GameEvent Ability { id, state = "used" | "refused", reason? } to the user.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)

local Abilities = {}

Abilities.Defs = {
	-- patch 4 (owner: prices raised a lot; was 5K / 75K / 750K / 5M / 50M)
	{ id = "ability_ringslow", price = 50e3, cooldown = 120 },
	{ id = "ability_hypespark", price = 1e6, cooldown = 180 },
	{ id = "ability_luckycup", price = 25e6, cooldown = 150 },
	{ id = "ability_ballburst", price = 1e9, cooldown = 90 },
	{ id = "ability_megasplit", price = 50e9, cooldown = 600 },
}

function Abilities.items(): { any }
	local out = {}
	for _, d in Abilities.Defs do
		table.insert(out, { id = d.id, kind = "ability", price = d.price, cooldown = d.cooldown })
	end
	return out
end

local function refuse(h: any, id: string, reason: string): boolean
	Ctx.event(h, "Ability", { id = id, state = "refused", reason = reason })
	return false
end

function Abilities.use(h: any, item: any): boolean
	local p = Ctx.players[h]
	if not p or not p.ready then
		return false
	end
	local id = item.id
	if id == "ability_ringslow" then
		local ok, why = Ctx.sys.warp()
		if not ok then
			return refuse(h, id, why or "active")
		end
		local a = Ctx.sys.Machine.attrs
		Ctx.fxAll("RingSlow", { userId = h.id, name = h.name, from = a.SlowFrom, ["until"] = a.SlowUntil })
	elseif id == "ability_hypespark" then
		local ok, why = Ctx.sys.Events.spark(p)
		if not ok then
			return refuse(h, id, why or "fever")
		end
		Ctx.fxAll("HypeSpark", { userId = h.id, name = h.name })
	elseif id == "ability_luckycup" then
		if (p.lucky or 0) > 0 then
			return refuse(h, id, "charged")
		end
		p.lucky = Config.Jackpot.LuckyDrops
		Ctx.sys.Players.setAttr(p, "Lucky", true)
	elseif id == "ability_ballburst" then
		if p.burst then
			return refuse(h, id, "pending")
		end
		p.burst = true
	elseif id == "ability_megasplit" then
		if p.split then
			return refuse(h, id, "pending")
		end
		p.split = true
	else
		return false
	end
	Ctx.event(h, "Ability", { id = id, state = "used" })
	Ctx.dirty(p)
	return true
end

-- Ball Burst: the pick-up that consumes it carries x2
function Abilities.onPickUp(p: any, n: number): number
	if p.burst then
		p.burst = false
		Ctx.dirty(p)
		return n * Config.Abilities.BurstMult
	end
	return n
end

return Abilities
