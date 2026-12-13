--!strict
--[[
	Wire rev 5: the `Balls` remote's buffer format (owner: gameplay-engineer; contract §4.3). Pure. Client and server
	share this module, so both sides change together.

	Wire.encode({ BallMsg }): buffer      Wire.decode(buffer): { BallMsg }      Wire.size(msgs): number (bytes)
	BallMsg = { t0 (server time, f64), ballId, owner (UserId), dropId, floor, gold, jackpot, nearMiss, split, child,
	            comet, home, bin, landT (s after t0), pay, pegPts, rings, ringMask, weight, skin, trail (u8 indices into
	            Config.Cosmetics; 0 = default / none), events: { PathEvent } }   (decode also sets `deck` = floor)
	PathEvent = { t (s after t0), x, y, vx, vy, ax, kind, id }   (kinds: Shared/Sim Sim.Kinds)

	Layout (little-endian): u16 count, then per ball a 58-byte header:
		f64 t0, u32 ballId, f64 owner, u32 dropId, u8 floor, u8 flags (1 gold, 2 jackpot, 4 nearMiss, 8 split, 16 child,
		32 comet, 64 home), u8 bin, f32 landT, f64 pay, f32 pegPts, u8 nEvents, u8 rings, u16 ringMask, f64 weight,
		u8 skin, u8 trail, u8 shape (owner 2026-12-13: Config.Cosmetics.Shapes; 0 = the plain ball)
	then per event 13 bytes: u16 t (1/2000 s: up to 32.7 s), i16 x and y (1/100 stud: +-327), i16 vx and vy
	(1/100 stud/s: +-327), u8 kind (bit 7 set = an i16 ax (1/100 stud/s^2) follows: 15 bytes), u16 id.
	Times are offsets from the ball's f64 t0. Quantisation: position 0.005, velocity 0.005, time 0.25 ms.
	A replacement (Ring Slow re-score) is simply a BallMsg with the same ballId; the client replaces the old one.
	A Splitter child is its own BallMsg (flag 16) with the parent's t0; its first event is the Split.
]]

local Wire = {}

export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }
export type BallMsg = {
	t0: number,
	ballId: number,
	owner: number,
	dropId: number,
	floor: number,
	deck: number?,
	gold: boolean,
	jackpot: boolean,
	nearMiss: boolean,
	split: boolean?,
	child: boolean?,
	comet: boolean?,
	home: boolean?,
	skin: number?,
	trail: number?,
	shape: number?,
	bin: number,
	landT: number,
	pay: number,
	pegPts: number,
	rings: number,
	ringMask: number,
	weight: number,
	events: { PathEvent },
}

local HEADER = 58
local EVENT = 13
local AX_EXTRA = 2
local AX_FLAG = 128
local T_SCALE = 2000
local P_SCALE = 100
local V_SCALE = 100
local A_SCALE = 100
Wire.Header = HEADER
Wire.Event = EVENT

local function q(v: number, scale: number): number
	return math.clamp(math.floor(v * scale + 0.5), -32768, 32767)
end

local function hasAx(e: PathEvent): boolean
	return q(e.ax or 0, A_SCALE) ~= 0
end

function Wire.eventBytes(e: PathEvent): number
	return EVENT + (if hasAx(e) then AX_EXTRA else 0)
end

