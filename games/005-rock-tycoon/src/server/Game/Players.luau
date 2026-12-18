--!strict
--[[
	Game/Players: the runtime record P, characters, the solo gate, saves and the leave path (owner: gameplay-engineer;
	contract §2.2, §2.10, §6, §8).

	P = { h, ready, d (Derived), carry (runs), vpos (fakes), mining, drop, padIn, padArmed, pause (teleport pause until),
	      lastPos, saveDirty, saveAt, saves (count), stateDirty, pushAt, netAt, walk }
	Players.onJoin(h)            load guard (unknown ids dropped, veins clamped, stale-read retry for real players),
	                             derive, world + board rebuild (no animations), attributes, State
	Players.onLeave(h)           SYNCHRONOUS, no yields: credit pours in flight, carry + belt balls -> platform, the
	                             in-smelt rock -> the tank front, then the Kit leave save
	Players.onCharacter(h, char) WalkSpeed; death returns the carry to the platform
	Players.rederive(P)          recompute P.d after a pad (WalkSpeed, PackCap, Pickaxe, PlatformCap, TankCap)
	Players.publish(P)           every player attribute the client reads
	Players.respawn(P, reason)   to the spawn; the carry goes back to the platform (fall off the plot, death)
	Players.step(dt)             10 Hz position sample: teleport check, fall-off; coalesced save flush
	Players.markMoved(P)         tests: a scripted move (exempt from the teleport check)
]]

local DataStoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Players = {}

local sampleT = 0
local PASSES = { "BigBackpack", "FastFurnace", "GoldenPickaxe", "AutoCarry" }
local SEQ_MAP = "RT_SaveSeq_v1"

local function seqMap(): any
	local ok, m = pcall(function()
		return MemoryStoreService:GetSortedMap(SEQ_MAP)
	end)
	return if ok then m else nil
end

