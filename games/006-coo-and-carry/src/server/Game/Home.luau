--!strict
--[[
	Game/Home: Roost Row plots, the roost tier models and HOME (gdd 13, 16; contract 5.1, advice 10).
	Plots: 12 (Layout.Roost.plots). On join a player gets their saved plot if it's free, else the first free one;
	a 13th player gets plot 0 (no roost model; HOME and respawns land at the Post Office, Layout.Spawn). Public attr
	Plot (0..12); data.game.plot saved. The plot model World.Roost.Plot<i> gets the tier model
	Models.Roost.tier(n) (world-builder) as its child "RoostTier", rebuilt when the Roost tier changes; it's removed
	when the owner leaves. If Models.Roost isn't there yet, the plot stays as the world built it (tile + name post).
	HOME (remote "Home"): only with an empty satchel and an empty tube, not in the intro, not homing, after the
	cooldown. Sets HomingUntil = now + Home.Channel and HomeNextAt = now + Home.Cooldown, own GameEvent homing
	{ untilT }; a real player's stream is requested around the perch. Cancelled (HomingUntil = 0) when a hawk or a
	snatch touches the bird (Home.cancel) or the bird picks up cargo or a letter. At the end the bird teleports to its
	plot's perch (own GameEvent snap { pos }, a Guard teleport grace).

	Home.Start()  Home.reset()  Home.step(now)  Home.onJoin(h)  Home.onLeave(h)  Home.refresh(h)
	Home.request(h): (boolean, reason?)   reasons "intro", "load", "tube", "cooldown", "homing"
	Home.unstuck(h): (boolean, reason?)   Roblox's Reset button (core gate): teleports to the nearest plaza pad
	    (stall / chute / board), cargo and letters kept, Home.UnstuckCooldown s (attr UnstuckNextAt); refused in the
	    intro ("intro"), under a hawk dive ("hawk") or a snatch glint ("glint"), on cooldown ("cooldown"). Own
	    GameEvent unstuck { ok, reason?, pos? } plus snap { pos }.
	Home.cancel(h)   Home.plot(h): number   Home.perch(h): Vector3   Home.spawnCF(h): CFrame   Home.owners(): { [i]: id }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Birds = require(script.Parent.Birds)

local HC = Config.Home

local Home = {}

local owners: { [number]: number } = {} -- plot -> handle id
local plotOf: { [number]: number } = {} -- handle id -> plot (0 = none)
local builtTier: { [number]: number } = {} -- plot -> tier model built
local homing: { [number]: { untilT: number, h: any } } = {}

local function plots(): { any }
	local L = Sky.layout()
	return (L and L.Roost and L.Roost.plots) or {}
end

local function spawnPos(): Vector3
	local L = Sky.layout()
	if L and typeof(L.Spawn) == "CFrame" then
		return L.Spawn.Position
	end
	return Sky.spawn().Position
end

local function gameData(h: any): any
	local d = Kit.Store.get(h)
	return d and d.game
end

function Home.plot(h: any): number
	return plotOf[h.id] or 0
end

function Home.owners(): { [number]: number }
	return table.clone(owners)
end

function Home.perch(h: any): Vector3
	local p = plots()[Home.plot(h)]
	if p and typeof(p.perch) == "Vector3" then
		return p.perch
	end
	return spawnPos()
end

-- where a character (re)spawns once the intro is done: above the plot's perch, facing the lane
function Home.spawnCF(h: any): CFrame
	local p = plots()[Home.plot(h)]
	if p and typeof(p.perch) == "Vector3" and typeof(p.cframe) == "CFrame" then
		return CFrame.lookAt(p.perch, p.perch + p.cframe.LookVector * Vector3.new(1, 0, 1))
	end
	local L = Sky.layout()
	if L and typeof(L.Spawn) == "CFrame" then
		return L.Spawn
	end
	return Sky.spawn()
end

local modelsMod: any = false
local function roostBuilder(): ((number) -> Instance?)?
	if modelsMod == false then
		local ok, m = pcall(function()
			return require(ReplicatedStorage.Shared.Models) :: any
		end)
		modelsMod = if ok then m else nil
	end
	local R = modelsMod and modelsMod.Roost
	if R and type(R.tier) == "function" then
		return R.tier
	end
	return nil
end

local function plotModel(i: number): Instance?
	local world = Ctx.world
	local r = world and world:FindFirstChild("Roost")
	return r and r:FindFirstChild("Plot" .. i)
end

local function clearModel(i: number)
	builtTier[i] = nil
	local m = plotModel(i)
	local old = m and m:FindFirstChild("RoostTier")
	if old then
		old:Destroy()
	end
end

local function buildModel(i: number, tier: number)
	if builtTier[i] == tier then
		return
	end
	local m = plotModel(i)
	local build = roostBuilder()
	local p = plots()[i]
	if not m or not build or not p then
		return
	end
	local ok, model = pcall(build, tier)
	if not ok or typeof(model) ~= "Instance" then
		if not ok then
			warn("[Home] Models.Roost.tier(" .. tier .. "): " .. tostring(model))
		end
		return
	end
	clearModel(i)
	local inst = model :: Instance
	inst.Name = "RoostTier"
	if inst:IsA("Model") then
		pcall(function()
			(inst :: Model):PivotTo(p.cframe)
		end)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	inst.Parent = m
	builtTier[i] = tier
end

function Home.refresh(h: any)
	local i = Home.plot(h)
	if i > 0 then
		buildModel(i, Birds.tier(h, "roost"))
	end
end

function Home.onJoin(h: any)
	if plotOf[h.id] ~= nil then
		Home.refresh(h)
		return
	end
	local n = #plots()
	local g = gameData(h)
	local want = g and tonumber(g.plot) or 0
	local pick = 0
	if want >= 1 and want <= n and owners[want] == nil then
		pick = want
	else
		for i = 1, n do
			if owners[i] == nil then
				pick = i
				break
			end
		end
	end
	plotOf[h.id] = pick
	if pick > 0 then
		owners[pick] = h.id
		Kit.Store.update(h, function(d: any)
			d.game.plot = pick
		end)
	end
	Ctx.attr(h, "Plot", pick)
	Ctx.attr(h, "HomingUntil", 0)
	Ctx.attr(h, "HomeNextAt", 0)
	Home.refresh(h)
end

function Home.onLeave(h: any)
	local i = plotOf[h.id]
	plotOf[h.id] = nil
	homing[h.id] = nil
	if i and i > 0 and owners[i] == h.id then
		owners[i] = nil
		clearModel(i)
	end
end

local function tubeEmpty(h: any): boolean
	local mail = Ctx.S.Mail
	if not mail then
		return true
	end
	for _, l in mail.tube(h) do
		if l then
			return false
		end
	end
	return true
end

function Home.request(h: any): (boolean, string?)
	local now = Ctx.now()
	local intro = Ctx.S.Intro
	if intro and intro.running(h) then
		return false, "intro"
	end
	if homing[h.id] then
		return false, "homing"
	end
	if Cargo.weight(Birds.cargo(h)) > 0 then
		return false, "load"
	end
	if not tubeEmpty(h) then
		return false, "tube"
	end
	if now < (tonumber(h.attrs.HomeNextAt) or 0) then
		return false, "cooldown"
	end
	local untilT = now + HC.Channel
	homing[h.id] = { untilT = untilT, h = h }
	Ctx.attr(h, "HomingUntil", untilT)
	Ctx.attr(h, "HomeNextAt", now + HC.Cooldown)
	Ctx.emit(h, "homing", { untilT = untilT })
	local player = h.player
	if player then
		local pos = Home.perch(h)
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(pos, 5)
			end)
		end)
	end
	return true, nil
