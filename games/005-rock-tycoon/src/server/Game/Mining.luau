--!strict
--[[
	Game/Mining: finite veins, server-paced swings, the backpack (owner: gameplay-engineer; contract §2.5).
	Mining.start(P, veinId): (ok, reason?)   reasons: bad, closed, empty, tier (NeedPickaxe), nopick, far, full, paused
	Mining.stop(P)                           Mining.refresh(P)  (the held Mine remote resends every 0.5 s)
	Mining.left(veinId): number              rocks left (saved per vein; absent = full; never regrows)
	Mining.spec(veinId): ({ tier, rocks }?, area?, entry?)
	Mining.step(dt)                          one swing every derive.swing s while every check holds; a rock every
	                                         Formula.hits swings -> the pack (rich during Rich Rocks, M2)
	Mining.areaLeft(area): number            Mining.onJoin(P) (every vein's model to its saved count)
	Player attributes: Mining (vein id or ""), MineHits, MineNeed. Vein models: World.setVein(id, left).
	M2: Rock Magnet (Abilities) adds reach and hits per swing; a rock is "rich" (x2) during Rich Rocks or while the
	Rich Rocks Boost (g.richLeft s) runs.
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Mining = {}

function Mining.spec(id: string): (any, string?, any)
	local e, area = Anchors.vein(id)
	if not (e and area) then
		return nil, nil, nil
	end
	local idx = tonumber(string.match(id, "_(%d+)$")) or 0
	local a = Config.Areas[area]
	return a and a.veins[idx], area, e
end

function Mining.left(id: string): number
	local spec = Mining.spec(id)
	if not spec then
		return 0
	end
	local P = Ctx.owner
	local g = P and Ctx.data(P.h)
	local v = g and g.veins[id]
	return if type(v) == "number" then v else spec.rocks
end

function Mining.areaLeft(area: string): number
	local n = 0
	for _, e in (Anchors.Veins[area] or {}) do
		n += Mining.left(e.id)
	end
	return n
end

local function radius(e: any): number
	return if e.big then Config.Mine.BigRadius else Config.Mine.SmallRadius
end

local function check(P: any, id: string): (boolean, string?)
	local spec, area, e = Mining.spec(id)
	if not spec then
		return false, "bad"
	end
	if not P.d.areas[area] then
		return false, "closed"
	end
	if Mining.left(id) <= 0 then
		return false, "empty"
	end
	if P.d.pickaxe <= 0 then
		return false, "nopick"
	end
	if not Formula.canMine(spec.tier, P.d.pickaxe) then
		return false, "tier"
	end
	local p = Ctx.pos(P)
	if not p then
		return false, "far"
	end
	local flat = Vector3.new(p.X - e.pos.X, 0, p.Z - e.pos.Z).Magnitude
	local reach = Config.Mine.Reach + (if Ctx.sys.Abilities.magnet(P) then Config.Abilities.Magnet.Reach else 0)
	if flat > reach + radius(e) or math.abs(p.Y - e.pos.Y) > 12 then
		return false, "far"
	end
	local g = Ctx.data(P.h)
	if not g or #g.pack >= P.d.pack then
		return false, "full"
	end
	if Ctx.sys.Players.paused(P) then
		return false, "paused"
	end
	return true, nil
end

local TOAST = {
	tier = "Mining.NeedPickaxe",
	nopick = "Mining.NoPickaxe",
	far = "Mining.TooFar",
	full = "Mining.PackFull",
	empty = "Mining.MinedOut",
}

local function publish(P: any)
	local m = P.mining
	Ctx.attr(P, "Mining", if m then m.id else "")
	Ctx.attr(P, "MineHits", if m then m.hits else 0)
	Ctx.attr(P, "MineNeed", if m then m.need else 0)
end

function Mining.start(P: any, id: string): (boolean, string?)
	if id == "" then
		Mining.stop(P)
		return true, nil
	end
	local ok, why = check(P, id)
	if not ok then
		local key = TOAST[why :: string]
		if key and (not P.mineToastAt or Ctx.now() - P.mineToastAt > 1.5) then
			P.mineToastAt = Ctx.now()
			local spec = Mining.spec(id)
			local params = nil
			if why == "tier" and spec then
				local pick = Config.Pickaxes[Config.Rocks[spec.tier].n]
				params = { pick and pick.name .. " Pickaxe" or "" }
			end
			Ctx.toast(P.h, key, params)
		end
		if P.mining and P.mining.id == id then
			Mining.stop(P)
		end
		return false, why
	end
	local now = Ctx.now()
	local m = P.mining
	if m and m.id == id then
		m.seen = now
		return true, nil
	end
	local spec = Mining.spec(id)
	P.mining = { id = id, hits = 0, need = Formula.hits(spec.tier, P.d.pickaxe), next = now + P.d.swing, seen = now }
	publish(P)
	return true, nil
end

function Mining.stop(P: any)
	if P.mining then
		P.mining = nil
		publish(P)
	end
end

local function rockOut(P: any, m: any)
	local g = Ctx.data(P.h)
	local spec, area = Mining.spec(m.id)
	if not (g and spec) then
		return
	end
	local left = Mining.left(m.id) - 1
	g.veins[m.id] = left
	local rich = (workspace:GetAttribute("KitEventKind") == "RichRocks" and workspace:GetAttribute("KitEventActive") == true)
		or (g.richLeft or 0) > 0 -- the Rich Rocks Boost product (seconds of play)
	table.insert(g.pack, if rich then spec.tier .. "*" else spec.tier)
	g.stats.rocks += 1
	if spec.tier == "iron" then
		g.stats.iron = (g.stats.iron or 0) + 1
	end
	Ctx.Kit.count(P.h, "rocks", 1)
	Ctx.world("setVein", m.id, left)
	Ctx.event(P.h, "RockMined", { vein = m.id, tier = spec.tier, left = left, pack = #g.pack, area = area })
	if Mining.areaLeft(area :: string) == 0 then
		Ctx.toast(P.h, "Mining.AreaEmpty", { Ctx.Content.Areas[area :: string].Name })
	end
	Ctx.sys.Players.publish(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
end

function Mining.step(_dt: number)
	local P = Ctx.owner
	local m = P and P.mining
	if not (P and m) then
		return
	end
	local now = Ctx.now()
	if now - m.seen > Config.Mine.Hold then
		Mining.stop(P)
		return
	end
	local guard = 0
	while P.mining == m and now >= m.next and guard < 8 do
		guard += 1
		local ok = check(P, m.id)
		if not ok then
			Mining.start(P, m.id) -- toasts the reason and stops
			if P.mining == m then
				Mining.stop(P)
			end
			return
		end
		m.next += P.d.swing
		m.hits += if Ctx.sys.Abilities.magnet(P) then Config.Abilities.Magnet.HitMult else 1
		if m.hits >= m.need then
			m.hits = 0
			rockOut(P, m)
		end
		publish(P)
	end
end

function Mining.onJoin(P: any)
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	for _, list in Anchors.Veins do
		for _, e in list do
			local spec = Mining.spec(e.id)
			if spec then
				Ctx.world("setVein", e.id, Mining.left(e.id))
			end
		end
	end
end

return Mining
