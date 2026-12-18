--!strict
--[[
	World: builds Rock Tycoon's mountain under workspace.World (owner: world-builder; contract §5, §7).
	Every static part is anchored. Positions come from Shared/Anchors.

	World.Build(): Model                   idempotent (returns the existing workspace.World). Applies the Theme
	        lighting. Children: Plot, Spawn (SpawnLocation), Railings, Board (Panel, Frame, FrontPane, SlotLid, Border,
	        Plinth, Pegs, Kickers, Bins, BinLabels, Sockets), Ledge (Deck, DropLine), Platform (Dais, Sign), Rack,
	        Factory (empty until pads: Tank, TankPad [a BasePart], Furnace [Mouth], Belt, Gates [Gate_<i>];
	        late: Elementals.<water|fire|lightning|void> + Elementals.Bays, Feeder, AutoBelt, Chute), Rebirth (altar,
	        from area5), BoardWall (BoardFace), Pebble (GOALS board), Booths (PassStand, CashSign, StarterSign;
	        only when Config.Monetization.Enabled), Pads,
	        Veins, Areas (edge, quarry, cave, magma, diamond, core), Scenery.
	        Attributes: HeroCamera, HeroCameraAlt (CFrame), PartCount. Watches workspace.AutoBelt (shows / removes
	        the Cliff Belt + chute) and ticks Board.Cup (the drifting x100 cup) at 10 Hz.
	World.applyPad(id, animate)            builds what pad `id` adds (pick* -> rack pickaxe, tank* -> Tank level,
	        furnace -> Furnace + Belt, smelt* -> furnace level, gate<i> -> Gate_<i>, area1..area4 -> open the gate,
	        area5 -> the Rebirth altar + elemental bays, water/fire/lightning/void -> producer (+ feeder),
	        autobelt -> Cliff Belt + chute).
	        Board, bins, gear and platform pads change nothing here (the game calls setBoard / setBins). Idempotent.
	        Built models get attribute BuiltAt = server time when `animate` (the client plays the build-in).
	World.resetPads()                      back to a fresh plot (rebirth): factory, late pieces and rack cleared,
	        gates closed, every Pad_<id> removed (Game/Pads respawns the visible ones).
	World.setBoard(layout, rows)           peg elements from the layout; rows <= `rows` shown
	World.setBins(n, values, boost)        rebuilds the bin row
	World.setVein(id, left)                vein depletion stage / stump
	World.padSpot(id): CFrame              the pad's floor centre (Anchors.Pads)
	World.spawnPad(id): Model              Pads.Pad_<id> (Models.Pad, attributes PadId, Price, Chain; BuyPrompt)
	World.removePad(id)                    the bought pad sinks 0.6 and fades (0.3 s), then is destroyed; renamed at
	        once (Pad_<id>_Bought) so spawnPad(id) builds a fresh one. Idempotent; no-op if it isn't there.
	World.root(): Model?                   workspace.World
]]

local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Shared = RS:WaitForChild("Shared")
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Anchors: any = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Sky = require(script.Sky)
local Cfg = require(script.Cfg)
local BoardWorld = require(script.Board)
local AreasWorld = require(script.Areas)
local Late = require(script.Late)

local World = {}

local G = Anchors.Ground
local state = { tank = 0, furnace = 0, pick = 0 }

local function model(parent: Instance, name: string): Model
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Model") then
		return f
	end
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function World.root(): Model?
	local w = workspace:FindFirstChild("World")
	if w and w:IsA("Model") then
		return w
	end
	return nil
end

local function stamp(inst: Instance, animate: boolean)
	if animate then
		inst:SetAttribute("BuiltAt", workspace:GetServerTimeNow())
	end
end

-- Core plot -----------------------------------------------------------------------------------------------------------

