--!strict
--[[
	Game/Players: per-player runtime records, characters and loading (owner: gameplay-engineer; contract §7, §9).

	Players.onJoin(h)            Kit onJoin hook: builds the P record (after the kit set the player up); P.ready = true last
	Players.onLeave(h)           Kit onLeave hook: credits landed balls (Balls.onLeave), writes Best, forgets P
	Players.onCharacter(h, char) Kit onCharacter hook: WalkSpeed, the "Players" collision group, death returns the stack
	Players.applyWalk(P)         WalkSpeed from the Speed level
	Players.levels(P): (strength, speed)
	Players.hrp(P): BasePart?
	Players.setAttr(P, key, value)   a public player attribute (Carry, Deck, RailT0, ...)

	P = { h, ready, char, carry, deck, railT0, railX0, railDir, railEnterT, intent, pouring, pourAcc, sendNow,
	      drop, drops, slideT0, slideDeck, tripMaxY, climbed, sampleAcc, blockedSince, busy, tut, tipNext,
	      stateDirty, pushAt, offRailT, live, bestUnwritten, lastBestWrite }
]]
local PhysicsService = game:GetService("PhysicsService")

local Ctx = require(script.Parent.Ctx)
local Formula = require(game:GetService("ReplicatedStorage").Shared.Formula)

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

function Players.levels(p: any): (number, number)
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

function Players.applyWalk(p: any)
	local char = p.char
	if not char or not p.ready then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local _, speed = Players.levels(p)
		hum.WalkSpeed = Formula.walkSpeed(speed)
	end
end

local function newRecord(h: any): any
	return {
		h = h,
		ready = false,
		char = nil,
		carry = 0,
		deck = 0,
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
		slideT0 = 0,
		slideDeck = 0,
		tripMaxY = 0,
		climbed = 0,
		sampleAcc = 0,
		blockedSince = nil,
		busy = false,
		tut = nil,
		tipNext = false,
		stateDirty = true,
		pushAt = 0,
		offRailT = 0,
		live = 0,
		bestUnwritten = false,
		lastBestWrite = -math.huge,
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
		hum.WalkSpeed = Formula.walkSpeed(select(2, Players.levels(p)))
		hum.Died:Connect(function()
			if Ctx.players[p.h] == p and p.char == char then
				Ctx.sys.Trips.returnStack(p, "death")
			end
		end)
	end
	-- a new character always starts on the ground: no rail, no slide, no stack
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
	local p = newRecord(h)
	Ctx.players[h] = p
	table.insert(Ctx.order, p)
	local d = Ctx.data(h)
	if d and type(d.last10) ~= "table" then
		d.last10 = {}
	end
	-- public attributes
	Players.setAttr(p, "Carry", 0)
	Players.setAttr(p, "Deck", 0)
	Players.setAttr(p, "RailT0", 0)
	Players.setAttr(p, "RailX0", 0)
	Players.setAttr(p, "RailDir", 1)
	Players.setAttr(p, "Pouring", false)
	Players.setAttr(p, "Busy", false)
	Players.setAttr(p, "SlideT0", 0)
	Players.setAttr(p, "SlideDeck", 0)
	Ctx.sys.Stats.onJoin(p)
	p.ready = true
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
		Ctx.sys.Balls.onLeave(p)
		Ctx.sys.Stats.onLeave(p)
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
