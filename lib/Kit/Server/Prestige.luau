--!strict
--[[
	Kit.Server.Prestige (Kit v2): unlimited prestige ("Rebirth", "Supersize"). Spend the requirement, reset progress,
	keep a permanent multiplier. Generalised from game 002's Supersize.

	Prestige.Start({ base = 1e6, growth = 5, bonus = 0.5, cap = 2^53?, spendAll = true,
	                 curve = "linear" | "pow"?, factor = 2?, reset = fn(h, data)?, busy = fn(h) -> string? })
		cost(level) = base x growth^level (doubles, never clamped); a cost past `cap` (or not finite) is "max".
		spendAll: true = the whole balance goes (the classic prestige); false = only the cost.
		reset(h, data): the game resets its own keys in data.game (upgrades, levels ...); the kit never guesses.
		busy(h): a reason string blocks it (e.g. "carrying"), nil allows it.
		curve (005): "linear" (default) = 1 + bonus x level; "pow" = factor ^ level (compounding, e.g. x2 x4 x8).
	Prestige.level(h): number   Prestige.cost(level): number?   Prestige.mult(h): number (the curve at the level)
	Prestige.multAt(level): number   Prestige.configure(settings)  merge settings after Start (tests; no re-register)
	Prestige.preview(h): { level, next, cost, max, bonus, nextBonus, can }
	Prestige.request(h, confirm): (boolean, reason?, view)   confirm false = preview only. Reasons: "max" "funds" or
	                                  busy's reason. KitAction "Prestige"(confirm: bool) -> view
	Attribute KitPrestige (level); leaderstat "Prestige" when the game lists it; Hooks "Prestige"(h, level);
	KitEvent Prestige { level, mult }. Overhead tags: Lib.Kit.UI.Tags reads KitPrestige.
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Currency = require(script.Parent.Currency)

type Handle = Handles.Handle
type Map = { [string]: any }

local Prestige = {}

local S: Map = { base = 1e6, growth = 5, bonus = 0.5, cap = 2 ^ 53, spendAll = true }
local enabled = false

function Prestige.enabled(): boolean
	return enabled
end

function Prestige.level(h: Handle): number
	local d = Store.get(h)
	local v = d and d.prestige
	return if type(v) == "number" then v else 0
end

function Prestige.cost(level: number): number?
	local c = (S.base or 1e6) * (S.growth or 5) ^ level
	if c ~= c or c == math.huge or c > (S.cap or 2 ^ 53) then
		return nil
	end
	return math.ceil(c)
end

function Prestige.multAt(level: number): number
	if S.curve == "pow" then
		return (S.factor or 2) ^ level
	end
	return 1 + (S.bonus or 0.5) * level
end

function Prestige.mult(h: Handle): number
	return Prestige.multAt(Prestige.level(h))
end

function Prestige.preview(h: Handle): Map
	local lv = Prestige.level(h)
	local cost = Prestige.cost(lv)
	return {
		level = lv,
		next = lv + 1,
		cost = cost or 0,
		max = cost == nil,
		bonus = Prestige.multAt(lv),
		nextBonus = Prestige.multAt(lv + 1),
		can = cost ~= nil and Currency.balance(h) >= cost,
	}
end

local function publish(h: Handle)
	local lv = Prestige.level(h)
	Handles.setAttr(h, "KitPrestige", lv)
	Handles.setStat(h, "Prestige", lv)
end

function Prestige.request(h: Handle, confirm: boolean): (boolean, string?, Map)
	local v = Prestige.preview(h)
	if v.max then
		return false, "max", v
	end
	if Currency.balance(h) < v.cost then
		return false, "funds", v
	end
	if S.busy then
		local ok, why = pcall(S.busy, h)
		if ok and type(why) == "string" then
			return false, why, v
		end
	end
	if not confirm then
		return true, nil, v
	end
	local spend = if S.spendAll ~= false then Currency.balance(h) else v.cost
	if not Currency.spend(h, spend) then
		return false, "funds", v
	end
	Store.update(h, function(d)
		d.prestige = (if type(d.prestige) == "number" then d.prestige else 0) + 1
		if S.reset then
			local ok, err = pcall(S.reset, h, d)
			if not ok then
				warn("[Kit.Prestige] reset: " .. tostring(err))
			end
		end
	end)
	local lv = Prestige.level(h)
	publish(h)
	Store.save(h)
	Net.send(h, "Prestige", { level = lv, mult = Prestige.mult(h) })
	Hooks.fire("Prestige", h, lv)
	Hooks.fire("Dirty", h)
	return true, nil, Prestige.preview(h)
end

function Prestige.configure(settings: Map)
	for k, v in settings do
		S[k] = v
	end
end

function Prestige.Start(settings: Map)
	enabled = true
	for k, v in settings do
		S[k] = v
	end
	Net.action("Prestige", { args = { "bool?" }, perSec = 1, burst = 3 }, function(h, confirm)
		local ok, reason, v = Prestige.request(h, confirm == true)
		if ok then
			return true, v
		end
		return false, reason
	end)
	Hooks.on("Join", publish)
end

return Prestige
