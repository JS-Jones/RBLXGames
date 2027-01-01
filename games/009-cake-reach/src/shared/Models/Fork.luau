--!strict
--[[
	Models/Fork: the Fork's mesh skin (owner: world-builder). Art: assets/fork/build.py.
	Fork.Build(pivot: CFrame, parent: Instance?): Model   visual-only model at the Props pivot (plain blocks until the
	                                                     meshes load); unanchored, massless, no collision, welded
	Fork.Skin(prop: Model): Model                          dress a Sim/Props "Fork": welded to prop.PrimaryPart, hides the
	                                                     prop's own parts once the meshes land (physics unchanged)
	The mesh is authored at one length; the plain shaft stretches (the head and grip move) to Config.ForkLen.
	(see Models/PropSkin)
]]
local PropSkin = require(script.Parent.PropSkin)

local Fork = {}

function Fork.Build(pivot: CFrame, parent: Instance?): Model
	return PropSkin.Build("Fork", pivot, parent)
end

function Fork.Skin(prop: Model): Model
	return PropSkin.Skin("Fork", prop)
end

return Fork