-- load guard: drop unknown ids, clamp vein counts (veins never regrow; a bad blob can't mint rocks)
function Players.sanitize(g: { [string]: any })
	local pads = {}
	for id, v in (if type(g.pads) == "table" then g.pads else {}) do
		if v == true and Config.PadById[id] then
			pads[id] = true
		end
	end
	g.pads = pads
	local veins = {}
	for id, left in (if type(g.veins) == "table" then g.veins else {}) do
		local e, area = Anchors.vein(id)
		local spec = e and area and Config.Areas[area]
		if spec then
			local idx = tonumber(string.match(id, "_(%d+)$")) or 0
			local v = spec.veins[idx]
			if v and type(left) == "number" and left == left then
				veins[id] = math.clamp(math.floor(left), 0, v.rocks)
			end
		end
	end
	g.veins = veins
	local function tiers(list: any): { string }
		local out = {}
		for _, t in (if type(list) == "table" then list else {}) do
			if type(t) == "string" and Config.Rocks[string.gsub(t, "%*$", "")] then
				table.insert(out, t)
			end
		end
		return out
	end
	g.pack = tiers(g.pack)
	g.tank = tiers(g.tank)
	local runs = {}
	for _, r in (if type(g.platform) == "table" then g.platform else {}) do
		if type(r) == "table" and type(r.k) == "string" and type(r.v) == "number" and type(r.n) == "number"
			and r.v == r.v and r.v >= 0 and r.v < 1e300 and r.n >= 1 then
			Formula.addRun(runs, r.k, r.v, math.floor(r.n))
		end
	end
	g.platform = runs
	if type(g.tutorial) ~= "table" then
		g.tutorial = { intro = false, done = false }
	end
end

-- a fast rejoin can read a blob older than the last session's write: compare with the seq written at leave
local function guardStale(h: any, d: { [string]: any })
	if h.fake then
		return
	end
	local m = seqMap()
	if not m then
		return
	end
	local ok, want = pcall(function()
		return m:GetAsync(tostring(h.id))
	end)
	if not ok or type(want) ~= "number" or want <= (d.game.saveSeq or 0) then
		return
	end
	local store = DataStoreService:GetDataStore("RockTycoon_v1")
	for _ = 1, 3 do
		task.wait(2)
		local ok2, fresh = pcall(function()
			return store:GetAsync(tostring(h.id))
		end)
		if ok2 and type(fresh) == "table" and type(fresh.game) == "table" and (fresh.game.saveSeq or 0) >= want then
			for k in d do
				d[k] = nil
			end
			for k, v in fresh do
				d[k] = v
			end
			Kit.Store.fill(d)
			return
		end
	end
end

function Players.rederive(P: any)
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	local passes = {}
	for _, key in PASSES do
		passes[key] = P.h.attrs["KitPass_" .. key] == true
	end
	P.d = Formula.derive(g.pads, passes)
	Players.applyWalk(P)
	Players.publish(P)
	Ctx.dirty(P)
end

function Players.applyWalk(P: any)
	local pl = P.h.player
	local char = pl and pl.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = Ctx.sys.Abilities.walk(P)
	end
end

function Players.publish(P: any)
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	local d = P.d
	Ctx.attr(P, "Pack", #g.pack)
	Ctx.attr(P, "PackCap", d.pack)
	Ctx.attr(P, "Pickaxe", d.pickaxe)
	local n = Formula.runsCount(P.carry)
	local extra = P.drop and P.drop.left or 0
	Ctx.attr(P, "Carry", n + extra)
	Ctx.attr(P, "CarryValue", Formula.runsValue(P.carry) + (P.drop and P.drop.leftValue or 0))
	local best = 1
	for _, r in P.carry do
		best = math.max(best, Formula.kindIndex(r.k))
	end
	Ctx.attr(P, "CarryKind", Config.BallKinds[best])
	Ctx.ws("PlatformCount", Formula.runsCount(g.platform))
	Ctx.ws("PlatformValue", Formula.runsValue(g.platform))
	Ctx.ws("PlatformCap", d.platform)
	Ctx.ws("TankCount", #g.tank)
	Ctx.ws("TankCap", d.tank)
	Ctx.ws("AutoBelt", d.autobelt == true)
	Ctx.ws("AutoDrop", d.autobelt == true and g.autoDrop == true)
	Ctx.attr(P, "RichLeft", math.ceil(g.richLeft or 0))
end

function Players.markMoved(P: any)
	P.lastPos = Ctx.pos(P)
	P.moved = true
end

function Players.returnCarry(P: any)
	local g = Ctx.data(P.h)
	if not g then
		return
	end
	for _, r in P.carry do
		Formula.addRun(g.platform, r.k, r.v, r.n)
	end
	table.clear(P.carry)
	Ctx.sys.Balls.returnUnreleased(P)
	Players.publish(P)
	Ctx.dirty(P)
	Ctx.saveSoon(P)
end

function Players.respawn(P: any, reason: string)
	Players.returnCarry(P)
	Ctx.sys.Mining.stop(P)
	if P.h.fake then
		P.vpos = Anchors.Spawn.Position + Vector3.new(0, 3, 0)
	else
		local pl = P.h.player
		local char = pl and pl.Character
		if char then
			pcall(function()
				char:PivotTo(Anchors.Spawn + Vector3.new(0, 3, 0))
			end)
		end
	end
	Players.markMoved(P)
	P.respawns += 1
	Ctx.event(P.h, "Respawned", { reason = reason })
end

function Players.onJoin(h: any)
	if Ctx.owner and Ctx.owner.h ~= h then
		-- solo servers: a second player can't share the plot
		if not h.fake and h.player then
			pcall(function()
				h.player:Kick(Ctx.Content.Solo and Ctx.Content.Solo.Taken or "This mountain is taken. Rejoin for your own!")
			end)
		end
		return
	end
	local store = Kit.Store.get(h)
	if not store then
		return
	end
	guardStale(h, store)
	local g = store.game
	Players.sanitize(g)
	local P = {
		h = h,
		ready = false,
		d = nil :: any,
		carry = {},
		vpos = if h.fake then Anchors.Spawn.Position + Vector3.new(0, 3, 0) else nil,
		mining = nil,
		drop = nil,
		padIn = {},
		padArmed = {},
		padFail = {},
		pause = 0,
		lastPos = nil,
		moved = false,
		saveDirty = false,
		saveAt = -math.huge,
		saves = 0,
		stateDirty = true,
		pushAt = 0,
		netAt = -math.huge,
		buys = {},
		respawns = 0,
	}
	Ctx.players[h] = P
	Ctx.owner = P
	P.d = Formula.derive(g.pads)
	Players.rederive(P)
	Ctx.sys.Factory.onJoin(P)
	Ctx.sys.Belt.onJoin(P)
	Ctx.sys.Board.apply(P, false)
	Ctx.sys.Mining.onJoin(P)
	Ctx.sys.Pads.onJoin(P)
	Ctx.sys.Stats.onJoin(P)
	P.ready = true
	Ctx.dirty(P)
end

-- SYNCHRONOUS: runs inside Kit's Store.onLeaving, before the final save. Never yields.
function Players.onLeave(h: any)
	local P = Ctx.players[h]
	if not P then
		return
	end
	local g = Ctx.data(h)
	local function step(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			Ctx.err("leave " .. name .. ": " .. tostring(err))
		end
	end
	step("Balls", function()
		Ctx.sys.Balls.onLeave(P)
	end)
	step("Belt", function()
		Ctx.sys.Belt.onLeave(P)
	end)
	step("Factory", function()
		Ctx.sys.Factory.onLeave(P)
	end)
	step("Carry", function()
		if g then
			for _, r in P.carry do
				Formula.addRun(g.platform, r.k, r.v, r.n)
			end
			table.clear(P.carry)
		end
	end)
	if g then
		g.saveSeq = (g.saveSeq or 0) + 1
		g.savedAt = os.time()
		if not h.fake then
			local seq = g.saveSeq
			local id = h.id
			task.spawn(function()
				local m = seqMap()
				if m then
					pcall(function()
						m:SetAsync(tostring(id), seq, 86400)
					end)
				end
			end)
		end
	end
	Ctx.players[h] = nil
	if Ctx.owner == P then
		Ctx.owner = nil
	end
end

function Players.onCharacter(h: any, char: Model)
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		local P = Ctx.players[h]
		if not P or not hum or not hum:IsA("Humanoid") then
			return
		end
		hum.WalkSpeed = Ctx.sys.Abilities.walk(P)
		P.lastPos = nil
		hum.Died:Connect(function()
			local cur = Ctx.players[h]
			if cur then
				Players.returnCarry(cur)
				Ctx.sys.Mining.stop(cur)
			end
		end)
	end)
end

local function flushSave(P: any, now: number)
	if P.saveDirty and now - P.saveAt >= Config.Save.Every then
		P.saveDirty = false
		P.saveAt = now
		P.saves += 1
		local g = Ctx.data(P.h)
		if g then
			g.saveSeq = (g.saveSeq or 0) + 1
			g.savedAt = os.time()
		end
		Kit.Store.save(P.h) -- async for real players: Step never yields
	end
end

function Players.step(dt: number)
	local now = Ctx.now()
	sampleT += dt
	local sample = sampleT >= 0.1
	local span = sampleT
	if sample then
		sampleT = 0
	end
	for _, P in Ctx.players do
		if not P.ready then
			continue
		end
		flushSave(P, now)
		local g = Ctx.data(P.h)
		if g and (g.richLeft or 0) > 0 then
			-- the Rich Rocks Boost counts down only while you play
			g.richLeft = math.max(0, g.richLeft - dt)
			if g.richLeft == 0 or math.ceil(g.richLeft) ~= P.h.attrs.RichLeft then
				Ctx.attr(P, "RichLeft", math.ceil(g.richLeft))
			end
		end
		if not sample then
			continue
		end
		-- a pass granted mid-session (or the join check finishing) re-derives the pass effects
		local sig = ""
		for _, key in PASSES do
			sig ..= if P.h.attrs["KitPass_" .. key] == true then "1" else "0"
		end
		if sig ~= P.passSig then
			P.passSig = sig
			Players.rederive(P)
		end
		local p = Ctx.pos(P)
		if p then
			if p.Y < Config.World.FallY then
				Players.respawn(P, "fall")
				continue
			end
			local last = P.lastPos
			if last and not P.moved then
				local flat = Vector3.new(p.X - last.X, 0, p.Z - last.Z).Magnitude
				if flat > 2 * P.d.walk * span + Config.Teleport.Slack then
					P.pause = now + Config.Teleport.Pause
				end
			end
			P.moved = false
			P.lastPos = p
		end
	end
end

function Players.paused(P: any): boolean
	return Ctx.now() < (P.pause or 0)
end

function Players.reset()
	sampleT = 0
end

return Players
