--!strict
--[[
	Game/Flow: the player's actions and timed transitions (contract 3, 4). Owner: gameplay-engineer. Pure.
	The phases themselves follow the sim (Observe); Flow only moves the chair or rebuilds the sim, and always tells the
	client with { kind = "Restart", cp, block, epoch, gen, why } (the client snaps to it).

	Flow.restart(S, why, x, y, c?, s?)     Verify.place on the server sim + the Restart event
	Flow.afterSubmit(S)                    a glitch flagged by Observe: back to the last rest
	Flow.reset(S, now): (boolean, string?) ResetClimb: the hearth floor, free, trusted, a new climb may start
	Flow.wiggle(S): (boolean, string?)     WIGGLE: still for Config.Wiggle.Window s while the input changed: the rest
	                                       below the chair (never higher)
	Flow.plant(S, now)                     after the kit's Prestige reset (Game/Rebirth): Planting for PlantingTime
	Flow.tick(S, now)                      ends Planting: a new pinned sim for the next generation, Prologue
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fork = Shared:WaitForChild("Fork")
local Course = require(Fork:WaitForChild("Course")) :: any
local Sim = require(Fork:WaitForChild("Sim")) :: any
local House = require(Fork:WaitForChild("House")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local Verify = require(script.Parent:WaitForChild("Verify")) :: any
local Observe = require(script.Parent:WaitForChild("Observe")) :: any
local Profile = require(script.Parent:WaitForChild("Profile")) :: any

local Flow = {}

local function emitRestart(S: any, why: string, v: any)
	S.emit({ kind = "Restart", cp = v.correction, block = v.block, epoch = v.epoch, gen = S.g.gen, why = why })
end

function Flow.restart(S: any, why: string, x: number, y: number, c: number?, s: number?)
	local v = Verify.place(S.run, x, y, c or 1, s or 0)
	local sim = S.run.sim
	S.prev.pinned, S.prev.frozen = sim.pinned, sim.frozen
	local rest, dx = House.restOf(S.course, sim.cx, sim.cy)
	S.lastRest = { restId = rest and rest.id, dx = dx, x = sim.cx, y = sim.cy, c = sim.cc, s = sim.cs }
	S.restDirty = true
	table.clear(S.wig.samples)
	if S.climb then
		S.climb.clean = false
	end
	emitRestart(S, why, v)
end

function Flow.afterSubmit(S: any)
	if S.pendingGlitch then
		S.pendingGlitch = false
		local x, y = House.place(S.course, S.lastRest)
		Flow.restart(S, "glitch", x, y)
	end
end

function Flow.reset(S: any, now: number): (boolean, string?)
	if S.phase ~= "Climb" and S.phase ~= "Summit" then
		return false, "phase"
	end
	if now - S.lastReset < Config.ResetEvery then
		return false, "limited"
	end
	S.lastReset = now
	local sim = S.run.sim
	sim.frozen = 0
	if (sim.rules // 2) % 2 == 0 then
		sim.rules += 2 -- the summit can be reached again
	end
	S.stay = false
	S.trusted, S.trustY = true, 0
	local start = S.course.chair
	Flow.restart(S, "reset", start.x, start.y)
	S.climb, S.climbAllowed = nil, true
	Observe.setPhase(S, Observe.phaseOf(S))
	return true
end

function Flow.wiggle(S: any): (boolean, string?)
	if S.phase ~= "Climb" then
		return false, "phase"
	end
	local W = Config.Wiggle
	local samples = S.wig.samples
	if #samples < W.Window then
		return false, "moving"
	end
	local sim = S.run.sim
	local inputs = 0
	for _, p in samples do
		if (p.x - sim.cx) ^ 2 + (p.y - sim.cy) ^ 2 > W.Move * W.Move then
			return false, "moving"
		end
		inputs += p.n
	end
	if inputs < W.MinInputBlocks then
		return false, "idle"
	end
	local rest = Course.restBelow(S.course, sim.cx, sim.cy)
	if not rest then
		return false, "none"
	end
	local x, y = House.place(S.course, { restId = rest.id, dx = sim.cx - rest.x0 })
	Flow.restart(S, "wiggle", x, y)
	return true
end

function Flow.plant(S: any, now: number)
	S.phase = "Planting"
	S.emit({ kind = "Phase", phase = "Planting" })
	S.plantingUntil = now + Config.PlantingTime
	S.climb, S.stay = nil, false
end

function Flow.tick(S: any, now: number)
	if S.phase == "Planting" and S.plantingUntil and now >= S.plantingUntil then
		S.plantingUntil = nil
		S.trusted, S.trustY = true, 0
		S.phase = "Loading"
		Profile.build(S, S.run.epoch + 1)
		S.climbAllowed = true
		local run = S.run
		emitRestart(S, "rebirth", { correction = Sim.checkpoint(run.sim), block = run.block, epoch = run.epoch })
		Observe.setPhase(S, Observe.phaseOf(S))
	end
end

return Flow
