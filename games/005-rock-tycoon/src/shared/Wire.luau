--!strict
--[[
	Wire (Rock Tycoon rev 005-1): the `Balls` remote's buffer format (owner: gameplay-engineer; contract §4.3). Pure.
	Forked from game 002's Wire rev 5: the event format is unchanged; the header drops owner/rings and adds the kind,
	the bin count, pegPop and the represented-ball count w.

	Wire.encode({ BallMsg }): buffer      Wire.decode(buffer): { BallMsg }      Wire.size(msgs): number (bytes)
	BallMsg = { t0 (server time, f64), ballId, dropId, child?, comet?, jackpot?, auto?, kind (Config.BallKinds index),
	            bin, bins (bin count at release), landT (s after t0), pay (this rep's whole pay), pegPop (one point at
	            this rep: vSum x pegRate x boost), w (balls represented), trail (0 = none), events }
	PathEvent = { t (s after t0), x, y, vx, vy, ax, kind, id }   (kinds: Shared/Sim Sim.Kinds)

	Layout (little-endian): u16 count, then per ball a 44-byte header:
		f64 t0, u32 ballId, u32 dropId, u8 flags (1 child, 2 comet, 4 jackpot (the x100 cup), 8 auto (Cliff Belt), 16 portal
		(x1.5), 32 vortex (x2)), u8 kind, u8 bin, u8 bins,
		f32 landT, f64 pay, f64 pegPop, u16 w, u8 nEvents, u8 trail
	then per event 13 bytes: u16 t (1/2000 s), i16 x, y (1/100 stud), i16 vx, vy (1/100 stud/s), u8 kind (bit 7 = an
	i16 ax at 1/100 follows: 15 bytes), u16 id. Decode also sets `flags` (the number).
]]

local Wire = {}

export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }
export type BallMsg = {
	t0: number,
	ballId: number,
	dropId: number,
	flags: number?,
	child: boolean?,
	comet: boolean?,
	jackpot: boolean?,
	auto: boolean?,
	portal: boolean?,
	vortex: boolean?,
	kind: number,
	bin: number,
	bins: number,
	landT: number,
	pay: number,
	pegPop: number,
	w: number,
	trail: number?,
	events: { PathEvent },
}

local HEADER = 44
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

function Wire.flags(m: BallMsg): number
	return (if m.child then 1 else 0) + (if m.comet then 2 else 0) + (if m.jackpot then 4 else 0) + (if m.auto then 8 else 0)
		+ (if m.portal then 16 else 0) + (if m.vortex then 32 else 0)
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
		buffer.writeu32(b, o + 12, m.dropId % 4294967296)
		buffer.writeu8(b, o + 16, Wire.flags(m))
		buffer.writeu8(b, o + 17, math.clamp(m.kind or 1, 0, 255))
		buffer.writeu8(b, o + 18, math.clamp(m.bin or 1, 0, 255))
		buffer.writeu8(b, o + 19, math.clamp(m.bins or 3, 0, 255))
		buffer.writef32(b, o + 20, m.landT)
		buffer.writef64(b, o + 24, m.pay)
		buffer.writef64(b, o + 32, m.pegPop)
		buffer.writeu16(b, o + 40, math.clamp(m.w or 1, 0, 65535))
		buffer.writeu8(b, o + 42, ne)
		buffer.writeu8(b, o + 43, math.clamp(m.trail or 0, 0, 255))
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
		local flags = buffer.readu8(b, o + 16)
		local ne = buffer.readu8(b, o + 42)
		local m: BallMsg = {
			t0 = buffer.readf64(b, o),
			ballId = buffer.readu32(b, o + 8),
			dropId = buffer.readu32(b, o + 12),
			flags = flags,
			child = bit32.band(flags, 1) ~= 0,
			comet = bit32.band(flags, 2) ~= 0,
			jackpot = bit32.band(flags, 4) ~= 0,
			auto = bit32.band(flags, 8) ~= 0,
			portal = bit32.band(flags, 16) ~= 0,
			vortex = bit32.band(flags, 32) ~= 0,
			kind = buffer.readu8(b, o + 17),
			bin = buffer.readu8(b, o + 18),
			bins = buffer.readu8(b, o + 19),
			landT = buffer.readf32(b, o + 20),
			pay = buffer.readf64(b, o + 24),
			pegPop = buffer.readf64(b, o + 32),
			w = buffer.readu16(b, o + 40),
			trail = buffer.readu8(b, o + 43),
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
