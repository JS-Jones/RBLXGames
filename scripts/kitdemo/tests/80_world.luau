--!strict
-- QA: the demo world and Lib.Kit.World (Lobby anchors, idempotence, anchoring, budget, NeonSign).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local DemoWorld = require(SSS.Server.Demo.World) :: any
local Lobby = require(RS.Lib.Kit.World.Lobby) :: any
local NeonSign = require(RS.Lib.Kit.World.NeonSign) :: any

local function countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function countNamed(parent: Instance, name: string): number
	local n = 0
	for _, c in parent:GetChildren() do
		if c.Name == name then
			n += 1
		end
	end
	return n
end

test("World.Build and Lobby.Build are idempotent", function()
	local w1 = DemoWorld.Build()
	local parts = countParts(w1)
	local w2 = DemoWorld.Build()
	expect(w1 == w2 and countNamed(workspace, "World") == 1, "World built twice")
	local lobby = w1:FindFirstChild("KitLobby")
	expect(lobby, "no KitLobby (fallback lobby in use?)")
	local l2 = Lobby.Build(w1)
	expect(l2 == lobby and countNamed(w1, "KitLobby") == 1, "Lobby.Build not idempotent")
	expect(countParts(w1) == parts, "part count changed on rebuild")
	expect(DemoWorld.lobby() == lobby, "World.lobby()")
end)

test("every lobby anchor exists with the right class and attributes", function()
	local lobby = workspace.World.KitLobby
	local sp = lobby:FindFirstChild("Spawn")
	expect(sp and sp:IsA("SpawnLocation") and sp.Neutral and sp.Duration == 0, "Spawn")
	for _, pair in { { "ShopStand", "Shop" }, { "CollectionStand", "Collection" } } do
		local m = lobby:FindFirstChild(pair[1])
		expect(m and m:IsA("Model") and m:GetAttribute("KitAction") == pair[2], pair[1] .. " model/attribute")
		local counter = m:FindFirstChild("Counter")
		local prompt = counter and counter:FindFirstChild("KitPrompt")
		expect(prompt and prompt:IsA("ProximityPrompt") and prompt:GetAttribute("KitAction") == pair[2], pair[1] .. " prompt")
	end
	local pad = lobby:FindFirstChild("EntryPad")
	expect(pad and pad:IsA("BasePart") and pad:GetAttribute("KitAction") == "Play" and pad.CanTouch, "EntryPad")
	local wall = lobby:FindFirstChild("BoardWall")
	local face = wall and wall:FindFirstChild("BoardFace")
	expect(face and face:IsA("BasePart") and face:GetAttribute("KitBoardFace") == true, "BoardWall.BoardFace")
	expect(face.Size.X >= 20 and face.Size.Y >= 10, "BoardFace too small " .. tostring(face.Size))
	local anchor = lobby:FindFirstChild("PodiumAnchor")
	expect(anchor and anchor:IsA("BasePart") and anchor.Transparency == 1 and not anchor.CanCollide, "PodiumAnchor")
	for i = 1, 3 do
		expect(type(anchor:GetAttribute("Step" .. i .. "Top")) == "number", "Step" .. i .. "Top")
		expect(lobby:FindFirstChild("Podium" .. i), "Podium" .. i)
	end
	for _, s in { "TitleSign", "PlaySign", "ShopSign", "CollectionSign", "BoardTitle", "PodiumSign" } do
		expect(lobby:FindFirstChild(s, true), "sign " .. s)
	end
	local arena = workspace.World:FindFirstChild("Arena")
	expect(arena and arena:FindFirstChild("ArenaSpawn"), "Arena / ArenaSpawn")
	-- every prompt's KitAction is a known value
	for _, d in lobby:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			local a = d:GetAttribute("KitAction")
			expect(table.find({ "Play", "Enter", "PlayAgain", "ClaimDaily", "SitOut", "Shop", "Collection" }, a), "prompt KitAction " .. tostring(a))
		end
	end
end)

