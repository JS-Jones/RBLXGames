--!strict
--[[
	World/Deck: the HANGAR DECK lobby (between matches) = the Kit lobby as a raised olive airbase deck behind the Start
	nest, facing -Z over the field (owner: world-builder). GDD §14 booth layout; contract §8 anchors.

	Deck.Build(world: Model): Model   builds Kit.World.Lobby at Theme.Field.LobbyPos (150 x 100; kit Spawn, Podium,
		Title; no kit Shop/Collection/EntryPad/Walls/Decor/BoardWall), renames it "Lobby" and adds:
		Balcony       invisible Part at the open front edge centre (LookVector -Z): pigeons free-fly off it
		ReadyPad      Part (Neon disc, CanTouch, CanQuery, no collide) at the deck centre; its ProximityPrompt
		              "KitPrompt" has KitAction = "Ready" (the server's Ready remote / touch decides)
		Booths        Model: BirdCoop, HatRack, TrailStand, Armory, SupplyDrop (Kit Booth.stand). Counter prompt
		              KitAction = "Shop" (SupplyDrop: "Passes"); the booth Model AND the counter prompt carry attribute
		              ShopTab = "bird" | "hat" | "trail" | "turret" | "robux" (TrailStand also ShopTab2 = "poof",
		              Armory ShopTab2 = "shell"). SupplyDrop tiles carry KitPass / KitProduct (kit Robux, free wiring).
		Pedestals     Model: one rotating preview pedestal per booth (same names), each with an anchored
		              "Turntable" part; Deck.WirePreviews spins them and cycles the featured looks
		BoardWall     Model with Part "BoardFace" (KitBoardFace = true, 36 x 14: 3 Kit BoardWall columns)
		TurretBoard   the NEXT TURRET board (Models.Lobby.board), next to the Armory
		Signs         Booth.sign VipSign (KitPass VIP), DoubleSign (KitPass DoubleCrumbs), StarterSign
		              (KitProduct RookieFlock), InviteSign (KitAction "Invite"), HowToSign, CardsSign
		Booths.Dressing  hutch + perched Dove/Parrot/Owl, coat tree with hats + mirror, dash hoop, shell rack, supply
		              crate with the parachute + Phoenix (static, anchored)
		Hangar, Barracks (pillars, railing, bunting, string lights, floodlights, crates)
	Deck.WireBoard(lobby)     keeps the board text in sync with workspace attributes KitWaiting, TurretNext,
		MatchPhase, MatchRound (server; safe to call once per build).
	Deck.WirePreviews(lobby)  server: spins every pedestal's Turntable (30 deg/s) and swaps its featured look every
		Deck.CycleSeconds (birds, hats on a pigeon, an orbiting pigeon with each Dash trail + a poof burst, turret
		skins and shells, the Exotic Flock on a supply crate). Meshes appear once Models.Mesh has them. Idempotent.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local Kit = ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit")
local KitWorld = require(Kit:WaitForChild("World") :: ModuleScript)
local Hangar = require(script.Parent.Hangar)

local Deck = {}

Deck.CycleSeconds = 6

local W, D = 150, 100
local C = Theme.Colors
local M = Theme.Materials
local U = Models.Util
local rad = math.rad
local Items = Content.Items :: { [string]: string }
local Signs = Content.Signs :: { [string]: string }
local Prompts = Content.Prompts :: { [string]: string }

local function anchorPart(parent: Instance, name: string, cf: CFrame, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size or Vector3.new(2, 2, 2)
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function sign(parent: Instance, name: string, cf: CFrame, text: string, color: Color3)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local board = U.add(m, "Board", "Block", Vector3.new(14, 7, 0.5), cf * CFrame.new(0, 7.5, 0), C.Panel)
	U.solid(board)
	U.add(m, "Post", "Block", Vector3.new(1, 4, 1), cf * CFrame.new(0, 2, 0.6), C.ArmyOlive)
	U.text(board, Enum.NormalId.Front, text, color, { name = "Sign" })
end

local function firstLine(s: string): string
	return (string.match(s, "^[^\n]+") or s)
end

local function rarityTile(key: string, rarity: string): { [string]: any }
	local R = Theme.Rarity :: { [string]: Color3 }
	return { key = key, label = Items[key] or key, sub = string.upper(rarity), color = R[rarity] or C.Panel }
end

-- one booth: Kit Booth.stand + ShopTab attributes + a rotating preview pedestal in front of it
local function booth(_lobby: Model, folders: { [string]: Model }, name: string, cf: CFrame, s: { [string]: any })
	local b = KitWorld.Booth.stand(folders.Booths, cf, {
		title = s.title,
		sub = s.sub,
		width = 18,
		items = s.items,
		action = s.action or "Shop",
		openText = s.openText,
		color = s.color,
		color2 = s.color2,
	}, Theme)
	b.Name = name
	b:SetAttribute("ShopTab", s.tab)
	if s.tab2 then
		b:SetAttribute("ShopTab2", s.tab2)
	end
	local counter = b:FindFirstChild("Counter")
	local prompt = counter and counter:FindFirstChild("KitPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt:SetAttribute("ShopTab", s.tab)
		if s.tab2 then
			prompt:SetAttribute("ShopTab2", s.tab2)
		end
		prompt.ObjectText = s.object or prompt.ObjectText
		prompt.MaxActivationDistance = 14
	end
	-- the pedestal sits 9 studs in front of the counter, on the booth's axis
	local pcf = cf * CFrame.new(0, 0, -11)
	Hangar.pedestal(folders.Pedestals, name, pcf, s.color)
	return b
end

-- an anchored static show model (birds stand, hats hang, shells rest)
local function place(m: Model?, cf: CFrame, parent: Instance)
	if not m then
		return
	end
	m:PivotTo(cf)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m.Parent = parent
end

-- booth dressing (cosmetics.md "Hangar Deck"): coop hutch + perched birds, coat tree with hats + mirror, a dash hoop,
-- the shell rack, the supply crate with its parachute. Placed beside each booth (booth-local +X side, or -X).
function Deck.dress(parent: Instance, coop: CFrame, hats: CFrame, trail: CFrame, arm: CFrame, sup: CFrame)
	local d = Instance.new("Model")
	d.Name = "Dressing"
	d.Parent = parent
	for n, v in { Coop = coop, Hats = hats, Trail = trail, Arm = arm, Sup = sup } do
		d:SetAttribute(n, v)
	end
	d:SetAttribute("Meshes", Models.Mesh.get("Pigeon") ~= nil)
	-- Bird Coop: a wooden hutch on the left of the booth + a perch with 3 idle birds
	local h = coop * CFrame.new(-14, 0, 1)
	local hutch = U.solid(U.add(d, "Hutch", "Block", Vector3.new(8, 6, 5), h * CFrame.new(0, 3, 0), C.Bark))
	for _, s in { -1, 1 } do
		U.add(d, "HutchRoof", "Wedge", Vector3.new(8.6, 2.2, 3), h * CFrame.new(0, 7.1, s * 1.5) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0), C.Straw)
	end
	U.add(d, "HutchDoor", "Cylinder", Vector3.new(0.3, 2.6, 2.6), h * CFrame.new(-1.8, 2.4, -2.55) * CFrame.Angles(0, rad(90), 0), C.Coal)
	local wire = U.add(d, "HutchWire", "Block", Vector3.new(3.4, 4, 0.2), h * CFrame.new(1.8, 3, -2.6), C.SteelSlate, M.Metal)
	wire.Transparency = 0.6
	local _ = hutch
	local perch = coop * CFrame.new(-14, 0, -5.5)
	for _, x in { -4.5, 4.5 } do
		U.add(d, "PerchPost", "Cylinder", Vector3.new(3.6, 0.4, 0.4), perch * CFrame.new(x, 1.8, 0) * CFrame.Angles(0, 0, rad(90)), C.Bark)
	end
	U.add(d, "Perch", "Cylinder", Vector3.new(9.4, 0.45, 0.45), perch * CFrame.new(0, 3.6, 0), C.Bark)
	for i, k in { "Dove", "Parrot", "Owl" } do
		local b = Models.Pigeon.build({ bird = k, trail = false, scale = 0.8 })
		Models.Pigeon.pose(b, Models.Pigeon.Poses.Idle(i))
		place(b, perch * CFrame.new((i - 2) * 3, 3.6, 0) * CFrame.Angles(0, rad((i - 2) * -20), 0), d)
	end
	-- Hat Rack: a coat tree with 3 hats on the right + a mirror
	local tree = hats * CFrame.new(14, 0, 1)
	U.solid(U.add(d, "TreeFoot", "Cylinder", Vector3.new(0.6, 3, 3), tree * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, rad(90)), C.Bark))
	U.solid(U.add(d, "TreePole", "Cylinder", Vector3.new(9, 0.5, 0.5), tree * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, rad(90)), C.Bark))
	for i, k in { "PilotCap", "PartyHat", "ChefHat" } do
		local a = rad(i * 120)
		local hook = tree * CFrame.Angles(0, a, 0)
		U.add(d, "TreeArm", "Cylinder", Vector3.new(1.6, 0.25, 0.25), hook * CFrame.new(0.8, 8, 0) * CFrame.Angles(0, 0, rad(30)), C.Bark)
		place(Models.Hats.build(k), hook * CFrame.new(1.5, 7.6, 0) * CFrame.Angles(0, -a, 0), d)
	end
	local mirror = hats * CFrame.new(14, 0, -5) * CFrame.Angles(0, rad(-25), 0)
	U.solid(U.add(d, "MirrorFrame", "Block", Vector3.new(4.6, 7.6, 0.4), mirror * CFrame.new(0, 3.8, 0.1), C.OliveDark))
	local glass = U.add(d, "Mirror", "Block", Vector3.new(4, 7, 0.1), mirror * CFrame.new(0, 3.8, -0.15), C.Chrome, M.Metal)
	glass.Reflectance = 0.4
	-- Trails & Poofs: a dash hoop (8 olive segments on 2 posts) beside the stand
	local hoop = trail * CFrame.new(-13, 0, 0)
	for i = 0, 7 do
		local a = i * math.pi / 4
		U.add(d, "Hoop", "Block", Vector3.new(4.2, 0.8, 0.8), hoop * CFrame.new(math.cos(a) * 5, 7 + math.sin(a) * 5, 0) * CFrame.Angles(0, 0, a + math.pi / 2), if i % 2 == 0 then C.ArmyOlive else C.KeyCyan)
	end
	for _, x in { -5.4, 5.4 } do
		U.solid(U.add(d, "HoopPost", "Block", Vector3.new(0.8, 7, 0.8), hoop * CFrame.new(x, 3.5, 0), C.SteelSlate, M.Metal))
	end
	-- Turret Armory: the shell rack (4 cradles) + ammo crates
	local rack = arm * CFrame.new(13, 0, 0)
	U.solid(U.add(d, "Shelf", "Block", Vector3.new(9, 0.6, 2.4), rack * CFrame.new(0, 3, 0), C.OliveDark))
	for _, x in { -4, 4 } do
		U.add(d, "ShelfLeg", "Block", Vector3.new(0.5, 3, 2), rack * CFrame.new(x, 1.5, 0), C.SteelSlate, M.Metal)
	end
	for i, k in { "WaterBalloon", "Tomato", "CreamPie", "RubberChicken" } do
		local x = -3.3 + (i - 1) * 2.2
		U.add(d, "Cradle", "Block", Vector3.new(1.6, 0.3, 1.6), rack * CFrame.new(x, 3.45, 0), C.Sand)
		place(Models.Shells.build(k, { scale = 0.6 }), rack * CFrame.new(x, 4.6, 0), d)
	end
	Hangar.crates(d, arm * CFrame.new(-13, 0, 1), 7)
	-- Supply Drop: the parachuted supply crate with the Phoenix perched on it
	local crate = Models.Shells.crate()
	crate:PivotTo(sup * CFrame.new(-14, 0, 1))
	crate.Parent = d
	local bird = Models.Pigeon.build({ bird = "Phoenix", trail = false })
	place(bird, sup * CFrame.new(-14, 5, 1), d)
	return d
end

function Deck.Build(world: Model): Model
	local origin = CFrame.new(Theme.Field.LobbyPos)
	local lobby = KitWorld.Lobby.Build(world, {
		origin = origin,
		size = Vector2.new(W, D),
		seed = 4,
		include = { EntryPad = false, Collection = false, Shop = false, Walls = false, Decor = false, BoardWall = false },
	}, Theme, {
		Title = Content.Intro.Title,
		Subtitle = Content.Lobby.FreeFly,
		Board = Content.Signs.Boards,
	})
	lobby.Name = "Lobby"
	local hx, hz = W / 2, D / 2
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local function facing(x: number, z: number, tx: number, tz: number): CFrame
		local p = at(x, 0, z).Position
		local t = at(tx, 0, tz).Position
		return CFrame.lookAt(p, Vector3.new(t.X, p.Y, t.Z))
	end
	local folders: { [string]: Model } = {}
	for _, n in { "Barracks", "Booths", "Pedestals", "Signs2" } do
		local f = Instance.new("Model")
		f.Name = n
		f.Parent = lobby
		folders[n] = f
	end
	local extra = folders.Barracks
	local signs = lobby:FindFirstChild("Signs") or folders.Signs2

	-- the podium: from the kit's right-back spot to the back-left corner, facing the plaza centre
	local podiumAnchor = lobby:FindFirstChild("PodiumAnchor") :: BasePart?
	if podiumAnchor then
		local old = podiumAnchor.CFrame
		local new = facing(-46, 30, 0, 0)
		local delta = new * old:Inverse()
		local move: { Instance } = { podiumAnchor }
		for _, n in { "Podium1", "Podium2", "Podium3", "PodiumDecor" } do
			local c = lobby:FindFirstChild(n)
			if c then
				table.insert(move, c)
			end
		end
		local ps = signs:FindFirstChild("PodiumSign")
		if ps then
			table.insert(move, ps)
		end
		for _, inst in move do
			if inst:IsA("BasePart") then
				inst.CFrame = delta * inst.CFrame
			elseif inst:IsA("Model") then
				inst:PivotTo(delta * inst:GetPivot())
			end
		end
	end

	-- pillars down to the grass (4 x 3)
	local pillarH = origin.Position.Y - 4.2
	for _, x in { -hx + 6, -hx / 3, hx / 3, hx - 6 } do
		for _, z in { -hz + 6, 0, hz - 6 } do
			U.solid(U.add(extra, "Pillar", "Block", Vector3.new(4, pillarH, 4), at(x, -4.2 - pillarH / 2, z), C.Tarmac, M.Concrete))
		end
	end
	-- railing: back + sides fully, the front only at the corners (the balcony opening faces the field)
	local railH = 3
	local function rail(cx: number, cz: number, sx: number, sz: number)
		U.solid(U.add(extra, "Rail", "Block", Vector3.new(sx, railH, sz), at(cx, railH / 2, cz), C.ArmyOlive))
		U.add(extra, "RailCap", "Block", Vector3.new(sx + 0.4, 0.5, sz + 0.4), at(cx, railH + 0.25, cz), C.OliveDark)
	end
	rail(-(hx + 33) / 2, hz + 0.75, hx - 33, 1.5)
	rail((hx + 33) / 2, hz + 0.75, hx - 33, 1.5)
	rail(-hx - 0.75, 0, 1.5, D)
	rail(hx + 0.75, 0, 1.5, D)
	local open = 64
	rail(-(hx + open / 2) / 2, -hz - 0.75, hx - open / 2, 1.5)
	rail((hx + open / 2) / 2, -hz - 0.75, hx - open / 2, 1.5)
	-- hazard stripes along the open balcony edge + a magenta Neon "launch here" lip
	for i = 0, 15 do
		local x = -open / 2 + (i + 0.5) * open / 16
		U.add(extra, "Hazard", "Block", Vector3.new(open / 16, 0.12, 2.4), at(x, 0.06, -hz + 2.6), if i % 2 == 0 then C.LoafGold else C.Coal)
	end
	U.add(extra, "BalconyLip", "Block", Vector3.new(open, 0.3, 1.2), at(0, 0.15, -hz + 0.6), C.BrainMagenta, M.Neon)
	anchorPart(lobby, "Balcony", at(0, 2, -hz), Vector3.new(open, 4, 2))

	-- the hangar behind the spawn: the deck's landmark (the back rail has a 72-stud gap for its door)
	U.solid(U.add(extra, "HangarFloor", "Block", Vector3.new(66, 4.4, 32), at(0, -2.2, hz + 16), C.Tarmac, M.Concrete))
	Hangar.shell(extra, at(0, 0, hz + 1))

	-- painted runway marks: a gold ring around the Ready Pad and centre lines to the balcony
	for i = 0, 5 do
		U.add(extra, "RunwayDash", "Block", Vector3.new(1, 0.1, 4), at(0, 0.05, -hz + 8 + i * 6.5), C.Stencil)
	end

	-- READY PAD (centre): a magenta Neon disc on a steel plinth, posts with chevrons and a hovering sign
	local rp = at(0, 0, 6)
	U.solid(U.add(extra, "ReadyPlinth", "Cylinder", Vector3.new(0.5, 14, 14), rp * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, rad(90)), C.SteelSlate, M.Metal))
	U.add(extra, "ReadyRim", "Cylinder", Vector3.new(0.3, 11.2, 11.2), rp * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, rad(90)), C.BrainMagenta, M.Neon)
	local pad = U.add(lobby, "ReadyPad", "Cylinder", Vector3.new(0.4, 10, 10), rp * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, rad(90)), C.Tarmac, M.Concrete)
	local floor = U.add(extra, "ReadyText", "Block", Vector3.new(7, 0.05, 3), rp * CFrame.new(0, 0.93, 0), C.Tarmac, M.Concrete)
	floor.Transparency = 1
	U.text(floor, Enum.NormalId.Top, Content.Lobby.Ready, C.BrainMagenta, { name = "ReadyFloor" })
	pad.CanTouch = true
	pad.CanQuery = true
	pad:SetAttribute("KitReadyPad", true)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "KitPrompt"
	pp.ActionText = Prompts.Ready or "Ready up"
	pp.ObjectText = Prompts.ReadyObject or "Ready Pad"
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp:SetAttribute("KitAction", "Ready")
	pp.Parent = pad
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local p = rp * CFrame.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		U.solid(U.add(extra, "ReadyPost", "Block", Vector3.new(1.2, 5, 1.2), p * CFrame.new(0, 2.5, 0), C.OliveDark))
		U.add(extra, "ReadyBeacon", "Ball", Vector3.one * 1.4, p * CFrame.new(0, 5.4, 0), C.BrainMagenta, M.Neon)
	end
	KitWorld.NeonSign.new(extra, CFrame.lookAt(rp.Position + Vector3.new(0, 12, 0), at(0, 12, hz).Position), firstLine(Signs.ReadyPad or "READY PAD"), {
		name = "ReadySign",
		width = 16,
		height = 3.4,
		color = C.BrainMagenta,
		lit = true,
		arrow = "Down",
	}, Theme)

	-- the five booths (GDD §14: Coop front-left, Hats front-right, Trails left, Armory right, Supply Drop back)
	local coopCF, hatCF, trailCF, armCF, supCF = facing(-46, -30, -6, 20), facing(46, -30, 6, 20), facing(-62, 2, 0, 2), facing(62, 2, 0, 2), facing(30, 34, 0, 0)
	booth(lobby, folders, "BirdCoop", coopCF, {
		title = firstLine(Signs.BirdCoop),
		sub = Content.Lobby.NewBirds,
		tab = "bird",
		object = Prompts.BirdCoopObject,
		openText = Prompts.BirdCoop,
		color = C.BrainMagenta,
		color2 = C.Stencil,
		items = {
			rarityTile("Dove", "Common"),
			rarityTile("Seagull", "Common"),
			rarityTile("Parrot", "Rare"),
			rarityTile("Owl", "Epic"),
			rarityTile("Flamingo", "Epic"),
			rarityTile("GoldenPigeon", "Legendary"),
		},
	})
	booth(lobby, folders, "HatRack", hatCF, {
		title = Signs.HatRack,
		tab = "hat",
		object = Prompts.HatRackObject,
		openText = Prompts.HatRack,
		color = C.Straw,
		color2 = C.Stencil,
		items = {
			rarityTile("PartyHat", "Common"),
			rarityTile("PilotCap", "Common"),
			rarityTile("CowboyHat", "Rare"),
			rarityTile("TopHat", "Epic"),
			rarityTile("VikingHelmet", "Epic"),
			rarityTile("RoyalCrown", "Legendary"),
		},
	})
	booth(lobby, folders, "TrailStand", trailCF, {
		title = Signs.TrailStand,
		tab = "trail",
		tab2 = "poof",
		object = Prompts.TrailStandObject,
		openText = Prompts.TrailStand,
		color = C.KeyCyan,
		color2 = C.Stencil,
		items = {
			rarityTile("JetStream", "Common"),
			rarityTile("Lightning", "Rare"),
			rarityTile("Rainbow", "Epic"),
			rarityTile("Confetti", "Common"),
			rarityTile("Fireworks", "Rare"),
			rarityTile("GoldCoins", "Legendary"),
		},
	})
	booth(lobby, folders, "Armory", armCF, {
		title = firstLine(Signs.Armory),
		sub = string.match(Signs.Armory, "\n(.+)$"),
		tab = "turret",
		tab2 = "shell",
		object = Prompts.ArmoryObject,
		openText = Prompts.Armory,
		color = C.OliveDark,
		color2 = C.Sand,
		items = {
			rarityTile("DesertCamo", "Common"),
			rarityTile("ToySoldier", "Rare"),
			rarityTile("DiscoDome", "Epic"),
			rarityTile("Tomato", "Common"),
			rarityTile("CreamPie", "Epic"),
			rarityTile("RubberChicken", "Legendary"),
		},
	})
	local S = Content.Store :: { [string]: any }
	local function robux(key: string, pass: boolean): { [string]: any }
		return { key = key, label = S[key] and S[key].Name or key, sub = S[key] and S[key].Desc or nil, color = if pass then C.LoafGold else C.KeyCyan, pass = pass or nil, product = (not pass) or nil }
	end
	booth(lobby, folders, "SupplyDrop", supCF, {
		title = Signs.SupplyDrop,
		sub = S.CosmeticNote,
		tab = "robux",
		action = "Passes",
		object = Prompts.SupplyDropObject,
		openText = Prompts.SupplyDrop,
		color = C.LoafGold,
		color2 = C.Stencil,
		items = {
			robux("VIP", true),
			robux("DoubleCrumbs", true),
			robux("ExoticFlock", true),
			robux("GoldArsenal", true),
			robux("CrumbsM", false),
			robux("BreadRain", false),
		},
	})

	Deck.dress(folders.Booths, coopCF, hatCF, trailCF, armCF, supCF)

	-- the NEXT TURRET board, right next to the Armory (front side), facing the plaza
	local board = Models.Lobby.board()
	board:PivotTo(facing(64, -22, 0, 4))
	board.Parent = lobby

	-- the leaderboard wall (3 Kit BoardWall columns) on the back-right, facing the plaza
	do
		local cf = facing(58, 32, 10, 0)
		local m = Instance.new("Model")
		m.Name = "BoardWall"
		m.Parent = lobby
		U.solid(U.add(m, "Backing", "Block", Vector3.new(40, 21, 2), cf * CFrame.new(0, 10.5, 1), C.ArmyOlive))
		local face = U.add(m, "BoardFace", "Block", Vector3.new(36, 14, 0.4), cf * CFrame.new(0, 9, -0.2), C.Panel)
		U.solid(face)
		face:SetAttribute("KitBoardFace", true)
		for _, b in { { 36.6, 0.4, 0, 16.2 }, { 36.6, 0.4, 0, 1.8 }, { 0.4, 14.4, -18.2, 9 }, { 0.4, 14.4, 18.2, 9 } } do
			U.add(m, "Glow", "Block", Vector3.new(b[1], b[2], 0.4), cf * CFrame.new(b[3], b[4], -0.4), C.LoafGold, M.Neon)
		end
		U.add(m, "Cap", "Block", Vector3.new(42, 1.2, 3), cf * CFrame.new(0, 21.6, 1), C.OliveDark)
		KitWorld.NeonSign.new(m, cf * CFrame.new(0, 19, -0.6), Content.Signs.Boards, {
			name = "BoardTitle",
			width = 22,
			height = 3,
			color = C.LoafGold,
			frame = false,
			lit = true,
		}, Theme)
		m.PrimaryPart = face
	end

	-- Robux signs at the deck entrance (flanking the spawn) + the one-time starter offer + invite
	local spawnPos = at(0, 0, hz - 16).Position
	local Booth = KitWorld.Booth
	local vip = Booth.sign(signs, facing(-16, 40, -16, 0), { title = Signs.Vip, sub = S.VIP and S.VIP.Desc, pass = "VIP", width = 10, color = C.LoafGold }, Theme)
	vip.Name = "VipSign"
	local dbl = Booth.sign(signs, facing(16, 40, 16, 0), { title = Signs.DoubleCrumbs, sub = S.DoubleCrumbs and S.DoubleCrumbs.Desc, pass = "DoubleCrumbs", width = 10, color = C.LoafGold }, Theme)
	dbl.Name = "DoubleSign"
	local st = Booth.sign(signs, facing(22, 18, 6, 40), { title = S.RookieFlock and S.RookieFlock.Name or "Rookie Flock", sub = S.StarterTag, product = "RookieFlock", width = 9, color = C.KeyCyan }, Theme)
	st.Name = "StarterSign"
	local inv = Booth.sign(signs, facing(-24, 26, -6, 40), { title = (Content.Signs :: any).Invite or "INVITE FRIENDS", sub = (Content.Signs :: any).InviteSub, action = "Invite", actionText = "Invite", width = 9, color = C.BrainMagenta }, Theme)
	inv.Name = "InviteSign"

	-- how-to and cards signs at the balcony corners, facing the spawn
	for _, s in { { -hx + 12, Content.Signs.HowTo, C.KeyCyan, "HowToSign" }, { hx - 12, Content.Signs.Cards, C.LoafGold, "CardsSign" } } do
		local p = at(s[1] :: number, 0, -hz + 5).Position
		sign(lobby, s[4] :: string, CFrame.lookAt(p, Vector3.new(spawnPos.X, p.Y, spawnPos.Z)), s[2] :: string, s[3] :: Color3)
	end

	-- dressing: floodlights at the four corners, bunting + string lights over the plaza, crates by the booths
	for _, c in { { -hx + 3, -hz + 3 }, { hx - 3, -hz + 3 }, { -hx + 3, hz - 3 }, { hx - 3, hz - 3 } } do
		Hangar.floodlight(extra, facing(c[1], c[2], 0, 0))
	end
	local flagColors = { C.BrainMagenta, C.LoafGold, C.KeyCyan, C.Stencil }
	local top = 21
	local hangarL, hangarR = at(-24, top + 3, hz + 1).Position, at(24, top + 3, hz + 1).Position
	Hangar.bunting(extra, hangarL, at(-hx + 3, top, -hz + 3).Position, flagColors, 4)
	Hangar.bunting(extra, hangarR, at(hx - 3, top, -hz + 3).Position, flagColors, 4)
	Hangar.lights(extra, at(-hx + 3, top - 1, hz - 3).Position, at(-hx + 3, top - 1, -hz + 3).Position, C.LoafGold, 14)
	Hangar.lights(extra, at(hx - 3, top - 1, hz - 3).Position, at(hx - 3, top - 1, -hz + 3).Position, C.LoafGold, 14)
	Hangar.lights(extra, at(-hx + 3, top - 1, -hz + 3).Position, at(hx - 3, top - 1, -hz + 3).Position, C.LoafGold, 20)
	local rng = Random.new(404)
	for i, c in { { -68, -18 }, { -68, 40 }, { -30, 46 } } do
		Hangar.crates(extra, at(c[1], 0, c[2]) * CFrame.Angles(0, rad(rng:NextNumber(0, 90)), 0), 40 + i)
	end
	return lobby
