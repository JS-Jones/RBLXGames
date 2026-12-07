--!strict
-- Onboarding: the server side of the scripted first game and the staged unlocks (GDD 17.5, 18; contract 5.3, 6.2).
-- The beats run on the client (Hunt/Tutorial); each reward is validated here once per account.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)
local Clock = require(script.Parent.Clock)

type PState = Registry.PState
type GameRun = Registry.GameRun

local Onboarding = {}
local O = Config.Onboarding

function Onboarding.stage(ps: PState): number
	return ps.data.gamesPlayed or 0
end

local function inTutorial(ps: PState): boolean
	local run = ps.run
	return ps.attrs.Game1 == true
		and run ~= nil
		and run.game1
		and (ps.data.gamesPlayed or 0) == 0
		and not ps.data.tutorialEchoDone
end

function Onboarding.tryTutorialCatch(ps: PState, gx: number, gy: number, x: number, y: number, _t: number): (boolean, string?)
	if not inTutorial(ps) or ps.tutorial.catchDone then
		return false, "Done"
	end
	if gy < Config.Ghost.MinWaypointY or gy > 260 or not Geo.inBounds(gx, gy) then
		return false, "BadArg"
	end
	local d = math.sqrt((x - gx) ^ 2 + (y - gy) ^ 2)
	if d > O.TutorialGhostBody + Track.claimRadius(ps) + O.ValidationSlack then
		return false, "Far"
	end
	ps.tutorial.catchDone = true
	-- The tutorial ghost is a Bone Raptor (Rare).
	Sys.Ghosts.creditCatch(ps, "Raptor", 3, gx, gy, false, 0, true)
	Net.send(ps, "TutorialAck", { step = "Catch", ok = true })
	return true, nil
end

function Onboarding.tryTutorialGrow(ps: PState, x: number, y: number, _t: number): (boolean, string?)
	if not inTutorial(ps) or not ps.tutorial.catchDone or ps.tutorial.growDone then
		return false, "Done"
	end
	if not Geo.inBounds(x, y) then
		return false, "BadArg"
	end
	ps.tutorial.growDone = true
	ps.tutorial.growAt = Clock.now()
	Sys.Potions.applySize(ps, "Grow", O.TutorialGrowTime)
	Net.send(ps, "TutorialAck", { step = "Grow", ok = true })
	return true, nil
end

function Onboarding.tryEchoBonk(ps: PState, ex: number, ey: number, x: number, y: number, _t: number): (boolean, string?)
	if not inTutorial(ps) then
		return false, "Done"
	end
	if ps.size ~= "Giant" then
		return false, "Size"
	end
	local d = math.sqrt((x - ex) ^ 2 + (y - ey) ^ 2)
	if d > Config.Ball.GiantRadius + O.EchoBonkBody + O.ValidationSlack then
		return false, "Far"
	end
	ps.data.tutorialEchoDone = true
	Score.add(ps, Config.Rex.EchoPoints, "EchoBonk", { echo = true, noMult = true, noSurge = true, x = ex, y = ey })
	Net.send(ps, "TutorialAck", { step = "Echo", ok = true })
	if Sys.TableRules then
		Sys.TableRules.endGame1Kickbacks(ps)
	end
	return true, nil
end

-- After a finished game: the staged unlocks (hub 1-3).
function Onboarding.afterGame(ps: PState, _run: GameRun, prevStage: number)
	local stage = Onboarding.stage(ps)
	if stage == prevStage then
		return
	end
	Registry.setAttr(ps, "GamesPlayed", stage)
	Registry.setAttr(ps, "Game1", stage == 0)
	if stage <= O.LanternStage then
		Net.send(ps, "OnboardStep", { stage = stage })
	end
	if prevStage < O.ShopStage and stage >= O.ShopStage then
		Net.send(ps, "ShopUnlocked", {})
	end
	if prevStage < O.LanternStage and stage >= O.LanternStage then
		Sys.Lantern.give(ps, 1, "Onboarding")
	end
end

return Onboarding
