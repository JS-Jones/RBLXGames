--!strict
--!native
--!optimize 2
--[[
	Wire: ball state codes, BallReport flags and the OrbStream frame format (design/contract.md 3.7).
	Owner: gameplay-engineer (WP-Table). Pure: no services.

	Wire.State = { Off = 0, Plunger = 1, Play = 2, Ramp = 3, Tunnel = 4, Nest = 5, Held = 6, Draining = 7 }
	Wire.StateName: { [number]: string }          -- code -> Sim state name
	Wire.ReportFlag = { FlipHeld = 1, Nudging = 2, TouchFlipper = 4, Charging = 8 }
	Wire.OrbFlag = { FlashBumperL = 1, FlashBumperR = 2, FlashNest = 4, FlashSlingL = 8, FlashSlingR = 16,
	                 FlipHit = 32, FlipHeld = 64, FlashBumperC = 128 }
	Wire.encodeOrbs(serverTime, orbs: { OrbSample }): buffer
	Wire.decodeOrbs(b: buffer): (serverTime, { OrbSample })
	Wire.hasFlag(flags, flag): boolean
	Wire.playFromEvent(ev: SimEvent, serverT: number): (string?, { any })
		-- the contract 4.3 table: a sim event -> the Play remote kind and its argument list (nil kind = not sent).
		-- serverT is the event's time converted to server time. Pure, so QA can test the client->server seam.
		-- contract 16.4: BumperHit (id "L" | "R" | "C" | "Nest", x, y, t), "Nest" = the Nest Skull (250);
		-- PostHit (postId, x, y, t) with postId a Layout Post circle id (letters and digits, at most 24 chars).
		-- The server checks the id against Layout and the position against that post.
		-- RivalBump -> Bump (otherSlot, x, y, t, vt): vt = the rival's view time (ev.vt, server time), clamped into
		-- [t - 0.5, t] (contract 16.4).
	Wire.reportFlags(flipHeld, nudging, touchingFlipper, charging): number   -- the BallReport flags

	Frame (little-endian): f64 serverTime, u8 count, then per orb 12 bytes:
	u8 slot, i16 x*10, i16 y*10, i16 vx*10, i16 vy*10, u8 radius*10, u8 state, u8 flags.
	Values are clamped to the type range; at most 255 orbs. decodeOrbs never errors on a short or bad buffer: it
	returns the orbs it could read.
]]

export type OrbSample = {
	slot: number,
	x: number,
	y: number,
	vx: number,
	vy: number,
	radius: number,
	state: number,
	flags: number,
}

local Wire = {}

Wire.State = { Off = 0, Plunger = 1, Play = 2, Ramp = 3, Tunnel = 4, Nest = 5, Held = 6, Draining = 7 }
Wire.StateName = {
	[0] = "Off",
	[1] = "Plunger",
	[2] = "Play",
	[3] = "Ramp",
	[4] = "Tunnel",
	[5] = "Nest",
	[6] = "Held",
	[7] = "Draining",
} :: { [number]: string }
Wire.ReportFlag = { FlipHeld = 1, Nudging = 2, TouchFlipper = 4, Charging = 8 }
Wire.OrbFlag = {
	FlashBumperL = 1,
	FlashBumperR = 2,
	FlashNest = 4,
	FlashSlingL = 8,
	FlashSlingR = 16,
	FlipHit = 32,
	FlipHeld = 64,
	FlashBumperC = 128,
}

local HEADER = 9
local PER_ORB = 12

local function i16(v: number): number
	if v ~= v then
		return 0
	end
	return math.clamp(math.round(v * 10), -32768, 32767)
end

local function u8(v: number): number
	if v ~= v then
		return 0
	end
	return math.clamp(math.round(v), 0, 255)
end

function Wire.hasFlag(flags: number, flag: number): boolean
	return bit32.band(flags, flag) ~= 0
end

