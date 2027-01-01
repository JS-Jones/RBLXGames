--!strict
--[[
	Cast: who can sit in the chair, and how each one is unlocked (pure; server and client use the same rule).
	Cast.List: { { id, levels } }              in unlock order; `levels` = how many levels must be Served
	Cast.Ready(id): boolean                    is this character's model in the game (Shared.Models.<id>)?
	Cast.Served(progress): number              levels Served in a progress save
	Cast.Open(id, progress): boolean           may this player use the character?
	Cast.Of(progress): string                  the saved pick, if it's still allowed, otherwise Mortimer
	Names and lines are in Content.Cast[id].
]]
local Cast = {}

Cast.List = {
	{ id = "Mortimer", levels = 0 },
	{ id = "Prudence", levels = 3 },
}

local function find(id: any): { id: string, levels: number }?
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

function Cast.Open(id: any, progress: any): boolean
	local c = find(id)
	return c ~= nil and Cast.Ready(c.id) and Cast.Served(progress) >= c.levels
end

function Cast.Of(progress: any): string
	local id = progress and progress.character
	return if type(id) == "string" and Cast.Open(id, progress) then id else "Mortimer"
end

return Cast