end

function Home.unstuck(h: any): (boolean, string?)
	local now = Ctx.now()
	local key = "p" .. tostring(h.id)
	local function no(reason: string): (boolean, string?)
		Ctx.emit(h, "unstuck", { ok = false, reason = reason, nextAt = tonumber(h.attrs.UnstuckNextAt) or 0 })
		return false, reason
	end
	local intro = Ctx.S.Intro
	if intro and intro.running(h) then
		return no("intro")
	end
	if now < (tonumber(h.attrs.UnstuckNextAt) or 0) then
		return no("cooldown")
	end
	local hawks = Ctx.S.Hawks
	if hawks and hawks.impactIn(key, now) < math.huge then
		return no("hawk")
	end
	local snatch = Ctx.S.Snatch
	if snatch and snatch.targeted(key, now) then
		return no("glint")
	end
	local here = Actors.pos(h) or Vector3.zero
	local best: Vector3? = nil
	for _, p in Sky.pads() do
		if not best or (p - here).Magnitude < (best - here).Magnitude then
			best = p
		end
	end
	local pos = (best or Home.spawnCF(h).Position) + Vector3.new(0, Config.Birds.SpawnUp, 0)
	Home.cancel(h)
	Actors.setPos(h, pos, Vector3.zero)
	Ctx.emit(h, "snap", { pos = pos })
	Guard.teleported(h, pos)
	Ctx.attr(h, "UnstuckNextAt", now + HC.UnstuckCooldown)
	Ctx.emit(h, "unstuck", { ok = true, pos = pos, nextAt = now + HC.UnstuckCooldown })
	return true, nil
end

function Home.cancel(h: any)
	if homing[h.id] then
		homing[h.id] = nil
		Ctx.attr(h, "HomingUntil", 0)
		Ctx.emit(h, "homing", { untilT = 0, cancelled = true })
	end
end

function Home.step(now: number)
	for id, r in homing do
		local h = r.h
		if Cargo.weight(Birds.cargo(h)) > 0 or not tubeEmpty(h) then
			Home.cancel(h)
		elseif now >= r.untilT then
			homing[id] = nil
			local cf = Home.spawnCF(h)
			local pos = cf.Position + Vector3.new(0, Config.Birds.SpawnUp, 0)
			Actors.setPos(h, pos, Vector3.zero, cf.LookVector)
			Ctx.emit(h, "snap", { pos = pos })
			Guard.teleported(h, pos)
		end
	end
end

function Home.reset()
	for i in builtTier do
		clearModel(i)
	end
	table.clear(owners)
	table.clear(plotOf)
	table.clear(builtTier)
	table.clear(homing)
end

function Home.Start()
	Ctx.S.Home = Home
end

return Home