function Wire.size(msgs: { BallMsg }): number
	local n = 2
	for _, m in msgs do
		n += HEADER
		for j = 1, math.min(#m.events, 255) do
			n += Wire.eventBytes(m.events[j])
		end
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
		local flags = (if m.gold then 1 else 0) + (if m.jackpot then 2 else 0) + (if m.nearMiss then 4 else 0)
			+ (if m.split then 8 else 0) + (if m.child then 16 else 0) + (if m.comet then 32 else 0) + (if m.home then 64 else 0)
		buffer.writef64(b, o, m.t0)
		buffer.writeu32(b, o + 8, m.ballId % 4294967296)
		buffer.writef64(b, o + 12, m.owner)
		buffer.writeu32(b, o + 20, m.dropId % 4294967296)
		buffer.writeu8(b, o + 24, math.clamp(m.floor or m.deck or 1, 0, 255))
		buffer.writeu8(b, o + 25, flags)
		buffer.writeu8(b, o + 26, m.bin)
		buffer.writef32(b, o + 27, m.landT)
		buffer.writef64(b, o + 31, m.pay)
		buffer.writef32(b, o + 39, m.pegPts)
		buffer.writeu8(b, o + 43, ne)
		buffer.writeu8(b, o + 44, math.clamp(m.rings or 0, 0, 255))
		buffer.writeu16(b, o + 45, math.clamp(m.ringMask or 0, 0, 65535))
		buffer.writef64(b, o + 47, m.weight or 1)
		buffer.writeu8(b, o + 55, math.clamp(m.skin or 0, 0, 255))
		buffer.writeu8(b, o + 56, math.clamp(m.trail or 0, 0, 255))
		buffer.writeu8(b, o + 57, math.clamp(m.shape or 0, 0, 255))
		o += HEADER
		for j = 1, ne do
			local e = evs[j]
			local ax = hasAx(e)
			buffer.writeu16(b, o, math.clamp(math.floor(e.t * T_SCALE + 0.5), 0, 65535))
			buffer.writei16(b, o + 2, q(e.x, P_SCALE))
			buffer.writei16(b, o + 4, q(e.y, P_SCALE))
			buffer.writei16(b, o + 6, q(e.vx, V_SCALE))
			buffer.writei16(b, o + 8, q(e.vy, V_SCALE))
			buffer.writeu8(b, o + 10, bit32.band(e.kind, 127) + (if ax then AX_FLAG else 0))
			buffer.writeu16(b, o + 11, math.clamp(e.id, 0, 65535))
			o += EVENT
			if ax then
				buffer.writei16(b, o, q(e.ax, A_SCALE))
				o += AX_EXTRA
			end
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
		local floor = buffer.readu8(b, o + 24)
		local m: BallMsg = {
			t0 = buffer.readf64(b, o),
			ballId = buffer.readu32(b, o + 8),
			owner = buffer.readf64(b, o + 12),
			dropId = buffer.readu32(b, o + 20),
			floor = floor,
			deck = floor,
			gold = bit32.band(flags, 1) ~= 0,
			jackpot = bit32.band(flags, 2) ~= 0,
			nearMiss = bit32.band(flags, 4) ~= 0,
			split = bit32.band(flags, 8) ~= 0,
			child = bit32.band(flags, 16) ~= 0,
			comet = bit32.band(flags, 32) ~= 0,
			home = bit32.band(flags, 64) ~= 0,
			bin = buffer.readu8(b, o + 26),
			landT = buffer.readf32(b, o + 27),
			pay = buffer.readf64(b, o + 31),
			pegPts = buffer.readf32(b, o + 39),
			rings = buffer.readu8(b, o + 44),
			ringMask = buffer.readu16(b, o + 45),
			weight = buffer.readf64(b, o + 47),
			skin = buffer.readu8(b, o + 55),
			trail = buffer.readu8(b, o + 56),
			shape = buffer.readu8(b, o + 57),
			events = table.create(ne),
		}
		o += HEADER
		local ok = true
		for j = 1, ne do
			if o + EVENT > len then
				ok = false
				break
			end
			local kb = buffer.readu8(b, o + 10)
			local e: PathEvent = {
				t = buffer.readu16(b, o) / T_SCALE,
				x = buffer.readi16(b, o + 2) / P_SCALE,
				y = buffer.readi16(b, o + 4) / P_SCALE,
				vx = buffer.readi16(b, o + 6) / V_SCALE,
				vy = buffer.readi16(b, o + 8) / V_SCALE,
				ax = 0,
				kind = bit32.band(kb, 127),
				id = buffer.readu16(b, o + 11),
			}
			o += EVENT
			if bit32.band(kb, AX_FLAG) ~= 0 then
				if o + AX_EXTRA > len then
					ok = false
					break
				end
				e.ax = buffer.readi16(b, o) / A_SCALE
				o += AX_EXTRA
			end
			m.events[j] = e
		end
		if not ok then
			break
		end
		table.insert(out, m)
	end
	return out
end

return Wire
