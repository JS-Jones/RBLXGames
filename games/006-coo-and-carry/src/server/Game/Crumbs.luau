--!strict
--[[
	Game/Crumbs: crumb trails on the low routes (gdd 3 low-sky course; decision 47: every trip has something to collect).
	The trails are shared data (Sky.crumbs(): one per town pair on its low waypoint line, Crumbs.PerTrail each), so the
	client draws them from the same code; what's taken is per player (each bird has its own trail). A crumb you fly
	through (swept, radius Crumbs.Radius) is yours: own GameEvent crumb { id, n (crumbs toward the next coin),
	back (when it reappears for you) }; every Crumbs.PerCoin crumbs pay +1 coin (Pay reason "crumbs", line "Crumbs").
	It comes back for you after Crumbs.Respawn s. Guard-flagged birds can't collect. Not saved.

	Crumbs.Start()  Crumbs.reset()  Crumbs.forget(h)  Crumbs.step(now, dt)
	Crumbs.sync(h): { taken: { [id]: backAt }, n }   (GameSync)    Crumbs.pos(id): Vector3?
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Pay = require(script.Parent.Pay)

local C = Config.Crumbs

type P = { taken: { [number]: number }, n: number, lastT: number? }

local Crumbs = {}

local players: { [number]: P } = {}
local acc = 0

local function st(h: any): P
	local p = players[h.id]
	if not p then
		p = { taken = {}, n = 0, lastT = nil }
		players[h.id] = p
	end
	return p :: P
end

function Crumbs.pos(id: number): Vector3?
	local t = Sky.crumbs()[id // 100]
	return t and t.pts[id % 100]
end

function Crumbs.sync(h: any): { [string]: any }
	local p = st(h)
	local now = Ctx.now()
	local taken = {}
	for id, back in p.taken do
		if back > now then
			taken[tostring(id)] = back
		end
	end
	return { taken = taken, n = p.n % C.PerCoin }
end

local function take(h: any, p: P, id: number, now: number)
	local back = now + C.Respawn
	p.taken[id] = back
	p.n += 1
	Ctx.emit(h, "crumb", { id = id, n = p.n % C.PerCoin, back = back })
	if p.n % C.PerCoin == 0 then
		Pay.credit(h, "crumbs", { { key = "Crumbs", amount = 1 } })
	end
end

local function sweep(h: any, p: P, now: number)
	local t0 = p.lastT or now
	p.lastT = now
	local here = Actors.pos(h)
	if not here or here.Y > Config.Sky.CloudLineY then
		return
	end
	local pts = Actors.since(h, t0 - 1e-6)
	if #pts == 0 then
		pts = { { t = now, pos = here } }
	end
	local pad = C.Radius + 60
	for ti, trail in Sky.crumbs() do
		local mn, mx = trail.min, trail.max
		if here.X < mn.X - pad or here.X > mx.X + pad or here.Z < mn.Z - pad or here.Z > mx.Z + pad then
			continue
		end
		if here.Y < mn.Y - pad or here.Y > mx.Y + pad then
			continue
		end
		for i, c in trail.pts do
			local id = ti * 100 + i
			if (p.taken[id] or 0) > now then
				continue
			end
			local hit = false
			if #pts == 1 then
				hit = (pts[1].pos - c).Magnitude <= C.Radius
			else
				for k = 2, #pts do
					if Rules.segDist(pts[k - 1].pos, pts[k].pos, c) <= C.Radius then
						hit = true
						break
					end
				end
			end
			if hit then
				take(h, p, id, now)
			end
		end
	end
end

function Crumbs.step(now: number, dt: number)
	acc += dt
	if acc < 1 / C.Hz then
		return
	end
	acc = 0
	for _, h in Ctx.handles() do
		if Kit.Store.isLoaded(h) and h.attrs.Ready ~= false and not Guard.suspect(h, now) then
			sweep(h, st(h), now)
		end
	end
end

function Crumbs.forget(h: any)
	players[h.id] = nil
end

function Crumbs.reset()
	table.clear(players)
	acc = 0
end

function Crumbs.Start()
	Ctx.S.Crumbs = Crumbs
end

return Crumbs
