--!strict
-- QA (round 1): static checks. Every module loads; World.Build anchors, budget, anchoring, idempotence; every
-- Models builder; Content keys used by the code exist; every card has text; HUD layout on 5 devices (with the
-- FLAP / DASH / FIRE / ZOOM buttons); pure HudMath helpers vs the server's numbers.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer")

local function walk(root: Instance, out: { ModuleScript })
	for _, d in root:GetDescendants() do
		if d:IsA("ModuleScript") then
			table.insert(out, d)
		end
	end
end

test("every module in Shared, Server.Game, Server.World and Lib loads", function()
	local mods: { ModuleScript } = {}
	walk(RS.Shared, mods)
	walk(SSS.Server.Game, mods)
	walk(SSS.Server.World, mods)
	table.insert(mods, SSS.Server.Game :: any)
	table.insert(mods, SSS.Server.World :: any)
	walk(RS.Lib, mods)
	local bad = {}
	for _, m in mods do
		-- client-only kit UI modules need a LocalPlayer; skip them here (UI/HudLayout + HudSlots + HudMath are pure)
		local full = m:GetFullName()
		if (string.find(full, "Lib.Kit.UI", 1, true) and m.Name ~= "HudLayout") or full == "ReplicatedStorage.Lib.HudKit" or full == "ReplicatedStorage.Lib.Sfx" then
			continue
		end
		local ok, err = pcall(require, m)
		if not ok then
			table.insert(bad, full .. ": " .. tostring(err))
		end
	end
	expect(#bad == 0, table.concat(bad, " | "))
	expect(#mods > 40, "found only " .. #mods .. " modules")
end)

test("pure client modules load headless (HudSlots, HudMath)", function()
	local UI = SP.StarterPlayerScripts.Client.UI
	expect(pcall(require, UI.HudSlots), "HudSlots")
	expect(pcall(require, UI.HudMath), "HudMath")
end)

local World = require(SSS.Server.World) :: any

test("World.Build: anchors, < 6000 parts, nothing loose, idempotent", function()
	local w = World.Build({ meshes = false })
	expect(w and w.Parent == workspace, "world in workspace")
	local need = { "Solid", "Bounds", "Nests.Start", "Nests.Goal", "Nests.Start.Spawns", "Nests.Start.Gate", "Tower.Pivot", "Tower.Cab", "Tower.Turret", "Spectate", "Lobby", "Lobby.Spawn", "Lobby.PodiumAnchor" }
	for _, path in need do
		local cur: Instance? = w
		for part in string.gmatch(path, "[^%.]+") do
			cur = cur and cur:FindFirstChild(part)
		end
		expect(cur ~= nil, "missing World." .. path)
	end
	expect(#w.Nests.Start.Spawns:GetChildren() >= 20, "20 spawns")
	local pivot = w.Tower.Pivot.Position
	expect((pivot - Vector3.new(0, 40, 0)).Magnitude < 1, "pivot " .. tostring(pivot))
	expect(math.abs(w.Nests.Start.Position.Z - 260) < 1 and math.abs(w.Nests.Goal.Position.Z + 260) < 1, "nest z")
	local parts, loose = 0, {}
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			local root = d.AssemblyRootPart
			-- the spinning radar dish is free on a motor hinge by design (Models.Cover.startRadar)
			local spinner = d.Parent and d.Parent.Name == "Radar" and d.Parent:FindFirstChildWhichIsA("HingeConstraint", true) ~= nil
			if not d.Anchored and not (root and root.Anchored) and not spinner then
				table.insert(loose, d:GetFullName())
			end
		end
	end
	print("QA world parts:", parts, "loose:", #loose)
	expect(parts < 6000, "parts " .. parts)
	expect(#loose == 0, "unanchored: " .. table.concat(loose, ", ", 1, math.min(#loose, 8)))
	local w2 = World.Build({ meshes = false })
	expect(w2 == w, "idempotent")
	local n = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "World" then
			n += 1
		end
	end
	expect(n == 1, "one World, found " .. n)
end)

test("every Models builder gives a Model with a PrimaryPart, within budget", function()
	local M = require(RS.Shared.Models) :: any
	local calls = {
		{ "Pigeon", function() return M.Pigeon.build() end },
		{ "Pigeon.fallback", function() return M.Pigeon.fallback() end },
		{ "Turret", function() return M.Turret.build() end },
		{ "Turret.fallback", function() return M.Turret.fallback() end },
		{ "Tower", function() return M.Tower.build() end },
		{ "Nest.Start", function() return M.Nest.build("Start") end },
		{ "Nest.Goal", function() return M.Nest.build("Goal") end },
		{ "Ground", function() return M.Ground.build() end },
		{ "Fence", function() return M.Fence.segment() end },
		{ "Cover.hangar", function() return M.Cover.hangar() end },
		{ "Cover.sandbags", function() return M.Cover.sandbags() end },
		{ "Cover.crates", function() return M.Cover.crates() end },
		{ "Cover.jeep", function() return M.Cover.jeep() end },
		{ "Cover.waterTower", function() return M.Cover.waterTower() end },
		{ "Cover.radar", function() return M.Cover.radar() end },
		{ "Scenery.tree", function() return M.Scenery.tree() end },
		{ "Lobby.board", function() return M.Lobby.board() end },
	}
	for _, k in { "jet", "helicopter", "bunker", "fuelTanks", "helipad", "windsock", "flagpole", "targetSign", "noPigeonsSign", "controlTower", "barracks" } do
		table.insert(calls, { "Props." .. k, function() return M.Props[k]() end })
	end
	local bad = {}
	for _, c in calls do
		local ok, m = pcall(c[2])
		if not ok then
			table.insert(bad, c[1] .. " errors: " .. tostring(m))
		elseif typeof(m) ~= "Instance" or not m:IsA("Model") then
			table.insert(bad, c[1] .. " not a Model")
		else
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			if not m.PrimaryPart then
				table.insert(bad, c[1] .. " no PrimaryPart")
			end
			if n > 400 then
				table.insert(bad, c[1] .. " parts " .. n)
			end
			m:Destroy()
		end
	end
	expect(#bad == 0, table.concat(bad, " | "))
end)

local Content = require(RS.Shared.Content) :: any

local PATHS = {
	"Announce.Count",
	"Announce.FinalRound",
	"Announce.FlockFled",
	"Announce.FlockWiped",
	"Announce.Go",
	"Announce.PigeonsWin",
	"Announce.Round",
	"Announce.Sweep",
	"Announce.Swept",
	"Announce.TurretFled",
	"Announce.YoureTurret",
	"Buttons",
	"Buttons.Dash",
	"Buttons.Fire",
	"Buttons.Flap",
	"Buttons.NextPigeon",
	"Buttons.Picked",
	"Buttons.PrevPigeon",
	"Buttons.Storm",
	"Buttons.Zoom",
	"Cards",
	"Counters",
	"Draft",
	"Draft.AutoPicked",
	"Draft.Round",
	"Draft.Sub",
	"Draft.Timer",
	"Draft.TitlePigeon",
	"Draft.TitleTurret",
	"Draft.WaitingOthers",
	"Feed.FirstAcross",
	"Feed.Poofed",
	"Feed.Swept",
	"Hints",
	"Hints.DashKeyboard",
	"Hints.Draft",
	"Hints.FlapKeyboard",
	"Hints.Goal",
	"Hints.Reveal",
	"Hints.TurretAimMouse",
	"Hints.TurretAimPad",
	"Hints.TurretAimTouch",
	"Hud.Left",
	"Hud.Out",
	"Hud.Ready",
	"Hud.Round",
	"Hud.Safe",
	"Hud.Spectating",
	"Hud.Timer",
	"Input",
	"Input.Storm.Keyboard",
	"Intro",
	"Intro.Lines",
	"Intro.Skip",
	"Intro.Title",
	"Intro.TurretLines",
	"Intro.TurretTitle",
	"Intro.WelcomeBack",
	"Kit",
	"Kit.Results.PlayAgain",
	"Lobby",
	"Lobby.FreeFly",
	"Lobby.JoinNextMatch",
	"Lobby.MatchRunning",
	"Lobby.NextTurret",
	"Lobby.Waiting",
	"Lobby.WaitingN",
	"Lobby.YouAreNext",
	"Lobby.YouArePigeon",
	"Pops",
	"Pops.AbilityUsed",
	"Pops.Blinded",
	"Pops.CloseCall",
	"Pops.Crossed",
	"Pops.Finished",
	"Pops.FirstAcross",
	"Pops.FullFlight",
	"Pops.Invisible",
	"Pops.Loading",
	"Pops.MultiHit",
	"Pops.Pinged",
	"Pops.Poof",
	"Pops.Poofed",
	"Pops.Pop",
	"Pops.Reloading",
	"Pops.ShieldPop",
	"Pops.Splat",
	"Pops.Storm",
	"Pops.Swept",
	"Pops.Visible",
	"Pops.Wipe",
	"Rarity",
	"Recap",
	"Recap.AllCrossed",
	"Recap.Left",
	"Recap.Line",
	"Recap.Next",
	"Recap.NonePoofed",
	"Recap.OneLeft",
	"Recap.TurretPoofs",
	"Recap.You.Crossed",
	"Recap.You.Out",
	"Reveal.Counter",
	"Reveal.FlockGot",
	"Reveal.FlockLine",
	"Reveal.FlockNothing",
	"Reveal.TurretGot",
	"Signs.Boards",
	"Signs.Cards",
	"Signs.Fence",
	"Signs.GoalNest",
	"Signs.HowTo",
	"Signs.Shop",
	"Signs.StartNest",
	"Signs.TurretQueue",
	"TurretName",
	"Upgrades",
}

test("every Content key the code uses exists (and is not empty)", function()
	local missing = {}
	for _, path in PATHS do
		local cur: any = Content
		for part in string.gmatch(path, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		if cur == nil or cur == "" then
			table.insert(missing, path)
		end
	end
	expect(#missing == 0, "missing Content." .. table.concat(missing, ", Content."))
end)

test("every card / upgrade id has Name, Desc, Stack and Rarity text; no placeholder text", function()
	local Cards = require(RS.Shared.Cards) :: any
	local bad = {}
	for id, d in Cards.Defs do
		local t = (if d.side == "pigeon" then Content.Cards else Content.Upgrades)[id]
		if not t or not t.Name or not t.Desc or not t.Stack or not t.Rarity then
			table.insert(bad, id)
		end
	end
	expect(#bad == 0, "card text missing: " .. table.concat(bad, ", "))
	local function scan(v: any, path: string)
		if type(v) == "string" then
			local low = string.lower(v)
			if string.find(low, "todo") or string.find(low, "coming soon") or string.find(low, "placeholder") or string.find(low, "lorem") then
				table.insert(bad, path)
			end
		elseif type(v) == "table" then
			for k, x in v do
				scan(x, path .. "." .. tostring(k))
			end
		end
	end
	scan(Content, "Content")
	expect(#bad == 0, "placeholder text: " .. table.concat(bad, ", "))
end)

test("AudioIds: { Music, Sfx } tables of positive ids (lib/Sfx shape); every sound the code plays has an id", function()
	local m = RS.Shared:FindFirstChild("AudioIds")
	expect(m ~= nil, "ReplicatedStorage.Shared.AudioIds is missing (client UI waits 2 s for it at start)")
	local ids = require(m :: ModuleScript) :: any
	expect(type(ids.Music) == "table" and type(ids.Sfx) == "table", "AudioIds must be { Music = {...}, Sfx = {...} }")
	for _, group in { "Music", "Sfx" } do
		for k, v in ids[group] do
			expect(type(v) == "number" and v > 0 and v == math.floor(v), "AudioIds." .. group .. "." .. tostring(k) .. " = " .. tostring(v))
		end
	end
	for _, name in { "Lobby", "Match" } do
		expect(ids.Music[name] ~= nil, "music " .. name .. " (UI/init plays it)")
	end
	local missing = {}
	for _, name in { "Ability", "Alarm", "Buy", "CardDeal", "CardFlip", "CardFlipEpic", "CardPick", "Click", "Crossed", "Crumb", "Dash", "DomeBonk", "Equip", "Error", "GateDrop", "Go", "Hint", "HitPoof", "HitPop", "Hover", "Legendary", "PartyHorn", "Ping", "Poof", "PoofYou", "PoopThrow", "Ready", "Recap", "Reveal", "ShellWhoosh", "ShieldPop", "Siren", "Splat", "Sweep", "Targeted", "Thud", "Tick", "Whoosh", "YouTurret" } do
		if ids.Sfx[name] == nil then
			table.insert(missing, name)
		end
	end
	expect(#missing == 0, "sounds played by the code with no AudioIds.Sfx id: " .. table.concat(missing, ", "))
end)

local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
local HudSlots = require(SP.StarterPlayerScripts.Client.UI.HudSlots) :: any

test("HUD layout: HudLayout.check(HudSlots) is empty on every device (incl. FLAP / DASH / FIRE / ZOOM)", function()
	for _, n in { "FlapBtn", "DashBtn", "FireBtn", "ZoomBtn", "Abilities", "StormBtn", "MatchBar", "Crumbs", "Build" } do
		expect(table.find(HudSlots.names, n) ~= nil, "slot " .. n .. " missing")
	end
	local problems = HudLayout.check(HudSlots.slots, HudSlots.opts)
	expect(#problems == 0, table.concat(problems, " | "))
	local devs = {}
	for _, d in HudLayout.Devices do
		table.insert(devs, d.name)
	end
	print("QA HudLayout devices:", table.concat(devs, ", "))
end)

test("HUD layout: touch buttons are big enough and on screen on phones (laptop too)", function()
	local sizes = {
		{ "phone", 844, 390, true, true },
		{ "small phone", 667, 375, true, true },
		{ "tablet", 1024, 768, true, false },
		{ "laptop", 1366, 768, false, false },
		{ "desktop", 1920, 1080, false, false },
	}
	for _, s in sizes do
		local L = HudLayout.compute(HudSlots.slots, s[2], s[3] - 58, { touch = s[4], small = s[5], exclusive = HudSlots.opts.exclusive })
		local ov = HudLayout.overlaps(L, HudSlots.slots, HudSlots.opts)
		expect(#ov == 0, s[1] .. ": " .. table.concat(ov, ", "))
		for _, n in HudSlots.control do
			local r = L.rects[n]
			expect(r ~= nil, s[1] .. " no rect for " .. n)
			expect(r.w >= 64 and r.h >= 64, s[1] .. " " .. n .. " too small " .. r.w .. "x" .. r.h)
			expect(r.x >= 0 and r.y >= 0 and r.x + r.w <= L.w and r.y + r.h <= L.h, s[1] .. " " .. n .. " offscreen")
		end
		local f, d = L.rects.FlapBtn, L.rects.DashBtn
		expect(not HudLayout.hits(f, d), s[1] .. " FLAP overlaps DASH")
		local fi, z = L.rects.FireBtn, L.rects.ZoomBtn
		expect(not HudLayout.hits(fi, z), s[1] .. " FIRE overlaps ZOOM")
		print(string.format("QA %s: FLAP %d,%d %dx%d DASH %d,%d FIRE %d,%d ZOOM %d,%d ABIL %d,%d", s[1], f.x, f.y, f.w, f.h, d.x, d.y, fi.x, fi.y, z.x, z.y, L.rects.Abilities.x, L.rects.Abilities.y))
	end
end)

local HudMath = require(SP.StarterPlayerScripts.Client.UI.HudMath) :: any

test("HudMath: clock, cooldown ring, recap / left lines, points text for every Config.Points key", function()
	local Config = require(RS.Shared.Config) :: any
	expect(HudMath.clock(24.2) == "0:25" and HudMath.clock(-3) == "0:00" and HudMath.clock(61) == "1:01", "clock")
	expect(HudMath.cooldownFrac(10, 2, 9) == 0.5 and HudMath.cooldownFrac(10, 2, 10) == 1 and HudMath.cooldownFrac(10, 2, 8) == 0, "cooldown frac")
	expect(HudMath.leftLine(Content, 1) == Content.Recap.OneLeft, "one left")
	expect(string.find(HudMath.leftLine(Content, 3), "3") ~= nil, "3 left")
	expect(string.find(HudMath.recapLine(Content, 2, 1), "2") ~= nil, "recap line")
	local generic = {}
	for key, n in Config.Points do
		if key == "crossPerRound" then
			continue -- a multiplier; the award key is "cross"
		end
		local t = HudMath.pointsText(Content, key, n)
		if t == "+" .. tostring(n) then
			table.insert(generic, key)
		end
	end
	expect(#generic == 0, "points keys with no pop text (plain +n): " .. table.concat(generic, ", "))
end)

test("HudMath.aimDir agrees with the server's TurretYaw / TurretPitch encoding", function()
	for _, dir in { Vector3.new(0, 0, 1), Vector3.new(1, -0.3, -0.5).Unit, Vector3.new(-0.7, 0.2, 0.7).Unit, Vector3.new(0, -0.5, -1).Unit } do
		local yaw = math.deg(math.atan2(-dir.X, -dir.Z))
		local pitch = math.deg(math.asin(dir.Y))
		local back = HudMath.aimDir(yaw, pitch)
		expect((back - dir).Magnitude < 1e-3, "round trip " .. tostring(dir) .. " -> " .. tostring(back))
		local cf = CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), 0).LookVector
		expect((cf - dir).Magnitude < 1e-3, "CFrame convention " .. tostring(cf))
	end
end)
