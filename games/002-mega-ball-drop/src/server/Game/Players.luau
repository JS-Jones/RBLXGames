--!strict
--[[
	Game/Players rev 4: per-player runtime records, characters, loading and save migration (owner: gameplay-engineer;
	contract §7, §10).

	Players.onJoin(h)            Kit onJoin hook: migrates the save, builds the P record; P.ready = true last
	Players.onLeave(h)           Kit onLeave hook: credits landed balls (Balls.onLeave), writes Best, forgets P
	Players.onCharacter(h, char) Kit onCharacter hook: WalkSpeed, the "Players" collision group, death returns the stack
	Players.migrate(d): boolean  rev < 4 -> rev 4 (goldRing -> ringReach, tutorial 0/1-3/4 -> 0/1/2, old deck data dropped);
	                             rev < 5 -> rev 5 (idempotent; contract §7): floorsOwned = legacyTopFloor(Speed) unless set,
	                             visited |= floors 1..floorsOwned (no first-visit windfall), milestones { strength, speed }
	                             = the last Milestone.Legacy.Every step reached (marked claimed), `jump` dropped
	Players.cleanShop(blob)      drops owned / equipped ability ids that no longer exist (rev 5)
	Players.applyWalk(P)         THE only WalkSpeed / JumpHeight writer: walkSpeed(P); JumpHeight x Tools.JumpMult with
	                             the Jump Coil on (rev 7)
	Players.walkSpeed(P): number the effective WalkSpeed: Formula.walkSpeed(Speed), x Tools.SpeedMult (cap SpeedCap) with
	                             the Speed Coil on. Trips.sample's climb cap uses it.
	P.wasNew                     the blob was never saved before (no rev, no drops, no Tickets; set before migrate)
	Players.levels(P): (strength, speed)
	Players.hrp(P): BasePart?    Players.pivot(P, cf): boolean   (moves a real character; fakes record P.lastPivot)
	Players.setAttr(P, key, value)   a public player attribute (Carry, Deck, RailT0, ...)

	P = { h, ready, char, carry, deck, side, railT0, railX0, railDir, railEnterT, intent, pouring, pourAcc,
	      sendNow, drop, drops, lastRelease, tripMaxY, climbed, blockedSince, busy, stateDirty, pushAt, offRailT, live,
	      bestUnwritten, lastBestWrite, lastPivot, climbToastAt, pendingJackpot, lucky, tutTrip, trip2Tries,
	      gateT0, gateIsOpen, gateLeft, gateWaited }
]]
local PhysicsService = game:GetService("PhysicsService")

local Ctx = require(script.Parent.Ctx)
local Shared = game:GetService("ReplicatedStorage").Shared
local Formula = require(Shared.Formula)
local Config = require(Shared.Config)

local Players = {}

local GROUP = "Players"
local groupReady = false

function Players.ensureGroup()
	if groupReady then
		return
	end
	groupReady = true
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
			PhysicsService:RegisterCollisionGroup(GROUP)
		end
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
end

function Players.setAttr(p: any, key: string, value: any)
	Ctx.Kit.Handles.setAttr(p.h, key, value)
end

function Players.levels(p: any): (number, number, number)
	local d = Ctx.data(p.h)
	if not d then
		return 1, 1
	end
	return d.strength.level, d.speed.level
end

function Players.hrp(p: any): BasePart?
	local char = p.char
	if not char or not char.Parent then
		return nil
	end
	local r = char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Players.pivot(p: any, cf: CFrame): boolean
	p.lastPivot = cf
	local char = p.char
	if not char or not char.Parent then
		return false
	end
	local ok = pcall(function()
		char:PivotTo(cf)
	end)
	return ok
end

-- the shop look: public BallSkin / BallTrail attributes (the client skins the carried and falling balls)
function Players.equipLook(h: any, item: any?, kind: string)
	if kind == "skin" then
		Ctx.Kit.Handles.setAttr(h, "BallSkin", if item then item.id else "skin_classic")
	elseif kind == "trail" then
		Ctx.Kit.Handles.setAttr(h, "BallTrail", if item then item.id else "")
	elseif kind == "shape" then
		Ctx.Kit.Handles.setAttr(h, "BallShape", if item then item.id else "shape_ball")
	end
end

function Players.walkSpeed(p: any): number
	local _, speed = Players.levels(p)
	local w = Formula.walkSpeed(speed)
	local R = Ctx.sys.Robux
	if R and R.toolOn(p, "SpeedCoil") then
		local T = Config.Tools
		w = math.max(w, math.min(T.SpeedCap, w * T.SpeedMult))
	end
	return w
end

