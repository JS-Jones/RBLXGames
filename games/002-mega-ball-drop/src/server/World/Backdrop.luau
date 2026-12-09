--!strict
--[[
	World/Backdrop: the height bands' part-built scenery (owner: world-builder; style.md "Height bands").
	workspace.World.Backdrop: Clouds (the cloud deck at y ~ 140), Moon (350 studs north-east, y ~ 300),
	Planets (2 ringed planets), Stars (45 Neon balls above y 230), Halo (Gold ring over the crown).
	Everything anchored, CanCollide / CanQuery off, outside the board's camera strip.
	Backdrop.Build(world): Model
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models") :: ModuleScript)

local Backdrop = {}

local ANCHORED = { anchored = true }

function Backdrop.Build(world: Model): Model
	local root = Instance.new("Model")
	root.Name = "Backdrop"
	local Z = Models.Geo.BoardZ

	Models.buildCloudDeck(140, ANCHORED).Parent = root

	local moon = Models.buildMoon(ANCHORED)
	moon:PivotTo(CFrame.new(250, 300, Z - 245))
	moon.Parent = root

	local planets = Instance.new("Model")
	planets.Name = "Planets"
	planets.Parent = root
	for i, spot in { Vector3.new(-290, 360, Z - 190), Vector3.new(-60, 470, Z - 420) } do
		local p = Models.buildPlanet(i, ANCHORED)
		p:PivotTo(CFrame.new(spot))
		p.Parent = planets
	end

	Models.buildStars(500, ANCHORED).Parent = root
	Models.buildHalo(ANCHORED).Parent = root

	root.Parent = world
	return root
end

return Backdrop
