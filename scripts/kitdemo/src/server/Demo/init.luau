--!strict
--[[
	Demo: "Target Rush", the Standard Game Kit sample game. Everything but the targets comes from Lib.Kit.Server.
	Each player in the round gets their own targets (up to Config.Targets.maxPerPlayer at once) floating in the
	arena; tap one before it fades for points (a combo adds more). A target that fades costs a life; 0 lives = OUT.
	Every 5th hit rolls a collectible. The Freeze ability adds 3 s to all of your live targets.

	Demo.Start(opts?)          builds the world and starts the kit. opts = { manual = true } for headless tests
	                           (Kit.Test.start: fake clock, no Heartbeat). Idempotent.
	Demo.hit(h, id): boolean   the Click remote's rule (only your own live target, only while in the round)
	Demo.expire(id): boolean   a target fades: its owner loses a life
	Remotes (ReplicatedStorage.Remotes, besides KitAction/KitEvent):
		Click      C->S RemoteEvent (targetId: id)  8/s, burst 12
		TargetHit  S->C RemoteEvent (targetId, points, combo)
		TargetMiss S->C RemoteEvent (targetId)
	Targets: workspace.KitDemoTargets.<id> (Part) with attributes TargetId, OwnerId, ExpiresAt (server time).
	Demo.Test = { hit(h, id): boolean (the exact Click remote path), expire(id): boolean, spawn(h): string?,
	              targets(h?): { id }, clear() }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local World = require(script.World)

type Handle = Kit.Handle

local Clock = Kit.Clock
local Handles = Kit.Handles
local Rounds = Kit.Rounds
local Lives = Kit.Lives
local Score = Kit.Score
local Net = Kit.Net

local T = Config.Targets

local Demo = {}

type Target = { id: string, owner: number, expires: number, part: BasePart }

local targets: { [string]: Target } = {}
local nextSpawn: { [number]: number } = {}
local combo: { [number]: number } = {}
local hits: { [number]: number } = {}
local counter = 0
local rng = Random.new()
local started = false

local function folder(): Folder
	local f = workspace:FindFirstChild("KitDemoTargets")
	if not f then
		f = Instance.new("Folder")
		f.Name = "KitDemoTargets"
		f.Parent = workspace
	end
	return f :: Folder
end

local function ownerColor(id: number): Color3
	local r = Random.new(math.abs(id) + 3)
	return Color3.fromHSV(r:NextNumber(), 0.6, 1)
end

local function count(owner: number): number
	local n = 0
	for _, t in targets do
		if t.owner == owner then
			n += 1
		end
	end
	return n
end

local function remove(id: string)
	local t = targets[id]
	if t then
		targets[id] = nil
		t.part:Destroy()
	end
end

local function clearAll()
	for id in targets do
		remove(id)
	end
	table.clear(nextSpawn)
	table.clear(combo)
end

local function removeOwned(owner: number)
	for id, t in targets do
		if t.owner == owner then
			remove(id)
		end
	end
end

local function spawnFor(h: Handle, elapsed: number): string
	counter += 1
	local id = "T" .. counter
	local life = math.max(T.lifeMin, T.lifeStart - elapsed * T.lifeRamp)
	local c = Config.Arena.center
	local pos = c + Vector3.new(rng:NextNumber(-T.areaX, T.areaX), rng:NextNumber(T.areaYMin, T.areaYMax), T.areaZ + rng:NextNumber(-4, 4))
	local p = Instance.new("Part")
	p.Name = id
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(T.size, T.size, T.size)
	p.Position = pos
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = ownerColor(h.id)
	p:SetAttribute("TargetId", id)
	p:SetAttribute("OwnerId", h.id)
	p:SetAttribute("ExpiresAt", Clock.now() + life)
	p.Parent = folder()
	targets[id] = { id = id, owner = h.id, expires = Clock.now() + life, part = p }
	return id
end

function Demo.hit(h: Handle, id: string): boolean
	local t = targets[id]
	if not t or t.owner ~= h.id or not Rounds.inRound(h) or Lives.isOut(h) or Clock.now() >= t.expires then
		return false
	end
	remove(id)
	local cmb = (combo[h.id] or 0) + 1
	combo[h.id] = cmb
	local pts = T.points + T.comboStep * math.min(cmb - 1, T.comboCap)
	Score.add(h, pts, "hit")
	local n = (hits[h.id] or 0) + 1
	hits[h.id] = n
	Kit.count(h, "hits", 1)
	if n % T.collectEvery == 0 and Kit.Collection.enabled() then
		local item = Kit.Collection.roll(rng)
		Kit.Collection.grant(h, item.id)
	end
	Net.fire(h, "TargetHit", id, pts, cmb)
	return true
end

function Demo.expire(id: string): boolean
	local t = targets[id]
	if not t then
		return false
	end
	remove(id)
	local h = Handles.get(t.owner)
	if h and Rounds.inRound(h) then
		combo[h.id] = 0
		Net.fire(h, "TargetMiss", id)
		Lives.lose(h, "expire:" .. id)
		return true
	end
	return false
end

local function tick(_dt: number, elapsed: number)
	local now = Clock.now()
	for id, t in targets do
		if now >= t.expires then
			Demo.expire(id)
		end
	end
	local interval = math.max(T.intervalMin, T.intervalStart - elapsed * T.intervalRamp)
	for _, h in Rounds.entered() do
		if not Lives.isOut(h) then
			local due = nextSpawn[h.id]
			if due == nil then
				nextSpawn[h.id] = now + T.firstDelay
			elseif now >= due and count(h.id) < T.maxPerPlayer then
				spawnFor(h, elapsed)
				nextSpawn[h.id] = now + interval
			end
		end
	end
end

local function teleport(h: Handle, cf: CFrame)
	local char = Handles.character(h)
	if char then
		pcall(char.PivotTo, char, cf)
	end
end

local function freeze(h: Handle, item: Kit.ShopItem): boolean
	if not Rounds.inRound(h) then
		return false
	end
	local add = item.duration or 3
	for _, t in targets do
		if t.owner == h.id then
			t.expires += add
			t.part:SetAttribute("ExpiresAt", t.expires)
		end
	end
	return true
end

function Demo.Start(opts: { manual: boolean? }?)
	if started then
		return
	end
	started = true
	World.Build()
	local cfg = {
		storeName = Config.StoreName,
		saveDefaults = { hits = 0, fastest = 0 },
		remotes = {
			Click = { kind = "event", args = { "id" }, perSec = 8, burst = 12 },
			TargetHit = { kind = "event", dir = "out" },
			TargetMiss = { kind = "event", dir = "out" },
		},
		rounds = Config.Rounds,
		lives = Config.Lives,
		score = Config.Score,
		currency = Config.Currency,
		shop = {
			items = Config.Shop.items,
			onAbility = freeze,
			-- K8 hooks, delegated so tests can set Config.Shop.canBuy / onBuy (nil = the default path)
			canBuy = function(h: any, item: any): (boolean, string?)
				local f = (Config.Shop :: any).canBuy
				if f then
					return f(h, item)
				end
				return true, nil
			end,
			onBuy = function(h: any, item: any)
				local f = (Config.Shop :: any).onBuy
				if f then
					f(h, item)
				end
			end,
		},
		collection = Config.Collection,
		podium = {
			anchor = "PodiumAnchor",
			spots = function(): { CFrame }
				local lobby = World.lobby()
				local ok, LobbyMod = pcall(function()
					return require(ReplicatedStorage.Lib.Kit.World.Lobby) :: any
				end)
				if lobby and ok and LobbyMod then
					return LobbyMod.PodiumSpots(lobby)
				end
				return {}
			end,
		},
		daily = Config.Daily,
		social = Config.Social,
		-- Kit v2
		robux = (function()
			local r = table.clone(Config.Robux)
			r.products = table.clone(Config.Robux.products)
			r.products.Fever = table.clone(Config.Robux.products.Fever)
			r.products.Fever.grant = function(h: Handle): boolean
				Kit.Events.queueFever(h.name)
				return true
			end
			return r
		end)(),
		offers = Config.Offers,
		milestones = Config.Milestones,
		prestige = {
			base = Config.Prestige.base,
			growth = Config.Prestige.growth,
			bonus = Config.Prestige.bonus,
			reset = function(_h: Handle, d: any)
				d.game.hits = 0
			end,
		},
		stations = {
			reach = Config.Stations.reach,
			kinds = {
				Run = { every = Config.Stations.kinds.Run.every, reward = function(h: Handle)
					Kit.Currency.credit(h, 1, "Station")
				end },
				Lift = { every = Config.Stations.kinds.Lift.every, reward = function(h: Handle)
					Kit.Currency.credit(h, 3, "Station")
				end },
			},
		},
		events = Config.Events,
		invites = Config.Invites,
		boards = {
			size = Config.Boards.size,
			refresh = Config.Boards.refresh,
			writeEvery = Config.Boards.writeEvery,
			boards = {
				{ id = "Coins", store = "KitDemo_Coins_v1", mode = "current", value = function(h: Handle): number
					return Kit.Currency.balance(h)
				end },
				{ id = "Prestige", store = "KitDemo_Prestige_v1", mode = "max", value = function(h: Handle): number
					return Kit.Prestige.level(h)
				end },
				-- K1 (game 007's Fastest Climb): lower wins, 0 = no entry
				{ id = "Fastest", store = "KitDemo_Fastest_v1", mode = "min", value = function(h: Handle): number
					local d = Kit.Store.get(h)
					return if d and type(d.game.fastest) == "number" then d.game.fastest else 0
				end },
			},
		},
		hooks = {
			onRoundStart = function(list: { Handle })
				clearAll()
				for _, h in list do
					teleport(h, World.arenaSpawn() * CFrame.new(rng:NextNumber(-6, 6), 0, 0))
				end
			end,
			onEnter = function(h: Handle, _late: boolean)
				teleport(h, World.arenaSpawn())
			end,
			onRoundTick = tick,
			onRoundEnd = function()
				for _, h in Rounds.entered() do
					local n = hits[h.id] or 0
					Kit.Store.update(h, function(d)
						d.game.hits = (d.game.hits or 0) + n
					end)
				end
				table.clear(hits)
				clearAll()
				for _, h in Handles.all() do
					teleport(h, World.lobbySpawn())
				end
			end,
			onOut = function(h: Handle)
				removeOwned(h.id)
			end,
			onLeave = function(h: Handle)
				removeOwned(h.id)
			end,
		},
	}
	if opts and opts.manual then
		Kit.Test.start(cfg)
	else
		Kit.Start(cfg)
	end
	Net.on("Click", function(h: Handle, id: string)
		return Demo.hit(h, id)
	end)
	local plaza = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Plaza")
	if plaza then
		Kit.Stations.bindFolder(plaza)
	end
	local lobby = World.lobby()
	local pad = lobby and lobby:FindFirstChild("EntryPad")
	if pad and pad:IsA("BasePart") then
		Kit.bindEntryPad(pad)
	end
end

Demo.Test = {
	hit = function(h: Handle, id: string): boolean
		local ok, res = Kit.Test.remote(h, "Click", id)
		return ok and res == true
	end,
	expire = Demo.expire,
	spawn = function(h: Handle): string?
		if not Rounds.inRound(h) then
			return nil
		end
		return spawnFor(h, Rounds.elapsed())
	end,
	targets = function(h: Handle?): { string }
		local out = {}
		for id, t in targets do
			if h == nil or t.owner == h.id then
				table.insert(out, id)
			end
		end
		table.sort(out)
		return out
	end,
	clear = function()
		clearAll()
		table.clear(hits)
	end,
}

return Demo
