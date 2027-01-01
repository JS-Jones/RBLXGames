--!strict
--[[
	Models/Table: the Table's mesh skin (owner: world-builder). Art: assets/table/build.py.
	Table.Build(pivot: CFrame, parent: Instance?): Model   visual-only model at the Props pivot (plain blocks until the
	                                                     meshes load); unanchored, massless, no collision, welded
	Table.Skin(prop: Model): Model                          dress a Sim/Props "Table": welded to prop.PrimaryPart, hides the
	                                                     prop's own parts once the meshes land (physics unchanged)
	(see Models/PropSkin)
]]
local PropSkin = require(script.Parent.PropSkin)

local Table = {}

function Table.Build(pivot: CFrame, parent: Instance?): Model
	return PropSkin.Build("Table", pivot, parent)
end

function Table.Skin(prop: Model): Model
	return PropSkin.Skin("Table", prop)
end

return Table
