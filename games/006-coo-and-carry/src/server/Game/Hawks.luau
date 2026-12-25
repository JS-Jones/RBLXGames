--!strict
--[[
	Game/Hawks: the hawks (contract §5.6; gdd §9; decision 17; advice 2 and 4). Server state, client visuals.

	Count = min(Max, Base + floor(highBirds / PerHighBirds)) (workspace attr HawkCount). Idle hawks circle Hawk Crag.
	Scheduling is per bird: each eligible bird (above the Cloud Line, outside every Safe Roof, carrying goods, not a
	Fledgling in its first FledgeSafe seconds; players and Postbirds alike) accrues dt / Gap x (1 + load / LoadRef); at
	>= its seeded threshold (0.75..1.25) and MinGap since its last dive, a free hawk is assigned. No pursuit in M1: the
	hawk appears Hawks.ReentryBack behind and above the bird (off screen), then telegraphs: impactAt = now + Telegraph,
	GameEvent "dive" { key, target, impactAt, from } to everyone. The client flies it onto the target's LIVE position.
	Dodge (advice 2): a Dash received in [impactAt + DodgeWindow[1], impactAt + DodgeWindow[2] + min(lag, LagCap)]
	(the early edge never moves); resolved at the late edge: "dodge" (+DodgeCoins, stats dodges) or "hit" (the top
	crate pops, 2 at PopsBig weight, thrown sideways; knocked KnockDown studs down; Homing cancelled), "safe" if the bird
	reached a Safe Roof, "gone" if it left. GameEvent "diveEnd" { key, target, result } to everyone. Never letters,
	coins or upgrades. Postbirds dodge with chance Npc.DodgeChance (seeded).

	Hawks.Start()  Hawks.reset()  Hawks.step(now, dt)
	Hawks.list(): { Hawk }              Hawk = { key, n, state, pos, target?, impactAt?, from?, dodged, yaw }
	Hawks.forceDive(targetKey, opts?): number?   impactAt (tests; opts = { hit: boolean? } forces the result)
	Hawks.introDive(h): boolean         the scripted first-minute dive on a Postbird near the new bird (once per
	                                    player, at most once per Intro.ScriptedGap per server)
	Hawks.count(): number               Hawks.eligible(x): boolean
	Hawks.impactIn(key, now): number    seconds to the next hit on this bird (math.huge = none; Intro holds hints)
	Hawks.log(): { { key, target, impactAt, result?, pos? } }   every dive this session (tests and sims; capped 2000)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)
local Who = require(script.Parent.Who)

local H = Config.Hawks

export type Hawk = {
	key: string,
	n: number,
	state: string,
	pos: Vector3,
	target: string?,
	impactAt: number?,
	from: Vector3?,
	dodged: boolean,
	force: boolean?,
	leaveUntil: number,
	yaw: number,
	angle: number,
}

local Hawks = {}

local hawks: { Hawk } = {}
local accrue: { [string]: { acc: number, need: number, last: number } } = {}
local diveLog: { any } = {}
local lastScripted = -math.huge
local scriptedFor: { [number]: boolean } = {}

local function crag(): Vector3
	local L = Sky.layout()
	local c = L and L.Crag and L.Crag.top
	if typeof(c) == "Vector3" then
		return c
	end
	return Config.World.HawkCrag + Vector3.new(0, 120, 0)
end

local function makeHawk(n: number): Hawk
	local a = n * 2 * math.pi / H.Max
	return {
		key = "h" .. n,
		n = n,
		state = "rest",
		pos = crag() + Vector3.new(math.cos(a) * H.CircleRadius, 20, math.sin(a) * H.CircleRadius),
		dodged = false,
		leaveUntil = 0,
		yaw = 0,
		angle = a,
	}
end

function Hawks.list(): { Hawk }
	return hawks
end

function Hawks.log(): { any }
	return diveLog
end

function Hawks.count(): number
	return #hawks
end

function Hawks.eligible(x: any): boolean
	local p = Who.pos(x)
	if not p or not Sky.isHigh(p) or Sky.safeAt(p) ~= nil then
		return false
	end
	if Who.load(x) <= 0 then
		return false
	end
	if Who.freshFledge(x) then
		return false
	end
	return true
end

local function busy(key: string): boolean
	for _, k in hawks do
		if k.target == key and (k.state == "telegraph" or k.state == "dive") then
			return true
		end
	end
	return false
end

local function freeHawk(): Hawk?
	for _, k in hawks do
		if k.state == "rest" then
			return k
		end
	end
	return nil
end

local function behindAbove(x: any): Vector3
	local p = Who.pos(x) :: Vector3
	local f = Who.heading(x)
	local back = H.ReentryBack
	return p - f * back.Z + Vector3.new(0, back.Y, 0)
end

local function assign(k: Hawk, x: any, now: number, force: boolean?)
	local key = Who.key(x)
	k.state = "telegraph"
	k.target = key
	k.from = behindAbove(x)
	k.pos = k.from :: Vector3
	k.impactAt = now + H.Telegraph
	k.dodged = false
	k.force = force
	local r = accrue[key]
	if r then
		r.acc = 0
		r.last = now
		r.need = 0.75 + Ctx.rng("hawks"):NextNumber() * 0.5
	else
		accrue[key] = { acc = 0, need = 0.75 + Ctx.rng("hawks"):NextNumber() * 0.5, last = now }
	end
	Ctx.emitAll("dive", { key = k.key, target = key, impactAt = k.impactAt, from = k.from })
	if not x.npc and Ctx.S.Intro then
		pcall(Ctx.S.Intro.hint, x, "Dash") -- the first hawk warning (the telegraph is longer than HintQuiet)
	end
	table.insert(diveLog, { key = k.key, target = key, impactAt = k.impactAt })
	if #diveLog > 2000 then
		table.remove(diveLog, 1)
	end
end

function Hawks.impactIn(key: string, now: number): number
	local best = math.huge
	for _, k in hawks do
		if k.target == key and (k.state == "telegraph" or k.state == "dive") and k.impactAt then
			best = math.min(best, (k.impactAt :: number) - now)
		end
	end
	return best
end

function Hawks.forceDive(targetKey: string, opts: { hit: boolean? }?): number?
	local x = Who.find(targetKey)
	if not x or busy(targetKey) then
		return nil
	end
	local k = freeHawk()
	if not k then
		local n = #hawks + 1
		k = makeHawk(n)
		table.insert(hawks, k :: Hawk)
	end
	local kk = k :: Hawk
	assign(kk, x, Ctx.now(), if opts then opts.hit else nil)
	return kk.impactAt
end

-- the late edge of the dodge window for this target (advice 2: only the late edge moves, by min(lag, LagCap))
local function lateEdge(k: Hawk, x: any?): number
	local lag = if x then math.min(Who.lag(x), H.LagCap) else 0
	return (k.impactAt :: number) + H.DodgeWindow[2] + lag
end

local function onDash(h: any, now: number)
	local key = Who.key(h)
	for _, k in hawks do
		if k.state == "telegraph" and k.target == key then
			local t = k.impactAt :: number
			if now >= t + H.DodgeWindow[1] and now <= lateEdge(k, h) then
				k.dodged = true
			end
		end
	end
end

local function resolve(k: Hawk, now: number)
	local x = Who.find(k.target)
	local result
	if not x then
		result = "gone"
	else
		local p = Who.pos(x)
		if p and Sky.safeAt(p) ~= nil and k.force == nil then
			result = "safe"
		else
			local dodged = k.dodged
			if k.force ~= nil then
				dodged = not k.force
			elseif x.npc then
				dodged = Ctx.rng("npcdodge"):NextNumber() < Config.Npc.DodgeChance
			end
			if dodged then
				result = "dodge"
				if not x.npc then
					Pay.credit(x, "dodge", { { key = "Dodge", amount = H.DodgeCoins } })
					Pay.stat(x, "dodges", 1)
				end
			else
				result = "hit"
				local n = if Who.load(x) >= H.PopsBig then 2 else 1
				-- thrown sideways (perpendicular to the bird's heading, seeded side), never back onto the bird
				local f = Who.heading(x)
				local side = Vector3.new(-f.Z, 0, f.X)
				if Ctx.rng("hawkside"):NextNumber() < 0.5 then
					side = -side
				end
				Who.popTop(x, n, "hawk", { dir = side })
				Who.knock(x, Vector3.new(0, -1, 0), H.KnockDown)
				Who.cancelHoming(x)
			end
		end
	end
	Ctx.emitAll("diveEnd", { key = k.key, target = k.target, result = result })
	for i = #diveLog, 1, -1 do
		local e = diveLog[i]
		if e.key == k.key and e.target == k.target and e.result == nil then
			e.result = result
			e.pos = if x then Who.pos(x) else nil
			break
		end
	end
	k.state = "leave"
	k.leaveUntil = now + H.LeaveSeconds
	k.impactAt = nil
end

local function wantCount(): number
	local high = 0
	for _, x in Who.all() do
		local p = Who.pos(x)
		if p and Sky.isHigh(p) then
			high += 1
		end
	end
	return math.min(H.Max, H.Base + math.floor(high / H.PerHighBirds))
end

function Hawks.step(now: number, dt: number)
	-- grow (never shrink a hawk that's busy)
	local want = wantCount()
	while #hawks < want do
		table.insert(hawks, makeHawk(#hawks + 1))
	end
	while #hawks > want and hawks[#hawks].state == "rest" do
		table.remove(hawks)
	end
	Ctx.wattr("HawkCount", #hawks)
	-- per-bird accrual
	local seen: { [string]: boolean } = {}
	for _, x in Who.all() do
		local key = Who.key(x)
		seen[key] = true
		local r = accrue[key]
		if not r then
			r = { acc = 0, need = 0.75 + Ctx.rng("hawks"):NextNumber() * 0.5, last = -math.huge }
			accrue[key] = r
		end
		local rr = r :: any
		if Ctx.flags.hawks and Hawks.eligible(x) then
			rr.acc += dt / H.Gap * (1 + Who.load(x) / H.LoadRef)
			if rr.acc >= rr.need and now - rr.last >= H.MinGap and not busy(key) then
				local k = freeHawk()
				if k then
					assign(k, x, now, nil)
				end
			end
		end
	end
	for key in accrue do
		if not seen[key] then
			accrue[key] = nil
		end
	end
	-- hawks
	local c = crag()
	for _, k in hawks do
		if k.state == "telegraph" then
			local x = Who.find(k.target)
			local tp = x and Who.pos(x)
			local t = k.impactAt :: number
			if tp and k.from then
				local f = math.clamp(1 - (t - now) / H.Telegraph, 0, 1)
				k.pos = (k.from :: Vector3):Lerp(tp, f * f)
			end
			if now >= lateEdge(k, x) then
				resolve(k, now)
			end
		elseif k.state == "leave" then
			k.pos += Vector3.new(0, 30 * dt, 0) + (c - k.pos).Unit * H.CircleSpeed * 2 * dt
			if now >= k.leaveUntil then
				k.state = "rest"
				k.target = nil
			end
		else
			k.angle += H.CircleSpeed / H.CircleRadius * dt
			local goal = c + Vector3.new(math.cos(k.angle) * H.CircleRadius, 20, math.sin(k.angle) * H.CircleRadius)
			local d = goal - k.pos
			local step = H.CircleSpeed * 3 * dt
			k.pos = if d.Magnitude <= step then goal else k.pos + d.Unit * step
			k.yaw = math.deg(math.atan2(-d.X, -d.Z))
		end
	end
end

-- the scripted first-minute dive (gdd 15): a Postbird near the new bird, or the nearest one
function Hawks.introDive(h: any): boolean
	local now = Ctx.now()
	if scriptedFor[h.id] or now - lastScripted < Config.Intro.ScriptedGap then
		return false
	end
	local npcs = Ctx.S.Npcs
	if not npcs then
		return false
	end
	local p = Who.pos(h)
	local x = npcs.stageForIntro(p)
	if not x then
		return false
	end
	if not Hawks.forceDive(Who.key(x), { hit = true }) then
		return false
	end
	scriptedFor[h.id] = true
	lastScripted = now
	return true
end

function Hawks.reset()
	table.clear(hawks)
	table.clear(diveLog)
	table.clear(accrue)
	table.clear(scriptedFor)
	lastScripted = -math.huge
end

function Hawks.Start()
	Ctx.S.Hawks = Hawks
	table.insert(Birds.onDash, onDash)
	Birds.warnOpen = function(h: any, now: number): boolean
		local key = Who.key(h)
		for _, k in hawks do
			if k.state == "telegraph" and k.target == key and now <= lateEdge(k, h) then
				return true
			end
		end
		return false
	end
end

return Hawks
