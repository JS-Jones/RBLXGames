--!strict
--[[
	Models: every 008 model (owner: world-builder). ReplicatedStorage.Shared.Models.

	Models.Fork    the telescoping duel fork: build(skin?), pose(model, pivotCFrame, tipWorld, down), setAccent, Reach
	Models.Cake    the cake: build(kind) ("Strawberry" | "Choc" | "Lemon" | "Splat"), setGlow; Radius, Height
	Models.Mesh    mesh packs: loadAll (server), ready, template, changed
	Every builder returns a Model with PrimaryPart "Root" and every part welded to it, with a mesh look when the
	pack is loaded (attribute Source = "mesh"), else a part fallback with the same nodes. Requiring this module on
	the server starts loading the mesh packs in the background (Mesh.loadAll); clients get the replicated templates
	(listen to Models.Mesh.changed to rebuild a fallback fork or cake with meshes).
]]

local RunService = game:GetService("RunService")

local Mesh = require(script.Mesh)

local Models = {
	Mesh = Mesh,
	Fork = require(script.Fork),
	Cake = require(script.Cake),
}

if RunService:IsServer() then
	task.spawn(Mesh.loadAll)
end

return Models
