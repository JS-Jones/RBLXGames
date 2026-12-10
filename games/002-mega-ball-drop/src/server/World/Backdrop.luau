--!strict
--[[
	World/Backdrop: the height bands' part-built scenery (owner: world-builder; style.md "Height bands").
	workspace.World.Backdrop rev 8: Halo (Gold ring over the crown) and Summit (crown arch + the TOP "Beacon").
	The Moon, planets, stars and clouds moved to the client (Client/Environment).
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
	-- rev 8: the Moon, planets, stars and the cloud layer are CLIENT-side (Client/Environment, by camera height).
	-- The world keeps the crown pieces: the Halo and the Summit (arch + the TOP Beacon).
	Models.buildHalo(ANCHORED).Parent = root
	Models.buildSummit(ANCHORED).Parent = root
	root.Parent = world
	return root
end

return Backdrop
