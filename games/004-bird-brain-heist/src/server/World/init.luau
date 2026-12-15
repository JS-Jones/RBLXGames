--!strict
--[[
	World: builds everything under workspace.World (owner: world-builder). Contract §8, style.md layout.

	World.Build(opts?: { meshes: boolean? }): Model
		Idempotent (returns the existing workspace.World if it has a Tower). Never yields; headless-safe.
		Applies Theme.Lighting.Base (World.Sky), builds the field (World/Field: Solid, Nests, Tower, Decor, Bounds,
		Spectate, Hazards, Practice) and the lobby deck (World/Deck: Kit lobby "Lobby" with Spawn, PodiumAnchor,
		Balcony, TurretBoard, ReadyPad, Booths, Pedestals, BoardWall; Deck.WirePreviews spins the previews). Sets World attribute HeroCamera (store poster angle).
		opts.meshes (default true): on the server, World.Tower.Turret starts as the part-built fallback and swaps to
		the LoadAsset mesh in the background when it arrives (same node names; World.Tower attribute TurretSource
		flips "fallback" -> "mesh"; clients re-find World.Tower.Turret on ChildAdded). Tests pass { meshes = false }.
	World.Sky = World/Sky (Sky.Apply(preset))
]]

local Sky = require(script.Sky)
local Field = require(script.Field)
local Deck = require(script.Deck)

local World = {}
World.Sky = Sky

function World.Build(opts: { meshes: boolean? }?): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") and existing:FindFirstChild("Tower") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	Sky.Apply("Base")
	local world = Instance.new("Model")
	world.Name = "World"
	Field.Build(world, { meshes = if opts then opts.meshes else nil })
	local lobby = Deck.Build(world)
	-- poster: the sentry on its tower front and centre, the flock's lanes and hangars around it, the Goal's gold
	-- arch and magenta dome beyond
	local eye = Vector3.new(70, 62, 130)
	local target = Vector3.new(-6, 24, -90)
	world:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))
	world.Parent = workspace
	pcall(Deck.WireBoard, lobby)
	pcall(Deck.WirePreviews, lobby)
	return world
end

return World
