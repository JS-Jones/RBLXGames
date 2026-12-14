--!strict
--[[
	World/Deck: the lobby = the Kit lobby as an olive barracks deck raised 30 studs behind the Start nest, facing -Z
	(owner: world-builder). Contract §8: World.Lobby (kit), .Spawn, .PodiumAnchor, .Balcony.

	Deck.Build(world: Model): Model   builds Kit.World.Lobby at Theme.Field.LobbyPos (no EntryPad, no Collection, no
		kit walls: the front is an open balcony over the field, pigeons free-fly off it), renames it "Lobby", adds
		6 concrete pillars, a low railing (sides + back + the front corners), the "Balcony" anchor (invisible Part at
		the front edge centre, LookVector = -Z), the "TurretBoard" (Models.Lobby.board) and the HowTo / Cards signs.
	Deck.WireBoard(lobby)             keeps the board text in sync with workspace attributes KitWaiting, TurretNext,
		MatchPhase, MatchRound (server; safe to call once per build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local KitWorld = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World") :: ModuleScript)

local Deck = {}

local W, D = 110, 80
local C = Theme.Colors
local M = Theme.Materials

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
	local board = Models.Util.add(m, "Board", "Block", Vector3.new(14, 7, 0.5), cf * CFrame.new(0, 7.5, 0), C.Panel)
	Models.Util.solid(board)
	Models.Util.add(m, "Post", "Block", Vector3.new(1, 4, 1), cf * CFrame.new(0, 2, 0.6), C.ArmyOlive)
	Models.Util.text(board, Enum.NormalId.Front, text, color, { name = "Sign" })
end

function Deck.Build(world: Model): Model
	local origin = CFrame.new(Theme.Field.LobbyPos)
	local lobby = KitWorld.Lobby.Build(world, {
		origin = origin,
		size = Vector2.new(W, D),
		seed = 4,
		include = { EntryPad = false, Collection = false, Walls = false },
	}, Theme, {
		Title = Content.Intro.Title,
		Subtitle = Content.Lobby.FreeFly,
		Shop = Content.Signs.Shop,
		Board = Content.Signs.Boards,
	})
	lobby.Name = "Lobby"
	local hx, hz = W / 2, D / 2
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local extra = Instance.new("Model")
	extra.Name = "Barracks"
	extra.Parent = lobby
	local U = Models.Util
	-- pillars down to the grass
	local pillarH = origin.Position.Y - 4.2
	for _, x in { -hx + 6, 0, hx - 6 } do
		for _, z in { -hz + 6, hz - 6 } do
			U.solid(U.add(extra, "Pillar", "Block", Vector3.new(4, pillarH, 4), at(x, -4.2 - pillarH / 2, z), C.Tarmac, M.Concrete))
		end
	end
	-- low railing: back + sides fully, the front only at the corners (the balcony opening faces the field)
	local railH = 3
	local function rail(cx: number, cz: number, sx: number, sz: number)
		U.solid(U.add(extra, "Rail", "Block", Vector3.new(sx, railH, sz), at(cx, railH / 2, cz), C.ArmyOlive))
		U.add(extra, "RailCap", "Block", Vector3.new(sx + 0.4, 0.5, sz + 0.4), at(cx, railH + 0.25, cz), C.OliveDark)
	end
	rail(0, hz + 0.75, W + 3, 1.5)
	rail(-hx - 0.75, 0, 1.5, D)
	rail(hx + 0.75, 0, 1.5, D)
	rail(-hx + 14, -hz - 0.75, 28, 1.5)
	rail(hx - 14, -hz - 0.75, 28, 1.5)
	-- the open balcony edge: a magenta Neon lip so it reads as "launch here"
	local lip = U.add(extra, "BalconyLip", "Block", Vector3.new(W - 56, 0.3, 1.2), at(0, 0.15, -hz + 0.6), C.BrainMagenta, M.Neon)
	lip.CastShadow = false
	anchorPart(lobby, "Balcony", at(0, 2, -hz) * CFrame.Angles(0, 0, 0), Vector3.new(W - 56, 4, 2))
	-- the NEXT TURRET board where the kit's Collection stand would be (right side, facing the plaza centre)
	local board = Models.Lobby.board()
	local bpos = at(hx - 9, 0, -hz * 0.2).Position
	board:PivotTo(CFrame.lookAt(bpos, Vector3.new(origin.Position.X, bpos.Y, bpos.Z)))
	board.Parent = lobby
	-- how-to and cards signs by the balcony corners, facing the spawn
	local spawnPos = at(0, 0, hz - 16).Position
	for _, s in { { -hx + 16, Content.Signs.HowTo, C.KeyCyan, "HowToSign" }, { hx - 16, Content.Signs.Cards, C.LoafGold, "CardsSign" } } do
		local p = at(s[1] :: number, 0, -hz + 8).Position
		sign(lobby, s[4] :: string, CFrame.lookAt(p, Vector3.new(spawnPos.X, p.Y, spawnPos.Z)), s[2] :: string, s[3] :: Color3)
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

return Deck
