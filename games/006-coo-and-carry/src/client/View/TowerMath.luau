--!strict
--[[
	View/TowerMath: the crate tower's PURE maths (contract §8, style.md "The crate tower"). No services, no Instances:
	QA can require it headlessly. TowerView owns the pool, the frame loop and BulkMoveTo.

	TowerMath.goods(): { [string]: GoodId }        tower char ("C", "s", ...) -> good (lowercase = NPC-tagged)
	TowerMath.parse(s): { GoodId }                 the Tower attr, bottom -> top (unknown chars skipped)
	TowerMath.diff(old, new): (kind, n)            "same" | "pop" (n top crates left) | "add" (n crates landed on top)
	                                               | "rebuild"; handles the MaxCrates window (bottom crates dropped)
	TowerMath.lod(dist, mine, wobbleRange, staticRange): "full" | "static" | "hidden"
	TowerMath.newState(): State                    lean / squash springs and the motion filter
	TowerMath.step(st, dt, pos, look, right): State   feeds the bird's motion into the springs (call every full frame)
	TowerMath.kick(st, lean: Vector2?, squash: number?)   an impulse (dash, hit, landing)
	TowerMath.offsets(n, st, t, opts?): { CFrame }  crate centres relative to the tower base (the satchel top,
	                                               +Y up, -Z forward), bottom -> top. opts = { rigid: boolean?, drop: { [k]: number }? }
	TowerMath.height(n): number                    studs of a rigid n-crate stack
	Wobble (style formula): sway_k = sin(t x Freq + k x Phase) x (Base + |turn| x TurnGain) x k^Exponent studs, plus
	a lag spring (Stiffness, Damping) that leans the top OUT of turns and BACK on a dash, and a squash spring that
	bounces the stack on landings and flaps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: any) :: any
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme") :: any) :: any

local TowerMath = {}

local W = Theme.Tower.Wobble
local H = (Config.Tower and Config.Tower.CrateHeight) or Theme.Tower.CrateSize.Y
local MAX = (Config.Tower and Config.Tower.MaxCrates) or Theme.Tower.MaxCrates

-- tuning (visual only; studs, seconds)
TowerMath.LeanGain = 0.0045 -- lean target (studs at the reference crate) per stud/s^2 of sideways acceleration
TowerMath.LeanMax = 1.6
TowerMath.LeanRef = 8 -- the crate index where `lean` is measured; the bend grows as (k / Ref)^Exponent
TowerMath.SquashGain = 0.0016 -- squash per stud/s^2 of vertical acceleration (landing: compress)
TowerMath.SquashMax = 0.28
TowerMath.SquashK = 90
TowerMath.SquashD = 9
TowerMath.AmpMax = 0.085 -- cap of (Base + |turn| x TurnGain) so a 15-crate top never swings off the bird
TowerMath.TurnMax = 4 -- rad/s used by the sway amplitude
TowerMath.DropHeight = 4 -- a new crate falls this far onto the stack
TowerMath.DropTime = 0.25

local goodsByChar: { [string]: string }? = nil
function TowerMath.goods(): { [string]: string }
	local m = goodsByChar
	if m then
		return m
	end
	local out: { [string]: string } = {}
	for _, g in Config.Goods.Order do
		local code = Config.Goods[g] and Config.Goods[g].code
		if type(code) == "string" then
			out[string.upper(code)] = g
			out[string.lower(code)] = g
		end
	end
	goodsByChar = out
	return out
end

function TowerMath.parse(s: any): { string }
	local out = {}
	if type(s) ~= "string" then
		return out
	end
	local map = TowerMath.goods()
	for i = 1, math.min(#s, MAX) do
		local g = map[string.sub(s, i, i)]
		if g then
			table.insert(out, g)
		end
	end
	return out
end

function TowerMath.diff(old: string, new: string): (string, number)
	if old == new then
		return "same", 0
	end
	local no, nn = #old, #new
	if nn < no and string.sub(old, 1, nn) == new then
		return "pop", no - nn
	end
	if nn > no and string.sub(new, 1, no) == old then
		return "add", nn - no
	end
	-- at the MaxCrates window the bottom is dropped from the string: a pop reveals one hidden bottom crate
	if nn == no and no >= MAX then
		if string.sub(new, 2) == string.sub(old, 1, no - 1) then
			return "pop", 1
		end
		if string.sub(new, 1, nn - 1) == string.sub(old, 2) then
			return "add", 1
		end
	end
	return "rebuild", 0
end

function TowerMath.lod(dist: number, mine: boolean, wobbleRange: number, staticRange: number): string
	if mine or dist <= wobbleRange then
		return "full"
	elseif dist <= staticRange then
		return "static"
	end
	return "hidden"
end

export type State = {
	lean: Vector2, -- x = sideways (bird right), y = fore-aft (bird forward), studs at LeanRef
	leanV: Vector2,
	squash: number,
	squashV: number,
	vel: Vector3?,
	lastPos: Vector3?,
	lastLook: Vector3?,
	turn: number, -- rad/s, smoothed, signed (+ = turning right)
	t: number,
}

function TowerMath.newState(): State
	return { lean = Vector2.zero, leanV = Vector2.zero, squash = 0, squashV = 0, vel = nil, lastPos = nil, lastLook = nil, turn = 0, t = 0 }
end

local function clampV2(v: Vector2, m: number): Vector2
	local mag = v.Magnitude
	return if mag > m then v * (m / mag) else v
end

-- one frame of motion: smoothed velocity -> acceleration in the bird's frame -> spring targets
function TowerMath.step(st: State, dt: number, pos: Vector3, look: Vector3, right: Vector3): State
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	st.t += dt
	local accel = Vector3.zero
	local lastPos = st.lastPos
	if lastPos then
		local raw = (pos - lastPos) / dt
		if raw.Magnitude > 600 then
			raw = st.vel or Vector3.zero -- a teleport (HOME, respawn): no huge kick
		end
		local prev = st.vel or raw
		local vel = prev + (raw - prev) * math.min(1, dt * 12)
		accel = (vel - prev) / dt
		st.vel = vel
	else
		st.vel = Vector3.zero
	end
	st.lastPos = pos
	-- turn rate from the flat heading change
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		flat = flat.Unit
		local prevLook = st.lastLook
		if prevLook then
			local cross = prevLook:Cross(flat).Y
			local ang = math.atan2(-cross, prevLook:Dot(flat)) / dt -- + = right turn (clockwise from above)
			st.turn += (math.clamp(ang, -8, 8) - st.turn) * math.min(1, dt * 10)
		end
		st.lastLook = flat
	end
	-- lean springs: the stack lags the bird, so the top leans against the acceleration (out of turns, back on a dash)
	local target = clampV2(Vector2.new(-accel:Dot(right), -accel:Dot(look)) * TowerMath.LeanGain, TowerMath.LeanMax)
	local k, d = W.Stiffness, W.Damping
	local a = (target - st.lean) * k - st.leanV * d
	st.leanV += a * dt
	st.lean = clampV2(st.lean + st.leanV * dt, TowerMath.LeanMax * 1.4)
	-- squash spring: a landing (big upward acceleration) compresses, then the stack bounces
	local sTarget = math.clamp(-accel.Y * TowerMath.SquashGain, -TowerMath.SquashMax, TowerMath.SquashMax)
	local sa = (sTarget - st.squash) * TowerMath.SquashK - st.squashV * TowerMath.SquashD
	st.squashV += sa * dt
	st.squash = math.clamp(st.squash + st.squashV * dt, -TowerMath.SquashMax, TowerMath.SquashMax)
	return st
end

-- the Dive (decision 38): at tuck k the stack is pushed BACK (lean y < 0) toward DiveLean and rattles sideways;
-- jitter in -0.5..0.5 (the caller's random). The springs keep it bounded and it settles when k drops to 0.
TowerMath.DiveLean = 1.6
TowerMath.DiveRattle = 9
function TowerMath.dive(st: State, dt: number, k: number, jitter: number)
	local want = -TowerMath.DiveLean * k
	st.leanV += Vector2.new(jitter * TowerMath.DiveRattle * k, (want - st.lean.Y) * 30 * k) * dt
end

function TowerMath.kick(st: State, lean: Vector2?, squash: number?)
	if lean then
		st.leanV += lean
	end
	if squash then
		st.squashV += squash
	end
end

function TowerMath.height(n: number): number
	return n * H
end

local function bend(k: number): number
	return (k / TowerMath.LeanRef) ^ W.Exponent
end

local function sideAt(k: number, st: State, amp: number, t: number): (number, number)
	if k <= 0 then
		return 0, 0
	end
	local sway = math.sin(t * W.Freq + k * W.Phase) * amp * k ^ W.Exponent * 0.6
	local fore = math.sin(t * W.Freq * 0.8 + k * W.Phase + 1.3) * amp * k ^ W.Exponent * 0.25
	local b = bend(k)
	return st.lean.X * b + sway, st.lean.Y * b + fore
end

function TowerMath.offsets(n: number, st: State, t: number, opts: { [string]: any }?): { CFrame }
	local out = table.create(n)
	local rigid = opts and opts.rigid == true
	local drop = opts and opts.drop
	if rigid then
		for k = 1, n do
			out[k] = CFrame.new(0, (k - 0.5) * H, 0)
		end
		return out
	end
	local amp = math.clamp(W.Base + math.min(math.abs(st.turn), TowerMath.TurnMax) * W.TurnGain, W.Base, TowerMath.AmpMax)
	local spacing = H * (1 + st.squash)
	local px, pz = 0, 0
	for k = 1, n do
		local x, z = sideAt(k, st, amp, t)
		local y = (k - 0.5) * spacing
		local d = drop and drop[k]
		if d then
			local e = math.clamp(d, 0, 1)
			y += (1 - e * e) * TowerMath.DropHeight
		end
		-- each crate tilts with the local slope of the bending stack, plus a tiny twist
		local rz = -math.atan((x - px) / H)
		local rx = math.atan((z - pz) / H)
		local twist = math.sin(t * 1.7 + k * 0.9) * amp * 0.6
		out[k] = CFrame.new(x, y, -z) * CFrame.Angles(-rx, twist, rz)
		px, pz = x, z
	end
	return out
end

return TowerMath