local function buildCore(root: Model)
	local plot = Models.Plot.build({ anchored = true })
	plot.Parent = root
	-- spawn sign just ahead-right of the spawn pad, facing the player (north face)
	local signAt = Anchors.Spawn.Position + Vector3.new(13, 0, 8)
	Models.Mk.block(plot, "SpawnSignPost", Vector3.new(0.8, 6, 0.8), CFrame.new(signAt + Vector3.new(0, 3, 0)), Theme.Colors.Wood, Theme.Materials.Default)
	local sign = Models.Mk.block(plot, "SpawnSign", Vector3.new(12, 5, 0.5), CFrame.new(signAt + Vector3.new(0, 7.5, 0)), Theme.Colors.Board, Theme.Materials.Default)
	Models.Mk.surface(sign, Enum.NormalId.Front, string.split(Content.Signs.Spawn, "\n"), { Theme.Colors.Gold, Theme.Colors.Text, Theme.Colors.Text })

	local spawnPad = Models.Plot.spawn({ anchored = true })
	spawnPad:PivotTo(CFrame.new(Anchors.Spawn.Position))
	local spawn = spawnPad:FindFirstChild("Spawn") :: BasePart
	spawn.Parent = root
	spawnPad:Destroy()

	-- railings on every cliff edge except the Drop Ledge, and the boulder wall between the plot and the quarry
	local rails = model(root, "Railings")
	local z = -0.6
	local function rail(a: Vector3, b: Vector3)
		Models.Plot.railing(a, b, { anchored = true }).Parent = rails
	end
	rail(Vector3.new(-89, G, z), Vector3.new(-62.5, G, z))
	rail(Vector3.new(62.5, G, z), Vector3.new(171, G, z))
	rail(Vector3.new(-149, 232, z), Vector3.new(-92, 232, z))
	rail(Vector3.new(-195, 226, z), Vector3.new(-151, 226, z))
	rail(Vector3.new(-241, 220, z), Vector3.new(-197, 220, z))
	local wall = model(rails, "QuarryWall")
	local C, M = Theme.Colors, Theme.Materials
	Models.Mk.block(wall, "Wall", Vector3.new(4, 10, 74), CFrame.new(-89, G + 5, -37), C.Cliff, M.Rock)
	Models.Mk.block(wall, "Wall", Vector3.new(4, 10, 56), CFrame.new(-89, G + 5, -114), C.Cliff, M.Rock)
	local rng = Random.new(7)
	for _, zz in { -10, -30, -52, -66, -96, -118, -134 } do
		local s = rng:NextNumber(5, 7)
		Models.Mk.cwedge(wall, "Facet", Vector3.new(s, s, s), CFrame.new(-86, G + s / 2, zz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), C.CliffLight, M.Rock, false)
	end

	local ledge = Models.Board.ledge({ anchored = true })
	ledge.Parent = root

	local platform = Models.Factory.platform({ anchored = true })
	platform:PivotTo(CFrame.new(Anchors.Platform.center))
	platform.Parent = root

	local rack = Models.Gear.rack({ anchored = true })
	rack:PivotTo(CFrame.new(Anchors.Rack.Position))
	rack.Parent = root

	local factory = model(root, "Factory")
	model(factory, "Gates")
	model(root, "Pads")
end

-- Factory pieces ------------------------------------------------------------------------------------------------------

local function factory(): Model?
	local root = World.root()
	local f = root and root:FindFirstChild("Factory")
	return if f and f:IsA("Model") then f else nil
end

local function setTank(level: number, animate: boolean)
	local f = factory()
	if not f or level <= state.tank then
		return
	end
	state.tank = level
	local old = f:FindFirstChild("Tank")
	if old then
		old:Destroy()
	end
	local tank = Models.Factory.tank(level, { anchored = true })
	tank:PivotTo(CFrame.new(Anchors.Tank))
	tank:SetAttribute("Cap", ({ 10, 25, 60, 150 })[level] or 10)
	stamp(tank, animate)
	tank.Parent = f
	if not f:FindFirstChild("TankPad") then
		local pm = Models.Factory.tankPad({ anchored = true })
		pm:PivotTo(CFrame.new(Anchors.TankPad.center))
		local pad = pm:FindFirstChild("TankPad") :: BasePart
		for _, p in pm:GetChildren() do
			if p ~= pad then
				p.Parent = pad
			end
		end
		pad.Parent = f
		stamp(pad, animate)
		pm:Destroy()
	end
end

