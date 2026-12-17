--!strict
--[[
	World/Cfg: read-only access to the gameplay-engineer's Shared/Config for the world builders, with the GDD numbers
	as a fallback (so World.Build works before or without Config). Config always wins when it has the field.

	Cfg.veins(area): { { tier: string, rocks: number } }   Config.Areas[area].veins, else GDD §6.1
	Cfg.padPrice(id): number?                             Config.Pads entry .price
	Cfg.binValues(n): { number }                          Formula.binValues(n), else GDD §5.9
	Cfg.gateMult(i): number                               Config.Gates[i], else GDD §7
]]

local RS = game:GetService("ReplicatedStorage")

local Cfg = {}

local function tryRequire(name: string): any
	local shared = RS:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok then
			return res
		end
	end
	return nil
end

local function rep(list: { any }, n: number, entry: any)
	for _ = 1, n do
		table.insert(list, entry)
	end
end

local FALLBACK_VEINS: { [string]: { any } } = { edge = {}, quarry = {} }
rep(FALLBACK_VEINS.edge, 15, { tier = "stone", rocks = 3 })
rep(FALLBACK_VEINS.quarry, 8, { tier = "stone", rocks = 4 })
rep(FALLBACK_VEINS.quarry, 32, { tier = "iron", rocks = 24 })

local FALLBACK_BINS: { [number]: { number } } = {
	[3] = { 1, 2, 1 },
	[5] = { 1, 2, 4, 2, 1 },
	[7] = { 1, 2, 3, 8, 3, 2, 1 },
	[9] = { 1, 2, 3, 5, 15, 5, 3, 2, 1 },
	[11] = { 1, 2, 3, 4, 8, 25, 8, 4, 3, 2, 1 },
	[13] = { 1, 2, 3, 4, 6, 12, 50, 12, 6, 4, 3, 2, 1 },
	[15] = { 1, 2, 3, 4, 5, 8, 20, 100, 20, 8, 5, 4, 3, 2, 1 },
}
local FALLBACK_GATES = { 1.5, 1.5, 1.5, 1.5, 2, 2, 2, 2.5 }

function Cfg.veins(area: string): { any }
	local out = {}
	local cfg = tryRequire("Config")
	local list = cfg and type(cfg.Areas) == "table" and type(cfg.Areas[area]) == "table" and cfg.Areas[area].veins
	local src = if type(list) == "table" then list else (FALLBACK_VEINS[area] or {})
	for i, e in src do
		local tier = if type(e) == "table" then (e.tier or e.Tier or e[1]) else nil
		local rocks = if type(e) == "table" then (e.rocks or e.Rocks or e[2]) else nil
		out[i] = { tier = string.lower(tostring(tier or "stone")), rocks = tonumber(rocks) or 3 }
	end
	return out
end

function Cfg.padPrice(id: string): number?
	local cfg = tryRequire("Config")
	if cfg and type(cfg.Pads) == "table" then
		for key, e in cfg.Pads do
			if type(e) == "table" and (e.id == id or key == id) then
				return tonumber(e.price)
			end
		end
	end
	return nil
end

function Cfg.binValues(n: number): { number }
	local f = tryRequire("Formula")
	if f and type(f.binValues) == "function" then
		local ok, v = pcall(f.binValues, n)
		if ok and type(v) == "table" and #v == n then
			return v
		end
	end
	if FALLBACK_BINS[n] then
		return FALLBACK_BINS[n]
	end
	local out = {}
	for i = 1, n do
		out[i] = 1
	end
	return out
end

function Cfg.gateMult(i: number): number
	local cfg = tryRequire("Config")
	local v = cfg and type(cfg.Gates) == "table" and cfg.Gates[i]
	if type(v) == "number" then
		return v
	end
	if type(v) == "table" and type(v.mult) == "number" then
		return v.mult
	end
	return FALLBACK_GATES[i] or 1.5
end

return Cfg
