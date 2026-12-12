--!strict
--[[
	Game/Actors: per-player round state and the position abstraction (contract 3.3). A real player's position is
	their HumanoidRootPart; a fake's (tests, bots) is `virtual`. Every system reads positions through here.

	Actors.enter(h, late)  Actors.leave(h)  Actors.reset()
	Actors.get(h): Actor?  Actors.all(): { Actor }  (in the round, present)   Actors.free(): { Actor }
	Actors.pos(a): Vector3?   Actors.setPos(a, p, look?)   Actors.posAt(a, t): Vector3?  (0.6 s ring buffer)
	Actors.isFree(a) (in round, not OUT, not binned)   Actors.isProtected(a)   Actors.protect(a, secs)
	Actors.spawnInDen(a)   Actors.toLobby(a)   Actors.record()  (samples every actor's position, once per tick)
	Actors.markOut(a)      Actors.character(a): Model?   Actors.root(a): BasePart?
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Actors = {}

export type Actor = {
	h: any,
	size: string,
	out: boolean,
	binned: boolean,
	binId: string?,
	binEndsAt: number,
	binSlot: number,
	ragdollUntil: number,
	pullUntil: number,
	pullTo: Vector3,
	pullSpeed: number,
	shoveUntil: number,
	shoveVel: Vector3,
	knockVel: Vector3,
	protectedUntil: number,
	virtual: Vector3?,
	look: Vector3,
	history: { { t: number, p: Vector3 } },
	holding: boolean,
	ctx: string?,
	policy: string?,
	holdSince: number,
	steer: number,
	slipScore: number,
	doors: { [string]: boolean },
	campCenter: Vector3?,
	campSince: number,
	nose: number,
	shoveReadyAt: number,
	ejectUsed: boolean,
	captures: number,
	slips: number,
	rescues: number,
	diedGrabbed: boolean,
	lastBin: number,
	botWant: Vector3,
}

local list: { [number]: Actor } = {}
local binCounter = 0

local function newActor(h: any): Actor
	return {
		h = h,
		size = "Normal",
		out = false,
		binned = false,
		binId = nil,
		binEndsAt = 0,
		binSlot = 0,
		ragdollUntil = 0,
		pullUntil = 0,
		pullTo = Vector3.zero,
		pullSpeed = 0,
		shoveUntil = 0,
		shoveVel = Vector3.zero,
		knockVel = Vector3.zero,
		protectedUntil = 0,
		virtual = nil,
		look = Vector3.new(-1, 0, 0),
		history = {},
		holding = false,
		ctx = nil,
		policy = nil,
		holdSince = 0,
		steer = 0,
		slipScore = 0,
		doors = {},
		campCenter = nil,
		campSince = 0,
		nose = 0,
		shoveReadyAt = 0,
		ejectUsed = false,
		captures = 0,
		slips = 0,
		rescues = 0,
		diedGrabbed = false,
		lastBin = 0,
		botWant = Vector3.zero,
	}
end

function Actors.nextBinId(): string
	binCounter += 1
	return "b" .. binCounter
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

function Actors.isFree(a: Actor): boolean
	return a.h.present and not a.out and not a.binned
end

function Actors.free(): { Actor }
	local out = {}
	for _, a in Actors.all() do
		if Actors.isFree(a) then
			table.insert(out, a)
		end
	end
	return out
end

function Actors.isProtected(a: Actor): boolean
	return a.protectedUntil > Ctx.now()
end

function Actors.protect(a: Actor, secs: number)
	a.protectedUntil = Ctx.now() + secs
	Kit.Handles.setAttr(a.h, "ProtectedUntil", a.protectedUntil)
end

function Actors.character(a: Actor): Model?
	return Kit.Handles.character(a.h)
end

function Actors.root(a: Actor): BasePart?
	local c = Actors.character(a)
	if not c then
		return nil
	end
	local r = c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Actors.pos(a: Actor): Vector3?
	if a.h.fake then
		return a.virtual
	end
	local r = Actors.root(a)
	return if r then r.Position else a.virtual
end

function Actors.setPos(a: Actor, p: Vector3, look: Vector3?)
	local lk = look or a.look
	if lk.Magnitude > 1e-3 then
		a.look = Vector3.new(lk.X, 0, lk.Z).Unit
	end
	a.virtual = p
	local c = Actors.character(a)
	if c then
		local hum = c:FindFirstChildOfClass("Humanoid")
		local r = Actors.root(a)
		local lift = 3
		if hum and r then
			lift = hum.HipHeight + r.Size.Y / 2
			if hum.RigType == Enum.HumanoidRigType.R6 then
				lift = r.Size.Y / 2 + 2 * c:GetScale()
			end
		end
		local at = p + Vector3.new(0, lift, 0)
		pcall(function()
			c:PivotTo(CFrame.lookAt(at, at + a.look))
		end)
	end
end

function Actors.posAt(a: Actor, t: number): Vector3?
	local hist = a.history
	local best: Vector3? = nil
	for i = #hist, 1, -1 do
		local s = hist[i]
		best = s.p
		if s.t <= t + 1e-6 then
			return s.p
		end
	end
	return best or Actors.pos(a)
end

function Actors.record()
	local now = Ctx.now()
	for _, a in list do
		local p = Actors.pos(a)
		if p then
			local hist = a.history
			table.insert(hist, { t = now, p = p })
			while #hist > 2 and hist[1].t < now - Config.HistoryTime do
				table.remove(hist, 1)
			end
		end
	end
end

function Actors.spawnInDen(a: Actor)
	local base = Ctx.denSpawn
	local jitter = Vector3.new(Ctx.rng:NextNumber(-4, 4), 0, Ctx.rng:NextNumber(-6, 6))
	local p = Vector3.new(base.Position.X, Ctx.floorY, base.Position.Z) + jitter
	Actors.setPos(a, p, base.LookVector)
	table.clear(a.history)
	Actors.protect(a, Config.Protection)
end

function Actors.toLobby(a: Actor)
	local c = Actors.character(a)
	if c then
		local r = Actors.root(a)
		if r then
			r.Anchored = false
		end
		pcall(function()
			c:PivotTo(Ctx.lobbySpawn + Vector3.new(Ctx.rng:NextNumber(-6, 6), 4, Ctx.rng:NextNumber(-6, 6)))
		end)
	end
end

local function publish(a: Actor)
	local h = a.h
	Kit.Handles.setAttr(h, "Size", a.size)
	Kit.Handles.setAttr(h, "Binned", a.binned)
	Kit.Handles.setAttr(h, "BinSlot", a.binSlot)
	Kit.Handles.setAttr(h, "BinEndsAt", a.binEndsAt)
	Kit.Handles.setAttr(h, "Out", a.out)
end
Actors.publish = publish

function Actors.enter(h: any, late: boolean): Actor
	local a = list[h.id]
	if a and a.h ~= h then
		a.h = h -- a rejoin keeps the round state
	end
	if not a then
		a = newActor(h)
		list[h.id] = a
		local bell = Ctx.S.Bells and Ctx.S.Bells.current() or 1
		local size = "Normal"
		for b = 2, bell do
			if Config.ShrinkBells[b] then
				size = Rules.shrink(size)
			end
		end
		a.size = size
	end
	assert(a, "actor")
	a.out = Kit.Lives.isOut(h)
	if a.out then
		publish(a)
		return a
	end
	if not a.binned then
		if Ctx.S.Sizes then
			Ctx.S.Sizes.apply(a, a.size)
		end
		Actors.spawnInDen(a)
	end
	if late then
		Ctx.emit(h, "toast", { id = "JoinedMid" })
	end
	publish(a)
	return a
end

function Actors.leave(h: any)
	local a = list[h.id]
	if a then
		a.holding = false
	end
end

function Actors.markOut(a: Actor)
	a.out = true
	a.binned = false
	a.holding = false
	publish(a)
	if Ctx.S.Sizes then
		Ctx.S.Sizes.apply(a, "Normal")
	end
	Actors.toLobby(a)
	Ctx.emit(a.h, "out", {})
end

function Actors.reset()
	for _, a in list do
		for _, k in { "Size", "Binned", "BinSlot", "BinEndsAt", "Out", "Ragdoll", "Pull", "PullSpeed", "PullEnds", "Nose", "ProtectedUntil" } do
			Kit.Handles.setAttr(a.h, k, nil)
		end
	end
	table.clear(list)
end

return Actors
