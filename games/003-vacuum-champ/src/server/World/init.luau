--!strict
--[[
	World: builds everything under workspace.World (owner: world-builder). Contract 6.1.

	World.Build(): Model   idempotent: if workspace.World exists (with a Den), returns it. Applies the Base lighting,
		builds World.Lobby (LockerRoom: Kit Lobby + statue + ropes + lockers, centred on the origin) and World.Den
		(den origin = Config.DenOrigin if present, else (0, 0, 400); also the Den attribute "Origin").
		Sets World attribute HeroCamera (the store/poster angle: sunset windows, the sofa Nozzle rises behind, the
		gold strike zone and the fireplace landmark).
	World.Sky = World/Sky (Sky.Apply(preset) for Base / Bell2 / Bell3 / LightsOut)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sky = require(script.Sky)
local LockerRoom = require(script.LockerRoom)
local Den = require(script.Den)

local World = {}
World.Sky = Sky

local DEFAULT_ORIGIN = Vector3.new(0, 0, 400)

local function denOrigin(): Vector3
	local ok, cfg = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript) :: any
	end)
	if ok and type(cfg) == "table" then
		local o = cfg.DenOrigin
		if typeof(o) == "Vector3" then
			return o
		elseif typeof(o) == "CFrame" then
			return o.Position
		end
	end
	return DEFAULT_ORIGIN
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") and existing:FindFirstChild("Den") then
		return existing
	end
	Sky.Apply("Base")
	local world: Model = if existing and existing:IsA("Model") then existing else Instance.new("Model")
	world.Name = "World"
	LockerRoom.Build(world)
	local origin = denOrigin()
	Den.Build(world, origin)
	local eye = origin + Vector3.new(52, 24, 26)
	local target = origin + Vector3.new(-40, 9, -6)
	world:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))
	world.Parent = workspace
	return world
end

return World
