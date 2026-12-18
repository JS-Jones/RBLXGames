--!strict
--[[
	World/Late: the late-game and plaza pieces (owner: world-builder; contract §7 "M2" anchors).

	Late.build(root)                    static plaza pieces, always there: BoardWall (Kit leaderboard face), Pebble
	        (Old Pebble + GOALS board, KitAction "Goals"), Booths (Kit Booth: PassStand stand with the 6 passes,
	        CashSign (KitProduct CashBag), StarterSign (KitProduct StarterBundle)). The Booths are built only when
	        Config.Monetization.Enabled (some approved pass / product id > 0); otherwise there is no Booths model.
	Late.apply(root, id, animate): boolean   builds what a late pad adds; true if `id` was one of these:
	        area5     -> World.Rebirth (the altar) + Factory.Elementals.Bays (4 empty bays)
	        water | fire | lightning | void -> Factory.Elementals.<id> (+ Factory.Feeder the first time)
	        autobelt  -> Factory.AutoBelt + Factory.Chute
	        Idempotent. Built models get BuiltAt when `animate`.
	Late.removeAutoBelt(root)           removes the Cliff Belt + chute (workspace.AutoBelt false)
	Late.reset(root)                    removes the altar, the elemental row, the feeder, the Cliff Belt and the chute.
]]

local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Anchors: any = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local KitWorld: any = require(RS:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World") :: ModuleScript)

local Late = {}

local ELEMENTS = { "water", "fire", "lightning", "void" }
local IS_ELEMENT: { [string]: boolean } = { water = true, fire = true, lightning = true, void = true }

local function folder(parent: Instance, name: string): Model
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Model") then
		return f
	end
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function stamp(inst: Instance, animate: boolean)
	if animate then
		inst:SetAttribute("BuiltAt", workspace:GetServerTimeNow())
	end
end

function Late.build(root: Instance)
	local C = Theme.Colors
	local wall = Models.Props.boardWall({ anchored = true })
	wall:PivotTo(Anchors.BoardWall)
	wall.Parent = root
	local pebble = Models.Props.pebble({ anchored = true })
	pebble:PivotTo(Anchors.Pebble)
	pebble.Parent = root
	-- purchase signs (Kit Booth: the prompts carry KitPass / KitProduct, Kit Robux does the rest). Review F6: none
	-- at all until the owner has approved products (Config.Monetization.Enabled), so nothing in the world says SOON.
	if not (Config.Monetization and Config.Monetization.Enabled) then
		return
	end
	local booths = folder(root, "Booths")
	local M = Content.Robux or {}
	local P = M.Passes or {}
	local S = M.Signs or {}
	local items = {}
	for _, key in { "DoubleCash", "BigBackpack", "FastFurnace", "GoldenPickaxe", "AutoCarry", "Vip" } do
		local info = P[key]
		table.insert(items, { key = key, label = if info then info.Name else key, sub = if info then info.Desc else nil, pass = true, color = C.Board })
	end
	local passLines = string.split(S.PassStand or "PASS STAND", "\n")
	local stand = KitWorld.Booth.stand(booths, Anchors.PassStand, {
		title = passLines[1],
		sub = passLines[2],
		width = 16,
		items = items,
		action = "Passes",
		color = C.Gold,
		color2 = C.Gold,
	}, Models.Mk.KitTheme)
	stand.Name = "PassStand"
	local cashLines = string.split(S.CashBooth or "CASH BOOTH", "\n")
	local cash = KitWorld.Booth.sign(booths, Anchors.CashSign, { title = cashLines[1], sub = cashLines[2], product = "CashBag", width = 8, color = C.Buy }, Models.Mk.KitTheme)
	cash.Name = "CashSign"
	local starterLines = string.split(S.StarterKiosk or "STARTER BUNDLE", "\n")
	local starter = KitWorld.Booth.sign(booths, Anchors.StarterSign, { title = starterLines[1], sub = starterLines[2], product = "StarterBundle", width = 8, color = C.Gold }, Models.Mk.KitTheme)
	starter.Name = "StarterSign"
end

local function factory(root: Instance): Model
	return folder(root, "Factory")
end

local function buildAltar(root: Instance, animate: boolean)
	if root:FindFirstChild("Rebirth") then
		return
	end
	local altar = Models.Pad.rebirth({ anchored = true })
	altar:PivotTo(Anchors.Altar)
	stamp(altar, animate)
	altar.Parent = root
	local row = folder(folder(factory(root), "Elementals"), "Bays")
	for _, id in ELEMENTS do
		if not row:FindFirstChild(id) then
			local bay = Models.Elemental.bay(id, { anchored = true })
			bay.Name = id
			bay:PivotTo(Anchors.Elementals[id])
			stamp(bay, animate)
			bay.Parent = row
		end
	end
end

local function buildElement(root: Instance, id: string, animate: boolean)
	local f = factory(root)
	local row = folder(f, "Elementals")
	if row:FindFirstChild(id) then
		return
	end
	local m = Models.Elemental.build(id, { anchored = true })
	m.Name = id
	m:PivotTo(Anchors.Elementals[id])
	stamp(m, animate)
	m.Parent = row
	if not f:FindFirstChild("Feeder") then
		local feeder = Models.Factory.feeder(Anchors.Feeder, { anchored = true })
		stamp(feeder, animate)
		feeder.Parent = f
	end
end

local function buildAutoBelt(root: Instance, animate: boolean)
	local f = factory(root)
	if not f:FindFirstChild("AutoBelt") then
		local belt = Models.Factory.autoBelt(Anchors.AutoBelt, { anchored = true })
		stamp(belt, animate)
		belt.Parent = f
	end
	if not f:FindFirstChild("Chute") then
		local chute = Models.Factory.chute({ anchored = true })
		stamp(chute, animate)
		chute.Parent = f
	end
end

function Late.apply(root: Instance, id: string, animate: boolean): boolean
	if id == "area5" then
		buildAltar(root, animate)
		return true
	elseif IS_ELEMENT[id] then
		buildAltar(root, false)
		buildElement(root, id, animate)
		return true
	elseif id == "autobelt" then
		buildAutoBelt(root, animate)
		return true
	end
	return false
end

function Late.removeAutoBelt(root: Instance)
	local f = root:FindFirstChild("Factory")
	if f then
		for _, name in { "AutoBelt", "Chute" } do
			local c = f:FindFirstChild(name)
			if c then
				c:Destroy()
			end
		end
	end
end

function Late.reset(root: Instance)
	local altar = root:FindFirstChild("Rebirth")
	if altar then
		altar:Destroy()
	end
	local f = root:FindFirstChild("Factory")
	if f then
		for _, name in { "Elementals", "Feeder", "AutoBelt", "Chute" } do
			local c = f:FindFirstChild(name)
			if c then
				c:Destroy()
			end
		end
	end
end

return Late
