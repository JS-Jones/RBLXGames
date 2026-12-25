--!strict
--[[
	Game/Stream: hawks and Postbirds as data (contract §5.9) plus the town prefetch (contract §6).
	At Net.StreamHz: one `buffer` to everyone on the unreliable remote "Actors" (Rules.packActors: per entity u8 id,
	u8 kind*16+state, 3 x f32 pos, i16 yaw x100, i16 vy x10; kind 1 = hawk (id = hawk n, state = Rules.HawkState),
	kind 2 = Postbird (id = k of "n<k>", state = Rules.NpcState)). Full state every send, so late joiners need nothing
	else. Prefetch: a real bird within Net.PrefetchRange of a town and closing on it gets
	RequestStreamAroundAsync(town centre) (task + pcall, at most once per town per Net.PrefetchEvery s).

	Stream.Start()  Stream.reset()  Stream.step(now, dt)  Stream.snapshot(): { Actor }  (what the last send carried)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)

local Stream = {}

local acc = 0
local last: { any } = {}
local prefetchAt: { [string]: number } = {}
local lastDist: { [string]: number } = {}

function Stream.snapshot(): { any }
	return last
end

local function yawOf(v: Vector3, fallback: number): number
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 0.5 then
		return fallback
	end
	return math.deg(math.atan2(-f.X, -f.Z))
end

local function collect(): { any }
	local list = {}
	local hawks = Ctx.S.Hawks
	if hawks then
		for _, k in hawks.list() do
			local prev = k.lastPos or k.pos
			local v = (k.pos - prev) * Config.Net.StreamHz
			k.lastPos = k.pos
			table.insert(list, {
				id = k.n,
				kind = 1,
				state = Rules.HawkState[k.state] or 0,
				pos = k.pos,
				yaw = yawOf(v, k.yaw or 0),
				vy = v.Y,
			})
		end
	end
	local npcs = Ctx.S.Npcs
	if npcs then
		for _, n in npcs.list() do
			local b = Actors.body(n)
			if b then
				local k = tonumber(string.match(n.key, "%d+")) or 0
				local st = if (tonumber(n.attrs.DizzyUntil) or 0) > Ctx.now()
					then Rules.NpcState.dizzy
					elseif n.plan and n.plan.state == "pause" then Rules.NpcState.perched
					else Rules.NpcState.fly
				table.insert(list, {
					id = k,
					kind = 2,
					state = st,
					pos = b.pos,
					yaw = yawOf(b.heading * 10, 0),
					vy = b.vel.Y,
				})
			end
		end
	end
	return list
end

local function prefetch(now: number)
	local range = Config.Net.PrefetchRange
	for _, h in Ctx.handles() do
		local p = h.player
		if not p then
			continue
		end
		local pos = Actors.pos(h)
		if not pos then
			continue
		end
		for _, town in Config.World.TownOrder do
			local c = Sky.center(town)
			if c then
				local d = (Vector3.new(c.X, 0, c.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
				local key = tostring(h.id) .. town
				local prev = lastDist[key]
				lastDist[key] = d
				if d <= range and prev and d < prev - 1 and now - (prefetchAt[key] or -math.huge) >= Config.Net.PrefetchEvery then
					prefetchAt[key] = now
					task.spawn(function()
						pcall(function()
							(p :: Player):RequestStreamAroundAsync(c, 5)
						end)
					end)
				end
			end
		end
	end
end

function Stream.step(now: number, dt: number)
	acc += dt
	if acc < 1 / Config.Net.StreamHz then
		return
	end
	acc = 0
	last = collect()
	if #last > 0 and Ctx.flags.stream then
		Kit.Net.fireAll("Actors", Rules.packActors(last))
	end
	if not Ctx.manual then
		prefetch(now)
	end
end

function Stream.reset()
	acc = 0
	last = {}
	table.clear(prefetchAt)
	table.clear(lastDist)
end

function Stream.Start()
	Ctx.S.Stream = Stream
end

return Stream
