--!strict
--[[
	Models: every 007 model (owner: world-builder). ReplicatedStorage.Shared.Models.

	Models.Rig     Spud + chair + fork posed from the fork simulation (build, setPose, setFork, setFace, look, setSkin)
	Models.Spud    the player: build, setFace (13 expressions), look, setSkin, setArms
	Models.Chair   the rooted wheelie chair: build, setSkin, setPerks
	Models.Fork    the telescoping fork: build, setPose (length 2.5..9, angle), flash, setSkin
	Models.Cake    the cakes: build(kind), setGlow, setGrey; Kinds, CenterY
	Models.Mesh    mesh packs: loadAll (server), ready, template, changed
	Every builder returns a Model with PrimaryPart "Root", every part welded to it, unanchored unless opts.anchored,
	and a mesh look when the pack is loaded (attribute Source = "mesh"), else a part fallback with the same nodes.
	Requiring this module on the server starts loading the mesh packs in the background (Mesh.loadAll).
]]

local RunService = game:GetService("RunService")

local Mesh = require(script.Mesh)

local Models = {
	Mesh = Mesh,
	Spud = require(script.Spud),
	Chair = require(script.Chair),
	Fork = require(script.Fork),
	Cake = require(script.Cake),
	Rig = require(script.Rig),
}

if RunService:IsServer() then
	task.spawn(Mesh.loadAll)
end

return Models
