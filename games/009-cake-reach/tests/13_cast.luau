--!strict
-- 13_cast: who may sit in the chair (3 levels served opens Prudence), what the server accepts, and the picker's row.
local RS = game:GetService("ReplicatedStorage")
local Cast = require(RS.Shared.Cast)
local Content = require(RS.Shared.Content)

local function served(n: number, pick: any?): any
	local p = { unlocked = n + 1, levels = {}, character = pick }
	for i = 1, n do
		p.levels[tostring(i)] = { served = true }
	end
	return p
end

test("unlock rule", function()
	expect(Cast.Open("Mortimer", nil), "Mortimer is always open")
	expect(not Cast.Open("Prudence", served(2)), "two levels: not yet")
	expect(Cast.Open("Prudence", served(3)) == Cast.Ready("Prudence"), "three levels: open once the model is in")
	expect(not Cast.Open("Nobody", served(6)) and not Cast.Open(7, served(6)), "unknown ids refused")
	expect(Cast.Of(served(1, "Prudence")) == "Mortimer", "a locked pick falls back to Mortimer")
	expect(Cast.Of(served(3, { 1 })) == "Mortimer", "a broken save falls back")
	if Cast.Ready("Prudence") then
		expect(Cast.Of(served(3, "Prudence")) == "Prudence", "the saved pick")
	end
	for _, c in Cast.List do
		expect((Content.Cast :: any)[c.id] ~= nil, c.id .. " has a name and lines")
	end
end)
