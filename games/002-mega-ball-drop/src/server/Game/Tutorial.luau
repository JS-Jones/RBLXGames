--!strict
--[[
	Game/Tutorial (owner: gameplay-engineer; contract §8). 4B-1 STEP 3 STUB: rev 4's tutorial (the trip 1-2 gate,
	the steered Golden thread and the forced jackpot) is built in step 5. Until then no trip is gated and no ball is
	steered; the saved `tutorial` value is kept untouched.

	Tutorial.gateOpen(P): boolean     Tutorial.allowAfk(P): boolean     Tutorial.step(dt)
]]

local Tutorial = {}

function Tutorial.gateOpen(_p: any): boolean
	return true
end

function Tutorial.allowAfk(_p: any): boolean
	return true
end

function Tutorial.step(_dt: number) end

return Tutorial
