--!strict
-- Hub (private to Game): the Hub remote's actions (design/contract.md 6.3), the ProfileView and the player
-- attributes derived from saved data. Every successful mutating action returns the new profile and sends `Profile`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Protocol = require(ReplicatedStorage.Shared.Protocol)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Hub = {}
local O = Config.Onboarding

function Hub.refreshAttrs(ps: PState)
	local d = ps.data
	Registry.setAttr(ps, "DataSaves", ps.canSave)
	Registry.setAttr(ps, "GamesPlayed", d.gamesPlayed or 0)
	Registry.setAttr(ps, "Game1", (d.gamesPlayed or 0) == 0)
	Registry.setAttr(ps, "Best", d.bestScore or 0)
	Registry.setAttr(ps, "Fossils", d.fossils or 0)
	Registry.setAttr(ps, "OrbSkin", d.equippedOrb)
	Registry.setAttr(ps, "Trail", d.equippedTrail)
	if not ps.run then
		Registry.setAttr(ps, "Ability", if type(d.equippedAbility) == "string" then d.equippedAbility else "")
	end
	Registry.setAttr(ps, "Lanterns", d.lanterns or 0)
	if Sys.Collection then
		Sys.Collection.refreshAttrs(ps)
	end
end

local function averages(d: { [string]: any }): (number?, number?, number?)
	local n = #d.recentGames
	if n == 0 then
		return nil, nil, nil
	end
	local f, s, c = 0, 0, 0
	for _, g in d.recentGames do
		f += g.fossils
		s += g.score
		c += g.catches
	end
	return f / n, s / n, c / n
end

function Hub.profile(ps: PState): Protocol.ProfileView
	local d = ps.data
	local gp = d.gamesPlayed or 0
	local avgF, avgS, avgC = averages(d)
	local nextGoal = Sys.NextGoal.pick({
		gamesPlayed = gp,
		fossils = d.fossils or 0,
		owned = d.owned,
		index = d.index,
		stars = d.stars,
		best = d.bestScore or 0,
		cycleLeft = Sys.Cycle.cycleLeft(),
		cyclePoints = ps.cyclePoints,
		medal = ps.medal,
		avgFossils = avgF,
		avgScore = avgS,
		catchesPerGame = avgC,
	})
	return {
		fossils = d.fossils or 0,
		best = d.bestScore or 0,
		gamesPlayed = gp,
		dataSaves = ps.canSave,
		index = table.clone(d.index),
		stars = table.clone(d.stars),
		companions = table.clone(d.companions),
		squadPct = math.floor(Sys.Collection.squadPct(d) * 100 + 0.5),
		owned = table.clone(d.owned),
		equippedOrb = d.equippedOrb,
		equippedTrail = d.equippedTrail,
		equippedAbility = if type(d.equippedAbility) == "string" then d.equippedAbility else "",
		lanterns = d.lanterns or 0,
		streak = Sys.Daily.streakView(d),
		challenges = Sys.Daily.views(d),
		challengesResetAt = Sys.Daily.resetAt(),
		nextGoal = nextGoal,
		friendBoostPct = Sys.Social.pct(ps),
		unlocked = {
			shop = gp >= O.ShopStage,
			streak = gp >= O.StreakStage,
			invite = gp >= O.InviteStage,
			challenges = gp >= O.ChallengesStage,
			lantern = gp >= O.LanternStage,
			cycleBar = gp + 1 >= O.CycleBarGame,
			autoReplay = gp >= O.AutoReplayStage,
		},
	}
end

function Hub.sendProfile(ps: PState)
	Net.send(ps, "Profile", { profile = Hub.profile(ps) })
end

local function loadedEnough(ps: PState): boolean
	return ps.loaded or Clock.now() - ps.joinedAt >= Config.Data.LoadTimeout
end

local function result(ps: PState, ok: boolean, reason: string?, mutated: boolean): Protocol.HubResult
	if ok and mutated then
		local prof = Hub.profile(ps)
		Net.send(ps, "Profile", { profile = prof })
		return { ok = true, profile = prof }
	end
	return { ok = ok, reason = reason }
end

function Hub.handle(ps: PState, action: string, arg: any): Protocol.HubResult
	Sys.TableRules.markInput(ps)
	if action == "Profile" then
		if not loadedEnough(ps) then
			return { ok = false, reason = "NotLoaded" }
		end
		Sys.Daily.refreshIfNewDay(ps)
		return { ok = true, profile = Hub.profile(ps) }
	end
	if not loadedEnough(ps) then
		return { ok = false, reason = "NotLoaded" }
	end
	if action == "Play" then
		-- rev 4: a late entry into the running round (contract 16.1/16.3)
		local ok, why, nextAt = Sys.Cycle.requestEntry(ps)
		return { ok = ok, reason = why, nextAt = nextAt }
	elseif action == "Lobby" then
		-- quit while alive counts as Out; then the avatar goes to the terrace with the personal results card
		if ps.run then
			Sys.TableRules.endGame(ps, "Quit")
		end
		ps.inLobby = true
		Registry.setAttr(ps, "InLobby", true)
		Registry.placeAvatar(ps, true)
		Sys.Cycle.sendPersonalResults(ps)
		return { ok = true }
	elseif action == "Buy" then
		if type(arg) ~= "string" then
			return { ok = false, reason = "BadArg" }
		end
		local ok, why = Sys.Shop.buy(ps, arg)
		return result(ps, ok, why, true)
	elseif action == "Equip" then
		if type(arg) ~= "string" then
			return { ok = false, reason = "BadArg" }
		end
		local ok, why = Sys.Shop.equip(ps, arg)
		return result(ps, ok, why, true)
	elseif action == "SetCompanions" then
		local ok, why = Sys.Collection.setCompanions(ps, arg)
		return result(ps, ok, why, true)
	elseif action == "ClaimStreak" then
		local ok, why = Sys.Daily.claimStreak(ps)
		return result(ps, ok, why, true)
	elseif action == "Invite" then
		return { ok = true }
	end
	return { ok = false, reason = "BadArg" }
end

return Hub
