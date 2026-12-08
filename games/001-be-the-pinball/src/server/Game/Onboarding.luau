--!strict
-- Onboarding (rev 4, gdd 26.11): game 1 is reduced to one-time client prompts on the account's first round, a 15 s
-- save on the first ball ever (TableRules) and the wide first skill shot. The tutorial ghost, the GROW flask, the Rex
-- Echo and the staged hubs are cut: every panel is open from the first visit. This module keeps the stage counter
-- and the Game1 / GamesPlayed attributes in sync after each round entry.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState
type GameRun = Registry.GameRun

local Onboarding = {}
local O = Config.Onboarding

function Onboarding.stage(ps: PState): number
	return ps.data.gamesPlayed or 0
end

-- After a finished round entry.
function Onboarding.afterGame(ps: PState, _run: GameRun, prevStage: number)
	local stage = Onboarding.stage(ps)
	if stage == prevStage then
		return
	end
	Registry.setAttr(ps, "GamesPlayed", stage)
	Registry.setAttr(ps, "Game1", stage == 0)
	-- the first-round LANTERN gift stays (LanternStage is 0, so it comes with the first finished round)
	if prevStage <= O.LanternStage and stage > O.LanternStage and Sys.Lantern then
		Sys.Lantern.give(ps, 1, "Onboarding")
	end
	if prevStage == 0 then
		Net.send(ps, "OnboardStep", { stage = stage })
	end
end

return Onboarding
