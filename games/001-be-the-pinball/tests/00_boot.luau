--!strict
-- 00_boot: every shared and server Game/World module loads; World.Build() is idempotent and within budget.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local function requireAll(root: Instance, label: string)
	local failed = {}
	local n = 0
	local list = { root }
	for _, d in root:GetDescendants() do
		table.insert(list, d)
	end
	for _, d in list do
		if d:IsA("ModuleScript") then
			n += 1
			local ok, err = pcall(require, d)
			if not ok then
				table.insert(failed, d:GetFullName() .. ": " .. tostring(err))
			end
		end
	end
	print(string.format("[boot] %s: %d modules, %d failed", label, n, #failed))
	expect(n > 0, label .. ": no modules found")
	expect(#failed == 0, label .. " failed: " .. table.concat(failed, " | "))
end

test("require every module in ReplicatedStorage.Shared", function()
	requireAll(RS.Shared, "Shared")
end)

test("require every module in ReplicatedStorage.Lib", function()
	requireAll(RS.Lib, "Lib")
end)

test("require every module in Server.Game", function()
	requireAll(SSS.Server.Game, "Server.Game")
end)

test("require every module in Server.World", function()
	requireAll(SSS.Server.World, "Server.World")
end)

test("World.Build: anchors, table pieces, budget, idempotent", function()
	local World = require(SSS.Server.World)
	local t0 = os.clock()
	local w1 = World.Build()
	local buildMs = (os.clock() - t0) * 1000
	local parts1 = World.PartCount()
	local w2 = World.Build()
	local parts2 = World.PartCount()
	print(string.format("[boot] World.Build %.0f ms, %d parts (second call %d)", buildMs, parts1, parts2))
	expect(w1 == w2, "second Build returned a different model")
	expect(parts1 == parts2, "part count changed on second Build")
	local worlds = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			worlds += 1
		end
	end
	expect(worlds == 1, "workspace has " .. worlds .. " World models")
	expect(parts1 <= 4500, "World has " .. parts1 .. " parts (> 4500)")

	local anchors = w1:FindFirstChild("Anchors")
	expect(anchors ~= nil, "World.Anchors missing")
	local missing = {}
	local names = { "TableOrigin", "Spawn", "CharacterPark", "HubCameraA", "HubCameraB", "IntroPath", "NestRoom",
		"NestEntry", "NestEgg1", "NestEgg2", "NestEgg3", "NestCamera", "PodiumSpot1", "PodiumSpot2", "PodiumSpot3" }
	for _, n in names do
		if not (anchors :: Instance):FindFirstChild(n) then
			table.insert(missing, "Anchors." .. n)
		end
	end
	local intro = (anchors :: Instance):FindFirstChild("IntroPath")
	if intro then
		for i = 1, 3 do
			if not intro:FindFirstChild("Cam" .. i) then
				table.insert(missing, "IntroPath.Cam" .. i)
			end
		end
	end
	local spawn = (anchors :: Instance):FindFirstChild("Spawn")
	expect(spawn == nil or spawn:IsA("SpawnLocation"), "Anchors.Spawn is not a SpawnLocation")

	local tbl = w1:FindFirstChild("Table")
	expect(tbl ~= nil, "World.Table missing")
	for _, n in { "FlipperL", "FlipperR", "BumperL", "BumperR", "NestSkull", "SlingL", "SlingR", "Plunger", "LaneR1",
		"LaneO", "LaneA", "LaneR2", "KickbackL", "KickbackR", "PotionPad_P1", "PotionPad_P2", "PotionPad_P3",
		"PotionPad_RP1", "PotionPad_RP2", "PotionPad_RP3", "SpineRamp", "RexSkullGate", "RampArrow" } do
		if not (tbl :: Instance):FindFirstChild(n) then
			table.insert(missing, "Table." .. n)
		end
	end
	for _, n in { "Boards", "Nest", "Podium" } do
		if not w1:FindFirstChild(n) then
			table.insert(missing, n)
		end
	end
	local boards = w1:FindFirstChild("Boards")
	if boards then
		for _, n in { "BoardLive", "BoardGlobal", "BoardJackpot", "BoardCycle" } do
			if not boards:FindFirstChild(n) then
				table.insert(missing, "Boards." .. n)
			end
		end
	end
	local haunts = w1:FindFirstChild("Haunts")
	if not haunts then
		table.insert(missing, "Haunts")
	else
		local ghosts = 0
		for _, c in haunts:GetChildren() do
			if c:IsA("Model") then
				ghosts += 1
			end
		end
		print("[boot] Haunts: " .. ghosts .. " models")
		if ghosts ~= 4 then
			table.insert(missing, "Haunts has " .. ghosts .. " models (want 4)")
		end
	end
	expect(#missing == 0, "missing: " .. table.concat(missing, ", "))

	local unanchored = 0
	for _, d in w1:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			unanchored += 1
		end
	end
	expect(unanchored == 0, unanchored .. " unanchored parts")
	local atm = 0
	for _, c in game:GetService("Lighting"):GetChildren() do
		if c:IsA("Atmosphere") then
			atm += 1
		end
	end
	expect(atm == 1, "Lighting has " .. atm .. " Atmospheres (want exactly 1)")
	expect(typeof(w1:GetAttribute("HeroCamera")) == "CFrame", "HeroCamera attribute missing")
end)

test("require client Table modules, Bus and Wire headlessly (no LocalPlayer/Workspace at require time)", function()
	local client = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
	expect(client ~= nil, "StarterPlayerScripts.Client missing")
	local failed = {}
	local n = 0
	local list: { Instance } = { RS.Shared.Wire }
	local bus = (client :: Instance):FindFirstChild("Bus")
	expect(bus ~= nil, "Client.Bus missing")
	table.insert(list, bus :: Instance)
	local tbl = (client :: Instance):FindFirstChild("Table")
	expect(tbl ~= nil, "Client.Table missing")
	table.insert(list, tbl :: Instance)
	for _, d in (tbl :: Instance):GetDescendants() do
		table.insert(list, d)
	end
	for _, d in list do
		if d:IsA("ModuleScript") then
			n += 1
			local t0 = os.clock()
			local ok, err = pcall(require, d)
			local dt = os.clock() - t0
			if not ok then
				table.insert(failed, d.Name .. ": " .. tostring(err))
			elseif dt > 1 then
				table.insert(failed, d.Name .. ": require yielded " .. string.format("%.1f", dt) .. " s")
			end
		end
	end
	print(string.format("[boot] client Table+Bus+Wire: %d modules, %d failed", n, #failed))
	expect(n >= 13, "expected >= 13 modules, got " .. n)
	expect(#failed == 0, table.concat(failed, " | "))
end)

test("every Models builder builds with a PrimaryPart (no silent World fallbacks)", function()
	local Models = require(RS.Shared.Models) :: any
	local Layout = require(RS.Shared.Layout) :: any
	local cases: { { any } } = {
		{ "GhostRaptor" }, { "GhostTrike" }, { "GhostRex" }, { "CompanionRaptor" }, { "CompanionTrike" },
		{ "Mannequin", "Cheer", "Kid" }, { "Mannequin", "Stand", "Statue" }, { "Orb", 4 }, { "Orb", 12 }, { "DemoOrb" },
		{ "PotionPad" }, { "Flask", "Grow" }, { "Flask", "Shrink" }, { "Egg" }, { "Footprint" }, { "Crown" },
		{ "Flipper", "L" }, { "Flipper", "R" }, { "SkullBumper" }, { "NestSkull" }, { "RibSlingshot", "L" },
		{ "RibSlingshot", "R" }, { "Fence", Vector2.new(0, 0), Vector2.new(10, 0), 1 }, { "Post", 2 }, { "LaneGuide" },
		{ "LanePlate", "R" }, { "LanePlate", "O" }, { "LanePlate", "A" }, { "TarPit" }, { "Catapult" }, { "Kickback" },
		{ "RampArrow" }, { "SpineRamp", Layout.Default.rampPath }, { "RexSkullGate" }, { "NestRoom" },
		{ "Board", "Live", 40, 20 }, { "Board", "Top", 40, 20 }, { "Board", "Jackpot", 40, 20 }, { "Board", "Cycle", 40, 20 },
		{ "Sign", 20, 8, "Stone" }, { "Sign", 20, 8, "Marquee" }, { "Podium" }, { "CliffChunk", Vector3.new(30, 20, 30), 1 },
		{ "DeadTree", 20, 1 }, { "Fern", 4 }, { "FossilArch", 30 }, { "Rock", 6 }, { "Moon", 40 }, { "SpawnPad" },
	}
	local failed = {}
	local n = 0
	for _, c in cases do
		local name = c[1]
		local fn = Models[name]
		n += 1
		if type(fn) ~= "function" then
			table.insert(failed, name .. ": missing")
			continue
		end
		local ok, m = pcall(fn, table.unpack(c, 2))
		if not ok then
			table.insert(failed, name .. ": " .. tostring(m))
		elseif typeof(m) ~= "Instance" or not m:IsA("Model") then
			table.insert(failed, name .. ": not a Model")
		else
			if not m.PrimaryPart then
				table.insert(failed, name .. ": no PrimaryPart")
			end
			local parts, loose = 0, 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if not d.Anchored then
						loose += 1
					end
				end
			end
			if parts == 0 or parts > 400 then
				table.insert(failed, name .. ": " .. parts .. " parts")
			end
			if loose > 0 then
				table.insert(failed, name .. ": " .. loose .. " unanchored")
			end
			m:Destroy()
		end
	end
	print(string.format("[boot] Models builders: %d built, %d failed", n, #failed))
	expect(#failed == 0, table.concat(failed, " | "))
end)

test("AudioIds entries are numbers", function()
	local A = require(RS.Shared.AudioIds) :: any
	local bad = {}
	local n = 0
	local function walk(t: any, path: string)
		for k, v in t do
			if type(v) == "table" then
				walk(v, path .. tostring(k) .. ".")
			else
				n += 1
				if type(v) ~= "number" then
					table.insert(bad, path .. tostring(k))
				end
			end
		end
	end
	walk(A, "")
	print("[boot] AudioIds: " .. n .. " entries")
	expect(#bad == 0, "non-number AudioIds: " .. table.concat(bad, ", "))
end)

test("Content keys used by the code exist (251 paths, from a grep of src)", function()
	local Content = require(RS.Shared.Content) :: any
	local missing = {}
	for _, path in { "Banners.BallNumber", "Banners.BallSaved", "Banners.CrownGain", "Banners.ExtraBall", "Banners.FinalScore", "Banners.Game1LastBall", "Banners.GameOver", "Banners.Giant", "Banners.Gulped", "Banners.GulpedSub", "Banners.LastBall", "Banners.Medal", "Banners.MegaGiant", "Banners.NewBest", "Banners.PerfectFlip", "Banners.Ramp", "Banners.RampCombo", "Banners.RexBonk", "Banners.RexBonkDouble", "Banners.Roar", "Banners.Server", "Banners.SkillShot", "Banners.Spit", "Banners.Tiny", "Boards.Cycle.NextMedal", "Boards.Cycle.Title", "Boards.Global", "Boards.Jackpot", "Boards.Live", "Boards.Loading", "Buttons.AddToSquad", "Buttons.Buy", "Buttons.Claim", "Buttons.Close", "Buttons.Equip", "Buttons.Equipped", "Buttons.Flip", "Buttons.Hold", "Buttons.Invite", "Buttons.Lobby", "Buttons.Orbs", "Buttons.Play", "Buttons.RemoveFromSquad", "Buttons.Shop", "Buttons.Squad", "Buttons.Trails", "ChallengeCard.AllDone", "ChallengeCard.AllDoneGoal", "ChallengeCard.Difficulty", "ChallengeCard.Done", "ChallengeCard.Progress", "ChallengeCard.Refresh", "ChallengeCard.Reward", "ChallengeCard.Title", "Challenges", "ComeBackTomorrow.Lantern", "ComeBackTomorrow.Line", "ComeBackTomorrow.Lure", "Crown.Intro", "Crown.Lost", "Crown.Shield", "Crown.Steal", "Crown.Stolen", "Cycle", "Cycle.AllMedals", "Cycle.Bar", "Cycle.Bar.Calm", "Cycle.Countdown", "Cycle.CycleEnd", "Cycle.NextMedal", "Cycle.Phases", "Cycle.RampageEnd", "Cycle.RampageStart", "Cycle.RampageWarning", "Cycle.SoloBest", "Cycle.SurgeEnd", "Cycle.SurgeStart", "Cycle.YourPoints", "EntryName", "Errors.BuyFailed", "Errors.DataNotSaved", "Errors.Generic", "Errors.InviteUnavailable", "Errors.NotEnough", "Hub.AutoPlay", "Hub.Best", "Hub.FossilsTitle", "Hub.FromBest", "Hub.InviteLabel", "Hub.Lines", "Hub.Lines.AlsoEarned", "Hub.Lines.Amount", "Hub.Lines.Balance", "Hub.Lines.Total", "Hub.NewBest", "Hub.NextGoalTitle", "Hub.Place", "Hub.Score", "Hub.Title", "Hub.WelcomeTitle", "Hud.Afk", "Hud.Best", "Hud.CrownArrow", "Hud.Jackpot", "Hud.LanternCharges", "Hud.Multiplier", "Hud.Score", "Index.CaughtCount", "Index.CompanionPct", "Index.Count", "Index.Odds", "Index.SquadBonus", "Index.SquadEmpty", "Index.SquadFull", "Index.SquadHelp", "Index.SquadTitle", "Index.StarCaps", "Index.StarProgress", "Index.Stars", "Index.Title", "Index.Unknown", "Input", "Input.Hold", "Input.Hold.Touch", "Input.Lantern", "Input.Tap", "Input.Tap.Touch", "Intro.Lines", "Intro.Skip", "Intro.Subtitle", "Intro.Title", "Intro.WelcomeBack", "Kiosk.Shop", "Kiosk.Squad", "Lantern.Button", "Leaderstats.Balls", "Leaderstats.Best", "Leaderstats.Points", "Medals", "Medals.None", "Nest.Crack", "Nest.Enter", "Nest.ExtraBallOverflow", "Nest.LanternOverflow", "Nest.Rewards.ExtraBall", "Nest.Rewards.Fossils", "Nest.Rewards.Lantern", "Nest.Rewards.MegaGrow", "Nest.TapHint", "NextGoal", "NextGoal.Afford", "NextGoal.Best", "NextGoal.Index", "NextGoal.Mastery", "NextGoal.Medal", "NextGoal.Shop", "Onboarding.Game1", "Onboarding.Game1Ids", "Onboarding.Game2Cycle", "Onboarding.Hub1Index", "Onboarding.Hub1IndexTap", "Onboarding.Hub2Shop", "Onboarding.Hub3Challenges", "Onboarding.Hub3Lantern", "Onboarding.Hub3LanternHow", "Onboarding.PlungerIdle", "Podium.Banner", "Podium.Places", "Podium.Title", "Reveal.Assist", "Reveal.Card", "Reveal.CatchPoints", "Reveal.Caught", "Reveal.Fade", "Reveal.Nameplate", "Reveal.NewEntry", "Reveal.Rex", "Rex.Bonk", "Rex.Gulp", "Rex.Rampage", "Rex.Respawn", "Rex.Roar", "Rex.Spit", "Round.Live", "Round.NextRound", "Round.Out", "Round.WaitNext", "Shop", "Shop.Balance", "Shop.IndexUnlock", "Shop.Items", "Shop.NeedMore", "Shop.Prestige", "Shop.Price", "Shop.Title", "Signs", "Signs.EggNest", "Signs.EggNestLore", "Signs.JackpotSign", "Signs.KioskShop", "Signs.KioskSquad", "Signs.Marquee", "Signs.NestSkull", "Signs.PipFeed", "Signs.PipRounds", "Signs.PlayPad", "Signs.PotionGrow", "Signs.PotionShrink", "Signs.RampArrow", "Signs.RampCombo", "Signs.RoarLanes", "Signs.RoundClock", "Species", "Species.Rex", "Squad.Chirp", "Streak.Day", "Streak.Day7", "Streak.Lantern", "Streak.Lure", "Streak.LureHelp", "Streak.Restart", "Streak.Reward", "Streak.Title", "Streak.Total", "Tiers", "Toasts.AfkEnded", "Toasts.AfkWarn", "Toasts.BallRescue", "Toasts.Bought", "Toasts.ChallengeDone", "Toasts.ChallengeTick", "Toasts.ChallengesAllDone", "Toasts.Equipped", "Toasts.FriendBoost", "Toasts.IndexSkin", "Toasts.Kickback", "Toasts.KickbackReady", "Toasts.LanternGain", "Toasts.LanternLit", "Toasts.LanternWait", "Toasts.Lure", "Toasts.MasteryStar", "Toasts.PodiumReward", "Toasts.PotionDenied", "Toasts.RexRescued", "Toasts.RexRescuer", "Toasts.Shove", "Toasts.Shoved", "Toasts.SizeEnd", "Toasts.SquadJoined", "Toasts.SquadMatch" } do
		local node = Content
		for part in string.gmatch(path, "[^%.]+") do
			if type(node) ~= "table" then
				node = nil
				break
			end
			node = node[part]
		end
		if node == nil then
			table.insert(missing, path)
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
end)
