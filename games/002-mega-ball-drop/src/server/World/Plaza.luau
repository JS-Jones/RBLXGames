--!strict
--[[
	World/Plaza: the sunny plaza (owner: world-builder). Reuses Kit.World.Lobby (contract §2): origin (0, 0, 10),
	size (180, 130), Theme floors, no entry pad / podium / walls / title / kit decor (the machine is the title and
	the scatter is ours). Then:
	  - CollectionStand -> World.UpgradeBooth at Geo.Booth (east of the Pile, where the teleport drops you), facing
	    the Pile, recoloured Gold (gold = value); its sign moves with it; KitPrompt + model get KitAction = "Upgrades".
	  - ShopStand (skins) moves to Anchors.ShopStand (east plaza), facing the spawn.
	  - BoardWall moves to Anchors.BoardWall (east edge), facing the spawn.
	Plaza.Build(world): Model (KitLobby)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lib = ReplicatedStorage:WaitForChild("Lib")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitWorld = Lib:WaitForChild("Kit"):WaitForChild("World")
local Lobby: any = require(KitWorld:WaitForChild("Lobby") :: ModuleScript)
local Util: any = require(KitWorld:WaitForChild("Util") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)

local Geo = Models.Geo

local Plaza = {}

Plaza.Origin = Vector3.new(0, 0, 10)
Plaza.Size = Vector2.new(180, 130)

-- moves a stand model and the sign that belongs to it by the same rigid transform
local function moveWith(model: Model, extras: { Instance }, to: CFrame)
	local from = model:GetPivot()
	local delta = to * from:Inverse()
	model:PivotTo(to)
	for _, e in extras do
		if e:IsA("Model") then
			e:PivotTo(delta * e:GetPivot())
			e.Parent = model
		end
	end
end

local function facing(pos: Vector3, target: Vector3): CFrame
	return Util.flatLook(pos, target)
end

function Plaza.Build(world: Model): Model
	local theme = table.clone(Theme)
	theme.Colors = table.clone(Theme.Colors)
	theme.Colors.Collection = Theme.Colors.Gold -- the upgrade booth is gold (value)
	local content = {
		Shop = Content.Buttons.Shop,
		ShopPrompt = Content.Buttons.Shop,
		Collection = Content.Signs.Booth,
		CollectionSub = Content.Signs.BoothSub or Content.Buttons.Upgrades,
		CollectionPrompt = Content.Prompts.Upgrades,
		Board = Content.Signs.BoardTitle,
	}
	if Content.Signs.ShopSub then
		content.ShopSub = Content.Signs.ShopSub
	end
	local lobby = Lobby.Build(world, {
		origin = CFrame.new(Plaza.Origin),
		size = Plaza.Size,
		tileSize = 20,
		include = {
			EntryPad = false,
			Podium = false,
			Walls = false,
			Title = false,
			Decor = false,
			Collection = true,
		},
	}, theme, content)

	local signs = lobby:FindFirstChild("Signs")
	local function sign(name: string): { Instance }
		local s = signs and signs:FindFirstChild(name)
		return if s then { s } else {}
	end

	-- the Upgrade booth east of the Pile, facing it (and the Pile Home the teleport uses)
	local stand = lobby:FindFirstChild("CollectionStand")
	if stand and stand:IsA("Model") then
		local pos = Geo.Booth + Vector3.new(0, 2, 0)
		moveWith(stand, sign("CollectionSign"), facing(pos, Vector3.new(Geo.PileCenter.X, 2, Geo.PileCenter.Z + 6)))
		stand.Name = "UpgradeBooth"
		stand:SetAttribute("KitAction", "Upgrades")
		for _, d in stand:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				d:SetAttribute("KitAction", "Upgrades")
				d.ActionText = Content.Prompts.Upgrades
				d.ObjectText = Content.Signs.Booth
			end
		end
		stand.Parent = world
	end

	-- the skins shop, east-front (the east stair foot is at x 82, z 7)
	local shop = lobby:FindFirstChild("ShopStand")
	if shop and shop:IsA("Model") then
		local at = Geo.Anchors.ShopStand
		local pos = at.Position + Vector3.new(0, 2, 0)
		moveWith(shop, sign("ShopSign"), facing(pos, pos + at.LookVector))
	end

	-- the leaderboard wall on the south-east, facing the spawn
	local board = lobby:FindFirstChild("BoardWall")
	if board and board:IsA("Model") then
		local face = board.PrimaryPart
		if face then
			local at = Geo.Anchors.BoardWall
			local pos = Vector3.new(at.Position.X, face.Position.Y, at.Position.Z)
			moveWith(board, {}, facing(pos, pos + at.LookVector))
		end
	end
	return lobby
end

return Plaza
