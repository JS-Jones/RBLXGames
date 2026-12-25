--!strict
--[[
	Models/Kit: the mesh-first world kits (owner: world-builder; style.md v2, decisions 22-27).
	A kit is one uploaded GLB (one MeshPart per node, our own textures; assets/<set>/build.py). The server loads each
	kit ONCE (InsertService:LoadAsset, grouped uploads) into ServerStorage.WorldKit.<set> and clones MeshParts into the
	world; clones share MeshId/TextureID, so they batch. Nothing here runs on the client.

	Kit.load(set: string, tries: number?): boolean   SERVER, YIELDS (~0.3-1 s per kit). MeshIds.World[set] = 0 or a
		failed load -> false (World then builds the part fallback). Cached; a failed set is not retried.
	Kit.loaded(set): boolean
	Kit.place(set, node, parent, cf: CFrame, opts?): MeshPart?   a clone placed so the node's authoring origin (the
		asset's base centre, front -Z) sits at cf. opts: scale (number), shadow (boolean; default by size), name.
		Visual only: Anchored, CanCollide/CanQuery/CanTouch false (World adds simple invisible colliders).
	Kit.info(set, node): { c: Vector3, s: Vector3, t: number }?   bbox centre / size in the authoring frame (KitInfo)
	Kit.tris(): number            triangles placed so far (all kits; the town budget check)
	The import is measured, not assumed: a probe showed Roblox turns a glTF 180 degrees about +Y, which the
	exporter (assets/kit.py export) undoes, so node positions arrive in the authoring frame.
]]

local RunService = game:GetService("RunService")
local InsertService = game:GetService("InsertService")

local MeshIds = require(script.Parent.Parent.MeshIds)
local KitInfo = require(script.Parent.KitInfo)
local Theme = require(script.Parent.Parent.Theme)

local Kit = {}

local folders: { [string]: Folder } = {}
local failed: { [string]: boolean } = {}
local placedTris = 0

local function storage(): Instance
	local ss = game:GetService("ServerStorage")
	local f = ss:FindFirstChild("WorldKit")
	if not f then
		f = Instance.new("Folder")
		f.Name = "WorldKit"
		f.Parent = ss
	end
	return f :: Instance
end

local function nodeName(name: string): string
	return (string.gsub(name, "_Node$", ""))
end

function Kit.id(set: string): number
	local w = (MeshIds :: any).World
	local id = if type(w) == "table" then w[set] else nil
	return if type(id) == "number" then id else 0
end

function Kit.loaded(set: string): boolean
	return folders[set] ~= nil
end

function Kit.load(set: string, tries: number?): boolean
	if folders[set] then
		return true
	end
	if failed[set] or not RunService:IsServer() then
		return false
	end
	local id = Kit.id(set)
	local want = (KitInfo :: any)[set]
	if id <= 0 or type(want) ~= "table" then
		failed[set] = true
		return false
	end
	for i = 1, tries or 3 do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local f = Instance.new("Folder")
			f.Name = set
			for _, d in res:GetDescendants() do
				if d:IsA("MeshPart") then
					local nm = nodeName(d.Name)
					if (nm == "MeshPart" or nm == "") and d.Parent then
						nm = nodeName(d.Parent.Name)
					end
					d.Name = nm
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Material = Theme.Mesh.Material
					d.Color = Color3.new(1, 1, 1)
					pcall(function()
						d.RenderFidelity = Theme.Mesh.RenderFidelity
						d.CollisionFidelity = Theme.Mesh.CollisionFidelity
					end)
					d.Parent = f
				end
			end
			res:Destroy()
			local complete = true
			for n, _ in want do
				if not f:FindFirstChild(n) then
					complete = false
				end
			end
			if complete then
				f.Parent = storage()
				folders[set] = f
				return true
			end
			f:Destroy()
		end
		if i < (tries or 3) then
			task.wait(1)
		end
	end
	failed[set] = true
	return false
end

function Kit.info(set: string, node: string): { c: Vector3, s: Vector3, t: number }?
	local s = (KitInfo :: any)[set]
	return if s then s[node] else nil
end

function Kit.place(set: string, node: string, parent: Instance, cf: CFrame, opts: { [string]: any }?): MeshPart?
	local f = folders[set]
	local tpl = f and f:FindFirstChild(node)
	local info = Kit.info(set, node)
	if not tpl or not tpl:IsA("MeshPart") or not info then
		return nil
	end
	local o = opts or {}
	local s: number = o.scale or 1
	local p = tpl:Clone()
	p.Name = o.name or node
	p.Size = tpl.Size * s
	p.CFrame = cf * CFrame.new(info.c * s)
	local small = math.max(p.Size.X, p.Size.Y, p.Size.Z) < Theme.Mesh.CastShadowMinSize * 2
	p.CastShadow = if o.shadow ~= nil then o.shadow else not small
	p.Parent = parent
	placedTris += info.t
	return p
end

function Kit.tris(): number
	return placedTris
end

return Kit
