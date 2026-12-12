--!strict
--[[
	World/LockerRoom: the lobby (owner: world-builder). The Kit Lobby themed with Theme + Content, renamed "Lobby",
	plus the M1 extras: the K.O. Nozzle champ statue (Models.Nozzle scale 1, posed FLEX, on a plinth with a gold plate
	and a NeonSign), ring ropes round the EntryPad, two locker banks behind the spawn.

	LockerRoom.Build(world: Instance): Model "Lobby"   idempotent. Kit anchors (contract 6.1): Spawn, ShopStand,
		CollectionStand, EntryPad, BoardWall.BoardFace, PodiumAnchor; plus ChampStatue (Model).
	The lobby floor centre is the world origin (0, 0, 0); its front (entry pad) is -Z; the den is far away at +Z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local Kit = ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit")
local KitWorld = Kit:WaitForChild("World")
local Lobby = require(KitWorld:WaitForChild("Lobby") :: ModuleScript)
local NeonSign = require(KitWorld:WaitForChild("NeonSign") :: ModuleScript)

local C = Theme.Colors

local LockerRoom = {}

local function split(s: string): (string, string)
	local a, b = string.match(s, "^(.-)\n(.*)$")
	if a and b then
		return a, b
	end
	return s, ""
end

function LockerRoom.Build(world: Instance): Model
	local existing = world:FindFirstChild("Lobby")
	if existing and existing:IsA("Model") then
		return existing
	end
	local shop, shopSub = split(Content.Signs.ShopStand)
	local play, playSub = split(Content.Signs.EntryPad)
	local lobby = Lobby.Build(world, {
		origin = CFrame.new(0, 0, 0),
		size = Vector2.new(120, 90),
		seed = 3,
		include = { Decor = false },
	}, Theme, {
		Title = Content.Intro.Title,
		Subtitle = Content.Intro.Lines[3],
		Shop = shop,
		ShopSub = shopSub,
		ShopPrompt = Content.Signs.ShopStand:match("^[^\n]+") or shop,
		Collection = Content.Signs.CollectionStand,
		CollectionSub = "",
		Play = play,
		PlaySub = playSub,
		Board = Content.Signs.BoardTitle,
		Podium = Content.Signs.Podium,
	})
	lobby.Name = "Lobby"

	-- ring ropes round the entry pad (open side toward the spawn, +Z)
	local pad = lobby:FindFirstChild("EntryPad")
	if pad and pad:IsA("BasePart") then
		local p = pad.Position
		local ropes = Models.RingRopes(24, { anchored = true })
		ropes:PivotTo(CFrame.new(p.X, 0, p.Z) * CFrame.Angles(0, math.pi, 0))
		ropes.Parent = lobby
	end

	-- the champ statue: front-left, facing the spawn
	do
		local statue = Instance.new("Model")
		statue.Name = "ChampStatue"
		local base = CFrame.new(-34, 0, -28) * CFrame.Angles(0, math.pi, 0)
		local plinth = Instance.new("Part")
		plinth.Name = "Plinth"
		plinth.Size = Vector3.new(22, 3, 30)
		plinth.CFrame = base * CFrame.new(0, 1.5, 0)
		plinth.Color = C.Walnut
		plinth.Material = Theme.Materials.Wood
		plinth.Anchored = true
		plinth.TopSurface = Enum.SurfaceType.Smooth
		plinth.Parent = statue
		local plate = Instance.new("Part")
		plate.Name = "Plate"
		plate.Size = Vector3.new(12, 2, 0.3)
		plate.CFrame = base * CFrame.new(0, 1.5, -15.2)
		plate.Color = C.ChampGold
		plate.Material = Theme.Materials.Metal
		plate.Anchored = true
		plate.CanCollide = false
		plate.Parent = statue
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Parent = plate
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Theme.UI.Font
		t.TextScaled = true
		t.TextColor3 = C.Ink
		t.Text = Content.Villain
		t.Parent = gui
		local champ = Models.Nozzle({ scale = Theme.Nozzle.StatueScale, anchored = true })
		champ:PivotTo(base * CFrame.new(0, 3, 2))
		Models.NozzleRig.SetPose(champ, "Flex", 2)
		champ.Parent = statue
		NeonSign.new(statue, base * CFrame.new(0, 36, 6) * CFrame.Angles(0, math.pi, 0), Content.Signs.LobbyTitle, {
			name = "StatueSign",
			width = 20,
			height = 6,
			color = C.ChampGold,
			lit = true,
		}, Theme)
		statue.PrimaryPart = plinth
		statue.Parent = lobby
	end

	-- locker banks behind the spawn
	for _, x in { -32, 32 } do
		local bank = Models.LockerBank(5, { anchored = true })
		bank:PivotTo(CFrame.new(x, 0, 42))
		bank.Parent = lobby
	end
	return lobby
end

return LockerRoom
