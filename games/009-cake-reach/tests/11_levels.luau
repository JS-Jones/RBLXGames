--!strict
-- 11_levels: every level builds on the plane with no spawn overlaps, the cake supported; LoadLevel swaps the room;
-- the medal rules; the saved progress rule (validation, only open levels, best medals kept, next level opens).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)
local Levels = require(RS.Shared.Sim.Levels)
local Progress = require(game.ServerScriptService.Server.Game.Progress)

local function rootOf(p: Instance, folder: Instance): Instance
	local cur: Instance = p
	while cur.Parent and cur.Parent ~= folder do
		cur = cur.Parent :: Instance
	end
	return cur
end

test("every level builds cleanly and LoadLevel swaps the room", function()
	local s = Session.new(workspace, Config)
	for n = 1, Levels.Count do
		s:LoadLevel(n)
		expect(s.level == n and s.state == "play", "level " .. n .. " loaded")
		local bad = {}
		for _, d in s.folder:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide and not d.Anchored then
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { s.folder }
				for _, o in workspace:GetPartsInPart(d, op) do
					if o.CanCollide and rootOf(o, s.folder) ~= rootOf(d, s.folder) then
						local pair = rootOf(d, s.folder).Name .. "/" .. d.Name .. " x " .. rootOf(o, s.folder).Name .. "/" .. o.Name
						if not (string.find(pair, "Hand") and string.find(pair, "Chair")) then
							table.insert(bad, pair)
						end
					end
				end
			end
		end
		print(string.format("level %d %s: %d props, overlaps %s", n, Levels.List[n].name, #s.folder:GetChildren(), if #bad == 0 then "none" else table.concat(bad, ", ")))
		expect(#bad == 0, "level " .. n .. " spawn overlaps")
		expect(not s:CakeOnFloor(), "level " .. n .. " cake supported")
		for _, l in s.locks do
			expect(math.abs(l.att.WorldPosition.Z - Config.PlaneZ) < 1e-3, "on the plane")
		end
	end
	s:LoadLevel(2)
	expect(#s:FindAll("Teacup") >= 7, "level 2 has the cup towers")
	s:LoadLevel(3)
	expect(s:Find("CakeStand") ~= nil and s:Find("Plate") == nil, "level 3: the cake on a stand")
	s:LoadLevel(4)
	expect(s:Find("Rug") == nil and (s:Find("Table") :: Model):FindFirstChild("Castors") ~= nil, "level 4: bare boards, a table on wheels")
	s:LoadLevel(5)
	expect(s:Find("Table") == nil and s:Find("Basket") ~= nil, "level 5: the basket, no table")
	local pulls = s.attempt.pulls
	s.rig.onGrab(s:Find("Fork") :: Model)
	expect(s.attempt.pulls == pulls + 1, "level 5: picking up the fork counts as a go")
	s:Step(1 / 60)
	expect(s.state == "play", "level 5 steps without a table or a rug")
	s:LoadLevel(6)
	expect(s:Find("CakeStand") ~= nil and #s:FindAll("Teacup") == 3, "level 6: the stand and a tower")
	local Content = require(RS.Shared.Content)
	for n, lv in Levels.List do
		expect(Content.Levels[n].Name == lv.name and Content.Levels[n].Par == lv.par, "level " .. n .. " name and par match Content")
	end
	s:LoadLevel(99)
	expect(s.level == Levels.Count, "clamped")
	s:Destroy()
end)

test("medals", function()
	local a = { pulls = 3, catches = 2, smashes = 0, cupGrabs = 0, tiltMax = 5, tableStartX = -7.6, tableX = -1, tableMoved = 6.6 }
	local m = Levels.Medals(1, a, Config)
	expect(m.served and m.tidy and m.steady and not m.sneaky, "level 1 by the hook")
	a.catches = 0
	expect(Levels.Medals(1, a, Config).sneaky, "level 1 by the rug is sneaky")
	a.smashes = 1
	expect(not Levels.Medals(2, a, Config).tidy and not Levels.Medals(2, a, Config).sneaky, "a smash: not tidy")
	a.smashes, a.pulls = 0, 9
	expect(not Levels.Medals(2, a, Config).steady and Levels.Medals(2, a, Config).sneaky, "over par; china untouched")
	a.tableMoved = 1
	expect(Levels.Medals(3, a, Config).sneaky, "level 3 straight off the stand")
	a.spears = 0
	expect(not Levels.Medals(4, a, Config).sneaky and not Levels.Medals(5, a, Config).sneaky, "4 and 5 the plain way")
	a.pulls, a.spears = 1, 1
	expect(Levels.Medals(4, a, Config).sneaky and Levels.Medals(5, a, Config).sneaky, "one tug; skewered")
end)

test("saved progress: validated, open levels only, best kept, next opens", function()
	local save = { unlocked = 1, levels = {} }
	local good = { served = true, tidy = false, steady = true, sneaky = false }
	expect(not Progress.Apply(save, 2, good, 3, 3), "a locked level is refused")
	expect(not Progress.Apply(save, 1.5, good, 3, 3), "a bad level is refused")
	expect(not Progress.Apply(save, 1, { served = false }, 3, 3), "an unserved result is refused")
	expect(not Progress.Apply(save, 1, good, -1, 3), "bad pulls refused")
	expect(not Progress.Apply(save, 1, { served = true, tidy = "yes" }, 3, 3), "bad medal refused")
	expect(Progress.Apply(save, 1, good, 5, 3) and save.unlocked == 2, "level 1 served opens level 2")
	expect(Progress.Apply(save, 1, { served = true, tidy = true }, 7, 3), "again")
	local l1 = save.levels["1"]
	expect(l1.tidy and l1.steady and l1.bestPulls == 5, "best of every medal kept")
	expect(Progress.Apply(save, 2, good, 4, 3) and Progress.Apply(save, 3, good, 4, 3), "2 and 3")
	expect(save.unlocked == 3, "never past the last level")
end)
