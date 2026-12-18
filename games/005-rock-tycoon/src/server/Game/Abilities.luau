--!strict
--[[
	Game/Abilities: the Shop abilities (owner: gameplay-engineer; GDD §9). Modest by design.
	Kit Shop onAbility -> Abilities.use(h, item): boolean
	  ability_magnet  Rock Magnet, `duration` s: mining reach + Config.Abilities.Magnet.Reach and every swing counts
	                  HitMult hits (two veins' worth of work at once)
	  ability_sprint  Sprint, `duration` s: WalkSpeed x Config.Abilities.Sprint.Walk
	Abilities.magnet(P): boolean   Abilities.walk(P): number (the WalkSpeed now)   Abilities.step(dt)
	Player attributes MagnetUntil / SprintUntil (server time) for the HUD.
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config

local Abilities = {}

function Abilities.magnet(P: any): boolean
	return Ctx.now() < (P.magnetUntil or 0)
end

function Abilities.walk(P: any): number
	local w = P.d.walk
	if Ctx.now() < (P.sprintUntil or 0) then
		w *= Config.Abilities.Sprint.Walk
	end
	return w
end

function Abilities.use(h: any, item: any): boolean
	local P = Ctx.players[h]
	if not (P and P.ready and item) then
		return false
	end
	local now = Ctx.now()
	local dur = item.duration or 15
	if item.id == "ability_magnet" then
		P.magnetUntil = now + dur
		Ctx.attr(P, "MagnetUntil", P.magnetUntil)
	elseif item.id == "ability_sprint" then
		P.sprintUntil = now + dur
		Ctx.attr(P, "SprintUntil", P.sprintUntil)
		Ctx.sys.Players.applyWalk(P)
	else
		return false
	end
	Ctx.toast(h, "AbilityUsed." .. item.id)
	return true
end

function Abilities.step(_dt: number)
	local P = Ctx.owner
	if P and P.ready and P.sprintUntil and Ctx.now() >= P.sprintUntil then
		P.sprintUntil = nil
		Ctx.sys.Players.applyWalk(P)
	end
end

return Abilities
