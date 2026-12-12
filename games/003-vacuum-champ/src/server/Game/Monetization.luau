--!strict
--[[
	Game/Monetization: the game side of Robux (contract 1.5, adv. 14-16). Every grant returns TRUE (false would be
	NotProcessedYet: an endless retry on a paid receipt). The grant is the only real gate.

	Monetization.grantSelfEject(h): true   valid -> eject now; else +1 saved ejectCredit ("EJECT (1 owned)")
	Monetization.ejectUse(h): (boolean, string?)   the EjectUse remote: credit first, else prompt the product
	Monetization.canEject(a): (boolean, string?)
	Monetization.grantParty(h): true       next round's modifier, or queued for the round after
	Monetization.onEnter(h)                Extra Life: +1 once per round per UserId
	Monetization.onPurchase(h, key)        StarterBundle: the Day One title
	Monetization.roundStart()  Monetization.partyQueue(): number
	Player attributes: EjectCredit, EjectUsed.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Ctx = require(script.Parent.Ctx)

local Monetization = {}

local extraGiven: { [number]: boolean } = {}
local party = 0

local function credit(h: any): number
	local d = Kit.Store.get(h)
	return if d and d.game then d.game.ejectCredit or 0 else 0
end

local function publishCredit(h: any)
	Kit.Handles.setAttr(h, "EjectCredit", credit(h))
end
Monetization.publishCredit = publishCredit

function Monetization.canEject(a: any): (boolean, string?)
	if not a or not a.binned or not Kit.Rounds.inRound(a.h) then
		return false, "notBinned"
	end
	if a.ejectUsed then
		return false, "used"
	end
	if Ctx.S.Nozzle.state() == "KNOCKED_DOWN" then
		return false, "down"
	end
	if a.binEndsAt - Ctx.now() <= Config.Bin.Clutch then
		return false, "clutch"
	end
	return true, nil
end

local function doEject(a: any)
	a.ejectUsed = true
	Kit.Handles.setAttr(a.h, "EjectUsed", true)
	Ctx.S.Bin.eject(a)
end

function Monetization.grantSelfEject(h: any): boolean
	local a = Ctx.S.Actors.get(h)
	if Monetization.canEject(a) then
		doEject(a)
	else
		Kit.Store.update(h, function(d)
			d.game.ejectCredit = (d.game.ejectCredit or 0) + 1
		end)
		publishCredit(h)
		Ctx.emit(h, "toast", { id = "EjectSaved" })
	end
	return true
end

function Monetization.ejectUse(h: any): (boolean, string?)
	local a = Ctx.S.Actors.get(h)
	local ok, why = Monetization.canEject(a)
	if not ok then
		Ctx.emit(h, "toast", { id = if why == "used" then "SelfEjectUsed" else "SelfEjectBlocked" })
		return false, why
	end
	if credit(h) > 0 then
		Kit.Store.update(h, function(d)
			d.game.ejectCredit = math.max(0, (d.game.ejectCredit or 0) - 1)
		end)
		publishCredit(h)
		doEject(a)
		return true, nil
	end
	local pok, reason = Kit.Robux.prompt(h, "SelfEject")
	return pok, reason
end

function Monetization.grantParty(h: any): boolean
	party += 1
	workspace:SetAttribute("PartyQueue", party)
	Kit.Announce.all("PopcornPartyGift", { name = h.name }, { chat = true, kind = "gold", cooldown = 0 })
	return true
end

function Monetization.partyQueue(): number
	return party
end

-- called at each round start: a queued party is used by the next round (modifiers are M2; the count is kept)
function Monetization.roundStart()
	table.clear(extraGiven)
	if party > 0 then
		party -= 1
		workspace:SetAttribute("PartyQueue", party)
		workspace:SetAttribute("Modifier", "PopcornParty")
	else
		workspace:SetAttribute("Modifier", "Standard")
	end
end

function Monetization.onEnter(h: any)
	if extraGiven[h.id] then
		return
	end
	if Kit.Robux.enabled() and Kit.Robux.owns(h, "ExtraLife") then
		extraGiven[h.id] = true
		Kit.Lives.add(h, 1)
	end
end

function Monetization.onPurchase(h: any, key: string)
	if key == "StarterBundle" then
		Kit.Store.update(h, function(d)
			d.game.titles = d.game.titles or {}
			d.game.titles.DayOne = true
		end)
	end
end

function Monetization.reset()
	table.clear(extraGiven)
	party = 0
	workspace:SetAttribute("PartyQueue", 0)
end

return Monetization
