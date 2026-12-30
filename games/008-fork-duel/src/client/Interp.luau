--!strict
--[[
	Interp: snapshot buffering and own-fork prediction (ui-engineer). PURE (no services), tests/23 drives it.

	Buffer (the other fork and the cake are drawn Delay seconds in the past, between two snapshots):
	    Interp.buffer(): Buffer
	    Interp.push(b, snap, localNow)          snapshots arrive out of order and duplicated (unreliable remote)
	    Interp.sample(b, localNow): Sample?     { cake = {x, z, rot, kind, vx, vz}, forks = {[1|2] = {x, z, down, hooked, grip, stun}},
	                                              latest = the newest snapshot } (nil before the first)
	    Interp.timeScale(b, scale)              slow motion: render time advances at `scale` (1 = normal), then catches up
	Own fork (Sim.predictFork when the gameplay package has it, a simple follow otherwise):
	    Interp.own(predict?, side?): Own
	    Interp.ownStep(o, input, dt, seq, phase?)   predict one step (no stab outside "play") and remember it
	    Interp.ownReconcile(o, serverFork, ackSeq)   soft: the error (position and velocity) at the acknowledged
	                                              seq is blended in (Blend per snapshot; > SnapDist snaps). Hooked,
	                                              or just unhooked: the server's tip is taken as is
	    o.fork = { side, x, z, vx, vz, down, hooked, grip, stun } (what is drawn)
]]

local Interp = {}

Interp.Delay = 0.1
Interp.Max = 40
Interp.Blend = 0.25
Interp.SnapDist = 4
Interp.FollowSpeed = 40 -- studs/s, the stand-in predictor

export type Buffer = { snaps: { any }, offset: number?, renderT: number?, lastLocal: number?, scale: number }

function Interp.buffer(): Buffer
	return { snaps = {}, offset = nil, renderT = nil, lastLocal = nil, scale = 1 }
end

function Interp.push(b: Buffer, snap: any, localNow: number)
	if type(snap) ~= "table" or type(snap.t) ~= "number" then
		return
	end
	local list = b.snaps
	-- server clock -> local clock: keep the smallest (least delayed) offset, drifting slowly up
	local off = snap.t - localNow
	if b.offset == nil or off > (b.offset :: number) then
		b.offset = off
	else
		b.offset = (b.offset :: number) + (off - (b.offset :: number)) * 0.02
	end
	for i = #list, 1, -1 do
		if list[i].t == snap.t then
			return -- duplicate
		end
		if list[i].t < snap.t then
			table.insert(list, i + 1, snap)
			if #list > Interp.Max then
				table.remove(list, 1)
			end
			return
		end
	end
	table.insert(list, 1, snap)
	if #list > Interp.Max then
		table.remove(list, 1)
	end
end

function Interp.timeScale(b: Buffer, scale: number)
	b.scale = math.clamp(scale, 0.05, 1)
end

local function lerp(a: number, c: number, t: number): number
	return a + (c - a) * t
end

