--!strict
--!native
--!optimize 2
-- HuntWire: the per-viewer ghost frame (design/contract.md 3.8). Owner: gameplay-engineer WP-Server.
-- Layout (little-endian): f64 serverTime, u8 count, then per entity 8 bytes:
--   u16 id, i16 x*10, i16 y*10, u8 flags, u8 info   with info = tier | (species << 3)
-- tier 0 = unknown, 1..7; species 0 = unknown, 1 = Raptor, 2 = Trike (Config.SpeciesOrder). Values are clamped.
-- 20 entities = 169 bytes. At most 255 entities per frame (extra entries are dropped).

local HuntWire = {}

HuntWire.Flag = {
	Warm = 1,
	Revealed = 2,
	Fleeing = 4,
	Fading = 8,
	Rex = 16,
	RexVisible = 32,
	Private = 64,
	Frozen = 128,
}

export type GhostSample = { id: number, x: number, y: number, flags: number, tier: number, species: number }

local HEADER = 9
local ENTRY = 8

local function clampInt(v: number, lo: number, hi: number): number
	if v ~= v then
		return 0
	end
	local r = math.round(v)
	if r < lo then
		return lo
	elseif r > hi then
		return hi
	end
	return r
end

function HuntWire.encode(serverTime: number, list: { GhostSample }): buffer
	local count = math.min(#list, 255)
	local b = buffer.create(HEADER + ENTRY * count)
	buffer.writef64(b, 0, serverTime)
	buffer.writeu8(b, 8, count)
	for i = 1, count do
		local g = list[i]
		local o = HEADER + (i - 1) * ENTRY
		buffer.writeu16(b, o, clampInt(g.id, 0, 65535))
		buffer.writei16(b, o + 2, clampInt(g.x * 10, -32768, 32767))
		buffer.writei16(b, o + 4, clampInt(g.y * 10, -32768, 32767))
		buffer.writeu8(b, o + 6, clampInt(g.flags, 0, 255))
		local info = clampInt(g.tier, 0, 7) + clampInt(g.species, 0, 31) * 8
		buffer.writeu8(b, o + 7, info)
	end
	return b
end

function HuntWire.decode(b: buffer): (number, { GhostSample })
	local len = buffer.len(b)
	if len < HEADER then
		return 0, {}
	end
	local t = buffer.readf64(b, 0)
	local count = buffer.readu8(b, 8)
	count = math.min(count, (len - HEADER) // ENTRY)
	local list = table.create(count)
	for i = 1, count do
		local o = HEADER + (i - 1) * ENTRY
		local info = buffer.readu8(b, o + 7)
		list[i] = {
			id = buffer.readu16(b, o),
			x = buffer.readi16(b, o + 2) / 10,
			y = buffer.readi16(b, o + 4) / 10,
			flags = buffer.readu8(b, o + 6),
			tier = bit32.band(info, 7),
			species = bit32.rshift(info, 3),
		}
	end
	return t, list
end

function HuntWire.has(flags: number, flag: number): boolean
	return bit32.band(flags, flag) ~= 0
end

return HuntWire
