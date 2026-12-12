--!strict
--[[
	Game/Fight: the fight loop around the kit round (GDD §5 HP, §6.4, §7, §9; contract v2 §8).
	HP and its scaling, who counts as fighting, the Corner / AFK bookkeeping, damage, the boss KO with the pool, the
	MVP and the Final Blow, and the end-of-fight results.

	Fight.start()                 at onRoundStart (after the fighters entered): HP = MaxHP of the counted set
	Fight.step(dt)                Corner depth, fought flags, holster, AFK, rescale, "ONE MORE HIT"
	Fight.damage(a, dmg, kind): number   applies damage (0 once HP is 0); the first hit to take HP to 0 = Final Blow
	Fight.koPending(): boolean    Fight.finishKO()   (called from Game.tick, never from a remote handler)
	Fight.finish(reason)          at onRoundEnd: "retain" on timeout, fightResult to everyone
	Fight.hp() / maxHP() / frac() / counted(): { Actor } / finalBlow(): Actor? / mvp(): Actor?
	Fight.busy(h): boolean        in the den mid-fight (offers stay away)
	Fight.setHP(frac)             tests
	workspace attributes: BossHP, BossMaxHP, Fighting, FinalBlow, MvpId
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Fight = {}

local hp = 0
local maxHP = 0
local fb: any = nil
local koFlag = false
local koDone = false
local mvpId = 0
local sig = ""
local hpWriteAcc = 0
local oneMore = false
local downAll = false

local function owned(a: any): number
	local d = Kit.Store.get(a.h)
	local g = d and (d :: any).game
	return if g and type(g.gunsOwned) == "number" then g.gunsOwned else 1
end
Fight.owned = owned

function Fight.counted(): { any }
	local now = Ctx.now()
	local out = {}
	for _, a in Ctx.S.Actors.fighters() do
		local early = Ctx.elapsed < Config.HP.CountGrace or now - a.joinedAt < Config.HP.CountGrace
		if not a.afk and (a.fought or early) then
			table.insert(out, a)
		end
	end
	return out
end

local function computeMax(set: { any }): number
	local d = {}
	for _, a in set do
		table.insert(d, Rules.dps(owned(a)))
	end
	return Rules.maxHP(d)
end

local function publishHP(force: boolean?)
	Ctx.attr(workspace, "BossMaxHP", math.floor(maxHP + 0.5))
	if force or hpWriteAcc >= 0.1 then
		hpWriteAcc = 0
		Ctx.attr(workspace, "BossHP", math.max(0, math.ceil(hp)))
	end
end

local function signature(set: { any }): string
	local ids = {}
	for _, a in set do
		table.insert(ids, tostring(a.h.id) .. ":" .. owned(a))
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

function Fight.start()
	fb = nil
	koFlag = false
	koDone = false
	oneMore = false
	downAll = false
	hpWriteAcc = 0
	local set = Fight.counted()
	if #set == 0 then
		set = Ctx.S.Actors.fighters()
	end
	sig = signature(set)
	maxHP = computeMax(set)
	hp = maxHP
	Ctx.attr(workspace, "FinalBlow", "")
	Ctx.attr(workspace, "Fighting", #set)
	publishHP(true)
end

function Fight.hp(): number
	return hp
end
function Fight.maxHP(): number
	return maxHP
end
function Fight.frac(): number
	return if maxHP > 0 then hp / maxHP else 0
end
function Fight.finalBlow(): any
	return fb
end
function Fight.koPending(): boolean
	return koFlag and not koDone
end
function Fight.isOver(): boolean
	return koFlag
end

function Fight.setHP(frac: number)
	hp = math.max(1, maxHP * frac)
	publishHP(true)
end

local function rescale()
	if koFlag then
		return
	end
	local set = Fight.counted()
	local s = signature(set)
	Ctx.attr(workspace, "Fighting", #set)
	if s == sig or #set == 0 then
		return
	end
	sig = s
	local newMax = computeMax(set)
	if Fight.frac() < Config.HP.FreezeBelow then
		return -- the Final Blow race is never moved
	end
	hp = Rules.rescale(hp, maxHP, newMax)
	maxHP = newMax
	publishHP(true)
end
Fight.rescale = rescale

local function afkStep(a: any, now: number, p: Vector3?)
	if p and (a.lastPos == nil or (Rules.flat(p - a.lastPos)).Magnitude > Config.Afk.moveEps) then
		a.lastPos = p
		a.lastActive = math.max(a.lastActive, now)
	end
	local idle = now - a.lastActive
	local wasAfk = a.afk
	a.afk = idle >= Config.Afk.notFighting
	if a.afk ~= wasAfk then
		Kit.Handles.setAttr(a.h, "Afk", a.afk)
	end
	if idle >= Config.Afk.toCorner and p and Ctx.inCorner(p) <= 0 and a.koUntil == 0 then
		Ctx.S.Actors.toCorner(a)
		a.lastActive = now - Config.Afk.notFighting -- stays AFK until they act
		Ctx.emit(a.h, "afk", {})
	end
end

function Fight.step(dt: number)
	local now = Ctx.now()
	hpWriteAcc += dt
	local anyUp, anyFighting = false, false
	for _, a in Ctx.S.Actors.fighters() do
		local p = Ctx.S.Actors.pos(a)
		local depth = if p then Ctx.inCorner(p) else 1
		Kit.Handles.setAttr(a.h, "InCorner", depth > 0)
		if depth <= 0 and Ctx.S.Actors.isUp(a) then
			a.fought = true
		end
		if Ctx.S.Guns then
			Ctx.S.Guns.updateHolster(a, depth)
		end
		if a.firing and depth <= 0 then
			a.uptime += dt
		end
		afkStep(a, now, p)
		if a.fought and not a.afk then
			anyFighting = true
			if Ctx.S.Actors.isUp(a) then
				anyUp = true
			end
		end
	end
	if anyFighting and not anyUp then
		if not downAll then
			downAll = true
			Ctx.emitAll("everyoneDown", {})
			Kit.Announce.all("EveryoneDown", {}, { cooldown = 10 })
		end
	else
		downAll = false
	end
	rescale()
	if not oneMore and not koFlag and Fight.frac() <= Config.HP.OneMoreHit then
		oneMore = true
		Ctx.emitAll("oneMoreHit", {})
	end
	publishHP()
end

function Fight.damage(a: any, dmg: number, _kind: string?): number
	if koFlag or dmg <= 0 then
		return 0
	end
	local applied = math.min(dmg, hp)
	hp -= dmg
	if hp <= 0 then
		hp = 0
		koFlag = true
		fb = a
	end
	a.dmgFight += applied
	table.insert(a.loud, { t = Ctx.now(), d = applied })
	a.lastActive = Ctx.now()
	publishHP(koFlag)
	return applied
end

function Fight.mvp(): any
	local best: any = nil
	for _, a in Ctx.S.Actors.fighters() do
		if a.dmgFight > 0 and (best == nil or a.dmgFight > best.dmgFight) then
			best = a
		end
	end
	return best
end

-- the KO payout: 25 % of MaxHP split by damage share of present fighters; MVP +25 %, Final Blow +50 % of their share
function Fight.payout(): { [number]: { share: number, mvp: number, fb: number, total: number } }
	local out = {}
	local total = 0
	local list = Ctx.S.Actors.fighters()
	for _, a in list do
		total += a.dmgFight
	end
	if total <= 0 then
		return out
	end
	local pool = Config.Cash.PoolFrac * maxHP
	local mvp = Fight.mvp()
	for _, a in list do
		if a.dmgFight > 0 then
			local share = pool * a.dmgFight / total
			local m = if a == mvp then share * Config.Cash.MvpBonus else 0
			local f = if a == fb then share * Config.Cash.FinalBlowBonus else 0
			out[a.h.id] = { share = share, mvp = m, fb = f, total = share + m + f }
		end
	end
	return out
end

function Fight.finishKO()
	if koDone then
		return
	end
	koDone = true
	Ctx.S.Cash.flush() -- live cash first, then the pool (advisor #2 nice-to-have)
	local pay = Fight.payout()
	local mvp = Fight.mvp()
	for _, a in Ctx.S.Actors.fighters() do
		local p = pay[a.h.id]
		if p then
			local got = Ctx.S.Cash.credit(a, p.total * Ctx.S.Cash.boost(a), "KO")
			p.total = got
			if a.dmgFight >= Config.Cash.KoMinShare * maxHP then
				Ctx.S.Cash.stat(a.h, "kos", 1)
			end
		end
		Kit.Handles.setAttr(a.h, "Mvp", a == mvp)
	end
	if mvp then
		Ctx.S.Cash.stat(mvp.h, "mvps", 1)
	end
	if fb then
		Ctx.S.Cash.stat(fb.h, "finalBlows", 1)
		Ctx.attr(workspace, "FinalBlow", fb.h.name)
		Kit.Announce.all("FinalBlow", { name = fb.h.name }, { cooldown = 1 })
	end
	mvpId = if mvp then mvp.h.id else 0
	Ctx.attr(workspace, "MvpId", mvpId)
	local shares = {}
	for id, p in pay do
		shares[tostring(id)] = p.total
	end
	Ctx.emitAll("ko", { fb = if fb then fb.h.name else "", fbId = if fb then fb.h.id else 0, mvp = if mvp then mvp.h.name else "", mvpId = mvpId, shares = shares })
	Kit.Announce.all("KO", {}, { cooldown = 1 })
	if Ctx.S.Boss then
		Ctx.S.Boss.knockOut()
	end
	Kit.Rounds.endNow("ko")
end

function Fight.finish(reason: string)
	if reason ~= "ko" then
		Ctx.S.Cash.flush()
		Ctx.emitAll("retain", { reason = reason })
		if Ctx.S.Boss then
			Ctx.S.Boss.flex()
		end
	end
	local mvp = Fight.mvp()
	for _, a in Ctx.S.Actors.fighters() do
		Ctx.emit(a.h, "fightResult", {
			reason = reason,
			earned = a.earned,
			dmg = math.floor(a.dmgFight),
			mvp = a == mvp and reason == "ko",
			fb = a == fb,
			kod = a.kod,
			seconds = Ctx.elapsed,
		})
		pcall(Kit.count, a.h, "fights", 1)
	end
end

function Fight.busy(h: any): boolean
	if not Kit.Rounds.isPlaying() then
		return false
	end
	local a = Ctx.S.Actors.get(h)
	if not a or not a.inFight or a.koUntil > 0 then
		return false
	end
	local p = Ctx.S.Actors.pos(a)
	return p ~= nil and Ctx.inCorner(p) <= 0
end

function Fight.reset()
	hp, maxHP, fb, koFlag, koDone, sig = 0, 0, nil, false, false, ""
end

return Fight