end

local function boardText(): string
	local phase = workspace:GetAttribute("MatchPhase")
	if type(phase) == "string" and phase ~= "" then
		return string.format(Content.Lobby.MatchRunning, tonumber(workspace:GetAttribute("MatchRound")) or 1)
	end
	local nextId = workspace:GetAttribute("TurretNext")
	if type(nextId) == "number" and nextId > 0 then
		local p = Players:GetPlayerByUserId(nextId)
		if p then
			return string.format(Content.Lobby.NextTurret, p.DisplayName)
		end
	end
	local missing = 2 - #Players:GetPlayers()
	if missing > 1 then
		return string.format(Content.Lobby.WaitingN, missing)
	elseif missing == 1 or workspace:GetAttribute("KitWaiting") == true then
		return Content.Lobby.Waiting
	end
	return Content.Lobby.FreeFly
end

function Deck.WireBoard(lobby: Instance)
	local board = lobby:FindFirstChild("TurretBoard")
	if not board or board:GetAttribute("Wired") then
		return
	end
	board:SetAttribute("Wired", true)
	local function refresh()
		pcall(function()
			Models.Lobby.setText(board, boardText())
		end)
	end
	for _, a in { "KitWaiting", "TurretNext", "MatchPhase", "MatchRound" } do
		workspace:GetAttributeChangedSignal(a):Connect(refresh)
	end
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	refresh()
end

