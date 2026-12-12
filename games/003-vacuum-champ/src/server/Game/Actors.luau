--!strict
--[[
	Game/Actors: per-player fight state and the position abstraction (contract v2 §2). A real player's position is
	their HumanoidRootPart; a fake's (tests, bots) is `virtual` (a floor point). Every system reads positions here.

	Actors.enter(h, late): Actor    Actors.leave(h)    Actors.reset()   Actors.forget(h)
	Actors.get(h): Actor?   Actors.all(): { Actor }   (entered this fight and present)
	Actors.pos(a): Vector3?          Actors.setPos(a, p, look?)   (p = a floor point; real characters are pivoted)
	Actors.posAt(a, t): Vector3?     interpolated from the 0.8 s ring buffer (advisor #2 item 7)
	Actors.groundedOver(a, t0, t1): boolean   grounded in EVERY sample over [t0, t1] (advisor #2 item 4)
	Actors.record()                  one sample per actor per tick { t, p, air }
	Actors.isUp(a): boolean          present, not KO'd / bagged
	Actors.canBeHit(a, t): boolean   up, not ragdolled / immune / protected at t, not in the Corner
	Actors.protect(a, secs)          Actors.toCorner(a)   Actors.character(a)   Actors.root(a)
	Actors.isRookie(a, now): boolean Actors.publish(a)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Ctx = require(script.Parent.Ctx)

local Actors = {}

export type Sample = { t: number, p: Vector3, air: boolean }
export type Actor = {
	h: any,
	virtual: Vector3?,
	look: Vector3,
	history: { Sample },
	ragdollUntil: number,
	pullUntil: number,
	pullTo: Vector3,
	pullSpeed: number,
	shoveUntil: number,
	shoveVel: Vector3,
	knockVel: Vector3,
	immuneUntil: number,
	protectedUntil: number,
	koUntil: number,
	bagged: boolean,
	binSlot: number,
	fought: boolean,
	joinedAt: number,
	rookieUntil: number,
	rookieFrom: number,
	lastActive: number,
	lastPos: Vector3?,
	afk: boolean,
	dmgFight: number,
	loud: { { t: number, d: number } },
	cashFrac: number,
	dmgPending: number,
	earned: number,
	kod: number,
	ragdolls: number,
	bonked: number,
	firing: boolean,
	fireOnAt: number,
	holstered: boolean,
	tokens: number,
	tokensAt: number,
	capWin: { { t: number, d: number } },
	jumpUntil: number,
	jumpFrom: number,
	standLift: number,
	policy: string?,
	oneShotsSeen: number,
	oneShotsEscaped: number,
	shotsAccepted: number,
	uptime: number,
	ringUsed: boolean,
	inFight: boolean,
}

local list: { [number]: Actor } = {}

local function newActor(h: any): Actor
	local now = Ctx.now()
	return {
		h = h,
		virtual = nil,
		look = Vector3.new(-1, 0, 0),
		history = {},
		ragdollUntil = 0,
		pullUntil = 0,
		pullTo = Vector3.zero,
		pullSpeed = 0,
		shoveUntil = 0,
		shoveVel = Vector3.zero,
		knockVel = Vector3.zero,
		immuneUntil = 0,
		protectedUntil = 0,
		koUntil = 0,
		bagged = false,
		binSlot = 0,
		fought = false,
		joinedAt = now,
		rookieUntil = 0,
		rookieFrom = 0,
		lastActive = now,
		lastPos = nil,
		afk = false,
		dmgFight = 0,
		loud = {},
		cashFrac = 0,
		dmgPending = 0,
		earned = 0,
		kod = 0,
		ragdolls = 0,
		bonked = 0,
		firing = false,
		fireOnAt = 0,
		holstered = true,
		tokens = 0,
		tokensAt = now,
		capWin = {},
		jumpUntil = 0,
		jumpFrom = 0,
		standLift = 3,
		policy = nil,
		oneShotsSeen = 0,
		oneShotsEscaped = 0,
		shotsAccepted = 0,
		uptime = 0,
		ringUsed = false,
		inFight = false,
	}
end

function Actors.get(h: any): Actor?
	if h == nil then
		return nil
	end
	return list[h.id]
end

function Actors.all(): { Actor }
	local out = {}
	for _, a in list do
		if a.h.present then
			table.insert(out, a)
		end
	end
	table.sort(out, function(x, y)
		return x.h.joinOrder < y.h.joinOrder
	end)
	return out
end

function Actors.fighters(): { Actor }
	local out = {}
	for _, a in Actors.all() do
		if a.inFight then
			table.insert(out, a)
		end
	end
	return out
end

function Actors.ensure(h: any): Actor
	local a = list[h.id]
	if a and a.h ~= h then
		a.h = h
	end
	if not a then
		a = newActor(h)
		list[h.id] = a
	end
	return a :: Actor
end

function Actors.character(a: Actor): Model?
	return Kit.Handles.character(a.h)
end

function Actors.root(a: Actor): BasePart?
	local c = Actors.character(a)
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Actors.pos(a: Actor): Vector3?
	if a.h.fake then
		return a.virtual
	end
	local r = Actors.root(a)
	return if r then r.Position else a.virtual
end

local function liftOf(c: Model): number
	local hum = c:FindFirstChildOfClass("Humanoid")
	local r = c:FindFirstChild("HumanoidRootPart")
	if hum and r and r:IsA("BasePart") then
		if hum.RigType == Enum.HumanoidRigType.R6 then
			return r.Size.Y / 2 + 2 * c:GetScale()
		end
		return hum.HipHeight + r.Size.Y / 2
	end
	return 3
end
Actors.liftOf = liftOf

function Actors.setPos(a: Actor, p: Vector3, look: Vector3?)
	local lk = look or a.look
	if Vector3.new(lk.X, 0, lk.Z).Magnitude > 1e-3 then
		a.look = Vector3.new(lk.X, 0, lk.Z).Unit
	end
	a.virtual = p
	local c = Actors.character(a)
	if c then
		local at = p + Vector3.new(0, liftOf(c) + 0.1, 0)
		pcall(function()
			c:PivotTo(CFrame.lookAt(at, at + a.look))
		end)
	end
end

function Actors.isRookie(a: Actor, now: number): boolean
	return a.rookieUntil > now
end

function Actors.protect(a: Actor, secs: number)
	a.protectedUntil = Ctx.now() + secs
	Kit.Handles.setAttr(a.h, "ProtectedUntil", a.protectedUntil)
end

function Actors.isUp(a: Actor): boolean
	return a.h.present and a.koUntil == 0 and not a.bagged
end

local function airNow(a: Actor, p: Vector3): boolean
	if a.h.fake then
		local now = Ctx.now()
		return a.jumpUntil > now and now >= (a.jumpFrom or 0)
	end
	return p.Y - (Ctx.floorY + a.standLift) >= Config.Fair.GroundedLift
end

function Actors.record()
	local now = Ctx.now()
	for _, a in list do
		local p = Actors.pos(a)
		if p and a.h.present then
			local hist = a.history
			table.insert(hist, { t = now, p = p, air = airNow(a, p) })
			while #hist > 2 and hist[1].t < now - Config.HistoryTime do
				table.remove(hist, 1)
			end
		end
	end
end

function Actors.posAt(a: Actor, t: number): Vector3?
	local hist = a.history
	local n = #hist
	if n == 0 then
		return Actors.pos(a)
	end
	if t >= hist[n].t then
		return hist[n].p
	end
	for i = n - 1, 1, -1 do
		local s0, s1 = hist[i], hist[i + 1]
		if s0.t <= t then
			local span = s1.t - s0.t
			local k = if span > 1e-6 then (t - s0.t) / span else 1
			return s0.p:Lerp(s1.p, k)
		end
	end
	return hist[1].p
end

-- grounded in EVERY sample over [t0, t1] (the samples inside the window plus the one before it)
function Actors.groundedOver(a: Actor, t0: number, t1: number): boolean
	local hist = a.history
	local any = false
	for i, s in hist do
		local nextT = if hist[i + 1] then hist[i + 1].t else math.huge
		if s.t <= t1 and nextT >= t0 then
			any = true
			if s.air then
				return false
			end
		end
	end
	if not any then
		local p = Actors.pos(a)
		return p ~= nil and not airNow(a, p)
	end
	return true
end

function Actors.canBeHit(a: Actor, t: number): boolean
	if not Actors.isUp(a) then
		return false
	end
	if a.ragdollUntil > t or a.immuneUntil > t or a.protectedUntil > t then
		return false
	end
	local p = Actors.posAt(a, t)
	return p ~= nil and Ctx.inCorner(p) <= 0
end

function Actors.cornerSpot(i: number?): CFrame
	local spots = Ctx.respawnSpots
	if #spots > 0 then
		return spots[((i or Ctx.rng:NextInteger(1, #spots)) - 1) % #spots + 1]
	end
	return Ctx.cornerSpawn + Vector3.new(Ctx.rng:NextNumber(-3, 3), 0, Ctx.rng:NextNumber(-8, 8))
end

function Actors.toCorner(a: Actor, i: number?)
	local cf = Actors.cornerSpot(i)
	local floor = cf.Position - Vector3.new(0, cf.Position.Y - Ctx.floorY, 0)
	local c = Actors.character(a)
	if c then
		local r = Actors.root(a)
		if r then
			r.Anchored = false
		end
		local at = cf.Position + Vector3.new(0, liftOf(c) + 0.2, 0)
		pcall(function()
			c:PivotTo(CFrame.lookAt(at, at + cf.LookVector))
		end)
		a.virtual = floor
	else
		Actors.setPos(a, Vector3.new(cf.Position.X, Ctx.floorY, cf.Position.Z), cf.LookVector)
	end
	table.clear(a.history)
end

function Actors.publish(a: Actor)
	local h = a.h
	Kit.Handles.setAttr(h, "KOUntil", a.koUntil)
	Kit.Handles.setAttr(h, "Bagged", a.bagged)
	Kit.Handles.setAttr(h, "BinSlot", a.binSlot)
	Kit.Handles.setAttr(h, "ImmuneUntil", a.immuneUntil)
	Kit.Handles.setAttr(h, "Rookie", a.rookieUntil)
end

function Actors.enter(h: any, _late: boolean): Actor
	local a = Actors.ensure(h)
	a.inFight = true
	a.joinedAt = Ctx.now()
	a.lastActive = Ctx.now()
	Actors.publish(a)
	return a
end

function Actors.leave(h: any)
	local a = list[h.id]
	if a then
		a.firing = false
	end
end

function Actors.forget(h: any)
	list[h.id] = nil
end

function Actors.reset()
	for _, a in list do
		for _, k in { "KOUntil", "Bagged", "BinSlot", "Ragdoll", "PullEnds", "ProtectedUntil", "ImmuneUntil", "Firing" } do
			Kit.Handles.setAttr(a.h, k, nil)
		end
	end
	table.clear(list)
end

-- fight-only state is cleared at every fight start; long-lived state (rookie window, stand height) is kept
function Actors.newFight()
	for _, a in list do
		a.inFight = false
		a.fought = false
		a.dmgFight = 0
		a.loud = {}
		a.earned = 0
		a.kod = 0
		a.ragdolls = 0
		a.bonked = 0
		a.koUntil = 0
		a.bagged = false
		a.binSlot = 0
		a.ringUsed = false
		a.oneShotsSeen = 0
		a.oneShotsEscaped = 0
		a.shotsAccepted = 0
		a.uptime = 0
		a.capWin = {}
	end
end

return Actors
