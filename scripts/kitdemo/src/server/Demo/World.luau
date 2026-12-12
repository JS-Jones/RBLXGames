--!strict
--[[
	Demo/World: the kit lobby (Lib.Kit.World.Lobby) plus a small target range ("arena") for Target Rush.
	World.Build(): Model     idempotent (workspace.World). Children: KitLobby, Arena (Floor, Backdrop, ArenaSpawn)
	World.lobby(): Model?    World.arenaSpawn(): CFrame    World.lobbySpawn(): CFrame
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(ReplicatedStorage.Lib.Build)
local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

local function buildArena(parent: Instance)
	local arena = Instance.new("Model")
	arena.Name = "Arena"
	local c = Config.Arena.center
	local size = Config.Arena.size
	Build.part({
		Name = "Floor",
		Size = size,
		Position = c - Vector3.new(0, size.Y / 2, 0),
		Color = Color3.fromRGB(64, 70, 150),
		Material = Enum.Material.SmoothPlastic,
		Parent = arena,
	})
	Build.part({
		Name = "Trim",
		Size = Vector3.new(size.X + 2, 0.4, size.Z + 2),
		Position = c - Vector3.new(0, size.Y + 0.2, 0),
		Color = Color3.fromRGB(255, 196, 46),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = arena,
	})
	local back = Build.part({
		Name = "Backdrop",
		Size = Vector3.new(size.X, 26, 2),
		Position = c + Vector3.new(0, 13, -size.Z / 2 - 1),
		Color = Color3.fromRGB(34, 38, 90),
		Material = Enum.Material.SmoothPlastic,
		Parent = arena,
	})
	for i = -2, 2 do
		Build.part({
			Name = "Stripe",
			Size = Vector3.new(0.6, 24, 0.4),
			Position = back.Position + Vector3.new(i * 12, 0, 1.2),
			Color = Color3.fromRGB(64, 200, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = arena,
		})
	end
	for _, sx in { -1, 1 } do
		Build.part({
			Name = "SideWall",
			Size = Vector3.new(2, 8, size.Z),
			Position = c + Vector3.new(sx * (size.X / 2 + 1), 4, 0),
			Color = Color3.fromRGB(255, 120, 170),
			Material = Enum.Material.SmoothPlastic,
			Parent = arena,
		})
	end
	Build.part({
		Name = "FrontWall",
		Size = Vector3.new(size.X, 8, 2),
		Position = c + Vector3.new(0, 4, size.Z / 2 + 1),
		Color = Color3.fromRGB(255, 120, 170),
		Material = Enum.Material.SmoothPlastic,
		Parent = arena,
	})
	local spawnPart = Build.part({
		Name = "ArenaSpawn",
		Size = Vector3.new(16, 0.2, 6),
		CFrame = CFrame.lookAt(c + Vector3.new(0, 0.1, size.Z / 2 - 8), c + Vector3.new(0, 0.1, -size.Z)),
		Color = Color3.fromRGB(88, 226, 120),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = arena,
	})
	spawnPart.Transparency = 0.4
	arena.Parent = parent
end

local function buildFallbackLobby(parent: Instance): Model
	-- Used only if Lib.Kit.World.Lobby is missing: a plain pad with the same anchor names.
	local m = Instance.new("Model")
	m.Name = "KitLobby"
	Build.part({ Name = "Floor", Size = Vector3.new(90, 2, 70), Position = Vector3.new(0, -1, 0), Color = Color3.fromRGB(110, 200, 255), Parent = m })
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Spawn"
	sp.Anchored = true
	sp.Neutral = true
	sp.Duration = 0
	sp.Size = Vector3.new(10, 1, 10)
	sp.CFrame = CFrame.new(0, 0.5, 25)
	sp.Color = Color3.fromRGB(88, 226, 120)
	sp.Parent = m
	local anchor = Build.part({ Name = "PodiumAnchor", Size = Vector3.new(1, 1, 1), CFrame = CFrame.lookAt(Vector3.new(-25, 0.5, 0), Vector3.new(0, 0.5, 0)), Transparency = 1, CanCollide = false, Parent = m })
	anchor.CanQuery = false
	local pad = Build.part({ Name = "EntryPad", Size = Vector3.new(12, 1, 12), Position = Vector3.new(0, 0.5, -25), Color = Color3.fromRGB(255, 196, 46), Material = Enum.Material.Neon, Parent = m })
	pad:SetAttribute("KitAction", "Play")
	m.Parent = parent
	return m
end

-- Kit v2: a Robux booth, a starter-pack sign and two AFK stations beside the lobby (Lib.Kit.World.Booth)
local function buildPlaza(parent: Instance)
	local ok, err = pcall(function()
		local Booth = require(ReplicatedStorage.Lib.Kit.World.Booth) :: any
		local plaza = Instance.new("Model")
		plaza.Name = "Plaza"
		plaza.Parent = parent
		local spots = Booth.row(CFrame.lookAt(Vector3.new(0, 0, 80), Vector3.new(0, 0, 0)), 3, 26)
		Booth.stand(plaza, spots[1], {
			title = "STORE",
			sub = "Passes & packs",
			items = {
				{ key = "DoubleCoins", label = "x2 Coins", pass = true },
				{ key = "Vip", label = "VIP", pass = true },
				{ key = "CoinPouch", label = "Coin Pouch", product = true },
			},
		})
		Booth.sign(plaza, spots[2], { title = "STARTER PACK", sub = "24 h only", product = "StarterBundle" })
		local st = Instance.new("Model")
		st.Name = "Stations"
		st.Parent = plaza
		Booth.station(st, spots[3] * CFrame.new(-5, 0, 0), "run1", "Run", { label = "RUN" })
		Booth.station(st, spots[3] * CFrame.new(5, 0, 0), "lift1", "Lift", { label = "LIFT" })
	end)
	if not ok then
		warn("[Demo.World] plaza: " .. tostring(err))
	end
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") then
		return existing
	end
	local world = Instance.new("Model")
	world.Name = "World"
	world.Parent = workspace
	local ok, lobby = pcall(function()
		local Lobby = require(ReplicatedStorage.Lib.Kit.World.Lobby) :: any
		return Lobby.Build(world)
	end)
	if not ok or not lobby then
		warn("[Demo.World] Kit lobby unavailable, using the fallback: " .. tostring(lobby))
		buildFallbackLobby(world)
	end
	buildArena(world)
	buildPlaza(world)
	return world
end

function World.lobby(): Model?
	local w = workspace:FindFirstChild("World")
	local l = w and w:FindFirstChild("KitLobby")
	return if l and l:IsA("Model") then l else nil
end

function World.arenaSpawn(): CFrame
	local w = workspace:FindFirstChild("World")
	local p = w and w:FindFirstChild("ArenaSpawn", true)
	if p and p:IsA("BasePart") then
		return p.CFrame * CFrame.new(0, 3.5, 0)
	end
	return CFrame.new(Config.Arena.center + Vector3.new(0, 4, 10))
end

function World.lobbySpawn(): CFrame
	local l = World.lobby()
	local s = l and l:FindFirstChild("Spawn")
	if s and s:IsA("BasePart") then
		return s.CFrame * CFrame.new(0, 3.5, 0)
	end
	return CFrame.new(0, 5, 0)
end

return World