function Players.applyWalk(p: any)
	local char = p.char
	if not char or not p.ready then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = Players.walkSpeed(p)
		local R = Ctx.sys.Robux
		local T = Config.Tools
		hum.UseJumpPower = false
		hum.JumpHeight = if R and R.toolOn(p, "JumpCoil") then T.BaseJumpHeight * T.JumpMult else T.BaseJumpHeight
	end
end

-- Save migration (contract §7). Returns true when it changed the blob.
local function migrate4(d: { [string]: any })
	local up = d.upgrades
	if type(up) == "table" then
		if type(up.goldRing) == "number" then
			up.ringReach = math.clamp(math.floor(up.goldRing), 1, Config.Upgrades.ringReach.Max)
		end
		up.goldRing = nil
	end
	local t = tonumber(d.tutorial) or 0
	d.tutorial = if t <= 0 then 0 elseif t < 4 then 1 else 2
	d.deck = nil
	d.decks = nil
	if type(d.visited) ~= "number" then
		d.visited = 1
	end
	d.rev = 4
end

local function migrate5(d: { [string]: any })
	local speed = if type(d.speed) == "table" then tonumber(d.speed.level) or 1 else 1
	if type(d.floorsOwned) ~= "number" then
		d.floorsOwned = Formula.legacyTopFloor(speed)
	end
	d.floorsOwned = math.clamp(math.floor(d.floorsOwned), 1, Config.FloorCount)
	local v = if type(d.visited) == "number" then d.visited else 1
	for k = 1, d.floorsOwned do
		v = bit32.bor(v, bit32.lshift(1, k - 1))
	end
	d.visited = v
	if type(d.milestones) ~= "table" then
		d.milestones = {}
	end
	local every = Config.Milestone.Legacy.Every -- rev 8 steps (rev 9 moved to 3; migration keeps its history)
	for _, stat in { "strength", "speed" } do
		local lvl = if type(d[stat]) == "table" then tonumber(d[stat].level) or 1 else 1
		local reached = (lvl // every) * every
		d.milestones[stat] = math.max(tonumber(d.milestones[stat]) or 0, reached)
	end
	-- count tracks: steps already reached are marked claimed (no backlog windfall for veterans)
	for track, key in { drops = "Drops", rings = "Rings", jackpots = "Jackpots" } do
		if d.milestones[track] == nil then
			local total = if type(d.stats) == "table" then tonumber(d.stats[track]) or 0 else 0
			local reached = 0
			for _, st in (Config.Milestone.Legacy :: any)[key] do
				if total >= st then
					reached = st
				end
			end
			d.milestones[track] = reached
		end
	end
	d.jump = nil
	d.rev = 5
end

function Players.migrate(d: { [string]: any }): boolean
	local rev = tonumber(d.rev) or 0
	if rev >= 5 then
		return false
	end
	if rev < 4 then
		migrate4(d)
	end
	migrate5(d)
	return true
end

function Players.cleanShop(blob: { [string]: any }?)
	local shop = blob and blob.shop
	if type(shop) ~= "table" then
		return
	end
	local Shop = Ctx.Kit.Shop
	if not (Shop and Shop.enabled()) then
		return
	end
	if type(shop.owned) == "table" then
		for id in shop.owned do
			if type(id) == "string" and string.sub(id, 1, 8) == "ability_" and not Shop.item(id) then
				shop.owned[id] = nil
			end
		end
	end
	if type(shop.equipped) == "table" then
		local a = shop.equipped.ability
		if a ~= nil and not Shop.item(a) then
			shop.equipped.ability = nil
		end
	end
end

local function newRecord(h: any): any
	return {
		h = h,
		ready = false,
		char = nil,
		carry = 0,
		deck = 0,
		side = -1,
		railT0 = 0,
		railX0 = 0,
		railDir = 1,
		railEnterT = 0,
		intent = false,
		pouring = false,
		pourAcc = 0,
		sendNow = false,
		drop = nil,
		drops = {},
		lastRelease = 0,
		tripMaxY = 0,
		climbed = 0,
		blockedSince = nil,
		busy = false,
		stateDirty = true,
		pushAt = 0,
		offRailT = 0,
		live = 0,
		bestUnwritten = false,
		lastBestWrite = -math.huge,
		lastPivot = nil,
		climbToastAt = -math.huge,
		pendingJackpot = 0, -- held jackpots (not saved; contract §1.5)
		lucky = 0, -- Lucky Cup drops left (4B-2)
		tutTrip = false, -- this trip's first ball is a tutorial ball
		trip2Tries = 0,
		gateT0 = nil,
		gateIsOpen = false,
		gateLeft = -1,
		gateWaited = nil,
		preDash = nil,
		slideDeck = 0,
		slideT0 = 0,
		-- 4B-2
		station = 0, stationAcc = 0,
		burst = false, split = false,
	}
end

local pendingChars: { [any]: Model } = {}

local function setGroup(inst: Instance)
	if inst:IsA("BasePart") then
		inst.CollisionGroup = GROUP
	end
end

local function bindCharacter(p: any, char: Model)
	p.char = char
	Players.ensureGroup()
	for _, d in char:GetDescendants() do
		setGroup(d)
	end
	char.DescendantAdded:Connect(setGroup)
	Players.applyWalk(p)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
	if hum and hum:IsA("Humanoid") then
		Players.applyWalk(p)
		hum.Died:Connect(function()
			if Ctx.players[p.h] == p and p.char == char then
				Ctx.sys.Trips.returnStack(p, "death")
			end
		end)
	end
	-- a new character always starts on the ground: no rail, no stack
	Ctx.sys.Trips.returnStack(p, "respawn")
end

function Players.onCharacter(h: any, char: Model)
	local p = Ctx.players[h]
	if p and p.ready then
		task.spawn(bindCharacter, p, char)
	else
		pendingChars[h] = char
	end
end

function Players.onJoin(h: any)
	local d = Ctx.data(h)
	local wasNew = false
	if d then
		local blob = Ctx.Kit.Store.get(h)
		wasNew = d.rev == nil
			and (type(d.stats) ~= "table" or (d.stats.drops or 0) == 0)
			and (blob == nil or (blob.coins or 0) == 0)
			and Ctx.Kit.Store.canSave(h)
		Players.migrate(d)
		Players.cleanShop(blob)
		if type(d.last10) ~= "table" then
			d.last10 = {}
		end
	end
	local p = newRecord(h)
	p.wasNew = wasNew
	Ctx.players[h] = p
	table.insert(Ctx.order, p)
	-- public attributes
	Players.setAttr(p, "Carry", 0)
	Players.setAttr(p, "Deck", 0)
	Players.setAttr(p, "RailT0", 0)
	Players.setAttr(p, "RailX0", 0)
	Players.setAttr(p, "RailDir", 1)
	Players.setAttr(p, "Pouring", false)
	Players.setAttr(p, "Busy", false)
	Players.setAttr(p, "HomeAt", 0)
	Players.setAttr(p, "SlideDeck", 0)
	Players.setAttr(p, "SlideT0", 0)
	Players.setAttr(p, "Station", "")
	Players.setAttr(p, "StationId", 0)
	Players.setAttr(p, "Lucky", false)
	local owned = Ctx.sys.Floors.owned(p)
	Players.setAttr(p, "TopFloor", owned)
	Players.setAttr(p, "OwnedFloor", owned)
	Players.setAttr(p, "Supersize", if d then d.supersize or 0 else 0)
	Players.setAttr(p, "BallTier", math.min(if d then d.supersize or 0 else 0, Config.Supersize.MaxTier))
	local Shop = Ctx.Kit.Shop
	if Shop and Shop.enabled() then
		Players.equipLook(h, Shop.item(Shop.equipped(h, "skin") or "skin_classic"), "skin")
		local tr = Shop.equipped(h, "trail")
		Players.equipLook(h, if tr then Shop.item(tr) else nil, "trail")
	end
	Ctx.sys.Stats.onJoin(p)
	Ctx.sys.Offers.onJoin(p)
	Ctx.sys.Robux.onJoin(p)
	Ctx.sys.Guide.onJoin(p)
	p.ready = true
	Ctx.sys.Invites.onJoin(p)
	Ctx.sys.Boards.update(p)
	local char = pendingChars[h]
	pendingChars[h] = nil
	if not char and h.player then
		char = h.player.Character
	end
	if char then
		task.spawn(bindCharacter, p, char)
	end
	-- a joiner sees every ball already in the air
	Ctx.sys.Balls.sendLive(p)
	Ctx.event(h, "State", Ctx.sys.state(h))
	p.stateDirty = false
end

function Players.onLeave(h: any)
	pendingChars[h] = nil
	local p = Ctx.players[h]
	if not p then
		return
	end
	p.ready = false
	local ok, err = pcall(function()
		Ctx.sys.Stations.stop(p, "leave")
		Ctx.sys.Tools.clear(p)
		Ctx.sys.Invites.onLeave(p)
		Ctx.sys.Robux.onLeave(p)
		Ctx.sys.Balls.onLeave(p)
		Ctx.sys.Stats.onLeave(p)
		Ctx.sys.Boards.onLeave(p) -- the final Tickets / Supersize write
	end)
	if not ok then
		Ctx.err("leave: " .. tostring(err))
	end
	Ctx.players[h] = nil
	local i = table.find(Ctx.order, p)
	if i then
		table.remove(Ctx.order, i)
	end
end

function Players.reset()
	table.clear(pendingChars)
end

return Players
