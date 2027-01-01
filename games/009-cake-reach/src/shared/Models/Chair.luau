--!strict
--[[
	Models/Chair: the Chair's mesh skin (owner: world-builder). Art: assets/chair/build.py.
	Chair.Build(pivot: CFrame, parent: Instance?): Model   visual-only model at the Props pivot (plain blocks until the
	                                                     meshes load); unanchored, massless, no collision, welded
	Chair.Skin(prop: Model): Model                          dress a Sim/Props "Chair": welded to prop.PrimaryPart, hides the
	                                                     prop's own parts once the meshes land (physics unchanged)
	(see Models/PropSkin)
]]
local PropSkin = require(script.Parent.PropSkin)

local Chair = {}

function Chair.Build(pivot: CFrame, parent: Instance?): Model
	return PropSkin.Build("Chair", pivot, parent)
end

function Chair.Skin(prop: Model): Model
	return PropSkin.Skin("Chair", prop)
end

return Chair
