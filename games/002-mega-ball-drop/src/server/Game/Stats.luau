--!strict
--[[
	Game/Stats: the "Tickets" and "Best Drop" leaderstats and Best Drop via Kit Score (owner: gameplay-engineer;
	contract §1.4). The kit's leaderstats are off (score.leaderstats = {}); this module owns both IntValues and
	mirrors them on every credit / spend (Kit hook "Dirty") and slam.
	Best: Store d.best = max(d.best, drop) then Score.commitBest(h, force). force is true at most once per
	Config.Best.WriteEvery s per player; a "best not yet written" flag forces the write at the next window and on leave.

	Stats.onJoin(P)   Stats.onLeave(P)   Stats.refresh(h)   Stats.step(dt)
	Stats.onDrop(P, total): boolean    true = a new Best Drop
	Stats.best(h): number
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Config = require(ReplicatedStorage.Shared.Config)

local Stats = {}

local NAMES = { "Tickets", "Best Drop" }

local function intValue(h: any, name: string): IntValue?
	local plr = h.player
	if not plr then
		return nil
	end
	local folder = plr:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = plr
	end
	local v = folder:FindFirstChild(name)
	if not v then
		v = Instance.new("IntValue")
		v.Name = name
		v.Parent = folder
	end
	return if v:IsA("IntValue") then v else nil
end

local function setStat(h: any, name: string, value: number)
	h.stats[name] = value
	local v = intValue(h, name)
	if v then
		v.Value = math.clamp(math.floor(value), -2 ^ 53, 2 ^ 53)
	end
end

function Stats.best(h: any): number
	return Ctx.Kit.Score.best(h)
end

function Stats.refresh(h: any)
	if not h.present then
		return
	end
	setStat(h, NAMES[1], Ctx.Kit.Currency.balance(h))
	setStat(h, NAMES[2], Stats.best(h))
end

function Stats.onJoin(p: any)
	for _, n in NAMES do
		intValue(p.h, n)
	end
	Stats.refresh(p.h)
end

local function commit(p: any, force: boolean)
	local K = Ctx.Kit
	K.Score.commitBest(p.h, force)
	if force then
		p.lastBestWrite = Ctx.now()
		p.bestUnwritten = false
	end
end

function Stats.onDrop(p: any, total: number): boolean
	local K = Ctx.Kit
	local newBest = false
	K.Store.update(p.h, function(d)
		if total > (d.best or 0) then
			d.best = total
			newBest = true
		end
	end)
	if newBest then
		p.bestUnwritten = true
		local canWrite = Ctx.now() - p.lastBestWrite >= Config.Best.WriteEvery
		commit(p, canWrite)
	end
	Stats.refresh(p.h)
	return newBest
end

function Stats.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if p.bestUnwritten and now - p.lastBestWrite >= Config.Best.WriteEvery then
			commit(p, true)
		end
	end
end

function Stats.onLeave(p: any)
	if p.bestUnwritten then
		commit(p, true)
	end
end

return Stats