function Wire.encodeOrbs(serverTime: number, orbs: { OrbSample }): buffer
	local count = math.min(#orbs, 255)
	local b = buffer.create(HEADER + PER_ORB * count)
	buffer.writef64(b, 0, serverTime)
	buffer.writeu8(b, 8, count)
	for i = 1, count do
		local o = orbs[i]
		local at = HEADER + (i - 1) * PER_ORB
		buffer.writeu8(b, at, u8(o.slot))
		buffer.writei16(b, at + 1, i16(o.x))
		buffer.writei16(b, at + 3, i16(o.y))
		buffer.writei16(b, at + 5, i16(o.vx))
		buffer.writei16(b, at + 7, i16(o.vy))
		buffer.writeu8(b, at + 9, u8(o.radius * 10))
		buffer.writeu8(b, at + 10, u8(o.state))
		buffer.writeu8(b, at + 11, u8(o.flags))
	end
	return b
end

function Wire.decodeOrbs(b: buffer): (number, { OrbSample })
	local out: { OrbSample } = {}
	if typeof(b) ~= "buffer" then
		return 0, out
	end
	local len = buffer.len(b)
	if len < HEADER then
		return 0, out
	end
	local t = buffer.readf64(b, 0)
	if t ~= t then
		t = 0
	end
	local count = buffer.readu8(b, 8)
	count = math.min(count, (len - HEADER) // PER_ORB)
	for i = 1, count do
		local at = HEADER + (i - 1) * PER_ORB
		table.insert(out, {
			slot = buffer.readu8(b, at),
			x = buffer.readi16(b, at + 1) / 10,
			y = buffer.readi16(b, at + 3) / 10,
			vx = buffer.readi16(b, at + 5) / 10,
			vy = buffer.readi16(b, at + 7) / 10,
			radius = buffer.readu8(b, at + 9) / 10,
			state = buffer.readu8(b, at + 10),
			flags = buffer.readu8(b, at + 11),
		})
	end
	return t, out
end

local function finite(v: any, default: number): number
	if type(v) == "number" and v == v and math.abs(v) < 1e6 then
		return v
	end
	return default
end

local function side(v: any): string
	return if v == "R" then "R" else "L"
end

function Wire.playFromEvent(ev: { [string]: any }, serverT: number): (string?, { any })
	if type(ev) ~= "table" then
		return nil, {}
	end
	local kind = ev.kind
	local x, y = finite(ev.x, 0), finite(ev.y, 0)
	local t = finite(serverT, 0)
	if kind == "Launch" then
		return "Launch", { finite(ev.charge, 0), ev.inWindow == true }
	elseif kind == "AutoLaunch" then
		return "Launch", { finite(ev.charge, 0), false }
	elseif kind == "GateReturn" then
		return "GateReturn", {}
	elseif kind == "Flip" then
		return "Flip", { true }
	elseif kind == "FlipRelease" then
		return "Flip", { false }
	elseif kind == "FlipHit" then
		return "FlipHit", { side(ev.side), ev.perfect == true, x, y, t }
	elseif kind == "BumperHit" then
		local id = ev.id
		if id ~= "L" and id ~= "R" and id ~= "C" and id ~= "Nest" then
			return nil, {}
		end
		return "BumperHit", { id, x, y, t }
	elseif kind == "RivalBump" then
		local slot = finite(ev.slot, -1)
		if slot < 0 or slot > 255 or slot ~= math.floor(slot) then
			return nil, {}
		end
		local vt = math.clamp(finite(ev.vt, t), t - 0.5, t)
		return "Bump", { slot, x, y, t, vt }
	elseif kind == "PostHit" then
		local id = ev.id
		if type(id) ~= "string" or #id == 0 or #id > 24 or string.find(id, "[^%w]") then
			return nil, {}
		end
		return "PostHit", { id, x, y, t }
	elseif kind == "SlingHit" then
		return "SlingHit", { side(ev.side), x, y, t }
	elseif kind == "LaneRoll" then
		local lane = finite(ev.lane, 0)
		if lane < 1 or lane > 4 then
			return nil, {}
		end
		return "LaneRoll", { lane, x, y, t }
	elseif kind == "RampEnter" then
		return "RampEnter", { x, y, t }
	elseif kind == "KickbackFire" then
		return "KickbackFire", { side(ev.side), x, y, t }
	elseif kind == "EyeEnter" then
		local eye = finite(ev.eye, 0)
		if eye ~= 1 and eye ~= 2 then
			return nil, {}
		end
		return "EyeEnter", { eye, x, y, t }
	elseif kind == "Drain" then
		return "Drain", { x, y, t }
	elseif kind == "BallRescue" then
		return "Rescue", {}
	end
	-- ChargeStart, ChargeInWindow, PlungerReady, RampExit, StuckKick, SizeApplied: local only
	return nil, {}
end

function Wire.reportFlags(flipHeld: boolean, nudging: boolean, touchingFlipper: boolean, charging: boolean): number
	local f = 0
	if flipHeld then
		f += Wire.ReportFlag.FlipHeld
	end
	if nudging then
		f += Wire.ReportFlag.Nudging
	end
	if touchingFlipper then
		f += Wire.ReportFlag.TouchFlipper
	end
	if charging then
		f += Wire.ReportFlag.Charging
	end
	return f
end

return Wire
