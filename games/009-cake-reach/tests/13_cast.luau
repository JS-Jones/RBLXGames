--!strict
-- 13_cast: who may sit in the chair (answering the telephone opens Prudence), what the server accepts, and the picker's row.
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
	expect(not Cast.Open("Prudence", served(1)), "one level: not yet")
	expect(Cast.Open("Prudence", served(2)) == Cast.Ready("Prudence"), "two levels: open once the model is in")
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

test("lifetime counts and the Fewest Pulls score", function()
	expect(Cast.Have("smashes", { smashes = 12 }) == 12 and Cast.Have("drops", {}) == 0, "counts")
	expect(not Cast.Open("Pip", served(5)), "five scenes: not yet")
	expect(Cast.Open("Pip", served(6)) == Cast.Ready("Pip"), "Pip's delivery served")
	expect(Cast.Open("Yuzu", served(10)) == Cast.Ready("Yuzu"), "the window shut")
	local Progress = require(game.ServerScriptService.Server.Game.Progress)
	local save: any = { unlocked = 3, levels = { ["1"] = { served = true, bestPulls = 3 }, ["2"] = { served = true, bestPulls = 4 } } }
	expect(Progress.PullsTotal(save, 3) == 0, "no score until every level is served")
	save.levels["3"] = { served = true, bestPulls = 0 }
	expect(Progress.PullsTotal(save, 3) == 7, "the sum of the best pulls")
	local Store = require(RS.Lib.Kit.Server.Store) :: any
	local Handles = require(RS.Lib.Kit.Server.Handles) :: any
	local h = Handles.fake and Handles.fake("Tally") or nil
	if h then
		Store.loadFake(h)
		expect(not Progress.Tally(h, 21, true) and not Progress.Tally(h, 1.5, true) and not Progress.Tally(h, 1, "yes"), "bad tallies refused")
		expect(Progress.Tally(h, 7, true), "a try counted")
		expect(not Progress.Tally(h, 7, true), "one a second")
		local p = Progress.Get(h)
		expect(p.smashes == 7 and p.drops == 1, "7 smashes, 1 drop")
		Store.releaseFake(h)
	end
end)

test("the board's text", function()
	local Picker = require(game.StarterPlayer.StarterPlayerScripts.Client.Show.Picker) :: any
	local empty = Picker.BoardText({}, 0)
	expect(string.find(empty, Content.Board.Empty, 1, true) ~= nil, "empty board says so")
	local t = Picker.BoardText({ { rank = 1, name = "Ann", score = 21 } }, 30)
	expect(string.find(t, "1. Ann  21", 1, true) ~= nil and string.find(t, "30", 1, true) ~= nil, t)
end)
