--!strict
--[[
	Game/Profile: the saved profile (contract §7). Kit Store blob "CooCarry_v1"; data.game = KitConfig.saveDefaults().
	Clamp on load (unknown goods dropped, n integer >= 1, cargo trimmed from the top to the capacity: Birds.setup),
	schema version `v`, the one-time starting coins (Config.Start.Coins, new profiles only), and the ready gate: no
	player action is accepted until Profile.ready(h). Cargo writes go straight into the cached blob (Store.update);
	Lib.Data saves every 60 s, on leave and on BindToClose (all players in parallel). Leaving never drops cargo
	(advice 1). Session lock on (KitConfig saveOptions): a server hop loads the newest save, never an older one.

	Profile.onJoin(h) (also assigns the Roost Row plot: Game/Home)      Profile.onLeave(h)      Profile.ready(h): boolean      Profile.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)

local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)
local Home = require(script.Parent.Home)

local Profile = {}

local ready: { [number]: boolean } = {}

function Profile.ready(h: any): boolean
	return ready[h.id] == true and Kit.Store.isLoaded(h)
end

function Profile.onJoin(h: any)
	Kit.Store.update(h, function(d: any)
		local g = d.game
		if type(g.v) ~= "number" or g.v < Config.Version then
			g.v = Config.Version
		end
		if type(g.stats) ~= "table" then
			g.stats = {}
		end
		if type(g.arcs) ~= "table" then
			g.arcs = {}
		end
		if type(g.hintsSeen) ~= "table" then
			g.hintsSeen = {}
		end
		if type(g.playSeconds) ~= "number" or g.playSeconds ~= g.playSeconds or g.playSeconds < 0 then
			g.playSeconds = 0
		end
	end)
	Birds.setup(h)
	local d = Kit.Store.get(h)
	if d and not d.game.startGiven then
		Kit.Store.update(h, function(x: any)
			x.game.startGiven = true
		end)
		if Kit.Store.isNew(h) and Config.Start.Coins > 0 then
			Pay.credit(h, "start", { { key = "Start", amount = Config.Start.Coins } })
		end
	end
	Home.onJoin(h) -- the plot (synchronous: ready never waits for one; a 13th player gets plot 0)
	ready[h.id] = true
end

function Profile.onLeave(h: any)
	ready[h.id] = nil
end

function Profile.reset()
	table.clear(ready)
end

return Profile