local function setFurnace(level: number, animate: boolean)
	local f = factory()
	if not f or level <= state.furnace then
		return
	end
	state.furnace = level
	local old = f:FindFirstChild("Furnace")
	if old then
		old:Destroy()
	end
	local furnace = Models.Factory.furnace(level, { anchored = true })
	furnace:PivotTo(CFrame.new(Anchors.Furnace.Position))
	stamp(furnace, animate)
	furnace.Parent = f
	if not f:FindFirstChild("Belt") then
		local belt = Models.Factory.belt(Anchors.BeltPath, { anchored = true })
		belt:SetAttribute("Length", Anchors.BeltLength)
		stamp(belt, animate)
		belt.Parent = f
	end
end

local function setGate(i: number, animate: boolean)
	local f = factory()
	local gates = f and f:FindFirstChild("Gates")
	if not gates or gates:FindFirstChild("Gate_" .. i) or not Anchors.Gates[i] then
		return
	end
	local g = Models.Factory.gate(i, Cfg.gateMult(i), { anchored = true })
	g.Name = "Gate_" .. i
	g:PivotTo(Anchors.Gates[i])
	g:SetAttribute("S", Anchors.GateS[i])
	stamp(g, animate)
	g.Parent = gates
end

local function setRack(level: number, animate: boolean)
	local root = World.root()
	local rack = root and root:FindFirstChild("Rack")
	if not rack or level <= state.pick then
		return
	end
	state.pick = level
	local old = rack:FindFirstChild("Pickaxe")
	if old then
		old:Destroy()
	end
	local bar = rack:FindFirstChild("Bar")
	local at = bar and bar:FindFirstChild("Display")
	if not (at and at:IsA("Attachment")) then
		return
	end
	local pick = Models.Gear.pickaxe(level, { anchored = true })
	pick:PivotTo(at.WorldCFrame * CFrame.Angles(0, 0, math.rad(-12)))
	stamp(pick, animate)
	pick.Parent = rack
	rack:SetAttribute("Level", level)
end

local SMELT_LEVEL: { [string]: number } = { smelt2 = 2, smelt3 = 3, smelt4 = 4, smelt5 = 5 }
local TANK_LEVEL: { [string]: number } = { tank = 1, tank25 = 2, tank60 = 3, tank150 = 4 }

function World.applyPad(id: string, animate: boolean)
	if not World.root() then
		return
	end
	local anim = animate == true
	local pick = string.match(id, "^pick(%d)$")
	local gate = string.match(id, "^gate(%d)$")
	if pick then
		setRack(tonumber(pick) :: number, anim)
	elseif TANK_LEVEL[id] then
		setTank(TANK_LEVEL[id], anim)
	elseif id == "furnace" then
		setFurnace(1, anim)
	elseif SMELT_LEVEL[id] then
		setFurnace(1, false)
		setFurnace(SMELT_LEVEL[id], anim)
	elseif gate then
		setGate(tonumber(gate) :: number, anim)
	elseif Late.apply(World.root() :: Model, id, anim) then
		return
	elseif Anchors.PadArea[id] then
		AreasWorld.open(World.root() :: Model, Anchors.PadArea[id], anim)
	end
end

function World.resetPads()
	local root = World.root()
	if not root then
		return
	end
	local f = factory()
	if f then
		for _, c in f:GetChildren() do
			if c.Name == "Gates" then
				c:ClearAllChildren()
			else
				c:Destroy()
			end
		end
	end
	local rack = root:FindFirstChild("Rack")
	local p = rack and rack:FindFirstChild("Pickaxe")
	if p then
		p:Destroy()
	end
	if rack then
		rack:SetAttribute("Level", 0)
	end
	state.tank, state.furnace, state.pick = 0, 0, 0
	Late.reset(root)
	if workspace:GetAttribute("AutoBelt") == true then
		Late.apply(root, "autobelt", false)
	end
	for _, area in Anchors.PadArea do
		AreasWorld.close(root, area)
	end
	local pads = root:FindFirstChild("Pads")
	if pads then
		pads:ClearAllChildren()
	end
end

function World.setBoard(layout: any, rows: number)
	local root = World.root()
	local board = root and root:FindFirstChild("Board")
	if board and board:IsA("Model") then
		BoardWorld.setBoard(board, layout, rows)
	end
