--!strict
-- Shop: the Fossil Shop (GDD 16.2; design/contract.md 5.3, 6.3). Cosmetic only; every rule checked on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Shop = {}

local ITEMS: { [string]: { id: string, kind: string, price: number } } = {}
for _, it in Config.Shop.Items do
	ITEMS[it.id] = { id = it.id, kind = it.kind, price = it.price }
end
-- rev 4 (gdd 26.4): abilities, bought once, one equipped, changed only in the lobby
for _, it in (Config.Shop :: any).Abilities or {} do
	ITEMS[it.id] = { id = it.id, kind = "ability", price = it.price }
end

local function kindOf(id: string): string?
	local it = ITEMS[id]
	if it then
		return it.kind
	end
	if table.find(Config.Shop.IndexItems, id) or id == Config.Shop.DefaultOrb then
		return "orb"
	end
	if id == Config.Shop.DefaultTrail then
		return "trail"
	end
	return nil
end
Shop.kindOf = kindOf

function Shop.cheapestUnowned(data: { [string]: any }): { id: string, price: number }?
	local best: { id: string, price: number }? = nil
	for _, it in Config.Shop.Items do
		if not data.owned[it.id] and (best == nil or it.price < best.price) then
			best = { id = it.id, price = it.price }
		end
	end
	return best
end

-- The cheapest unowned item the player can afford now, if any.
function Shop.affordable(data: { [string]: any }): { id: string, price: number }?
	local best: { id: string, price: number }? = nil
	for _, it in Config.Shop.Items do
		if not data.owned[it.id] and it.price <= (data.fossils or 0) and (best == nil or it.price < best.price) then
			best = { id = it.id, price = it.price }
		end
	end
	return best
end

function Shop.equip(ps: PState, itemId: any): (boolean, string?)
	if type(itemId) ~= "string" then
		return false, "BadArg"
	end
	local kind = kindOf(itemId)
	if not kind then
		return false, "Unknown"
	end
	if not ps.data.owned[itemId] then
		return false, "NotOwned"
	end
	if kind == "ability" then
		if ps.run then
			return false, "InRound"
		end
		-- equipping the equipped ability again takes it off
		local nextId = if ps.data.equippedAbility == itemId then "" else itemId
		ps.data.equippedAbility = nextId
		Registry.setAttr(ps, "Ability", nextId)
		return true, nil
	end
	if kind == "orb" then
		ps.data.equippedOrb = itemId
		Registry.setAttr(ps, "OrbSkin", itemId)
	else
		ps.data.equippedTrail = itemId
		Registry.setAttr(ps, "Trail", itemId)
	end
	return true, nil
end

function Shop.buy(ps: PState, itemId: any): (boolean, string?)
	if type(itemId) ~= "string" then
		return false, "BadArg"
	end
	if (ps.data.gamesPlayed or 0) < Config.Onboarding.ShopStage then
		return false, "Locked"
	end
	local it = ITEMS[itemId]
	if not it then
		return false, "Unknown"
	end
	if ps.data.owned[itemId] then
		return false, "Owned"
	end
	if (ps.data.fossils or 0) < it.price then
		return false, "TooPoor"
	end
	Sys.Economy.credit(ps, -it.price, "Shop")
	ps.data.owned[itemId] = true
	if it.kind == "ability" and ps.run then
		return true, nil -- owned now; equip it in the lobby
	end
	return Shop.equip(ps, itemId)
end

return Shop
