--!strict
--[[
	World/Lobby: the Rim terrace lobby (GDD 26.3; owner: environment-artist). Avatars walk here, overlooking the table,
	next to the Podium and the cliff boards. The cluster sits on the terrace's left shoulder under the ValleyArch:

	  table x  -170        -148            -112            -84
	           SHOP kiosk  SPAWN (arch)    PLAY pad        SQUAD kiosk
	                                       countdown sign behind PLAY

	Names and tags (WP-Server / ui-engineer wire them):
	  World.Lobby.Spawn          SpawnLocation (the game's only ENABLED spawn; also re-parented as Anchors.Spawn)
	  World.Lobby.KioskShop      Model tagged "KioskShop";  ProximityPrompt "KioskPrompt" in its "Counter" part
	  World.Lobby.KioskSquad     Model tagged "KioskSquad"; ProximityPrompt "KioskPrompt" in its "Counter" part
	      prompts: HoldDuration 0, MaxActivationDistance 10, RequiresLineOfSight false
	  World.Lobby.CountdownSign  Model tagged "CountdownSign"; TextLabel "CountdownText" (SurfaceGui on "Board", Front)
	  World.Lobby.PlayPad        Model; its Neon top Part "PlayPad" is tagged "PlayPad" (CanTouch, CanCollide)
	  World.Lobby.PipRoundsSign  Ranger Pip's round rules (Content.Signs.PipRounds)
	  World.Lobby.Barriers       invisible collidable walls around the terrace (front lip, both ends, back)

	The terrace floor, its lip, the board plinths and the Podium steps collide; everything else on the Rim doesn't.

	Lobby.Build(world: Model, rim: Model): { spawn: SpawnLocation }
]]

local CollectionService = game:GetService("CollectionService")

local Util = require(script.Parent.Util)
local Rim = require(script.Parent.Rim)
local NeonSigns = require(script.Parent.NeonSigns)
local Signs = require(script.Parent.Signs)

local Theme = Util.Theme
local Layout = Util.Layout
local Content = Util.Content
local C = Theme.Colors
local M = Theme.Materials

local Lobby = {}

local TY = Rim.TERRACE_Y
local X0, X1 = Rim.X0, Rim.X1

local function solid(p: BasePart)
	p.CanCollide = true
	p.CanQuery = true
end

local function kiosk(parent: Instance, name: string, tag: string, lines: { string }, promptText: any, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	local function blk(pn: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		return Util.part(m, { Name = pn, Size = size, CFrame = at * cf, Color = color, Material = mat })
	end
	local counter = blk("Counter", Vector3.new(12, 4, 4), CFrame.new(0, 2, 0), C.Bark, M.Bone)
	solid(counter)
	blk("CounterTop", Vector3.new(13, 0.6, 5), CFrame.new(0, 4.3, -0.2), C.Bone, M.Bone)
	blk("Trim", Vector3.new(12.2, 0.4, 0.3), CFrame.new(0, 3.4, -2.05), C.Glow, M.Glow).CastShadow = false
	for _, sx in { -1, 1 } do
		solid(blk("Post", Vector3.new(1, 11, 1), CFrame.new(sx * 6, 5.5, 2.6), C.BoneShade, M.Bone))
		blk("Post", Vector3.new(1, 7, 1), CFrame.new(sx * 6, 7.5, -2.2), C.BoneShade, M.Bone)
	end
	blk("Back", Vector3.new(12, 7, 0.5), CFrame.new(0, 7.5, 2.8), C.StoneDark, M.Stone)
	blk("Roof", Vector3.new(15, 1, 8), CFrame.new(0, 11.3, 0.2) * CFrame.Angles(math.rad(-8), 0, 0), C.Stone, M.Stone)
	blk("RoofTrim", Vector3.new(15.2, 0.5, 0.3), CFrame.new(0, 11.4, -3.9), C.Glow, M.Glow).CastShadow = false
	local header = blk("Header", Vector3.new(13, 3.6, 0.5), CFrame.new(0, 14, -1.5), C.Bark, M.Bone)
	NeonSigns.label(header, "KioskText", lines[1], C.Glow)
	if lines[2] then
		local sub = blk("Subtitle", Vector3.new(11, 1.6, 0.3), CFrame.new(0, 9.4, 2.5), C.Bark, M.Bone)
		NeonSigns.label(sub, "KioskSubText", lines[2], C.Bone)
	end
	local light = Instance.new("PointLight")
	light.Color = C.Glow
	light.Brightness = 0.8
	light.Range = 12
	light.Parent = header
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "KioskPrompt"
	prompt.ActionText = promptText.Action
	prompt.ObjectText = promptText.Object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	m.PrimaryPart = counter
	CollectionService:AddTag(m, tag)
	m.Parent = parent
	return m
end

function Lobby.Build(world: Model, rim: Model): { spawn: SpawnLocation }
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = world

	-- Collide what avatars walk on or against
	for _, d in rim:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Terrace" or d.Name == "TerraceLip" or d.Name == "BoardPlinth") then
			solid(d)
		end
	end
	local podium = world:FindFirstChild("Podium")
	if podium then
		for _, d in podium:GetDescendants() do
			if d:IsA("BasePart") and (d.Name:match("^Step") or d.Name:match("^Top")) then
				solid(d)
			end
		end
	end

	local toward = Layout.toWorld(0, 150, 0) -- the table
	local function flatLook(p: Vector3, target: Vector3): CFrame
		return CFrame.lookAt(p, Vector3.new(target.X, p.Y, target.Z))
	end

	-- Spawn under the ValleyArch
	local sp = Rim.point(-148, 351)
	local pad = Util.model("SpawnPad")
	local spawn: SpawnLocation
	local found = pad and pad:FindFirstChildWhichIsA("SpawnLocation", true)
	if pad and found then
		pad.Name = "SpawnPad"
		Util.placeLocal(pad, flatLook(sp + Vector3.new(0, 0.05, 0), toward))
		pad.Parent = lobby
		spawn = found :: SpawnLocation
	else
		local s = Instance.new("SpawnLocation")
		s.Size = Vector3.new(16, 1, 16)
		s.CFrame = CFrame.new(sp + Vector3.new(0, 0.5, 0))
		s.Color = C.Bone
		s.Material = M.Bone
		s.Anchored = true
		s.Parent = lobby
		spawn = s
	end
	spawn.Name = "Spawn"
	spawn.Enabled = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.CanCollide = true

	-- PLAY pad
	local playAt = Rim.point(-112, 347)
	local playModel = Instance.new("Model")
	playModel.Name = "PlayPad"
	local base = Util.part(playModel, {
		Name = "Base",
		Size = Vector3.new(16, 1, 16),
		CFrame = flatLook(playAt + Vector3.new(0, 0.5, 0), toward),
		Color = C.StoneDark,
		Material = M.Stone,
	})
	solid(base)
	local top = Util.part(playModel, {
		Name = "PlayPad",
		Size = Vector3.new(13, 0.3, 13),
		CFrame = base.CFrame * CFrame.new(0, 0.62, 0),
		Color = C.Glow,
		Material = M.Glow,
		Transparency = 0.15,
		CastShadow = false,
	})
	solid(top)
	top.CanTouch = true
	NeonSigns.label(top, "PlayText", Content.Signs.PlayPad[1], C.Bark, Enum.NormalId.Top)
	-- the rim line on the base's front edge (facing the table side, where players walk up from the spawn)
	NeonSigns.label(base, "PlaySubText", Content.Signs.PlayPad[2], C.Glow, Enum.NormalId.Front)
	local glow = Instance.new("PointLight")
	glow.Color = C.Glow
	glow.Brightness = 1.2
	glow.Range = 18
	glow.Parent = top
	for _, corner in { Vector3.new(-7.5, 0, -7.5), Vector3.new(7.5, 0, -7.5), Vector3.new(-7.5, 0, 7.5), Vector3.new(7.5, 0, 7.5) } do
		Util.part(playModel, {
			Name = "Stone",
			Size = Vector3.new(1.6, 3.2, 1.6),
			CFrame = base.CFrame * CFrame.new(corner + Vector3.new(0, 2, 0)),
			Color = C.BoneShade,
			Material = M.Bone,
		})
	end
	playModel.PrimaryPart = top
	CollectionService:AddTag(top, "PlayPad")
	playModel.Parent = lobby

	-- Countdown sign behind the PLAY pad, facing the terrace and the table
	local cdAt = Rim.point(-112, 367)
	local cdModel = Instance.new("Model")
	cdModel.Name = "CountdownSign"
	local cf = CFrame.lookAt(cdAt, cdAt + Vector3.new(0, 0, 10))
	for _, sx in { -1, 1 } do
		solid(Util.part(cdModel, {
			Name = "Post",
			Size = Vector3.new(2, 24, 2),
			CFrame = cf * CFrame.new(sx * 16, 12, 0.8),
			Color = C.StoneDark,
			Material = M.Stone,
		}))
	end
	local board = Util.part(cdModel, {
		Name = "Board",
		Size = Vector3.new(34, 11, 1),
		CFrame = cf * CFrame.new(0, 17, 0),
		Color = C.Bark,
		Material = M.Bone,
	})
	for _, sy in { -1, 1 } do
		Util.part(cdModel, {
			Name = "Glow",
			Size = Vector3.new(34.6, 0.6, 0.5),
			CFrame = cf * CFrame.new(0, 17 + sy * 5.8, -0.3),
			Color = C.Glow,
			Material = M.Glow,
			CastShadow = false,
		})
	end
	Util.part(cdModel, {
		Name = "Cap",
		Size = Vector3.new(36, 1.2, 2.4),
		CFrame = cf * CFrame.new(0, 23.2, 0),
		Color = C.Bone,
		Material = M.Bone,
	})
	local titleStrip = Util.part(cdModel, {
		Name = "Title",
		Size = Vector3.new(22, 3.4, 0.6),
		CFrame = cf * CFrame.new(0, 25.6, 0),
		Color = C.Bark,
		Material = M.Bone,
	})
	NeonSigns.label(titleStrip, "CountdownTitle", Content.Signs.RoundClock[1], C.Glow)
	NeonSigns.label(board, "CountdownText", Content.Signs.PlayPad[1], C.Bone)
	cdModel.PrimaryPart = board
	CollectionService:AddTag(cdModel, "CountdownSign")
	cdModel.Parent = lobby

	-- Kiosks, turned toward the middle of the cluster
	local hub = Rim.point(-128, 344)
	local shopAt = Rim.point(-171, 334)
	local squadAt = Rim.point(-84, 334)
	kiosk(lobby, "KioskShop", "KioskShop", Content.Signs.KioskShop, Content.Kiosk.Shop, flatLook(shopAt, hub))
	kiosk(lobby, "KioskSquad", "KioskSquad", Content.Signs.KioskSquad, Content.Kiosk.Squad, flatLook(squadAt, hub))

	-- Ranger Pip's round rules on the terrace rail, facing the lobby
	local pipAt = Rim.point(-128, 326)
	Signs.make(lobby, "PipRoundsSign", "PipRounds", 18, 8, "Ranger", CFrame.lookAt(pipAt, Vector3.new(hub.X, pipAt.Y, hub.Z)), hub + Vector3.new(0, 5, 0))

	-- Invisible barriers: the front lip (the drop to the table), both ends, and the back (the cliff is visual only)
	local barriers = Instance.new("Folder")
	barriers.Name = "Barriers"
	barriers.Parent = lobby
	local zFront = Layout.toWorld(0, 322, 0).Z
	local zBack = Rim.point(0, 372).Z
	local function wall(x0: number, x1: number, z0: number, z1: number)
		local p = Util.wbox(barriers, x0, x1, TY - 1, TY + 22, z0, z1, C.Stone, M.Stone, "Barrier")
		p.Transparency = 1
		p.CanCollide = true
		p.CastShadow = false
	end
	wall(X0 - 1, X1 + 1, zFront - 1.6, zFront - 0.6)
	wall(X0 - 1, X1 + 1, zBack - 2, zBack - 3)
	wall(X0 - 1, X0, zFront, zBack - 3)
	wall(X1, X1 + 1, zFront, zBack - 3)

	return { spawn = spawn }
end

return Lobby
