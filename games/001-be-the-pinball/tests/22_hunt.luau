--!strict
-- 22_hunt: ghost reveal and catch scoring through Game.Test (contract 6.2 RevealRequest / GhostCatch), in a rev-4 round.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys
-- The always-on Rex (S2) stalks and gulps; these tests cover other rules, so its step is off here (24_s2 covers it).
local rexStep = Sys.Rex.step
Sys.Rex.step = function(_dt: number) end

local GX, GY = 40, 130

local function setup(): (any, number)
	T.Init({ seed = 3, ambient = false })
	local ps = T.AddFake({ name = "Hunter", gamesPlayed = 5 })
	T.StartGame(ps)
	T.PlaceRex(85, 300, false) -- parked and paused away from the hunt
	T.Report(ps, -40, 90, 0, 0, "Play") -- far from the ghost
	local id = T.SpawnGhost({ species = "Raptor", tier = 2, x = GX, y = GY })
	T.ClearOutbox(ps)
	return ps, id
end

local function expectNoErrors()
	expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
end

test("SpawnGhost -> RevealRequest -> GhostCatch scores and sends GhostCatch", function()
	local ps, id = setup()
	local g = Sys.Ghosts.get(id)
	expect(g ~= nil and not g.revealed, "ghost missing or pre-revealed")
	-- catch before reveal: hidden
	local bx, by = GX - 6, GY
	T.Report(ps, bx, by, 0, 0, "Play")
	local ok, why = T.Play(ps, "GhostCatch", id, bx, by)
	expect(not ok and why == "Hidden", "catch of a hidden ghost: " .. tostring(ok) .. " " .. tostring(why))
	-- reveal request in range
	T.Report(ps, GX - 20, GY, 0, 0, "Play")
	ok, why = T.Play(ps, "RevealRequest", id, GX - 20, GY)
	expect(ok, "RevealRequest rejected: " .. tostring(why))
	expect(g.revealed, "ghost not revealed")
	local rev = T.Outbox(ps, "GhostReveal")
	expect(#rev == 1 and rev[1].payload.id == id and rev[1].payload.witness == "full", "GhostReveal event wrong")
	-- catch from too far
	T.Report(ps, GX - 30, GY, 0, 0, "Play")
	ok, why = T.Play(ps, "GhostCatch", id, GX - 30, GY)
	expect(not ok and why == "Far", "far catch: " .. tostring(why))
	-- catch at the ghost (server position)
	local scoreBefore = ps.run.score
	T.Report(ps, g.x - 6, g.y, 0, 0, "Play")
	ok, why = T.Play(ps, "GhostCatch", id, g.x - 6, g.y)
	expect(ok, "GhostCatch rejected: " .. tostring(why))
	local gc = T.Outbox(ps, "GhostCatch")
	expect(#gc == 1, "GhostCatch events " .. #gc)
	local want = math.floor(Config.Rarity[2].points * Config.Species.Raptor.pointsMult * ps.run.multiplier * Sys.Cycle.pointsMult() + 0.5)
	expect(gc[1].payload.points == want, "points " .. tostring(gc[1].payload.points) .. " want " .. want)
	expect(gc[1].payload.species == "Raptor" and gc[1].payload.tier == 2, "species/tier wrong")
	expect(type(gc[1].payload.fossils) == "number", "fossils not a number")
	expect(ps.run.score - scoreBefore == want, "score delta " .. (ps.run.score - scoreBefore))
	expect(ps.run.catches == 1, "run.catches " .. ps.run.catches)
	expect(Sys.Ghosts.get(id) == nil, "caught ghost still exists")
	expect(#T.Outbox(ps, "GhostGone") == 1, "GhostGone missing")
	-- double catch
	ok = T.Play(ps, "GhostCatch", id, g.x - 6, g.y)
	expect(not ok, "ghost caught twice")
	expectNoErrors()
end)

test("server reveals a ghost when the reported ball comes within RevealRange", function()
	local ps, id = setup()
	T.Report(ps, GX - 15, GY, 0, 0, "Play")
	T.Advance(0.2)
	local g = Sys.Ghosts.get(id)
	expect(g ~= nil and g.revealed, "ghost not revealed by the server from the ball track")
	expectNoErrors()
end)

test("RevealRequest from out of range is rejected; a later in-range request still reveals (MINOR: once-flag)", function()
	local ps, id = setup()
	local ok, why = T.Play(ps, "RevealRequest", id, -40, 90)
	expect(not ok and why == "Far", "far reveal: " .. tostring(ok) .. " " .. tostring(why))
	T.Report(ps, GX - 20, GY, 0, 0, "Play")
	ok, why = T.Play(ps, "RevealRequest", id, GX - 20, GY)
	print("[hunt] in-range RevealRequest after a far one: " .. tostring(ok) .. " " .. tostring(why))
	expect(ok, "in-range RevealRequest after a rejected far one: " .. tostring(why))
end)

test("assist: a second fake near the catch gets Assist and no points", function()
	T.Init({ seed = 4, ambient = false })
	local a = T.AddFake({ name = "A", gamesPlayed = 5 })
	local b = T.AddFake({ name = "B", gamesPlayed = 5 })
	T.StartGame(a)
	T.StartGame(b)
	T.PlaceRex(85, 300, false)
	local id = T.SpawnGhost({ species = "Trike", tier = 1, x = GX, y = GY, revealed = true })
	T.Report(b, GX + 10, GY, 0, 0, "Play")
	T.Report(a, GX - 6, GY, 0, 0, "Play")
	T.ClearOutbox(a)
	T.ClearOutbox(b)
	local bScore = b.run.score
	local ok, why = T.Play(a, "GhostCatch", id, GX - 6, GY)
	expect(ok, "catch rejected: " .. tostring(why))
	expect(#T.Outbox(b, "Assist") == 1, "no Assist for B")
	expect(b.run.score == bScore, "assist gave points")
	expect(#T.Outbox(a, "GhostCatch") == 1, "no GhostCatch for A")
	expectNoErrors()
end)

test("ambient ghosts: population fills and the ghost frame encodes for a viewer", function()
	T.Init({ seed = 5, ambient = true })
	local ps = T.AddFake({ name = "Watcher", gamesPlayed = 5 })
	T.StartGame(ps)
	T.PlaceRex(85, 300, false)
	T.Advance(3)
	local n = #Sys.Ghosts.list()
	print("[hunt] ambient ghosts after 3 s: " .. n .. " (target " .. Sys.Ghosts.targetCount() .. ")")
	expect(n >= Sys.Ghosts.targetCount(), "population below target")
	local frame = T.Frame(ps)
	expect(type(frame) == "table", "frame not decoded")
	expectNoErrors()
end)

Sys.Rex.step = rexStep
