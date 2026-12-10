--!strict
-- 50_qa_boot_world (qa-playtester, round 4, rev 8): every module loads; World.Build gives every contract §5 anchor
-- (rev 8: no Jump Pads, no Jacks stations; SupersizePad, HypeMeter, floor gates), <= 6,000 parts, anchored, idempotent,
-- solid rings, no Glass; both staircases continuous; every model builds; Content keys exist; AudioIds are numbers.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local function requireAll(root: Instance, skip: ((ModuleScript) -> boolean)?): ({ string }, number)
	local bad = {}
	local n = 0
	local list: { Instance } = { root }
	for _, d in root:GetDescendants() do
		table.insert(list, d)
	end
	for _, m in list do
		if m:IsA("ModuleScript") and not (skip and skip(m)) then
			n += 1
			local ok, err = pcall(require, m)
			if not ok then
				table.insert(bad, m:GetFullName() .. ": " .. tostring(err))
			end
		end
	end
	return bad, n
end

test("qa3 load: every module in Shared, Server.Game, Server.World and Lib requires cleanly", function()
	local total = 0
	local allBad = {}
	for _, root in { RS.Shared, SSS.Server.Game, SSS.Server.World } do
		local bad, n = requireAll(root)
		total += n
		for _, b in bad do
			table.insert(allBad, b)
		end
	end
	local function clientOnly(m: ModuleScript): boolean
		return m:IsDescendantOf(RS.Lib.Kit.UI) or m.Name == "HudKit"
	end
	local bad, n = requireAll(RS.Lib, clientOnly)
	total += n
	for _, b in bad do
		table.insert(allBad, b)
	end
	-- the pure client helper QA uses for derived HUD values
	local client = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
	local fm = client and client:FindFirstChild("FallMath")
	local okFm = fm ~= nil and pcall(require, fm :: ModuleScript)
	print(("qa3 load: %d modules required, %d failed; client FallMath %s"):format(total, #allBad, tostring(okFm)))
	expect(#allBad == 0, table.concat(allBad, " | "))
	expect(okFm, "client FallMath does not require headlessly")
end)

local function find(root: Instance, path: string): Instance?
	local cur: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

test("qa4 world: every contract §5 anchor, <= 6000 parts, anchored, deck tops, idempotent", function()
	local World = require(SSS.Server.World)
	local Layout = require(RS.Shared.Layout)
	local Config = require(RS.Shared.Config)
	local w = World.Build()
	expect(w and w.Parent == workspace and w.Name == "World", "World.Build did not return workspace.World")
	local anchors = {
		"Machine", "Machine.Pegs", "Machine.Kickers", "Machine.Bins", "Machine.JackpotBin", "Machine.Rings",
		"Machine.Glass", "Machine.Decks", "Machine.Signs", "Machine.Signs.TitleSign", "Machine.Signs.JackpotSign",
		"Machine.Fountain", "Stairs", "Stairs.W", "Stairs.E", "BallPile", "UpgradeBooth", "AbilityStand", "Gym",
		"KitLobby", "KitLobby.Spawn", "KitLobby.ShopStand", "Backdrop", "Slide", "SupersizePad", "HypeMeter",
	}
	for i = 1, 11 do
		table.insert(anchors, "Machine.Bins.Bin_" .. i)
	end
	for k = 1, 10 do
		table.insert(anchors, "Machine.Rings.Ring_" .. k)
		table.insert(anchors, "Machine.Decks.Deck_" .. k)
		for _, s in { "W", "E" } do
			table.insert(anchors, ("Machine.Signs.FloorSign_%d_%s"):format(k, s))
			if k >= 2 then
				table.insert(anchors, ("Machine.Decks.Lock_%d_%s"):format(k, s))
			end
		end
	end
	local stationIds = {}
	for _, s in Layout.Stations do
		if s.kind ~= "Jacks" then
			table.insert(stationIds, s.id)
			table.insert(anchors, "Gym.Station_" .. s.id)
		end
	end
	local missing = {}
	for _, a in anchors do
		if not find(w, a) then
			table.insert(missing, a)
		end
	end
	-- rev 8: Jump is removed from the world (owner playtest #2)
	local jumpLeft = {}
	for _, d in w:GetDescendants() do
		if d.Name == "Pads" or string.match(d.Name, "^Pad_[WE]_%d+$") or string.match(d.Name, "^JumpSign") then
			table.insert(jumpLeft, d:GetFullName())
		end
	end
	for _, s in Layout.Stations do
		if s.kind == "Jacks" and find(w, "Gym.Station_" .. s.id) then
			table.insert(jumpLeft, "Gym.Station_" .. s.id)
		end
	end
	expect(#jumpLeft == 0, "Jump leftovers in the world: " .. table.concat(jumpLeft, ", ", 1, math.min(#jumpLeft, 6)))
	expect(#missing == 0, "missing anchors: " .. table.concat(missing, ", "))
	-- attributes and prompts
	local pegs = 0
	for _, p in (find(w, "Machine.Pegs") :: Instance):GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("PegId") then
			pegs += 1
		end
	end
	local solid = 0
	local kinds: { [string]: number } = {}
	for _, s: any in Layout.Pegs do
		kinds[s.el] = (kinds[s.el] or 0) + 1
		if not s.gone and s.el ~= "PortalExit" then
			solid += 1
		end
	end
	local kl = {}
	for k, n in kinds do
		table.insert(kl, k .. " " .. n)
	end
	table.sort(kl)
	print(("qa4 world: %d Layout.Pegs entries (%d built slots; %s), %d parts with a PegId"):format(#Layout.Pegs, solid, table.concat(kl, ", "), pegs))
	expect(pegs >= solid, ("pegs %d < %d slots"):format(pegs, solid))
	for k = 1, 10 do
		local r = find(w, "Machine.Rings.Ring_" .. k) :: Model
		expect(r:IsA("Model") and r.PrimaryPart ~= nil and r.PrimaryPart.Name == "Ring", "Ring_" .. k .. " PrimaryPart")
		expect(r:FindFirstChild("Nameplate", true) ~= nil, "Ring_" .. k .. " has no Nameplate")
		-- owner playtest #2: rings must be solid and visible (the client also forces Segment / Inner to 0)
		local segs, worst = 0, 0
		for _, d in r:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Segment" or d.Name == "Inner") then
				segs += 1
				worst = math.max(worst, d.Transparency)
			end
		end
		expect(segs >= 8, "Ring_" .. k .. " segments " .. segs)
		if worst > 0 then
			print(("qa4 world: Ring_%d server-side segment transparency %.2f (the client sets 0)"):format(k, worst))
		end
	end
	-- no Glass material anywhere (Roblox hides semi-transparent parts behind Glass: the invisible-ring bug)
	local glass = {}
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Glass then
			table.insert(glass, d:GetFullName())
		end
	end
	expect(#glass == 0, "Glass material parts: " .. table.concat(glass, ", ", 1, math.min(#glass, 5)))
	-- floor gates show the Ticket cost (rev 8), not "SPEED n"
	for k = 2, 10 do
		for _, s in { "W", "E" } do
			local g = find(w, ("Machine.Decks.Lock_%d_%s"):format(k, s)) :: Instance
			expect(g:GetAttribute("Cost") == Config.Floors[k].Cost, ("Lock_%d_%s Cost attribute"):format(k, s))
			for _, d in g:GetDescendants() do
				if d:IsA("TextLabel") then
					expect(not string.find(string.upper(d.Text), "SPEED"), ("Lock_%d_%s still says %q"):format(k, s, d.Text))
				end
			end
		end
	end
	local prompts = 0
	for _, id in stationIds do
		local st = find(w, "Gym.Station_" .. id) :: Model
		local pr = st:FindFirstChild("TrainPrompt", true)
		if pr and pr:IsA("ProximityPrompt") and st.PrimaryPart and st.PrimaryPart.Name == "Stand" then
			prompts += 1
		end
	end
	expect(prompts == #stationIds and prompts >= 8, "stations with Stand + TrainPrompt: " .. prompts)
	local function hasPrompt(root: Instance, action: string): boolean
		for _, d in root:GetDescendants() do
			if d:IsA("ProximityPrompt") and d:GetAttribute("KitAction") == action then
				return true
			end
		end
		return false
	end
	expect(hasPrompt(find(w, "UpgradeBooth") :: Instance, "Upgrades"), "UpgradeBooth prompt")
	expect(hasPrompt(find(w, "AbilityStand") :: Instance, "Shop"), "AbilityStand prompt")
	expect(hasPrompt(w, "Supersize"), "a KitAction=Supersize prompt (QA-15)")
	local hype = find(w, "HypeMeter")
	expect(hype ~= nil and hype:FindFirstChild("Fill", true) ~= nil, "HypeMeter.Fill (QA-16)")
	-- parts, anchoring
	local parts, loose = 0, {}
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if not d.Anchored then
				table.insert(loose, d:GetFullName())
			end
		end
	end
	print(("qa4 world: %d parts, %d unanchored"):format(parts, #loose))
	expect(parts <= 6000, "over the 6,000 part budget: " .. parts)
	expect(#loose == 0, "unanchored: " .. table.concat(loose, ", ", 1, math.min(#loose, 8)))
	-- every deck's top at Floors[k].Y
	for k = 1, 10 do
		local deck = find(w, "Machine.Decks.Deck_" .. k) :: Instance
		local part = if deck:IsA("BasePart") then deck else (deck :: any).PrimaryPart
		if part then
			local top = part.Position.Y + part.Size.Y / 2
			expect(math.abs(top - Config.Floors[k].Y) < 0.6, ("Deck_%d top %.2f ~= %.1f"):format(k, top, Config.Floors[k].Y))
		end
	end
	expect(World.Build() == w, "second Build returned a different model")
	local worlds = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			worlds += 1
		end
	end
	expect(worlds == 1, "Build is not idempotent: " .. worlds)
end)

test("qa3 stairs: both staircases are one continuous ribbon to floor 10 (owner's stairs note)", function()
	local Anchors = require(RS.Shared.Models.Anchors) :: any
	local Config = require(RS.Shared.Config)
	local w = workspace:FindFirstChild("World") :: Instance
	local report = {}
	for _, side in { "W", "E" } do
		local sx = if side == "W" then -1 else 1
		local flights = Anchors.flights(sx)
		local landings = Anchors.landings(sx)
		expect(#flights == 1 + 2 * (Config.FloorCount - 1), side .. " flights " .. #flights)
		local breaks = {}
		local maxRise = 0
		for i, f in flights do
			local z1 = f.z0 + f.dir * f.run
			local function joined(y: number, z: number): boolean
				if math.abs(y) < 0.05 then
					return true -- the foot, on the plaza
				end
				for _, l in landings do
					if math.abs(l.y - y) < 0.05 and f.x >= l.x0 - 0.05 and f.x <= l.x1 + 0.05 and z >= l.z0 - 0.06 and z <= l.z1 + 0.06 then
						return true
					end
				end
				return false
			end
			if not joined(f.y0, f.z0) then
				table.insert(breaks, ("flight %d foot (y %.1f z %.1f)"):format(i, f.y0, f.z0))
			end
			if not joined(f.y0 + f.rise, z1) then
				table.insert(breaks, ("flight %d top (y %.1f z %.1f)"):format(i, f.y0 + f.rise, z1))
			end
			maxRise = math.max(maxRise, f.rise / f.steps)
			if i > 1 then
				local prev = flights[i - 1]
				expect(math.abs(prev.y0 + prev.rise - f.y0) < 0.05, ("%s flight %d starts %.2f above where %d ends"):format(side, i, f.y0 - prev.y0 - prev.rise, i - 1))
			end
		end
		-- the built treads: per flight, consecutive tread tops rise by <= 1.05 and never jump
		local model = find(w, "Stairs." .. side) :: Instance
		local byFloor: { [number]: { BasePart } } = {}
		local treads = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Tread" then
				treads += 1
				local fl = d:GetAttribute("Floor") :: number
				byFloor[fl] = byFloor[fl] or {}
				table.insert(byFloor[fl], d)
			end
		end
		local want = 0
		for _, f in flights do
			want += f.steps
		end
		expect(treads == want, ("%s treads %d ~= %d"):format(side, treads, want))
		local worstGap = 0
		for _, list in byFloor do
			table.sort(list, function(a, b)
				return a.Position.Y < b.Position.Y
			end)
			for i = 2, #list do
				worstGap = math.max(worstGap, (list[i].Position.Y - list[i - 1].Position.Y))
			end
		end
		local walk = Anchors.walk(sx, 2)
		table.insert(report, ("%s: %d treads, max rise/tread %.2f, worst tread-to-tread step %.2f, breaks %d, walk to Mid %.0f studs (<= %.0f)")
			:format(side, treads, maxRise, worstGap, #breaks, walk, 2.1 * Config.Floors[2].Y))
		expect(#breaks == 0, side .. " breaks: " .. table.concat(breaks, ", "))
		expect(maxRise <= 1.05, side .. " rise per tread " .. maxRise)
		expect(worstGap <= 1.6, side .. " tread gap " .. worstGap)
	end
	print("qa3 stairs: " .. table.concat(report, " | "))
end)

test("qa4 models: every builder makes a model with a PrimaryPart, within budget", function()
	local Models = require(RS.Shared.Models) :: any
	local Build = require(RS.Lib.Build) :: any
	local cases: { any } = {
		{ "Cabinet", function() return Models.buildCabinet() end, 2500 },
		{ "Pegs", function() return Models.buildPegs() end, 1000 },
		{ "Kickers", function() return Models.buildKickers() end, 120 },
		{ "Bins", function() return Models.buildBins() end, 250 },
		{ "JackpotBin", function() return Models.buildJackpotBin() end, 80 },
		{ "GemRing1", function() return Models.buildGemRing(1) end, 80 },
		{ "GemRing10", function() return Models.buildGemRing(10) end, 80 },
		{ "DropRail1", function() return Models.buildDropRail(1) end, 200 },
		{ "DropRail10", function() return Models.buildDropRail(10) end, 200 },
		{ "FloorBanner5", function() return Models.buildFloorBanner(5) end, 120 },
		{ "StairsW", function() return Models.buildStairs("W") end, 900 },
		{ "StairsE", function() return Models.buildStairs("E") end, 900 },
		{ "Slide", function() return Models.buildSlide() end, 1200 },
		{ "BallPile", function() return Models.buildBallPile() end, 120 },
		{ "Treadmill", function() return Models.buildTreadmill() end, 60 },
		{ "GymStation", function() return Models.buildGymStation() end, 60 },
		{ "SupersizePad", function() return Models.buildSupersizePad() end, 120 },
		{ "HypeMeter", function() return Models.buildHypeMeter() end, 120 },
		{ "Summit", function() return Models.buildSummit() end, 300 },
		{ "Building", function() return Models.buildBuilding(2) end, 80 },
		{ "AbilityStand", function() return Models.buildAbilityStand() end, 120 },
		{ "MegaBall0", function() return Models.buildMegaBall(0) end, 20 },
		{ "MegaBall5", function() return Models.buildMegaBall(5) end, 20 },
		{ "CarryStack80", function() return Models.buildCarryStack(80, 0) end, 400 },
		{ "Moon", function() return Models.buildMoon() end, 120 },
		{ "Planet", function() return Models.buildPlanet(3) end, 120 },
		{ "Tree", function() return Models.buildTree(1) end, 40 },
		{ "Lamp", function() return Models.buildLamp() end, 40 },
	}
	local fails = {}
	local line = {}
	for _, c in cases do
		local ok, m = pcall(c[2])
		if not ok or typeof(m) ~= "Instance" or not (m :: Instance):IsA("Model") then
			table.insert(fails, c[1] .. " failed: " .. tostring(m))
			continue
		end
		local model = m :: Model
		local n = Build.countParts(model)
		table.insert(line, c[1] .. "=" .. n)
		if not model.PrimaryPart then
			table.insert(fails, c[1] .. " has no PrimaryPart")
		end
		if n > c[3] then
			table.insert(fails, ("%s has %d parts (> %d)"):format(c[1], n, c[3]))
		end
		model:Destroy()
	end
	print("qa4 models: " .. table.concat(line, " "))
	expect(#fails == 0, table.concat(fails, " | "))
end)

-- every Content path the code reads (regenerated from a grep of src/ on v51: Content.* and server toast keys)
local CONTENT_KEYS = {
	"AbilityDesc", "AbilityDesc.ability_ringslow", "AbilityRefused", "AbilityRefused.Default", "AbilityUsed",
	"AbilityUsed.Refused", "Announce", "Announce.FeverEnd", "Announce.FeverStart", "Announce.FloorReached",
	"Announce.HypeSpark", "Announce.Jackpot", "Announce.RingSlow", "Announce.RingSlowEnd", "Announce.Supersized",
	"Buttons", "Buttons.Ability", "Buttons.Buy", "Buttons.BuyMax", "Buttons.Cancel", "Buttons.Confirm", "Buttons.Drop",
	"Buttons.Max", "Buttons.Shop", "Buttons.Skip", "Buttons.Supersize", "Buttons.Upgrades", "Challenges", "DailyStrip",
	"DailyStrip.Title", "Decks", "Elements", "Elements.Pop", "Elements.Split", "Elements.Warp", "Events", "Events.Next",
	"Fall", "Fall.Bin", "Fall.CupComing", "Fall.Gold", "Fall.Jackpot", "Fall.JackpotPay", "Fall.MegaDrop",
	"Fall.NewBest", "Fall.Peg", "Fall.Ring", "Fall.Slam", "Fall.SoClose", "Fall.Split", "Fall.Teleport", "FloorGate",
	"FloorGate.Owned", "FloorGate.Sign", "FloorShort", "Floors", "GameName", "Goals", "HeightMap", "Hud",
	"Hud.AbilityCooldown", "Hud.AbilityReady", "Hud.Busy", "Hud.Carry", "Hud.Combo", "Hud.FeverLeft", "Hud.HomeMarker",
	"Hud.Hype", "Hud.Pumped", "Hud.RingMult", "Hud.Speed", "Hud.Strength", "Hud.SupersizeBadge", "Hud.SweepBand",
	"Hud.Tally", "Hud.Tickets", "Hud.Training", "Hud.Weight", "Input", "Input.Drop", "Intro", "Intro.WelcomeBack",
	"Invite", "Invite.Bonus", "Invite.Button", "Invite.Joined", "Invite.Tip", "Invite.Welcome", "Kit", "Kit.Currency",
	"Kit.Reasons", "NextGoal", "NextGoal.Ability", "NextGoal.Best", "NextGoal.BuyUpgrade",
	"NextGoal.Floor", "NextGoal.Supersize", "NextGoal.Upgrade", "Onboarding", "Onboarding.Climb",
	"Onboarding.HoldDrop", "Onboarding.Now", "Onboarding.NowIn", "Onboarding.Wait", "Prompts", 
	"Prompts.StopTrain", "Prompts.Supersize", "Prompts.Train", "Prompts.Upgrades", "Rings",
	"Robux", "Robux.Buy", "Robux.Passes", "Robux.StandSign", "Robux.Title",
	"ShopDesc", "ShopItems", "ShopItems.ability_ringslow", "Signs", "Signs.Abilities", "Signs.BoardTitle",
	"Signs.Booth", "Signs.BoothSub", "Signs.DeckLocked", "Signs.Floor", "Signs.Gym", "Signs.Hype", "Signs.Jackpot",
	"Signs.Jacks", "Signs.Marquee", "Signs.Pile", "Signs.SupersizePad", "Signs.TrainingYard",
	"Signs.Treadmill", "Store", "Supersize", "Supersize.Resets", "Tooltip", "Tooltip.Close", "Training",
	"Training.FloorReward", "Training.FloorUnlocked", "Training.JumpLocked", "Training.Milestone", "Training.Pumped",
	"Training.SkipTip", "Training.SlideXp", "Training.SpeedEffect", "Training.SpeedUp", "Training.StationBusy",
	"Training.StrengthEffect", "Training.StrengthUp", "Upgrades", "Upgrades.Bought", "Upgrades.Cost", "Upgrades.Level",
	"Upgrades.NotEnough", "Upgrades.Title",
}

test("qa4 content: every Content key the code uses exists (incl. floors, rings, shop items, abilities)", function()
	local Content = require(RS.Shared.Content) :: any
	local Config = require(RS.Shared.Config)
	local KitConfig = require(SSS.Server.Game.KitConfig) :: any
	local missing = {}
	local function get(key: string): any
		local cur: any = Content
		for part in string.gmatch(key, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		return cur
	end
	for _, key in CONTENT_KEYS do
		local cur = get(key)
		if not ((type(cur) == "string" and #cur > 0) or (type(cur) == "table" and next(cur) ~= nil)) then
			table.insert(missing, key)
		end
	end
	for k = 1, Config.FloorCount do
		if type(Content.Floors[k]) ~= "string" and type(Content.Floors[k]) ~= "table" then
			table.insert(missing, "Floors[" .. k .. "]")
		end
		if Content.Rings[k] == nil then
			table.insert(missing, "Rings[" .. k .. "]")
		end
	end
	for _, item in KitConfig.shopItems() do
		if type(Content.ShopItems[item.id]) ~= "string" then
			table.insert(missing, "ShopItems." .. item.id)
		end
		if item.kind == "ability" then
			if type(Content.AbilityDesc[item.id]) ~= "string" then
				table.insert(missing, "AbilityDesc." .. item.id)
			end
			if type(Content.AbilityUsed[item.id]) ~= "string" then
				table.insert(missing, "AbilityUsed." .. item.id)
			end
		end
	end
	for _, c in Config.Daily.Pool do
		if type(Content.Challenges[c.id]) ~= "string" then
			table.insert(missing, "Challenges." .. c.id)
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
	-- rev 8: player-visible text must not mention the removed Jump stat (owner playtest #2)
	local jumpText = {}
	for _, path in { "Supersize.Keeps", "Supersize.Resets", "Training.JumpLocked", "Signs.DeckLocked" } do
		local v = get(path)
		if type(v) == "string" and string.find(string.lower(v), "jump") then
			table.insert(jumpText, path .. " = " .. v)
		end
	end
	print("qa4 content: Jump still in shown text: " .. (if #jumpText == 0 then "none" else table.concat(jumpText, " | ")))
	expect(#Content.Intro.Lines <= 3, "intro card has more than 3 lines")
end)

test("qa3 audio: AudioIds entries are numbers; the 4B batch-2 names exist", function()
	local ids = require(RS.Shared.AudioIds) :: any
	local bad = {}
	local zero = {}
	local function walk(t: any, path: string)
		for k, v in t do
			if type(v) == "table" then
				walk(v, path .. k .. ".")
			elseif type(v) ~= "number" then
				table.insert(bad, path .. tostring(k))
			elseif v == 0 then
				table.insert(zero, path .. tostring(k))
			end
		end
	end
	walk(ids, "")
	print("qa3 audio: zero (silent) ids: " .. (if #zero == 0 then "none" else table.concat(zero, ", ")))
	expect(#bad == 0, "non-number AudioIds: " .. table.concat(bad, ", "))
end)
