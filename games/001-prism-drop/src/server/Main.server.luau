--!strict
-- Prism Drop: server game loop.
-- Builds the arena, runs rounds, tracks survivors and saves Wins / Best.

local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local rng = Random.new()

--------------------------------------------------------------------------
-- Remotes shared with the client
--------------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"

local statusValue = Instance.new("StringValue")
statusValue.Name = "Status"
statusValue.Value = "Loading..."
statusValue.Parent = remotes

-- ColorCall(colorIndex: number?, callTime: number, beat: number)
-- colorIndex 0 means "hide the banner".
local colorCall = Instance.new("RemoteEvent")
colorCall.Name = "ColorCall"
colorCall.Parent = remotes

remotes.Parent = ReplicatedStorage

local function setStatus(text: string)
	statusValue.Value = text
end

--------------------------------------------------------------------------
-- Look and feel
--------------------------------------------------------------------------
Lighting.ClockTime = 19.5
Lighting.Brightness = 2
Lighting.OutdoorAmbient = Color3.fromRGB(90, 80, 130)
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.3
atmosphere.Color = Color3.fromRGB(180, 160, 255)
atmosphere.Decay = Color3.fromRGB(80, 60, 140)
atmosphere.Parent = Lighting

--------------------------------------------------------------------------
-- Arena
--------------------------------------------------------------------------
type Tile = { part: BasePart, colorIndex: number }

local arenaFolder = Instance.new("Folder")
arenaFolder.Name = "Arena"
arenaFolder.Parent = workspace

local tiles: { Tile } = {}
local half = (Config.GRID + 1) / 2

for x = 1, Config.GRID do
	for z = 1, Config.GRID do
		local part = Instance.new("Part")
		part.Name = string.format("Tile_%d_%d", x, z)
		part.Anchored = true
		part.Size = Vector3.new(Config.TILE - Config.GAP, 1, Config.TILE - Config.GAP)
		part.Position = Config.ARENA_ORIGIN + Vector3.new((x - half) * Config.TILE, 0, (z - half) * Config.TILE)
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Color = Color3.fromRGB(60, 60, 80)
		part.Parent = arenaFolder
		table.insert(tiles, { part = part, colorIndex = 0 })
	end
end

local arenaSpan = Config.GRID * Config.TILE

-- Glowing void under the arena: touching it ends your run.
local void = Instance.new("Part")
void.Name = "Void"
void.Anchored = true
void.CanCollide = false
void.Size = Vector3.new(arenaSpan + 80, 2, arenaSpan + 80)
void.Position = Config.ARENA_ORIGIN - Vector3.new(0, 18, 0)
void.Material = Enum.Material.Neon
void.Color = Color3.fromRGB(40, 10, 70)
void.Transparency = 0.15
void.Parent = arenaFolder

void.Touched:Connect(function(hit: BasePart)
	local character = hit.Parent
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
	end
end)

-- Lobby sign
local sign = Instance.new("Part")
sign.Name = "Sign"
sign.Anchored = true
sign.Size = Vector3.new(40, 14, 1)
sign.Position = Config.LOBBY_POSITION + Vector3.new(0, 9, 30)
sign.Material = Enum.Material.SmoothPlastic
sign.Color = Color3.fromRGB(25, 22, 40)
sign.Parent = workspace

local surface = Instance.new("SurfaceGui")
surface.Face = Enum.NormalId.Front
surface.CanvasSize = Vector2.new(800, 280)
surface.Parent = sign

local signText = Instance.new("TextLabel")
signText.Size = UDim2.fromScale(1, 1)
signText.BackgroundTransparency = 1
signText.Font = Enum.Font.GothamBlack
signText.TextScaled = true
signText.TextColor3 = Color3.fromRGB(240, 230, 255)
signText.Text = "PRISM DROP\nA colour is called. Every other tile falls.\nBe the last one standing."
signText.Parent = surface

-- Face the sign toward the spawn.
sign.CFrame = CFrame.lookAt(sign.Position, Config.LOBBY_POSITION + Vector3.new(0, 9, 0))

local function shuffleColors()
	-- Every colour appears at least once, the rest are random.
	local count = #Config.COLORS
	local order = table.create(#tiles, 0)
	for i = 1, #tiles do
		order[i] = if i <= count then i else rng:NextInteger(1, count)
	end
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for i, tile in tiles do
		tile.colorIndex = order[i]
		tile.part.Color = Config.COLORS[order[i]].Color
	end
end

local function dropAllExcept(colorIndex: number)
	for _, tile in tiles do
		if tile.colorIndex ~= colorIndex then
			tile.part.CanCollide = false
			tile.part.Transparency = 0.9
		end
	end
end

local function restoreTiles()
	for _, tile in tiles do
		tile.part.CanCollide = true
		tile.part.Transparency = 0
	end
end

shuffleColors()

--------------------------------------------------------------------------
-- Player data
--------------------------------------------------------------------------
local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("PrismDrop_v1")
	end)
	if ok then
		store = result
	else
		warn("DataStore unavailable, progress will not save:", result)
	end
