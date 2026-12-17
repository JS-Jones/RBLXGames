--!strict
--[[
	Game: Rock Tycoon server wiring (owner: gameplay-engineer; design/contract.md §5, §9).
	Phase 3 bootstrap: the systems (Pads, Mining, Factory, Belt, Carry, Balls, Board ...) are added in 4A.

	Game.Start(): ()   idempotent
]]

local Game = {}

local started = false

function Game.Start()
	if started then
		return
	end
	started = true
end

return Game
