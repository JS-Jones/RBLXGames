--!strict
--[[
	Shared/Cargo: the satchel as ordered stacks, bottom -> top (contract §5.1, advice 7). PURE.
	Cargo = { Stack }, Stack = { g: GoodId, n: int, npc: boolean }  (buy order; the top stack is the last bought)
	Cargo.weight(c): number                     sum of n x Config.Goods[g].weight
	Cargo.units(c, g?): number                  units (of g, or all)
	Cargo.add(c, g, n, npc?): Cargo             merges into the top stack when good and NPC tag match (returns a copy)
	Cargo.popCrate(c): (Cargo, g?, n, npc)      the top visible crate: max(1, floor(WeightPerCrate / unit weight)) units
	Cargo.take(c, g, n, npcLast?): (Cargo, taken)   removes up to n units of g (top first; npcLast = non-NPC first)
	Cargo.crates(c): number                     sum over stacks of ceil(weight / WeightPerCrate)
	Cargo.encode(c): string                     one char per crate bottom -> top ("C S F T H", lowercase = NPC);
	                                            above Config.Tower.MaxCrates the bottom crates are dropped
	Cargo.clamp(raw, cap): Cargo                sanitises saved / untrusted data: known goods, int n >= 1, merges,
	                                            trims from the top to `cap` weight
	Cargo.valid(g): boolean
]]
local Config = require(script.Parent.Config)

export type Stack = { g: string, n: number, npc: boolean }
export type Cargo = { Stack }

local G = Config.Goods
local T = Config.Tower

local Cargo = {}

function Cargo.valid(g: any): boolean
	return type(g) == "string" and type(G[g]) == "table" and (G[g] :: any).weight ~= nil
end

local function w(g: string): number
	return (G :: any)[g].weight
end

local function copy(c: Cargo): Cargo
	local out = {}
	for i, s in c do
		out[i] = { g = s.g, n = s.n, npc = s.npc }
	end
	return out
end

function Cargo.weight(c: Cargo): number
	local t = 0
	for _, s in c do
		t += s.n * w(s.g)
	end
	return t
end

function Cargo.units(c: Cargo, g: string?): number
	local t = 0
	for _, s in c do
		if g == nil or s.g == g then
			t += s.n
		end
	end
	return t
end

function Cargo.add(c: Cargo, g: string, n: number, npc: boolean?): Cargo
	local out = copy(c)
	if not Cargo.valid(g) or n < 1 then
		return out
	end
	local tag = npc == true
	local top = out[#out]
	if top and top.g == g and top.npc == tag then
		top.n += math.floor(n)
	else
		table.insert(out, { g = g, n = math.floor(n), npc = tag })
	end
	return out
end

function Cargo.perCrate(g: string): number
	return math.max(1, math.floor(T.WeightPerCrate / w(g)))
end

function Cargo.popCrate(c: Cargo): (Cargo, string?, number, boolean)
	local out = copy(c)
	local top = out[#out]
	if not top then
		return out, nil, 0, false
	end
	local k = math.min(top.n, Cargo.perCrate(top.g))
	top.n -= k
	if top.n <= 0 then
		table.remove(out)
	end
	return out, top.g, k, top.npc
end

function Cargo.take(c: Cargo, g: string, n: number, npcLast: boolean?): (Cargo, number)
	local out = copy(c)
	local left = math.max(0, math.floor(n))
	local taken = 0
	local passes = if npcLast then { false, true } else { "any" } :: { any }
	for _, want in passes do
		for i = #out, 1, -1 do
			local s = out[i]
			if left > 0 and s.g == g and (want == "any" or s.npc == want) then
				local k = math.min(s.n, left)
				s.n -= k
				left -= k
				taken += k
			end
		end
	end
	for i = #out, 1, -1 do
		if out[i].n <= 0 then
			table.remove(out, i)
		end
	end
	return out, taken
end

local function stackCrates(s: Stack): number
	return math.ceil(s.n * w(s.g) / T.WeightPerCrate)
end

function Cargo.crates(c: Cargo): number
	local t = 0
	for _, s in c do
		t += stackCrates(s)
	end
	return t
end

function Cargo.encode(c: Cargo): string
	local chars = {}
	for _, s in c do
		local code = (G :: any)[s.g].code :: string
		if s.npc then
			code = string.lower(code)
		end
		for _ = 1, stackCrates(s) do
			table.insert(chars, code)
		end
	end
	local extra = #chars - T.MaxCrates
	if extra > 0 then
		return table.concat(chars, "", extra + 1, #chars)
	end
	return table.concat(chars)
end

function Cargo.clamp(raw: any, cap: number): Cargo
	local out: Cargo = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, s in raw do
		if type(s) == "table" and Cargo.valid(s.g) and type(s.n) == "number" and s.n == s.n and s.n >= 1 then
			out = Cargo.add(out, s.g, math.floor(math.min(s.n, 1000)), s.npc == true)
		end
	end
	-- trim from the top until it fits
	local guard = 0
	while Cargo.weight(out) > cap and #out > 0 and guard < 2000 do
		local top = out[#out]
		top.n -= 1
		if top.n <= 0 then
			table.remove(out)
		end
		guard += 1
	end
	return out
end

return Cargo