end

type Stats = { wins: IntValue, best: IntValue }
local stats: { [Player]: Stats } = {}
local loaded: { [Player]: boolean } = {}

local function savePlayer(player: Player)
	local s = stats[player]
	local ds = store
	if not (ds and s and loaded[player]) then
		return
	end
	local ok, err = pcall(function()
		ds:SetAsync(tostring(player.UserId), { wins = s.wins.Value, best = s.best.Value })
	end)
	if not ok then
		warn("Save failed for", player.Name, err)
	end
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = leaderstats

	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Parent = leaderstats

	leaderstats.Parent = player
	stats[player] = { wins = wins, best = best }

	local ds = store
	if ds then
		local ok, data = pcall(function()
			return ds:GetAsync(tostring(player.UserId))
		end)
		if ok then
			if type(data) == "table" then
				wins.Value = math.max(wins.Value, tonumber(data.wins) or 0)
				best.Value = math.max(best.Value, tonumber(data.best) or 0)
			end
			loaded[player] = true
		else
			warn("Load failed for", player.Name, data)
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	savePlayer(player)
	stats[player] = nil
	loaded[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		savePlayer(player)
	end
end)

--------------------------------------------------------------------------
-- Round loop
--------------------------------------------------------------------------
local function isAlive(player: Player): boolean
	local character = player.Character
	if not character or player.Parent ~= Players then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return false
	end
	-- Fell below the arena floor.
	return root.Position.Y > Config.ARENA_ORIGIN.Y - 6
end

local function placeOnArena(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local tile = tiles[rng:NextInteger(1, #tiles)]
	character:PivotTo(CFrame.new(tile.part.Position + Vector3.new(0, 5, 0)))
end

local function countAlive(alive: { [Player]: boolean }): number
	local n = 0
	for player in alive do
		if isAlive(player) then
			n += 1
		else
			alive[player] = nil
		end
	end
	return n
end

local function listNames(alive: { [Player]: boolean }): string
	local names = {}
	for player in alive do
		table.insert(names, player.DisplayName)
	end
	table.sort(names)
	return table.concat(names, ", ")
end

local function runRound()
	local alive: { [Player]: boolean } = {}
	local contestants = 0
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			alive[player] = true
			contestants += 1
		end
	end
	if contestants == 0 then
		return
	end

	local multiplayer = contestants >= 2
	restoreTiles()
	shuffleColors()
	for player in alive do
		placeOnArena(player)
	end

	for i = Config.READY_TIME, 1, -1 do
		setStatus(string.format("Get ready... %d", i))
		task.wait(1)
	end

	local callTime = Config.START_CALL_TIME
	local beat = 0
	while true do
		beat += 1
		shuffleColors()
		local pick = rng:NextInteger(1, #Config.COLORS)
		local colorName = Config.COLORS[pick].Name
		setStatus(string.format("Beat %d: get to %s!", beat, colorName:upper()))
		colorCall:FireAllClients(pick, callTime, beat)
		task.wait(callTime)

		dropAllExcept(pick)
		task.wait(Config.DROP_TIME)

		local remaining = countAlive(alive)
		for player in alive do
			local s = stats[player]
			if s and beat > s.best.Value then
				s.best.Value = beat
			end
		end

		restoreTiles()
		colorCall:FireAllClients(0, 0, beat)

		if remaining == 0 then
			break
		end
		if multiplayer and remaining <= 1 then
			break
		end
		if beat >= Config.MAX_BEATS then
			break
		end

		callTime = math.max(Config.MIN_CALL_TIME, callTime - Config.CALL_DECAY)
		task.wait(Config.BETWEEN_BEATS)
	end

	-- Decide winners.
	local remaining = countAlive(alive)
	local won = remaining > 0 and (multiplayer or beat >= Config.MAX_BEATS)
	if won then
		for player in alive do
			local s = stats[player]
			if s then
				s.wins.Value += 1
			end
			savePlayer(player)
		end
		setStatus(string.format("%s won after %d beats!", listNames(alive), beat))
	elseif remaining > 0 then
		-- Unreachable in practice, kept for clarity.
		setStatus(string.format("Round over at beat %d.", beat))
	else
		setStatus(string.format("Everyone fell! The round lasted %d beats.", beat))
	end

	task.wait(4)
	for player in alive do
		if player.Parent == Players then
			player:LoadCharacter()
		end
	end
end

while true do
	if #Players:GetPlayers() == 0 then
		setStatus("Waiting for players...")
		task.wait(1)
		continue
	end

	for i = Config.INTERMISSION, 1, -1 do
		setStatus(string.format("Next round in %d", i))
		task.wait(1)
	end

	local ok, err = pcall(runRound)
	if not ok then
		warn("Round error:", err)
		restoreTiles()
		colorCall:FireAllClients(0, 0, 0)
	end
end
