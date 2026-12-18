--!strict
--[[
	Game/Stats: leaderstats (owner: gameplay-engineer; contract §1.1). StringValues Cash and Best Drop ("$1.2T"),
	IntValue Rebirths, so a balance past 2^63 never touches an IntValue. Real players only.
	Stats.onJoin(P)   Stats.refresh(P)   Stats.step(dt) (1 Hz; also counts g.runSecs)   Stats.avg(h): number (the last-10 drop average)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Format = require(ReplicatedStorage.Lib.Kit.UI.Format) :: any

local Stats = {}

local acc = 0

function Stats.avg(h: any): number
	local g = Ctx.data(h)
	if not g or #g.last10 == 0 then
		return 0
	end
	local s = 0
	for _, v in g.last10 do
		s += v
	end
	return s / #g.last10
end

local function value(folder: Instance, name: string, class: string): any
	local v = folder:FindFirstChild(name)
	if not v then
		v = Instance.new(class)
		v.Name = name
		v.Parent = folder
	end
	return v
end

function Stats.refresh(P: any)
	local pl = P.h.player
	if not pl then
		return
	end
	local folder = pl:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = pl
	end
	local store = Kit.Store.get(P.h)
	value(folder, "Cash", "StringValue").Value = "$" .. Format.short(Kit.Currency.balance(P.h))
	value(folder, "Best Drop", "StringValue").Value = "$" .. Format.short(store and store.best or 0)
	value(folder, "Rebirths", "IntValue").Value = store and store.prestige or 0
end

function Stats.onJoin(P: any)
	Stats.refresh(P)
end

function Stats.step(dt: number)
	acc += dt
	if acc < 1 then
		return
	end
	acc = 0
	local P = Ctx.owner
	if P and P.ready then
		local g = Ctx.data(P.h)
		if g then
			g.runSecs = (g.runSecs or 0) + 1 -- F7: this run's play time
		end
		Stats.refresh(P)
	end
end

return Stats