-- preview shows: a key list per pedestal and a builder (key) -> (Model, offset on the turntable)
type Show = { keys: { string }, build: (key: string) -> (Model?, CFrame?) }

local function welded(m: Model, root: BasePart)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
		end
	end
end

local rarityOf: { [string]: number } = {}
local function rarity(key: string): Color3
	if next(rarityOf) == nil then
		local ok, cfg = pcall(require, Shared:WaitForChild("Config") :: ModuleScript)
		local items = ok and type(cfg) == "table" and cfg.Shop and cfg.Shop.items
		if type(items) == "table" then
			for _, it in items do
				if type(it) == "table" and type(it.id) == "string" then
					rarityOf[it.id] = if it.pass then 4 else (tonumber(it.rarity) or 1)
				end
			end
		end
		rarityOf.__loaded = 1
	end
	return Models.Looks.rarityColor(rarityOf[key] or 1)
end

local function shows(): { [string]: Show }
	return {
		BirdCoop = {
			keys = { "Sparrow", "Duck", "Toucan", "GoldenPigeon" },
			build = function(k)
				local m = Models.Pigeon.build(k)
				Models.Pigeon.pose(m, Models.Pigeon.Poses.Idle(0))
				return m, CFrame.new()
			end,
		},
		HatRack = {
			keys = { "VikingHelmet", "RoyalCrown", "ArmyBeret" },
			build = function(k)
				return Models.Pigeon.build("CityPigeon", k), CFrame.new()
			end,
		},
		TrailStand = {
			keys = Models.Looks.Order.trail,
			build = function(k)
				local m = Models.Pigeon.build({ bird = "CityPigeon", trail = false })
				Models.Cosmetics.trail(m, k)
				Models.Pigeon.pose(m, Models.Pigeon.Poses.Glide)
				-- the bird circles the turntable axis, banked; its trail draws the loop
				return m, CFrame.new(4.5, 2.5, 0) * CFrame.Angles(0, 0, rad(-25))
			end,
		},
		Armory = {
			keys = { "DesertCamo", "JungleCamo", "ToySoldier", "RoboSentry", "DiscoDome", "GoldSentry" },
			build = function(k)
				return Models.Turret.build({ skin = k, scale = 0.4 }), CFrame.Angles(0, math.pi, 0)
			end,
		},
		SupplyDrop = {
			keys = { "Phoenix", "RoboPigeon", "Peacock", "ChromeSentry" },
			build = function(k)
				if k == "ChromeSentry" then
					return Models.Turret.build({ skin = k, scale = 0.4 }), CFrame.Angles(0, math.pi, 0)
				end
				return Models.Pigeon.build(k), CFrame.new()
			end,
		},
	}
