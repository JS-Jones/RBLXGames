--!strict
--[[
	Cast: who can sit in the chair, and how each one is unlocked (pure; server and client use the same rule).
	Cast.List: { { id, need, count } }         in unlock order; need = "served" (levels), "smashes" or "drops" (lifetime)
	Cast.Have(need, progress): number          how far the player is
	Cast.Ready(id): boolean                    is this character's model in the game (Shared.Models.<id>)?
	Cast.Served(progress): number              levels Served in a progress save
	Cast.Open(id, progress): boolean           may this player use the character?
	Cast.Of(progress): string                  the saved pick, if it's still allowed, otherwise Mortimer
	Names and lines are in Content.Cast[id].
]]
local Cast = {}

Cast.List = {
	{ id = "Mortimer", need = "served", count = 0 },
	{ id = "Prudence", need = "served", count = 2 },
	{ id = "Pip", need = "served", count = 6 },
	{ id = "Yuzu", need = "served", count = 11 },
	{ id = "Dolores", need = "served", count = 12 },
	{ id = "Bartleby", need = "served", count = 13 },
}

local function find(id: any): { id: string, need: string, count: number }?
	for _, c in Cast.List do
		if c.id == id then
			return c
		end
	end
	return nil
end

function Cast.Ready(id: string): boolean
	local models = script.Parent and script.Parent:FindFirstChild("Models")
	return models ~= nil and models:FindFirstChild(id) ~= nil
end

function Cast.Served(progress: any): number
	local n = 0
	for _, l in (progress and progress.levels) or {} do
		if type(l) == "table" and l.served == true then
			n += 1
		end
	end
	return n
end

function Cast.Have(need: string, progress: any): number
	if need == "served" then
		return Cast.Served(progress)
	end
	local v = progress and progress[need]
	return if type(v) == "number" and v == v then v else 0
end

function Cast.Open(id: any, progress: any): boolean
	local c = find(id)
	return c ~= nil and Cast.Ready(c.id) and Cast.Have(c.need, progress) >= c.count
end

function Cast.Of(progress: any): string
	local id = progress and progress.character
	return if type(id) == "string" and Cast.Open(id, progress) then id else "Mortimer"
end

return Cast
