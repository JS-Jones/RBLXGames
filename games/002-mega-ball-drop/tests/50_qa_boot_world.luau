--!strict
-- 50_qa_boot_world (qa-playtester): every module loads, World.Build anchors / budget / anchoring / idempotence,
-- every model builds with a PrimaryPart inside budget, Content keys used by the code exist, AudioIds.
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

test("qa load: every module in Shared, Server.Game, Server.World and Lib requires cleanly", function()
	local total = 0
	local allBad = {}
	for _, root in { RS.Shared, SSS.Server.Game, SSS.Server.World } do
		local bad, n = requireAll(root)
		total += n
		for _, b in bad do
			table.insert(allBad, b)
		end
	end
	-- client-only kit UI modules are checked separately (they may need a LocalPlayer)
	local function clientOnly(m: ModuleScript): boolean
		return m:IsDescendantOf(RS.Lib.Kit.UI) or m.Name == "HudKit"
	end
	local bad, n = requireAll(RS.Lib, clientOnly)
	total += n
	for _, b in bad do
		table.insert(allBad, b)
	end
	local uiBad, uiN = requireAll(RS.Lib.Kit.UI)
	print(("qa load: %d modules required, %d failed; client-only kit UI %d (%d failed on the server, info only)")
		:format(total, #allBad, uiN, #uiBad))
	expect(#allBad == 0, table.concat(allBad, " | "))
end)

local ANCHORS = {
	"Machine", "Machine.Pegs", "Machine.Kickers", "Machine.Bins", "Machine.Bins.Dividers", "Machine.JackpotBin",
	"Machine.GoldRing", "Machine.Glass", "Machine.Decks", "Machine.Decks.Deck_1", "Machine.Decks.Deck_2",
	"Machine.Decks.Deck_3", "Machine.Decks.Lock_2", "Machine.Decks.Lock_3", "Machine.Signs", "Machine.Fountain",
	"Stairs", "Slide", "BallPile", "UpgradeBooth", "KitLobby", "KitLobby.Spawn",
}

local function find(root: Instance, path: string): Instance?
	local cur: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

test("qa world: Build gives every contract anchor, <= 6000 parts, static parts anchored, idempotent", function()
	local World = require(SSS.Server.World)
	local Layout = require(RS.Shared.Layout)
	local w = World.Build()
	expect(w and w.Parent == workspace and w.Name == "World", "World.Build did not return workspace.World")
	local missing = {}
	for _, a in ANCHORS do
		if not find(w, a) then
			table.insert(missing, a)
		end
	end
	expect(#missing == 0, "missing anchors: " .. table.concat(missing, ", "))
	-- pegs / kickers / bins carry their attributes
	local pegs, kick, bins = 0, 0, 0
	for _, p in (find(w, "Machine.Pegs") :: Instance):GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("PegId") then
			pegs += 1
		end
	end
	for _, p in (find(w, "Machine.Kickers") :: Instance):GetChildren() do
		if p:GetAttribute("PegId") then
			kick += 1
		end
	end
	for i = 1, 11 do
		local b = find(w, "Machine.Bins.Bin_" .. i)
		if b and b:GetAttribute("Bin") == i and b:FindFirstChild("Value", true) then
			bins += 1
		end
	end
	expect(pegs == #Layout.Pegs, ("pegs %d ~= %d"):format(pegs, #Layout.Pegs))
	expect(kick == #Layout.Kickers, ("kickers %d ~= %d"):format(kick, #Layout.Kickers))
	expect(bins == 11, "bins with attribute + Value label: " .. bins)
	local cup = find(w, "Machine.JackpotBin") :: Model
	local ring = find(w, "Machine.GoldRing") :: Model
	expect(cup:IsA("Model") and cup.PrimaryPart and cup.PrimaryPart.Name == "Cup", "JackpotBin PrimaryPart Cup")
	expect(ring:IsA("Model") and ring.PrimaryPart and ring.PrimaryPart.Name == "Ring", "GoldRing PrimaryPart Ring")
	local prompt = nil
	for _, d in (find(w, "UpgradeBooth") :: Instance):GetDescendants() do
		if d:IsA("ProximityPrompt") and d:GetAttribute("KitAction") == "Upgrades" then
			prompt = d
		end
	end
	expect(prompt ~= nil, "UpgradeBooth has no prompt with KitAction = Upgrades")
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
	print(("qa world: %d parts, %d unanchored"):format(parts, #loose))
	expect(parts <= 6000, "over the 6,000 part budget: " .. parts)
	expect(#loose == 0, "unanchored static parts: " .. table.concat(loose, ", ", 1, math.min(#loose, 8)))
	-- deck tops where the contract says
	for d, y in { 40, 71.5, 115 } do
		local deck = find(w, "Machine.Decks.Deck_" .. d) :: BasePart
		local top = deck.Position.Y + deck.Size.Y / 2
		expect(math.abs(top - y) < 0.3, ("Deck_%d top %.2f ~= %.1f"):format(d, top, y))
	end
	local w2 = World.Build()
	expect(w2 == w, "second Build returned a different model")
	local worlds = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			worlds += 1
		end
	end
	expect(worlds == 1, "Build is not idempotent: " .. worlds .. " World models")
end)

test("qa models: every builder makes a model with a PrimaryPart, within budget", function()
	local Models = require(RS.Shared.Models)
	local Build = require(RS.Lib.Build)
	local cases: { any } = {
		{ "Cabinet", function() return Models.buildCabinet() end, 2500 },
		{ "Pegs", function() return Models.buildPegs() end, 400 },
		{ "Kickers", function() return Models.buildKickers() end, 100 },
		{ "Bins", function() return Models.buildBins() end, 200 },
		{ "JackpotBin", function() return Models.buildJackpotBin() end, 80 },
		{ "GoldRing", function() return Models.buildGoldRing() end, 80 },
		{ "DropRail1", function() return Models.buildDropRail(1) end, 200 },
		{ "DropRail3", function() return Models.buildDropRail(3) end, 200 },
		{ "Stairs", function() return Models.buildStairs() end, 800 },
		{ "Slide", function() return Models.buildSlide() end, 1200 },
		{ "BallPile", function() return Models.buildBallPile() end, 120 },
		{ "MegaBall", function() return Models.buildMegaBall(0) end, 20 },
		{ "CarryStack40", function() return Models.buildCarryStack(40, 0) end, 400 },
		{ "Tree", function() return Models.buildTree(1) end, 40 },
		{ "Hill", function() return Models.buildHill(2) end, 40 },
		{ "Cloud", function() return Models.buildCloud(3) end, 40 },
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
	print("qa models: " .. table.concat(line, " "))
	expect(#fails == 0, table.concat(fails, " | "))
end)

-- every Content path the code reads (grep of src/ for Content.*, O.*, I.*, server toast keys, Upgrades rows)
local CONTENT_KEYS = {
	"Announce.Jackpot", "Buttons.Buy", "Buttons.Drop", "Buttons.Max", "Buttons.Upgrades",
	"Decks.Low", "Decks.Mid", "Decks.Top",
	"Fall.Bin", "Fall.Gold", "Fall.Jackpot", "Fall.JackpotPay", "Fall.KickedOut", "Fall.MegaDrop", "Fall.NewBest",
	"Fall.Peg", "Fall.Slam", "Fall.SoClose",
	"GameName", "Hud.Busy", "Hud.Carry", "Hud.Combo", "Hud.LinedUp", "Hud.Pumped", "Hud.Speed", "Hud.Strength",
	"Hud.Tally", "Hud.Tickets", "Input.Drop.Touch", "Input.Drop.Keyboard", "Input.Drop.Gamepad",
	"Intro.WelcomeBack", "Intro.Title", "Intro.Skip", "Intro.Lines",
	"NextGoal.Deck", "NextGoal.Upgrade",
	"Onboarding.Climb", "Onboarding.HoldDrop", "Onboarding.Now", "Onboarding.Wait", "Onboarding.BuyFirst",
	"Onboarding.GoldTip", "Onboarding.GrabBall", "Onboarding.Slide", "Onboarding.SpendJackpot",
	"Onboarding.WaitLinedUp", "Onboarding.NextTimeLinedUp",
	"Prompts.Upgrades", "Signs.BoardTitle", "Signs.Booth", "Signs.BoothSub", "Signs.DeckLocked", "Signs.Jackpot",
	"Signs.Marquee", "Signs.Pile",
	"Training.DeckUnlocked", "Training.Pumped", "Training.SpeedEffect", "Training.SpeedMax", "Training.SpeedUp",
	"Training.StrengthEffect", "Training.StrengthMax", "Training.StrengthUp", "Training.DeckLocked",
	"Upgrades.Bought", "Upgrades.Cost", "Upgrades.Level", "Upgrades.NotEnough", "Upgrades.Title",
	"Upgrades.BallValue.Name", "Upgrades.BallValue.Desc", "Upgrades.PegBonus.Name", "Upgrades.PegBonus.Desc",
	"Upgrades.BinPower.Name", "Upgrades.BinPower.Desc", "Upgrades.GoldRing.Name", "Upgrades.GoldRing.Desc",
	"Kit.NextGoal.BuyNow", "Kit.NextGoal.Play",
}

test("qa content: every Content key the code uses exists and is non-empty", function()
	local Content = require(RS.Shared.Content) :: any
	local KitContent = require(RS.Lib.Kit.Shared.Content) :: any
	local missing = {}
	for _, key in CONTENT_KEYS do
		local cur: any = Content
		for part in string.gmatch(key, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		-- Kit.* keys may come from the kit defaults (merged)
		if cur == nil and string.sub(key, 1, 4) == "Kit." then
			cur = KitContent
			for part in string.gmatch(string.sub(key, 5), "[^%.]+") do
				cur = if type(cur) == "table" then cur[part] else nil
			end
		end
		local okType = (type(cur) == "string" and #cur > 0) or (type(cur) == "table" and next(cur) ~= nil)
		if not okType then
			table.insert(missing, key)
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
	-- the deck-locked toast is formatted with a number; the level-up templates with a number
	local ok1 = pcall(string.format, Content.Training.DeckLocked, 5)
	local ok2 = pcall(string.format, Content.Training.StrengthUp, 3)
	expect(ok1 and ok2, "Training templates don't format with a number")
	expect(#Content.Intro.Lines <= 3, "intro card has more than 3 lines")
end)

test("qa audio: an AudioIds module exists and every entry is a number", function()
	local mod = RS.Shared:FindFirstChild("AudioIds")
	expect(mod ~= nil, "no Shared.AudioIds: the game is silent (every Sfx.Play / PlayMusic is a no-op)")
	local ids = require(mod :: ModuleScript) :: any
	local bad = {}
	local function walk(t: any, path: string)
		for k, v in t do
			if type(v) == "table" then
				walk(v, path .. k .. ".")
			elseif type(v) ~= "number" then
				table.insert(bad, path .. tostring(k))
			end
		end
	end
	walk(ids, "")
	expect(#bad == 0, "non-number AudioIds: " .. table.concat(bad, ", "))
end)
