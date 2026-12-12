--!strict
--[[
	Game/Bin: the clear belly bin (GDD 6, contract 7 "Binned avatars", adv. 3).
	At capture the server scales the character to the Bin height, anchors it, PivotTo's it ONCE into its slot and
	sets BinSlot; clients keep binned characters in their slot of their own smoothed Nozzle every frame.
	The server writes the character again only at release.

	Bin.capture(a): boolean   Bin.count(): number   Bin.occupants(): { Actor }
	Bin.latchPos(): Vector3   Bin.nearLatch(a): boolean
	Bin.tryRescue(h): (boolean, string?)   "notFree" | "far" | "empty" | "down"
	Bin.openAll(cause: "rescue" | "knockdown", by?: Handle)   Bin.eject(a): boolean   Bin.step(dt)   Bin.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Bin = {}

local function setGroup(char: Model, group: string)
	local ok = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(group)
	end)
	if not ok then
		return
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end
Bin.setGroup = setGroup

function Bin.occupants(): { any }
	local out = {}
	for _, a in Ctx.S.Actors.all() do
		if a.binned then
			table.insert(out, a)
		end
	end
	return out
end

function Bin.count(): number
	return #Bin.occupants()
end

local function freeSlot(): number
	local used = {}
	for _, a in Bin.occupants() do
		used[a.binSlot] = true
	end
	local i = 1
	while used[i] do
		i += 1
	end
	return i
end

function Bin.latchPos(): Vector3
	return (Ctx.S.Nozzle.cf() * Rules.nozzleGeometry().latch).Position
end

function Bin.nearLatch(a: any): boolean
	local p = Ctx.S.Actors.pos(a)
	if not p then
		return false
	end
	return Rules.flat(p - Bin.latchPos()).Magnitude <= Config.Bin.LatchReach
end

local function placeInSlot(a: any)
	local char = Kit.Handles.character(a.h)
	if not char then
		return
	end
	local r = char:FindFirstChild("HumanoidRootPart")
	if r and r:IsA("BasePart") then
		r.Anchored = true
	end
	local cf = Ctx.S.Nozzle.cf() * Rules.binSlot(a.binSlot)
	pcall(char.PivotTo, char, cf)
end

function Bin.capture(a: any): boolean
	if a.binned or a.out or not a.h.present then
		return false
	end
	local now = Ctx.now()
	a.binned = true
	a.binId = Ctx.S.Actors.nextBinId()
	a.binEndsAt = now + Ctx.S.Bells.scaling().binTime
	a.binSlot = freeSlot()
	a.captures += 1
	a.holding = false
	a.steer = 0
	a.lastBin = now
	Ctx.stats.captures += 1
	Ctx.S.Ragdoll.clear(a)
	local char = Kit.Handles.character(a.h)
	if char then
		setGroup(char, "Binned")
		Ctx.S.Sizes.apply(a, "Bin")
		placeInSlot(a)
	end
	Ctx.S.Actors.publish(a)
	Ctx.emit(a.h, "binned", { endsAt = a.binEndsAt })
	Ctx.S.Scoring.tip(a.h, "FirstBinned")
	local n = Bin.count()
	Kit.Announce.all("Binned", { name = a.h.name }, { cooldown = 4 })
	if n == Config.Nozzle.BinFullAt then
		Ctx.emitAll("binFull", {})
	end
	return true
end

-- out of the bin, behind him, protected
local function release(a: any)
	a.binned = false
	a.binSlot = 0
	a.binEndsAt = 0
	a.steer = 0
	local pivot = Ctx.S.Nozzle.cf()
	local back = pivot.Position - Rules.flat(pivot.LookVector).Unit * 10
	local spot = Vector3.new(back.X, Ctx.floorY, back.Z)
	local Nav = Ctx.S.Nav
	if not Nav.inBounds(spot) or not Nav.lineClear(pivot.Position, spot) then
		local i = Nav.nearest(spot, false)
		if i then
			spot = Nav.node(i)
		end
	end
	local char = Kit.Handles.character(a.h)
	if char then
		local r = char:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			r.Anchored = false
		end
		setGroup(char, "Players")
		Ctx.S.Sizes.apply(a, a.size)
	end
	Ctx.S.Actors.setPos(a, spot, -pivot.LookVector)
	table.clear(a.history)
	Ctx.S.Actors.protect(a, Config.Protection)
	Ctx.S.Actors.publish(a)
end

function Bin.openAll(cause: string, by: any?)
	local list = Bin.occupants()
	if #list == 0 then
		return
	end
	local now = Ctx.now()
	local byActor = if by then Ctx.S.Actors.get(by) else nil
	local clutch = false
	for _, a in list do
		if a.binEndsAt - now < Config.Bin.Clutch then
			clutch = true
		end
		release(a)
		Ctx.emit(a.h, "freed", { by = if by then by.name else nil, cause = cause })
	end
	if cause == "rescue" and byActor then
		byActor.rescues += #list
		Ctx.S.Scoring.add(byActor.h, "Rescue", Config.Score.Rescue * #list)
		if clutch then
			Ctx.S.Scoring.add(byActor.h, "Clutch", Config.Score.Clutch)
		end
		Kit.Announce.all("Rescue", { name = byActor.h.name, n = #list }, { cooldown = 2 })
	end
	Ctx.attr(Ctx.root, "BinCount", 0)
end

function Bin.eject(a: any): boolean
	if not a.binned then
		return false
	end
	release(a)
	Ctx.emit(a.h, "freed", { cause = "eject" })
	return true
end

function Bin.tryRescue(h: any): (boolean, string?)
	local a = Ctx.S.Actors.get(h)
	if not a or not Ctx.S.Actors.isFree(a) or Ctx.S.Ragdoll.isDown(a) then
		return false, "notFree"
	end
	if Bin.count() == 0 then
		return false, "empty"
	end
	if Ctx.S.Nozzle.state() == "KNOCKED_DOWN" then
		return false, "down"
	end
	if not Bin.nearLatch(a) then
		return false, "far"
	end
	Bin.openAll("rescue", h)
	return true, nil
end

local function empty(a: any)
	local h = a.h
	local id = a.binId or "?"
	a.binned = false
	a.binSlot = 0
	a.binEndsAt = 0
	local char = Kit.Handles.character(h)
	if char then
		local r = char:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			r.Anchored = false
		end
		setGroup(char, "Players")
	end
	Kit.Lives.lose(h, "bin:" .. id)
	Ctx.emit(h, "emptied", { lives = Kit.Lives.get(h) })
	Kit.Announce.all("Emptied", { name = h.name }, { cooldown = 4 })
	if Kit.Lives.isOut(h) then
		Ctx.S.Actors.markOut(a)
	else
		Ctx.S.Sizes.apply(a, a.size)
		Ctx.S.Actors.spawnInDen(a)
		Ctx.S.Actors.publish(a)
	end
end

function Bin.step(_dt: number)
	local now = Ctx.now()
	for _, a in Bin.occupants() do
		if now >= a.binEndsAt then
			empty(a)
		end
	end
	-- held rescues (ACTION held 0.3 s near the latch)
	if Bin.count() > 0 then
		for _, a in Ctx.S.Actors.all() do
			if a.holding and a.ctx == "rescue" and now - a.holdSince >= Config.Bin.LatchHold then
				local ok = Bin.tryRescue(a.h)
				if ok then
					a.holding = false
				end
			end
		end
	end
end

function Bin.reset()
	for _, a in Bin.occupants() do
		a.binned = false
		local char = Kit.Handles.character(a.h)
		if char then
			local r = char:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				r.Anchored = false
			end
			setGroup(char, "Players")
		end
	end
end

Bin.placeInSlot = placeInSlot

return Bin
