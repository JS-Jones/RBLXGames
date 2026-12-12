--!strict
-- QA round 1: loading, world, models, content keys, audio ids, HUD layout (checklist items 1, 2, 3, 5, 6, 10).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer")

local function requireAll(root: Instance, skip: ((ModuleScript) -> boolean)?): { string }
	local bad = {}
	local list = { root }
	for _, d in root:GetDescendants() do
		table.insert(list, d)
	end
	for _, m in list do
		if m:IsA("ModuleScript") and not (skip and skip(m)) then
			local ok, err = pcall(require, m)
			if not ok then
				table.insert(bad, m:GetFullName() .. ": " .. tostring(err))
			end
		end
	end
	return bad
end

test("every module in Shared, Server.Game, Server.World and Lib (server side) loads", function()
	local bad = {}
	for _, root in { RS.Shared, SSS.Server.Game, SSS.Server.World } do
		for _, e in requireAll(root) do
			table.insert(bad, e)
		end
	end
	-- Lib: everything except the client-only UI tree (needs a LocalPlayer); its pure modules are required below
	for _, e in requireAll(RS.Lib, function(m: ModuleScript): boolean
		return m:IsDescendantOf(RS.Lib.Kit.UI) or m.Name == "Client"
	end) do
		table.insert(bad, e)
	end
	for _, n in { "HudLayout", "Format" } do
		local ok, err = pcall(require, RS.Lib.Kit.UI:FindFirstChild(n) :: ModuleScript)
		if not ok then
			table.insert(bad, n .. ": " .. tostring(err))
		end
	end
	-- the client's pure modules
	local client = SP.StarterPlayerScripts:FindFirstChild("Client")
	expect(client ~= nil, "no StarterPlayerScripts.Client")
	for _, n in { "HudSlots", "HudMath" } do
		local m = client and client:FindFirstChild(n)
		local ok, err = pcall(require, m :: ModuleScript)
		if not ok then
			table.insert(bad, n .. ": " .. tostring(err))
		end
	end
	expect(#bad == 0, table.concat(bad, "\n"))
end)

local World = require(SSS.Server.World) :: any

local function countParts(root: Instance): (number, { string })
	local n, loose = 0, {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			if not d.Anchored then
				table.insert(loose, d:GetFullName())
			end
		end
	end
	return n, loose
end

test("World.Build: contract anchors, < 6000 parts, all anchored, idempotent", function()
	local w = World.Build()
	expect(w == workspace:FindFirstChild("World"), "Build must return workspace.World")
	local den = w:FindFirstChild("Den")
	expect(den ~= nil, "no World.Den")
	for _, n in { "DenSpawn", "NozzleStart", "NozzleRoot", "Bounds", "Nav", "Gloves", "Gaps", "PopcornSpots", "Solid" } do
		expect(den:FindFirstChild(n) ~= nil, "missing Den." .. n)
	end
	local g1 = den.Gloves:FindFirstChild("Glove1")
	expect(g1 ~= nil, "missing Glove1")
	for _, n in { "Spring", "Zone", "CrankPoint" } do
		expect(g1:FindFirstChild(n, true) ~= nil, "Glove1 missing " .. n)
	end
	expect(g1:GetAttribute("Gate") == "", "Glove1 Gate")
	local zone = g1:FindFirstChild("Zone", true) :: BasePart
	expect(math.abs(zone.Size.X - 12) < 0.5 and math.abs(zone.Size.Z - 12) < 0.5, "zone 12 x 12: " .. tostring(zone.Size))
	for _, n in { "Sofa", "ArmchairA", "ArmchairB" } do
		local g = den.Gaps:FindFirstChild(n)
		expect(g ~= nil and g:GetAttribute("MaxSize") == "Small", "gap " .. n)
	end
	for i = 1, 10 do
		local s = den.PopcornSpots:FindFirstChild(string.format("Spot%02d", i))
		expect(s ~= nil and type(s:GetAttribute("Gate")) == "string", "spot " .. i)
	end
	local nodes = 0
	for _, c in den.Nav:GetChildren() do
		if c:IsA("BasePart") then
			nodes += 1
		end
	end
	print("nav nodes: " .. nodes .. " (contract 30-50)")
	expect(nodes >= 30, "nav nodes " .. nodes)
	local lobby = w:FindFirstChild("Lobby")
	expect(lobby ~= nil, "no World.Lobby")
	for _, n in { "Spawn", "EntryPad", "PodiumAnchor", "ChampStatue" } do
		expect(lobby:FindFirstChild(n, true) ~= nil, "Lobby missing " .. n)
	end
	local n1, loose = countParts(w)
	print(string.format("World parts: %d (den %d)", n1, (countParts(den))))
	expect(n1 < 6000, "parts " .. n1)
	expect(#loose == 0, "unanchored: " .. table.concat(loose, ", ", 1, math.min(#loose, 10)))
	local w2 = World.Build()
	expect(w2 == w, "second Build returned another model")
	local n2 = countParts(w2)
	expect(n2 == n1, "not idempotent: " .. n1 .. " -> " .. n2)
	local worlds = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			worlds += 1
		end
	end
	expect(worlds == 1, "World count " .. worlds)
end)

test("every Models builder: a Model with a PrimaryPart, a sane part count", function()
	local Models = require(RS.Shared.Models) :: any
	local args: { [string]: { any } } = {
		Crank = { 4 },
		GapSign = { "Small" },
		PosterFrame = { 6, 8, "Champ" },
		Trophy = { "Cup" },
		RingRopes = { 30 },
		LockerBank = { 4 },
	}
	local bad, lines = {}, {}
	for name, fn in Models do
		if type(fn) == "function" and string.sub(name, 1, 3) ~= "Set" and name ~= "Fire" then
			local a = args[name] or {}
			local ok, m = pcall(fn, table.unpack(a))
			if not ok then
				table.insert(bad, name .. " errored: " .. tostring(m))
			elseif typeof(m) ~= "Instance" or not m:IsA("Model") then
				table.insert(bad, name .. " returned " .. typeof(m))
			else
				local n = countParts(m)
				table.insert(lines, name .. "=" .. n)
				if not m.PrimaryPart then
					table.insert(bad, name .. " has no PrimaryPart")
				end
				if n > 400 then
					table.insert(bad, name .. " parts " .. n)
				end
				m:Destroy()
			end
		end
	end
	print("model parts: " .. table.concat(lines, " "))
	expect(#bad == 0, table.concat(bad, "\n"))
end)

test("Content keys used by the code exist", function()
	local C = require(RS.Shared.Content) :: any
	local paths = {
		"Intro.Lines", "Intro.Title", "Intro.Skip", "Villain", "GameName",
		"Announcer.Bell2", "Announcer.Bell3", "Announcer.BinFull", "Announcer.ChampWins", "Announcer.Gassed",
		"Announcer.GetUp", "Announcer.RearUp", "Announcer.RefCount", "Announcer.Slip", "Announcer.Sniff",
		"Announcer.Suction", "Announcer.Whiff", "Announcer.RoundStart", "Announcer.Binned", "Announcer.Rescue",
		"Announcer.Emptied", "Announcer.Knockdown", "Announcer.NewChampion",
		"Buttons.Action", "Buttons.Crank", "Buttons.Rescue", "Buttons.SelfEject", "Buttons.Shove", "Buttons.SteerLeft",
		"Buttons.SteerRight",
		"Hud.ArrowCrank", "Hud.ArrowZone", "Hud.Bell", "Hud.BellFinal", "Hud.BinTimer", "Hud.Knockdowns",
		"Hud.LatchBillboard", "Hud.NoseMeter", "Hud.Target", "Hud.TeamBinned", "Hud.TeamFree", "Hud.YouBinned",
		"Input.Crank", "Input.Rescue", "Input.Shove", "Input.Steer",
		"Signs.BoardTitle", "Signs.CollectionStand", "Signs.CrankHere", "Signs.EntryPad", "Signs.GapSmall",
		"Signs.GapTiny", "Signs.LobbyTitle", "Signs.Podium", "Signs.Poster", "Signs.ShopStand", "Signs.TVCabinet",
		"Stamps.Bell", "Stamps.Binned", "Stamps.ChampWins", "Stamps.Knockdown", "Stamps.NewChampion", "Stamps.Shrink",
		"Stamps.Slipped", "Store.Owned", "Store.SelfEject.Name", "Store.SelfEject.Desc",
		"Toasts.BinFull", "Toasts.Emptied", "Toasts.Freed", "Toasts.FreedBy", "Toasts.GloveArmedAll", "Toasts.LastLife",
		"Toasts.ShoveCooldown", "Toasts.ShoveTooSoon", "Toasts.SniffWarn", "Toasts.Sniffed",
		-- dynamic ids the server sends (toast / tip / pop / payout line keys / sizes / kit announce keys)
		"Toasts.EjectSaved", "Toasts.JoinedMid", "Toasts.ShoveProtected", "Toasts.SelfEjectUsed",
		"Toasts.SelfEjectBlocked", "Toasts.PopcornPartyGift",
		"Tips.FirstArrow", "Tips.FirstBinned", "Tips.FirstCrank", "Tips.FirstGassed", "Tips.FirstShrink",
		"Tips.FirstRearUp", "Tips.FirstSuction", "Tips.FirstArmed",
		"Pops.Bump", "Pops.BellSurvived", "Pops.Clutch", "Pops.Door", "Pops.FinalBell", "Pops.GloveArmed", "Pops.Kernel",
		"Pops.Knockdown", "Pops.Lured", "Pops.NewChampion", "Pops.Rescue", "Pops.Slip",
		"Kit.CoinLines.Minimum", "Kit.CoinLines.Boost", "Kit.CoinLines.Score", "Kit.EndReasons.teamWin",
		"Kit.EndReasons.allOut", "Kit.EndReasons.timeout", "Kit.EndReasons.error",
		"Sizes.Normal", "Sizes.Small", "Sizes.Tiny",
	}
	local missing = {}
	for _, p in paths do
		local cur: any = C
		for part in string.gmatch(p, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		if cur == nil then
			table.insert(missing, p)
		end
	end
	expect(#missing == 0, "missing Content keys: " .. table.concat(missing, ", "))
end)

test("AudioIds: the M1 stub exists and every entry is a number", function()
	local m = RS.Shared:FindFirstChild("AudioIds")
	expect(m ~= nil, "Shared.AudioIds missing (contract 11: M1 'AudioIds stub'); the client runs silent")
	if m then
		local ids = require(m :: ModuleScript) :: any
		for k, v in ids do
			expect(type(v) == "number" or type(v) == "table", "AudioIds." .. tostring(k) .. " is " .. type(v))
		end
	end
end)

test("HudLayout.check(HudSlots) is empty on every device", function()
	local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
	local HudSlots = require(SP.StarterPlayerScripts.Client.HudSlots) :: any
	local names = {}
	for _, d in HudLayout.Devices do
		table.insert(names, d.name)
	end
	print("devices: " .. table.concat(names, ", "))
	local problems = HudLayout.check(HudSlots.slots, HudSlots.opts)
	expect(#problems == 0, table.concat(problems, "\n"))
	-- every slot is bound by the HUD code (names list matches the slots)
	expect(#HudSlots.names == #HudSlots.slots, "names list")
end)
