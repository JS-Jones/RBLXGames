--!strict
--[[
	Game/Floors rev 8: floors are BOUGHT with Tickets, in order, and kept forever (owner playtest #2; gdd rev 8 §4;
	contract §1.6). Saved as data.game.floorsOwned (1..FloorCount; set by the rev 5 migration in Players).

	Floors.owned(P | h): number        the highest owned floor (1 when unknown)
	Floors.buy(P, k): { ok, reason?, floor, balance }   the BuyFloor remote. Only k = owned + 1; the price is spent in
	        one Kit Currency.spend (atomic: the balance check and the debit are one update). Reasons: "loading" "max"
	        "order" (k ~= owned + 1) "funds". On success: floorsOwned = k, attributes TopFloor / OwnedFloor, GameEvent
	        FloorUnlocked { floor }, Fx FloorReached { userId, name, floor }, the Floor board and leaderstat.
	Floors.set(P, k)                   tests and migration (no spend, no Fx)
	Floors.grantAll(P)                 the All Floors pass (rev 10): floorsOwned = 10, granted floors marked visited
	Supersize keeps floorsOwned. The first drop from a floor pays Formula.floorReward(k) once (Balls, game.visited).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Floors = {}

function Floors.owned(p: any): number
	local h = if p and p.h then p.h else p
	local d = h and Ctx.data(h)
	local n = d and tonumber(d.floorsOwned)
	if not n then
		return 1
	end
	return math.clamp(math.floor(n), 1, Config.FloorCount)
end

local function publish(p: any, k: number)
	Ctx.sys.Players.setAttr(p, "TopFloor", k)
	Ctx.sys.Players.setAttr(p, "OwnedFloor", k)
	Ctx.sys.Boards.update(p)
	Ctx.sys.Stats.refresh(p.h)
	Ctx.dirty(p)
end

function Floors.set(p: any, k: number)
	local d = Ctx.data(p.h)
	if d then
		d.floorsOwned = math.clamp(math.floor(k), 1, Config.FloorCount)
		publish(p, d.floorsOwned)
	end
end

-- the All Floors pass: owns every floor at once (and on every join). Floors it grants are marked VISITED, so their
-- first-visit bonus (25% of a price nobody paid) never pays; floors bought with Tickets and not yet visited keep theirs.
function Floors.grantAll(p: any)
	local d = Ctx.data(p.h)
	if not d then
		return
	end
	local owned = Floors.owned(p)
	if owned >= Config.FloorCount then
		return
	end
	local v = if type(d.visited) == "number" then d.visited else 1
	for k = owned + 1, Config.FloorCount do
		v = bit32.bor(v, bit32.lshift(1, k - 1))
	end
	d.visited = v
	d.floorsOwned = Config.FloorCount
	publish(p, Config.FloorCount)
	if p.ready then
		Ctx.event(p.h, "FloorUnlocked", { floor = Config.FloorCount, pass = true })
	end
end

function Floors.buy(p: any, k: number): { [string]: any }
	local K = Ctx.Kit
	local d = Ctx.data(p.h)
	if not p.ready or not d or not K.Store.isLoaded(p.h) then
		return { ok = false, reason = "loading", floor = 0, balance = 0 }
	end
	local owned = Floors.owned(p)
	local out = { ok = false, floor = owned, balance = K.Currency.balance(p.h) } :: { [string]: any }
	if owned >= Config.FloorCount then
		out.reason = "max"
		return out
	end
	if type(k) ~= "number" or k ~= owned + 1 then
		out.reason = "order"
		return out
	end
	local cost = Formula.floorCost(k) :: number
	if not K.Currency.spend(p.h, cost) then
		out.reason = "funds"
		return out
	end
	d.floorsOwned = k
	publish(p, k)
	Ctx.event(p.h, "FloorUnlocked", { floor = k })
	Ctx.fxAll("FloorReached", { userId = p.h.id, name = p.h.name, floor = k })
	out.ok = true
	out.floor = k
	out.balance = K.Currency.balance(p.h)
	return out
end

return Floors
