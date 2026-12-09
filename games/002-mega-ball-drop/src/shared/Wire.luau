--!strict
--[[
	Wire: the `Balls` remote's buffer format (owner: gameplay-engineer; contract §4.2). Pure.

	Wire.encode({ BallMsg }): buffer      Wire.decode(buffer): { BallMsg }      Wire.size(msgs): number (bytes)
	BallMsg = { t0 (server time, f64), ballId, owner (UserId), dropId, deck, gold, jackpot, nearMiss, kicked, bin,
	            landT (s after t0), pay, pegPts, events: { PathEvent } }
	PathEvent = { t (s after t0), x, y, vx, vy, ax, kind, id }   (kinds: Shared/Sim Sim.Kinds)

	Layout (little-endian): u16 count, then per ball
		f64 t0, u32 ballId, f64 owner, u32 dropId, u8 deck, u8 flags (1 gold, 2 jackpot, 4 nearMiss, 8 kicked = the cup kicked a gold ball out: "SO CLOSE!"), u8 bin,
		f32 landT, f64 pay, f32 pegPts, u8 nEvents   (45 bytes)
		per event (15 bytes): u16 t (1/4 ms units, so up to 16.38 s), i16 x and y (1/200 stud), i16 vx and vy
		(1/200 stud/s), i16 ax (1/100 stud/s^2), u8 kind, u16 id
	Times are offsets from the ball's f64 t0 (an absolute time of ~1.8e9 has no sub-second precision in f32).
	Quantisation: position 0.0025 studs, velocity 0.0025 studs/s, time 0.125 ms (well inside 1 ms).
]]

local Wire = {}

export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }
export type BallMsg = {
	t0: number,
	ballId: number,
	owner: number,
	dropId: number,
	deck: number,
	gold: boolean,
	jackpot: boolean,
	nearMiss: boolean,
	kicked: boolean?,
	bin: number,
	landT: number,
	pay: number,
	pegPts: number,
	events: { PathEvent },
}

local HEADER = 45
local EVENT = 15
local T_SCALE = 4000
local P_SCALE = 200
local V_SCALE = 200
local A_SCALE = 100

local function q(v: number, scale: number): number
	return math.clamp(math.floor(v * scale + 0.5), -32768, 32767)
end

function Wire.size(msgs: { BallMsg }): number
	local n = 2
	for _, m in msgs do
		n += HEADER + EVENT * math.min(#m.events, 255)
	end
	return n
end

function Wire.encode(msgs: { BallMsg }): buffer
	local count = math.min(#msgs, 65535)
	local b = buffer.create(Wire.size(msgs))
	buffer.writeu16(b, 0, count)
	local o = 2
	for i = 1, count do
		local m = msgs[i]
		local evs = m.events
		local ne = math.min(#evs, 255)
		buffer.writef64(b, o, m.t0)
		buffer.writeu32(b, o + 8, m.ballId % 4294967296)
		buffer.writef64(b, o + 12, m.owner)
		buffer.writeu32(b, o + 20, m.dropId % 4294967296)
		buffer.writeu8(b, o + 24, m.deck)
		buffer.writeu8(b, o + 25, (if m.gold then 1 else 0) + (if m.jackpot then 2 else 0) + (if m.nearMiss then 4 else 0) + (if m.kicked then 8 else 0))
		buffer.writeu8(b, o + 26, m.bin)
		buffer.writef32(b, o + 27, m.landT)
		buffer.writef64(b, o + 31, m.pay)
		buffer.writef32(b, o + 39, m.pegPts)
		buffer.writeu8(b, o + 43, ne)
		-- byte 44 is padding (reserved)
		o += HEADER
		for j = 1, ne do
			local e = evs[j]
			buffer.writeu16(b, o, math.clamp(math.floor(e.t * T_SCALE + 0.5), 0, 65535))
			buffer.writei16(b, o + 2, q(e.x, P_SCALE))
			buffer.writei16(b, o + 4, q(e.y, P_SCALE))
			buffer.writei16(b, o + 6, q(e.vx, V_SCALE))
			buffer.writei16(b, o + 8, q(e.vy, V_SCALE))
			buffer.writei16(b, o + 10, q(e.ax, A_SCALE))
			buffer.writeu8(b, o + 12, e.kind)
			buffer.writeu16(b, o + 13, math.clamp(e.id, 0, 65535))
			o += EVENT
		end
	end
	return b
end

function Wire.decode(b: buffer): { BallMsg }
	local out: { BallMsg } = {}
	local len = buffer.len(b)
	if len < 2 then
		return out
	end
	local count = buffer.readu16(b, 0)
	local o = 2
	for _ = 1, count do
		if o + HEADER > len then
			break
		end
		local flags = buffer.readu8(b, o + 25)
		local ne = buffer.readu8(b, o + 43)
		local m: BallMsg = {
			t0 = buffer.readf64(b, o),
			ballId = buffer.readu32(b, o + 8),
			owner = buffer.readf64(b, o + 12),
			dropId = buffer.readu32(b, o + 20),
			deck = buffer.readu8(b, o + 24),
			gold = bit32.band(flags, 1) ~= 0,
			jackpot = bit32.band(flags, 2) ~= 0,
			nearMiss = bit32.band(flags, 4) ~= 0,
			kicked = bit32.band(flags, 8) ~= 0,
			bin = buffer.readu8(b, o + 26),
			landT = buffer.readf32(b, o + 27),
			pay = buffer.readf64(b, o + 31),
			pegPts = buffer.readf32(b, o + 39),
			events = table.create(ne),
		}
		o += HEADER
		if o + ne * EVENT > len then
			break
		end
		for j = 1, ne do
			m.events[j] = {
				t = buffer.readu16(b, o) / T_SCALE,
				x = buffer.readi16(b, o + 2) / P_SCALE,
				y = buffer.readi16(b, o + 4) / P_SCALE,
				vx = buffer.readi16(b, o + 6) / V_SCALE,
				vy = buffer.readi16(b, o + 8) / V_SCALE,
				ax = buffer.readi16(b, o + 10) / A_SCALE,
				kind = buffer.readu8(b, o + 12),
				id = buffer.readu16(b, o + 13),
			}
			o += EVENT
		end
		table.insert(out, m)
	end
	return out
end

return Wire
