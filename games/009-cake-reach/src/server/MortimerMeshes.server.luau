--!strict
-- Thin bootstrap (world-builder): loads Mortimer's, the chair's, the table's and the fork's meshes into
-- ReplicatedStorage.Assets in the background (Models/Mesh). Never blocks; the builders show plain fallbacks until then.
require(game:GetService("ReplicatedStorage").Shared.Models.Mesh).LoadAll()