end

function World.setBins(n: number, values: { number }?, boost: number?)
	local root = World.root()
	local board = root and root:FindFirstChild("Board")
	if board and board:IsA("Model") then
		BoardWorld.setBins(board, n, values or Cfg.binValues(n), boost)
	end
end

function World.setVein(id: string, left: number)
	local root = World.root()
	if root then
		AreasWorld.setVein(root, id, left)
	end
end

function World.padSpot(id: string): CFrame
	return Anchors.Pads[id] or CFrame.new(0, G, -60)
end

function World.spawnPad(id: string): Model
	local root = World.root() :: Model
	local pads = model(root, "Pads")
	local name = "Pad_" .. id
	local existing = pads:FindFirstChild(name)
	if existing and existing:IsA("Model") then
		return existing
	end
	local chain = Anchors.PadChain[id] or "Board"
	local color: Color3? = nil
	local area = Anchors.PadArea[id]
	if area then
		local a = Anchors.Areas[area]
		color = if a then Theme.Areas[a.theme].Accent else Theme.Colors.Gold
	elseif chain == "Elemental" then
		local key = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
		color = Theme.Elementals[key] and Theme.Elementals[key].Accent
	end
	local info = Content.Pads[id]
	local label = if type(info) == "table" then info.Name else id
	local price = Cfg.padPrice(id)
	local pad = Models.Pad.build(chain, label, price, { anchored = true, color = color })
	pad.Name = name
	pad:PivotTo(World.padSpot(id))
	pad:SetAttribute("PadId", id)
	pad:SetAttribute("Price", price or 0)
	pad:SetAttribute("Chain", chain)
	pad.Parent = pads
	return pad
end

function World.removePad(id: string)
	local root = World.root()
	local pads = root and root:FindFirstChild("Pads")
	local pad = pads and pads:FindFirstChild("Pad_" .. id)
	if not (pad and pad:IsA("Model")) then
		return
	end
	-- rename at once so a respawn of the same id never finds it; sink + fade, then gone
	pad.Name = "Pad_" .. id .. "_Bought"
	pad:SetAttribute("Bought", true)
	local TP = Theme.Pads.Buy
	local info = TweenInfo.new(TP.SinkTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, d in pad:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Light") then
			(d :: any).Enabled = false
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			TweenService:Create(d, info, { CFrame = d.CFrame - Vector3.new(0, TP.Sink, 0), Transparency = 1 }):Play()
		end
	end
	Debris:AddItem(pad, TP.SinkTime + 0.1)
end

local function countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

function World.Build(): Model
	local existing = World.root()
	if existing then
		return existing
	end
	Sky.Apply()
	local root = Instance.new("Model")
	root.Name = "World"
	buildCore(root)
	BoardWorld.build(root)
	AreasWorld.build(root)
	Late.build(root)
	local scenery = Models.Scenery.build(5, { anchored = true })
	scenery.Parent = root
	state.tank, state.furnace, state.pick = 0, 0, 0
	root:SetAttribute("HeroCamera", CFrame.lookAt(Anchors.HeroEye, Anchors.HeroTarget))
	root:SetAttribute("HeroCameraAlt", CFrame.lookAt(Anchors.HeroAltEye, Anchors.HeroAltTarget))
	root:SetAttribute("PartCount", countParts(root))
	root.Parent = workspace
	-- the Cliff Belt follows workspace.AutoBelt (the autobelt pad or the Auto Carry pass)
	local function syncAutoBelt()
		if workspace:GetAttribute("AutoBelt") == true then
			Late.apply(root, "autobelt", true)
		else
			Late.removeAutoBelt(root)
		end
	end
	workspace:GetAttributeChangedSignal("AutoBelt"):Connect(syncAutoBelt)
	if workspace:GetAttribute("AutoBelt") == true then
		syncAutoBelt()
	end
	-- the drifting x100 cup: 10 Hz on the server time
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local board = root:FindFirstChild("Board")
		if board and board:IsA("Model") and board:FindFirstChild("Cup") then
			BoardWorld.stepCup(board, workspace:GetServerTimeNow())
		end
	end)
	return root
end

return World