local function lerpAngle(a: number, c: number, t: number): number
	local d = (c - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

local function fork(f: any): any
	f = if type(f) == "table" then f else {}
	return { x = num(f.x, 0), z = num(f.z, 0), down = num(f.down, 0), hooked = f.hooked == true, grip = num(f.grip, 1), stun = num(f.stun, 0) }
end

local function cake(c: any): any
	c = if type(c) == "table" then c else {}
	return { x = num(c.x, 0), z = num(c.z, 0), vx = num(c.vx, 0), vz = num(c.vz, 0), rot = num(c.rot, 0), kind = c.kind }
end

function Interp.sample(b: Buffer, localNow: number): any?
	local list = b.snaps
	if #list == 0 then
		return nil
	end
	local target = localNow + (b.offset or 0) - Interp.Delay
	-- render time: follows the target, slowed during slow motion, then catches up (never runs backwards)
	local last = b.lastLocal or localNow
	local dt = math.max(localNow - last, 0)
	b.lastLocal = localNow
	local rt = b.renderT
	if rt == nil then
		rt = target
	else
		rt = (rt :: number) + dt * b.scale
		if b.scale >= 1 then
			rt = math.max(rt :: number, math.min(target, (rt :: number) + dt * 2)) -- catch up at up to 3x
			if target - (rt :: number) > 0.6 then
				rt = target - 0.6
			end
		end
		rt = math.min(rt :: number, target)
	end
	b.renderT = rt
	local t = rt :: number
	local newest = list[#list]
	local a, c = list[1], list[1]
	if t >= newest.t then
		a, c = newest, newest
	elseif t > list[1].t then
		for i = 1, #list - 1 do
			if list[i].t <= t and list[i + 1].t >= t then
				a, c = list[i], list[i + 1]
				break
			end
		end
	end
	local k = if c.t > a.t then math.clamp((t - a.t) / (c.t - a.t), 0, 1) else 1
	local ca, cc = cake(a.cake), cake(c.cake)
	local outCake = cc
	if ca.kind == cc.kind and math.abs(cc.x - ca.x) + math.abs(cc.z - ca.z) < 8 then
		outCake = { x = lerp(ca.x, cc.x, k), z = lerp(ca.z, cc.z, k), vx = cc.vx, vz = cc.vz, rot = lerpAngle(ca.rot, cc.rot, k), kind = cc.kind }
	end
	local forks = {}
	for side = 1, 2 do
		local fa = fork(a.forks and a.forks[side])
		local fc = fork(c.forks and c.forks[side])
		local useB = k >= 0.5
		forks[side] = {
			x = lerp(fa.x, fc.x, k),
			z = lerp(fa.z, fc.z, k),
			down = lerp(fa.down, fc.down, k),
			hooked = if useB then fc.hooked else fa.hooked,
			grip = lerp(fa.grip, fc.grip, k),
			stun = if useB then fc.stun else fa.stun,
		}
	end
	return { cake = outCake, forks = forks, latest = newest, at = if k >= 0.5 then c else a }
end

-- own fork -------------------------------------------------------------------------------------------------------

export type Own = { fork: any, predict: any, hist: { [number]: { x: number, z: number, vx: number, vz: number } } }

local function full(f: any, side: number?): any
	local b = fork(f)
	f = if type(f) == "table" then f else {}
	b.side = if type(f.side) == "number" then f.side else (side or 1)
	b.vx, b.vz = num(f.vx, 0), num(f.vz, 0)
	return b
end

function Interp.own(predict: any?, side: number?): Own
	return { fork = full(nil, side), predict = predict, hist = {} }
end

local function follow(f: any, input: any, dt: number)
	if not f.hooked then
		local dx, dz = input.x - f.x, input.z - f.z
		local l = math.sqrt(dx * dx + dz * dz)
		local step = Interp.FollowSpeed * dt
		if l <= step or l < 1e-6 then
			f.x, f.z = input.x, input.z
		else
			f.x += dx / l * step
			f.z += dz / l * step
		end
	end
	local goal = if input.hold then 1 else 0
	f.down += math.clamp(goal - f.down, -dt * 9, dt * 9)
end

-- one predicted step. phase: outside "play" the server never stabs (hold is forced off, as in Sim.step)
function Interp.ownStep(o: Own, input: any, dt: number, seq: number, phase: string?)
	local f = o.fork
	local inp = input
	if phase ~= nil and phase ~= "play" then
		inp = { x = input.x, z = input.z, hold = false }
	end
	local done = false
	if type(o.predict) == "function" then
		done = pcall(o.predict, f, inp, dt)
	end
	if not done then
		follow(f, inp, dt)
	end
	o.hist[seq] = { x = f.x, z = f.z, vx = f.vx, vz = f.vz }
	o.hist[seq - 90] = nil
end

function Interp.ownReconcile(o: Own, server: any, ack: number?)
	if type(server) ~= "table" then
		return
	end
	local s = full(server, o.fork.side)
	local f = o.fork
	local wasHooked = f.hooked
	f.hooked, f.grip, f.stun = s.hooked, s.grip, s.stun
	if s.hooked or wasHooked then
		-- a hooked tip rides the cake (the server's), and the moment it lets go we start from the server's state
		f.x, f.z, f.vx, f.vz = s.x, s.z, s.vx, s.vz
		o.hist = {}
		return
	end
	local h = if type(ack) == "number" then o.hist[ack] else nil
	local ex, ez, evx, evz
	if h then
		ex, ez, evx, evz = s.x - h.x, s.z - h.z, s.vx - h.vx, s.vz - h.vz
	else
		ex, ez, evx, evz = s.x - f.x, s.z - f.z, s.vx - f.vx, s.vz - f.vz
	end
	if ex ~= ex or ez ~= ez or evx ~= evx or evz ~= evz then
		return
	end
	local blend = Interp.Blend
	if math.sqrt(ex * ex + ez * ez) > Interp.SnapDist then
		blend = 1
	end
	f.x += ex * blend
	f.z += ez * blend
	f.vx += evx * blend
	f.vz += evz * blend
	-- the remembered seqs move too, so the same error is not counted twice
	for k, v in o.hist do
		if type(ack) ~= "number" or k >= ack then
			v.x += ex * blend
			v.z += ez * blend
			v.vx += evx * blend
			v.vz += evz * blend
		end
	end
end

return Interp