end

function Deck.WirePreviews(lobby: Instance)
	local peds = lobby:FindFirstChild("Pedestals")
	if not peds or peds:GetAttribute("Wired") or not RunService:IsServer() then
		return
	end
	peds:SetAttribute("Wired", true)
	local ok, list = pcall(shows)
	if not ok then
		return
	end
	type Slot = { tt: BasePart, base: CFrame, show: Show, i: number, model: Model?, name: string }
	local slots: { Slot } = {}
	for name, show in list :: { [string]: Show } do
		local ped = peds:FindFirstChild(name)
		local tt = ped and ped:FindFirstChild("Turntable")
		if tt and tt:IsA("BasePart") and #show.keys > 0 then
			table.insert(slots, { tt = tt, base = tt.CFrame, show = show, i = 0, model = nil, name = name })
		end
	end
	local poofKeys = Models.Looks.Order.poof
	local poofI = 0
	local function swap(sl: Slot)
		sl.i = sl.i % #sl.show.keys + 1
		local key = sl.show.keys[sl.i]
		local okb, m, off = pcall(sl.show.build, key)
		if not okb or typeof(m) ~= "Instance" then
			return
		end
		local model = m :: Model
		if sl.model then
			sl.model:Destroy()
		end
		model:PivotTo(sl.tt.CFrame * (off or CFrame.new()))
		welded(model, sl.tt)
		model.Parent = sl.tt.Parent
		sl.model = model
		local ped = sl.tt.Parent
		local ring = ped and ped:FindFirstChild("Ring")
		if ring and ring:IsA("BasePart") then
			ring.Color = rarity(key)
		end
		if sl.name == "TrailStand" then
			poofI = poofI % #poofKeys + 1
			pcall(Models.Cosmetics.poof, workspace, poofKeys[poofI], sl.tt.Position + Vector3.new(0, 3, 0))
		end
	end
	for k, sl in slots do
		task.delay(k * 0.3, swap, sl)
	end
	local angle = 0
	local acc = 0
	local cycle = 0
	RunService.Heartbeat:Connect(function(dt)
		angle = (angle + dt * rad(30)) % (2 * math.pi)
		acc += dt
		cycle += dt
		if acc < 1 / 30 then
			return
		end
		acc = 0
		for _, sl in slots do
			if sl.tt.Parent then
				local spin = if sl.name == "TrailStand" then angle * 6 else angle
				sl.tt.CFrame = sl.base * CFrame.Angles(0, spin, 0)
			end
		end
		if cycle >= Deck.CycleSeconds then
			cycle = 0
			-- rebuild the static dressing once the bird meshes have loaded (it was built with the fallbacks)
			local booths = lobby:FindFirstChild("Booths")
			local dr = booths and booths:FindFirstChild("Dressing")
			if dr and dr:GetAttribute("Meshes") == false and Models.Mesh.get("Pigeon") and Models.Mesh.get("PigeonPlain") then
				local a = dr:GetAttributes()
				dr:Destroy()
				pcall(Deck.dress, booths :: Instance, a.Coop, a.Hats, a.Trail, a.Arm, a.Sup)
			end
			for _, sl in slots do
				if sl.tt.Parent then
					pcall(swap, sl)
				end
			end
		end
	end)
end

return Deck
