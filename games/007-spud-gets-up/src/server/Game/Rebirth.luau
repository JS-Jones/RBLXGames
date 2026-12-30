--!strict
--[[
	Game/Rebirth: PLANT ME (gdd 8). Owner: gameplay-engineer. Pure. The kit's Prestige runs it as its reset hook;
	Flow.plant then plays Planting and Flow.tick builds the next generation's pinned sim at the hearth.

	Rebirth.allowed(S): string?        nil when PLANT ME may run (phase Summit), else the reason ("busy")
	Rebirth.reset(S, g)                the next generation in the blob:
	    resets: gen + 1, pose (hearth, pinned), free, cakesEaten, turnDone, summitThisGen, crumbsThisGen
	    keeps:  bestHeight, verifiedBest, bestSteps, notesFound, gardenPlants (+ this variety), settings, turnSeen
	    verifiedRebirths + 1 only if the summit was reached verified and trusted (the Rebirths board reads it)
]]

local Rebirth = {}

function Rebirth.allowed(S: any): string?
	if not S or S.phase ~= "Summit" then
		return "busy"
	end
	return nil
end

function Rebirth.reset(S: any, g: { [string]: any })
	table.insert(g.gardenPlants, g.gen % 5)
	if S.summitTrusted then
		g.verifiedRebirths += 1
	end
	g.gen += 1
	g.free = false
	g.cakesEaten = {}
	g.turnDone = false
	g.summitThisGen = false
	g.crumbsThisGen = {}
	g.pose = nil
	S.summitTrusted = false
end

return Rebirth
