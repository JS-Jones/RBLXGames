--!strict
-- 50_qa_world (qa-playtester, round 1, M1): every module loads; World.Build gives every contract §7 anchor, stays
-- under budget, is anchored and idempotent; every Models builder builds with a PrimaryPart; Content keys the code uses
-- exist; AudioIds are numbers; HudLayout.check(HudSlots) is clean on every device; pad spots never collide.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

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

local function find(root: Instance, path: string): Instance?
	local cur: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

local function parts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local client = StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")

test("qa1 load: every module in Shared, Server.Game, Server.World and Lib requires; client pure helpers too", function()
	local allBad, total = {}, 0
	for _, root in { RS.Shared, SSS.Server.Game, SSS.Server.World } do
		local bad, n = requireAll(root)
		total += n
		for _, b in bad do
			table.insert(allBad, b)
		end
	end
	local bad, n = requireAll(RS.Lib, function(m: ModuleScript): boolean
		return m:IsDescendantOf(RS.Lib.Kit.UI) or m.Name == "HudKit"
	end)
	total += n
	for _, b in bad do
		table.insert(allBad, b)
	end
	for _, name in { "FallMath", "HudSlots" } do
		local m = client and client:FindFirstChild(name)
		local ok = m ~= nil and pcall(require, m :: ModuleScript)
		if not ok then
			table.insert(allBad, "client " .. name)
		end
	end
	print(("qa1 load: %d modules, %d failed"):format(total, #allBad))
	expect(total > 60, "modules found " .. total)
	expect(#allBad == 0, table.concat(allBad, " | "))
end)

test("qa1 world: every contract §7 anchor, <= 6,000 parts, anchored, idempotent", function()
	local World = require(SSS.Server.World) :: any
	local Anchors = require(RS.Shared.Anchors) :: any
	local w = World.Build()
	local missing = {}
	for _, path in {
		"Plot", "Spawn", "Railings", "Board.Panel", "Board.Frame", "Board.FrontPane", "Board.Pegs", "Board.Kickers",
		"Board.Bins", "Board.BinLabels", "Ledge.Deck", "Ledge.DropLine", "Platform.Dais", "Platform.Sign", "Rack",
		"Factory", "Factory.Gates", "Pads", "Veins", "Areas", "Areas.edge.Zone", "Areas.quarry.Gate", "Areas.quarry.Zone",
		"Areas.cave.Gate", "Scenery",
	} do
		if not find(w, path) then
			table.insert(missing, path)
		end
	end
	expect(#missing == 0, "missing anchors: " .. table.concat(missing, ", "))
	expect(w:FindFirstChild("Spawn") and (w :: any).Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
	expect(typeof(w:GetAttribute("HeroCamera")) == "CFrame" and type(w:GetAttribute("PartCount")) == "number", "HeroCamera / PartCount")
	-- every slot of all 16 rows is one Peg_<id> part
	local pegs = (w :: any).Board.Pegs
	local slots = 0
	for k = 1, 16 do
		local n = if k % 2 == 1 then 11 else 10
		for c = 1, n do
			slots += 1
			local p = pegs:FindFirstChild("Peg_" .. (k * 100 + c))
			if not p then
				table.insert(missing, "Peg_" .. (k * 100 + c))
			elseif p:GetAttribute("Row") ~= k then
				table.insert(missing, "Row attr " .. p.Name)
			end
		end
	end
	expect(#missing == 0, "peg slots: " .. table.concat(missing, ",", 1, math.min(#missing, 10)))
	-- every vein: a Model with PrimaryPart and the §4.1 attributes
	local badV = {}
	for area, list in Anchors.Veins do
		for _, e in list do
			local v = find(w, "Veins.Vein_" .. e.id)
			if not (v and v:IsA("Model") and v.PrimaryPart and v:GetAttribute("VeinId") == e.id and v:GetAttribute("Area") == area
				and type(v:GetAttribute("Rocks")) == "number" and type(v:GetAttribute("Max")) == "number" and v:GetAttribute("Tier")) then
				table.insert(badV, e.id)
			end
		end
	end
	expect(#badV == 0, "veins: " .. table.concat(badV, ","))
	local n = parts(w)
	print(("qa1 world: %d parts at build"):format(n))
	expect(n <= 6000 and n <= 3000, "part count " .. n)
	local loose = {}
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored and not d:FindFirstAncestor("GateTumbling") then
			table.insert(loose, d:GetFullName())
		end
	end
	expect(#loose == 0, "unanchored: " .. table.concat(loose, ", ", 1, math.min(#loose, 8)))
	local w2 = World.Build()
	expect(w2 == w and parts(w2) == n and #workspace:GetChildren() > 0, "idempotent")
	local worlds = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			worlds += 1
		end
	end
	expect(worlds == 1, "one World")
end)

test("qa1 world at full M1 build: every M1 pad applied, still anchored and under budget; bins stay at the bottom", function()
	local World = require(SSS.Server.World) :: any
	local Config = require(RS.Shared.Config) :: any
	local w = World.Build()
	World.resetPads()
	for _, p in Config.Pads do
		if p.stage <= 2 then
			World.applyPad(p.id, false)
			World.spawnPad(p.id)
		end
	end
	World.setBins(15, Config.Bins.Values[15], 2)
	local n = parts(w)
	print(("qa1 world: %d parts with every stage 0-2 pad built and spawned, 15 bins"):format(n))
	expect(n <= 3000, "part count at full M1 " .. n)
	for _, path in { "Factory.Tank", "Factory.TankPad", "Factory.Furnace", "Factory.Belt", "Factory.Gates.Gate_1",
		"Factory.Gates.Gate_2", "Factory.Gates.Gate_3", "Rack.Pickaxe" } do
		expect(find(w, path) ~= nil, "built: " .. path)
	end
	expect(find(w, "Areas.quarry.Gate") == nil and find(w, "Areas.cave.Gate") == nil, "area gates open")
	local loose = {}
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored and not d:FindFirstAncestor("GateTumbling") then
			table.insert(loose, d:GetFullName())
		end
	end
	expect(#loose == 0, "unanchored: " .. table.concat(loose, ", ", 1, math.min(#loose, 8)))
	-- bins: every split keeps the row at the bottom (y 0..8) across x -60..60
	for _, nb in Config.Bins.Counts do
		World.setBins(nb, Config.Bins.Values[nb], 1)
		local bins = find(w, "Board.Bins") :: Instance
		local count, minX, maxX, maxY = 0, math.huge, -math.huge, -math.huge
		for _, b in bins:GetChildren() do
			if b:IsA("BasePart") and string.match(b.Name, "^Bin_") then
				count += 1
				minX = math.min(minX, b.Position.X - b.Size.X / 2)
				maxX = math.max(maxX, b.Position.X + b.Size.X / 2)
				maxY = math.max(maxY, b.Position.Y + b.Size.Y / 2)
			end
		end
		expect(count == nb, ("bins %d: %d Bin_ parts"):format(nb, count))
		expect(maxY <= 9 and minX >= -61 and maxX <= 61, ("bins %d at the bottom: x %.1f..%.1f top %.1f"):format(nb, minX, maxX, maxY))
	end
	World.resetPads()
	World.setBins(3, Config.Bins.Values[3], 1)
	expect(find(w, "Factory.Tank") == nil and find(w, "Areas.quarry.Gate") ~= nil and #(find(w, "Pads") :: Instance):GetChildren() == 0, "resetPads")
end)

test("qa1 models: every builder builds with a PrimaryPart, within budget", function()
	local Models = require(RS.Shared.Models) :: any
	local Anchors = require(RS.Shared.Anchors) :: any
	local cases = {
		{ "Plot.build", function() return Models.Plot.build() end, 600 },
		{ "Plot.railing", function() return Models.Plot.railing(Vector3.new(0, 250, 0), Vector3.new(20, 250, 0)) end, 60 },
		{ "Plot.spawn", function() return Models.Plot.spawn() end, 40 },
		{ "Board.build", function() return Models.Board.build() end, 80 },
		{ "Board.ledge", function() return Models.Board.ledge() end, 60 },
		{ "Bins.build", function() return Models.Bins.build(15, { 1, 2, 3, 4, 5, 8, 20, 20, 20, 8, 5, 4, 3, 2, 1 }, 1) end, 60 },
		{ "Bins.labels", function() return Models.Bins.labels(7, { 1, 2, 3, 8, 3, 2, 1 }, 1) end, 30 },
		{ "Factory.platform", function() return Models.Factory.platform() end, 80 },
		{ "Factory.tank", function() return Models.Factory.tank(4) end, 80 },
		{ "Factory.tankPad", function() return Models.Factory.tankPad() end, 20 },
		{ "Factory.furnace", function() return Models.Factory.furnace(5) end, 80 },
		{ "Factory.belt", function() return Models.Factory.belt(Anchors.BeltPath) end, 200 },
		{ "Factory.gate", function() return Models.Factory.gate(8, 2.5) end, 40 },
		{ "Ball.build", function() return Models.Ball.build("iron") end, 10 },
		{ "Ball.rock", function() return Models.Ball.rock("gold") end, 10 },
		{ "Ball.carryStack", function() return Models.Ball.carryStack(30, "stone") end, 40 },
		{ "Mine.vein", function() return Models.Mine.vein("iron", { size = "big", seed = 3, rocks = 24 }) end, 40 },
		{ "Pad.build", function() return Models.Pad.build("Factory", "Rock Tank", 8) end, 12 },
		{ "Gear.rack", function() return Models.Gear.rack() end, 30 },
		{ "Gear.pickaxe", function() return Models.Gear.pickaxe(6) end, 20 },
		{ "Gear.backpack", function() return Models.Gear.backpack(3) end, 20 },
		{ "Area.gate", function() return Models.Area.gate("Quarry", "ROPE BRIDGE") end, 60 },
		{ "Area.edge", function() return Models.Area.edge() end, 300 },
		{ "Area.quarry", function() return Models.Area.quarry() end, 400 },
		{ "Area.cave", function() return Models.Area.cave() end, 400 },
		{ "Scenery.build", function() return Models.Scenery.build(5) end, 1200 },
		{ "Scenery.pine", function() return Models.Scenery.pine(2) end, 12 },
	}
	local bad = {}
	for _, c in cases do
		local ok, m = pcall(c[2])
		if not ok then
			table.insert(bad, c[1] .. " errors: " .. tostring(m))
		elseif not (typeof(m) == "Instance" and m:IsA("Model") and m.PrimaryPart) then
			table.insert(bad, c[1] .. " has no PrimaryPart")
		else
			local n = parts(m)
			if n > c[3] then
				table.insert(bad, ("%s %d parts > %d"):format(c[1], n, c[3]))
			end
			m:Destroy()
		end
	end
	expect(#bad == 0, table.concat(bad, " | "))
end)

test("qa1 content, audio and HUD: keys the code uses exist, AudioIds are numbers, HudLayout clean", function()
	local Content = require(RS.Shared.Content) :: any
	local Config = require(RS.Shared.Config) :: any
	local Anchors = require(RS.Shared.Anchors) :: any
	local AudioIds = require(RS.Shared.AudioIds) :: any
	local missing = {}
	local function has(path: string)
		local cur: any = Content
		for part in string.gmatch(path, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		if cur == nil then
			table.insert(missing, path)
		end
	end
	-- every Content.X.Y the source uses (grep -rhoE "Content\.[A-Z]..." src) and every toast key the server sends
	for _, p in {
		"Areas.Locked", "Areas.NewArea", "Areas.Owned", "Buttons.Drop", "Buttons.Mine", "Buttons.SkipCam", "Fall.Bin",
		"Fall.Comet", "Fall.FirstDrop", "Fall.Jackpot", "Fall.JackpotPay", "Fall.MegaDrop", "Fall.NewBest", "Fall.Peg",
		"Fall.Slam", "Fall.Split", "Fall.Starter", "Fall.Warp", "Guide.AimTip", "Guide.Drop", "Guide.Progress",
		"Hud.Backpack", "Hud.BackpackFull", "Hud.BallWorth", "Hud.Carry", "Hud.Combo", "Hud.Money", "Hud.RebirthBar",
		"Hud.Tally", "Input.Mine.Touch", "Intro.Lines", "Intro.Skip", "Intro.Title", "Intro.WelcomeBack", "Kit.Currency",
		"Mining.GatePass", "Mining.Grabbed", "Mining.MinedOut", "Mining.NoPickaxe", "Mining.RockPop", "Mining.Smelted",
		"Mining.TankFull", "Mining.TankLoaded", "Mining.TooFar", "Pads.Bought", "Pads.Locked", "Pads.NotEnough",
		"Pads.Price", "ProgressMap.Top", "SafetyNet.Toast", "Signs.BestLane", "Signs.Bin", "Signs.Gate", "Signs.Ledge",
		"Signs.Platform", "Signs.Spawn", "Signs.Stump", "Signs.Tank", "Signs.TankCount", "Signs.ToolRack", "Signs.Vein",
		"Solo.Taken", "Tooltip.Backpack", "Tooltip.Platform", "Tooltip.Tank",
		"Mining.AreaEmpty", "Mining.NeedPickaxe", "Mining.NoTank", "Mining.PackFull", "Mining.PlatformFull",
		"NextGoal.BuyNow", "NextGoal.Save", "NextGoal.Area", "NextGoal.Mine",
		-- client Hud GUIDE_TEXT (every Guide.of step)
		"Guide.GrabBalls", "Guide.BuyPickaxe", "Guide.BuyTank", "Guide.BuyFurnace", "Guide.Mine", "Guide.Load",
		"Guide.Wait", "Guide.Grab", "Guide.DropAgain", "Guide.BuyGate", "Guide.FillPack", "Guide.BuyBridge",
		"Guide.MineIron", "Guide.Done", "Guide.BuyBackpack", "Guide.BuyNext",
	} do
		has(p)
	end
	for _, p in Config.Pads do
		local e = Content.Pads[p.id]
		if not (type(e) == "table" and type(e.Name) == "string") then
			table.insert(missing, "Pads." .. p.id .. ".Name")
		end
	end
	for area in Anchors.Veins do
		if not (Content.Areas[area] and type(Content.Areas[area].Name) == "string") then
			table.insert(missing, "Areas." .. area .. ".Name")
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
	local badA = {}
	for group, t in AudioIds do
		for name, id in t do
			if type(id) ~= "number" or id ~= math.floor(id) or id < 0 then
				table.insert(badA, group .. "." .. name)
			end
		end
	end
	expect(#badA == 0, "AudioIds not numbers: " .. table.concat(badA, ","))
	local zero = {}
	for name, id in AudioIds.Sfx do
		if id == 0 then
			table.insert(zero, name)
		end
	end
	table.sort(zero)
	print("qa1 audio: silent (id 0) sfx: " .. table.concat(zero, ","))
	local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
	local HudSlots = require((client :: Instance):FindFirstChild("HudSlots") :: ModuleScript) :: any
	local problems = HudLayout.check(HudSlots.slots, HudSlots.opts)
	print("qa1 hud: " .. #problems .. " layout problems")
	expect(#problems == 0, table.concat(problems, " | "))
	local names = {}
	for _, d in HudLayout.Devices do
		table.insert(names, d.name)
	end
	expect(#names >= 5, "devices checked: " .. table.concat(names, ","))
end)

test("qa1 pads: no two simultaneously visible pads share a spot (200 random buy orders, every stage)", function()
	local Config = require(RS.Shared.Config) :: any
	local Formula = require(RS.Shared.Formula) :: any
	local Anchors = require(RS.Shared.Anchors) :: any
	local rng = Random.new(11)
	local clashes = {}
	local seen = {}
	for _ = 1, 200 do
		local owned = {}
		for _ = 1, #Config.Pads do
			local vis = Formula.visibleList(owned, 1)
			if #vis == 0 then
				break
			end
			for i = 1, #vis do
				for j = i + 1, #vis do
					local a, b = Anchors.Pads[vis[i]].Position, Anchors.Pads[vis[j]].Position
					if (a - b).Magnitude < 9 then
						local key = vis[i] .. "+" .. vis[j]
						if not seen[key] then
							seen[key] = true
							table.insert(clashes, key)
						end
					end
				end
			end
			owned[vis[rng:NextInteger(1, #vis)]] = true
		end
	end
	expect(#clashes == 0, "pads on one spot at once: " .. table.concat(clashes, ", "))
end)
