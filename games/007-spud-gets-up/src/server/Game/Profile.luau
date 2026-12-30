--!strict
--[[
	Game/Profile: the saved game blob, the per-player Session, and the leave rule (contract 3; decisions 8, 10, 11).
	Owner: gameplay-engineer. Pure: no kit, no services. Game/init calls it from the kit's onLoaded / onLeaving.

	Profile.defaults(): Blob                    the data.game defaults (KitConfig.saveDefaults)
	Profile.clamp(g)                            makes a loaded blob safe (types, ranges, unknown keys left alone)
	Profile.open(id, g, now, emit): Session     builds the server sim from the blob (House.place on the saved rest)
	Profile.build(S, epoch?)                    (re)builds S.run for S.g (rejoin, rebirth)
	Profile.write(S)                            the session's pose and flags into S.g (the kit saves g)
	Profile.leave(S, now)                       the leave rule, then write: at rest or dug = the last rest; moving =
	                                            Verify.landing; input withheld over Verify.LeaveLagMax = the catcher
	                                            below the last rest
	Profile.sync(S): Sync                       the GameSync answer (contract 4, "Final shapes")

	Blob (data.game): { v, gen, free, turnSeen, turnDone, cakesEaten = { int }, pose = { restId, dx, x, y, c, s,
	  trusted, trustY }?, bestHeight, verifiedBest, verifiedRebirths, bestSteps (0 = none), summitThisGen,
	  gardenPlants = { int }, notesFound = {}, fallNoteIx = {}, crumbsThisGen = {}, settings = {}, hintsSeen = {} }
	Session S: { id, g, run, course, now, emit, phase, prev = { pinned, frozen, cakes }, lastRest, trusted, trustY,
	  climb = { startN, clean }?, climbAllowed, stay, zone, zonesSeen, restDirty, saveDue, saveNow, lastSave,
	  wig = { samples, inputs }, plantingUntil, summitTrusted, back }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fork = Shared:WaitForChild("Fork")
local Sim = require(Fork:WaitForChild("Sim")) :: any
local Course = require(Fork:WaitForChild("Course")) :: any
local Tuning = require(Fork:WaitForChild("Tuning")) :: any
local House = require(Fork:WaitForChild("House")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local Verify = require(script.Parent:WaitForChild("Verify")) :: any
local Observe = require(script.Parent:WaitForChild("Observe")) :: any

local Profile = {}

export type Session = { [string]: any }

function Profile.defaults(): { [string]: any }
	local settings = {}
	for k, s in Config.Settings do
		settings[k] = s.default
	end
	return {
		v = Config.Version,
		gen = 0,
		free = false,
		turnSeen = false,
		turnDone = false,
		cakesEaten = {},
		pose = nil,
		bestHeight = 0,
		verifiedBest = 0,
		verifiedRebirths = 0,
		bestSteps = 0,
		summitThisGen = false,
		gardenPlants = {},
		notesFound = {},
		fallNoteIx = {},
		crumbsThisGen = {},
		settings = settings,
		hintsSeen = {},
	}
end

local function num(v: any, lo: number, hi: number, d: number): number
	if type(v) ~= "number" or v ~= v then
		return d
	end
	return math.clamp(v, lo, hi)
end

function Profile.clamp(g: { [string]: any })
	g.gen = math.floor(num(g.gen, 0, 1e6, 0))
	g.free = g.free == true
	g.turnSeen = g.turnSeen == true
	g.turnDone = g.turnDone == true
	g.summitThisGen = g.summitThisGen == true
	g.bestHeight = num(g.bestHeight, 0, 1e5, 0)
	g.verifiedBest = num(g.verifiedBest, 0, g.bestHeight, 0)
	g.verifiedRebirths = math.floor(num(g.verifiedRebirths, 0, g.gen, 0))
	g.bestSteps = math.floor(num(g.bestSteps, 0, 2 ^ 40, 0))
	local nCakes = #House.course(g.gen).cakes
	local eaten, seen = {}, {}
	for _, i in (if type(g.cakesEaten) == "table" then g.cakesEaten else {}) do
		if type(i) == "number" and i % 1 == 0 and i >= 1 and i <= nCakes and not seen[i] then
			seen[i] = true
			table.insert(eaten, i)
		end
	end
	g.cakesEaten = eaten
	if #eaten > 0 then
		g.free = true -- the first cake frees the chair (a crash between the two saves can't strand it pinned)
	end
	if type(g.pose) ~= "table" or type(g.pose.x) ~= "number" or type(g.pose.y) ~= "number" or g.pose.x ~= g.pose.x or g.pose.y ~= g.pose.y then
		g.pose = nil
	end
	for _, k in { "gardenPlants", "notesFound", "fallNoteIx", "crumbsThisGen", "hintsSeen" } do
		if type(g[k]) ~= "table" then
			g[k] = {}
		end
	end
	local settings = if type(g.settings) == "table" then g.settings else {}
	for k, s in Config.Settings do
		local v = settings[k]
		if s.kind == "num" then
			settings[k] = num(v, s.min, s.max, s.default)
		elseif s.kind == "bool" then
			settings[k] = if type(v) == "boolean" then v else s.default
		elseif table.find(s.values, v) == nil then
			settings[k] = s.default
		end
	end
	g.settings = settings
end

function Profile.build(S: Session, epoch: number?)
	local g = S.g
	local course = House.course(g.gen)
	local opts = House.simOpts(g)
	local x, y, c, s = House.place(course, g.pose)
	opts.place = { x = x, y = y, c = c, s = s }
	opts.shaft = House.shaft()
	opts.now = S.now
	opts.epoch = epoch
	opts.onBlock = S.onBlock
	local run = Verify.new(course, opts)
	local sim = run.sim
	local allEaten = #g.cakesEaten >= sim.nCakes
	if allEaten and not g.turnDone then
		sim.frozen, sim.frozenAt = 1, sim.stepN -- the turn wasn't finished: it plays again
	end
	S.run, S.course = run, course
	S.prev = { pinned = sim.pinned, frozen = sim.frozen, cakes = {} }
	for i = 1, sim.nCakes do
		S.prev.cakes[i] = sim.cakes[(i - 1) * 8 + 5]
	end
	local rest, dx = House.restOf(course, sim.cx, sim.cy)
	S.lastRest = { restId = rest and rest.id, dx = dx, x = sim.cx, y = sim.cy, c = sim.cc, s = sim.cs }
	S.zone = Course.zoneAt(sim.cy - Tuning.RestHeight)
	S.zonesSeen = { [S.zone] = true }
	S.stay = false
	S.climb = nil
end

function Profile.open(id: number, g: { [string]: any }, now: number, emit: (any) -> ()): Session
	Profile.clamp(g)
	local pose = g.pose
	local S: Session = {
		id = id,
		g = g,
		now = now,
		emit = emit,
		phase = "Loading",
		trusted = if pose then pose.trusted ~= false else true,
		trustY = if pose and type(pose.trustY) == "number" then pose.trustY else 0,
		climb = nil,
		climbAllowed = false,
		restDirty = false,
		saveDue = false,
		saveNow = false,
		lastSave = now,
		wig = { samples = {}, inputs = {} },
		plantingUntil = nil,
		summitTrusted = false,
		lastReset = -math.huge,
	}
	S.onBlock = function()
		Observe.block(S)
	end
	Profile.build(S)
	local sim = S.run.sim
	-- a Fastest Climb only starts in a session that also saw the turn (decision 12: no rejoin mid-climb)
	S.climbAllowed = not g.turnDone
	if pose and sim.cy - Tuning.RestHeight >= Config.Back.MinHeight then
		S.back = math.floor(sim.cy - Tuning.RestHeight)
	end
	S.phase = Observe.phaseOf(S)
	return S
end

function Profile.write(S: Session)
	local g = S.g
	local r = S.lastRest
	g.pose = {
		restId = r.restId,
		dx = r.dx,
		x = r.x,
		y = r.y,
		c = r.c,
		s = r.s,
		trusted = S.trusted,
		trustY = S.trustY,
	}
end

local function restPose(S: Session, rest: any, x: number)
	S.lastRest = { restId = rest.id, dx = x - rest.x0, x = x, y = rest.y + Tuning.RestHeight, c = 1, s = 0 }
end

function Profile.leave(S: Session, now: number)
	local run = S.run
	if not run then
		return
	end
	local sim = run.sim
	local sp = math.sqrt(sim.cvx * sim.cvx + sim.cvy * sim.cvy)
	local resting = sim.chairTouch == 1 and sp < Verify.SaveSpeed and sim.dug == 0
	if sim.frozen ~= 0 or S.phase == "Planting" then
		-- the turn, the summit or the seed: the pose is where the sim stands
		local rest, dx = House.restOf(S.course, sim.cx, sim.cy)
		if rest then
			S.lastRest = { restId = rest.id, dx = dx, x = sim.cx, y = sim.cy, c = sim.cc, s = sim.cs }
		end
	elseif Verify.lag(run, now) > Verify.LeaveLagMax then
		-- input withheld: the unseen time counts as a fall from the last rest
		local r = S.lastRest
		local c = Course.catcherBelow(S.course, r.x, r.y)
		if c then
			restPose(S, c, r.x)
		end
	elseif sim.dug == 1 or resting then
		-- keep the last rest (a dig is not a rest; the last rest is)
		if resting then
			local rest, dx = House.restOf(S.course, sim.cx, sim.cy)
			if rest then
				S.lastRest = { restId = rest.id, dx = dx, x = sim.cx, y = sim.cy, c = sim.cc, s = sim.cs }
			end
		end
	else
		-- moving: where the chair would land (decision 10)
		local land = Verify.landing(run)
		local rest = nil
		if land.rested then
			rest = House.restOf(S.course, land.x, land.y)
		end
		rest = rest or Course.catcherBelow(S.course, land.x, land.y)
		if rest then
			restPose(S, rest, land.x)
		end
	end
	Profile.write(S)
end

function Profile.sync(S: Session): { [string]: any }
	local g = S.g
	local run = S.run
	return {
		phase = S.phase,
		gen = g.gen,
		cp = Sim.checkpoint(run.sim),
		block = run.block,
		epoch = run.epoch,
		casual = run.casual,
		cakesEaten = table.clone(g.cakesEaten),
		turnSeen = g.turnSeen,
		turnDone = g.turnDone,
		free = g.free,
		bestHeight = g.bestHeight,
		verifiedBest = g.verifiedBest,
		verifiedRebirths = g.verifiedRebirths,
		bestSteps = if g.bestSteps > 0 then g.bestSteps else nil,
		settings = table.clone(g.settings),
		hintsSeen = table.clone(g.hintsSeen),
		back = S.back,
	}
end

return Profile
