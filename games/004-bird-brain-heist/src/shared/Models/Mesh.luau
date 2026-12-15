--!strict
--[[
	Models/Mesh: loads the hero meshes (InsertService:LoadAsset) as flat node Models (owner: world-builder).
	Server only (LoadAsset fails on clients; every call is pcall-guarded and never throws).

	Keys: "Pigeon" (Classic texture), "PigeonPlain" (Plain texture, same nodes), "Turret", "Turret_<SkinKey>"
	(MeshIds.Turrets[SkinKey], same nodes), "Helmet" (the Mind Helmet hat, node "Helmet", pigeon model space).
	Mesh.load(key, tries: number?): Model?
		YIELDS (up to `tries` x 2 s, default 3). Returns a cached flat Model: one MeshPart per node, named by node
		(the "<Node>_Node" wrappers are stripped), positioned in MODEL space (origin = the pivots.json origin, facing
		-Z). Every MeshPart: unanchored, Massless, CanCollide/CanQuery/CanTouch false, CollisionFidelity Box.
		nil when the id is 0, LoadAsset fails, or a node is missing. Callers clone the result.
		The import lands X-mirrored vs pivots.json: Pigeon wing names are swapped back; Turret gets attribute
		MirrorX = true (Models.Turret mirrors its code parts and the radar pivot to match).
	Mesh.AllKeys: { string }     every key above (Game/Assets should load them all)
	Mesh.get(key): Model?        no yield: ReplicatedStorage.Assets.<key> (Game/Assets) or the cache, else nil
	Mesh.Nodes: { [key]: { string } }     required node names
	Mesh.Expected: { [key]: { node: string, centre: Vector3 } }   used to re-centre the import (translation only)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")

local MeshIds = require(script.Parent.Parent.MeshIds)

local Mesh = {}

Mesh.Nodes = {
	Pigeon = { "Body", "Head", "WingL", "WingR", "Tail" },
	Turret = { "Base", "Ring", "Head", "Radar", "Mount", "Barrel" },
	Helmet = { "Helmet" },
}

-- node centres from assets/<model>/out/pivots.json
Mesh.Expected = {
	Pigeon = { node = "Body", centre = Vector3.new(0.001, 1.671, 0.072) },
	Turret = { node = "Base", centre = Vector3.new(0, 1.18, 0) },
	Helmet = { node = "Helmet", centre = Vector3.new(0, 4.169, -1.414) },
}

-- every loadable key (Game/Assets loads these into ReplicatedStorage.Assets)
Mesh.AllKeys = { "Pigeon", "PigeonPlain", "Helmet", "Turret" }
for _, k in { "DesertCamo", "JungleCamo", "ToySoldier", "RoboSentry", "DiscoDome", "GoldSentry", "ChromeSentry" } do
	table.insert(Mesh.AllKeys, "Turret_" .. k)
end

-- the rig family of a key ("PigeonPlain" -> "Pigeon", "Turret_GoldSentry" -> "Turret")
function Mesh.family(key: string): string
	if string.sub(key, 1, 6) == "Pigeon" then
		return "Pigeon"
	elseif string.sub(key, 1, 6) == "Turret" then
		return "Turret"
	end
	return key
end

function Mesh.id(key: string): number
	local ids = MeshIds :: any
	local skin = string.match(key, "^Turret_(.+)$")
	local id = if skin then (ids.Turrets or {})[skin] else ids[key]
	return if type(id) == "number" then id else 0
end

local cache: { [string]: Model } = {}
local failed: { [string]: boolean } = {}

local function nodeName(name: string): string
	return (string.gsub(name, "_Node$", ""))
end

local function flatten(res: Instance, fullKey: string): Model?
	local key = Mesh.family(fullKey)
	local m = Instance.new("Model")
	m.Name = fullKey
	for _, d in res:GetDescendants() do
		if d:IsA("MeshPart") then
			local nm = nodeName(d.Name)
			if nm == "MeshPart" or nm == "" then
				local p = d.Parent
				nm = if p then nodeName(p.Name) else nm
			end
			d.Name = nm
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = true
			pcall(function()
				d.CollisionFidelity = Enum.CollisionFidelity.Box
				d.RenderFidelity = Enum.RenderFidelity.Automatic
			end)
			d.Parent = m
		end
	end
	for _, n in Mesh.Nodes[key] do
		if not m:FindFirstChild(n) then
			m:Destroy()
			return nil
		end
	end
	-- re-centre (translation only) so the node sits where pivots.json says
	local exp = Mesh.Expected[key]
	local ref = m:FindFirstChild(exp.node) :: BasePart
	local delta = exp.centre - ref.Position
	if delta.Magnitude > 0.05 then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") then
				d.CFrame = d.CFrame + delta
			end
		end
	end
	-- the Roblox import lands X-mirrored vs pivots.json (measured on a live server: WingR at -X, Radar at +X).
	-- Pigeon: symmetric, so swap the wing names back; Turret: flag it so code parts and pivots mirror too.
	if key == "Pigeon" then
		local wl, wr = m:FindFirstChild("WingL") :: BasePart, m:FindFirstChild("WingR") :: BasePart
		if wl.Position.X > wr.Position.X then
			wl.Name, wr.Name = "WingR", "WingL"
		end
	elseif key == "Turret" then
		local radar = m:FindFirstChild("Radar") :: BasePart
		m:SetAttribute("MirrorX", radar.Position.X > 0)
	end
	m.PrimaryPart = ref
	m.WorldPivot = CFrame.new()
	return m
end

function Mesh.get(key: string): Model?
	local f = ReplicatedStorage:FindFirstChild("Assets")
	local m = f and f:FindFirstChild(key)
	local nodes = Mesh.Nodes[Mesh.family(key)]
	if nodes and m and m:IsA("Model") and m:FindFirstChild(nodes[1]) then
		return m
	end
	return cache[key]
end

function Mesh.load(key: string, tries: number?): Model?
	local have = Mesh.get(key)
	if have then
		return have
	end
	if failed[key] or not RunService:IsServer() then
		return nil
	end
	local id = Mesh.id(key)
	if id <= 0 then
		failed[key] = true
		return nil
	end
	for i = 1, tries or 3 do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local m = flatten(res, key)
			res:Destroy()
			if m then
				cache[key] = m
				return m
			end
		end
		if i < (tries or 3) then
			task.wait(2)
		end
	end
	failed[key] = true
	return nil
end

return Mesh