test("podium spots sit on the steps; 1st is the highest", function()
	local lobby = workspace.World.KitLobby
	local spots = Lobby.PodiumSpots(lobby)
	expect(#spots == 3, "spots")
	for i = 1, 3 do
		local step = lobby:FindFirstChild("Podium" .. i, true)
		local top = step.Position.Y + step.Size.Y / 2
		expect(math.abs(spots[i].Position.Y - (top + 3)) < 0.01, "spot " .. i .. " height")
	end
	expect(spots[1].Position.Y > spots[2].Position.Y and spots[2].Position.Y > spots[3].Position.Y, "step heights order")
	expect(#Lobby.PodiumSpots(Instance.new("Model")) == 0, "PodiumSpots on an empty model")
end)

test("everything static is anchored; part budget", function()
	local world = workspace.World
	local unanchored = {}
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			table.insert(unanchored, d:GetFullName())
		end
	end
	expect(#unanchored == 0, "unanchored: " .. table.concat(unanchored, ", ", 1, math.min(5, #unanchored)))
	local n = countParts(world)
	local lobbyN = countParts(world.KitLobby)
	print(string.format("      [info] world parts %d (lobby %d)", n, lobbyN))
	expect(n < 6000, "world parts " .. n)
	expect(lobbyN < 600, "lobby parts " .. lobbyN .. " (header says about 230)")
	local total = 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
		end
	end
	expect(total < 6000, "workspace parts " .. total)
end)

test("Lobby.Build with settings: origin, include flags, own parent", function()
	local holder = Instance.new("Folder")
	holder.Name = "QALobbyTest"
	holder.Parent = workspace
	local origin = CFrame.new(500, 10, 500)
	local l = Lobby.Build(holder, { origin = origin, include = { Decor = false, Title = false }, seed = 3 })
	expect(l and l.Name == "KitLobby" and l.Parent == holder, "built")
	expect(l:FindFirstChild("Decor") == nil or #l.Decor:GetChildren() == 0, "Decor excluded but present")
	expect(l:FindFirstChild("TitleSign", true) == nil, "Title excluded but present")
	for _, name in { "Spawn", "ShopStand", "CollectionStand", "EntryPad", "BoardWall", "PodiumAnchor" } do
		expect(l:FindFirstChild(name), "anchor " .. name .. " missing with settings")
	end
	expect((l.Spawn.Position - origin.Position).Magnitude < 120, "lobby not at the origin")
	expect(Lobby.Build(holder) == l, "idempotent in another parent")
	for _, d in l:GetDescendants() do
		if d:IsA("BasePart") then
			expect(d.Anchored, "unanchored " .. d:GetFullName())
		end
	end
	holder:Destroy()
end)

test("NeonSign: new, SetLit with intensity, IsLit, SetText, Pulse, fromModel, SetLitByName", function()
	local holder = Instance.new("Folder")
	holder.Name = "QASignTest"
	holder.Parent = workspace
	local sign = NeonSign.new(holder, CFrame.lookAt(Vector3.new(0, 50, 300), Vector3.new(0, 50, 320)), "AIM HERE", { name = "QASign", arrow = "Down", postHeight = 3 })
	local m = sign.model
	expect(m and m.Parent == holder and m.Name == "QASign" and m:GetAttribute("KitNeonSign") == true, "model")
	expect(sign:IsLit() == false and m:GetAttribute("Lit") == false, "starts unlit")
	expect(sign.textLabel and sign.textLabel.Text == "AIM HERE", "text")
	local glow = m:FindFirstChild("Glow")
	expect(glow and glow:IsA("BasePart"), "Glow parts")
	local rest = glow.Transparency
	sign:SetLit(true, 0.5)
	expect(sign:IsLit() and m:GetAttribute("Intensity") == 0.5, "lit 0.5")
	expect(glow.Transparency < rest, "lit should be less transparent")
	local light = m.Board:FindFirstChildWhichIsA("PointLight")
	expect(light == nil or light.Enabled, "light on")
	sign:SetLit(false)
	expect(not sign:IsLit() and math.abs(glow.Transparency - rest) < 1e-6, "unlit restores")
	expect(light == nil or not light.Enabled, "light off")
	sign:SetText("GO")
	expect(sign.textLabel.Text == "GO", "SetText")
	local ok, err = pcall(function()
		sign:Pulse()
		sign:Pulse(Color3.new(1, 0, 0))
	end)
	expect(ok, "Pulse errored: " .. tostring(err))
	local wrapped = NeonSign.fromModel(m)
	expect(wrapped and wrapped.model == m, "fromModel")
	expect(NeonSign.fromModel(Instance.new("Model")) == nil, "fromModel on junk")
	expect(NeonSign.SetLitByName(holder, "QASign", true, 1) == 1 and m:GetAttribute("Lit") == true, "SetLitByName")
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			expect(d.Anchored, "sign part unanchored " .. d.Name)
		end
	end
	sign:Destroy()
	expect(m.Parent == nil, "Destroy")
	local lobby = workspace.World.KitLobby
	expect(NeonSign.SetLitByName(lobby, "PlaySign", true) >= 1, "lobby PlaySign not found by SetLitByName")
	holder:Destroy()
end)
