--!strict
--[[
	Game/Assets: loads the boss and gun meshes (InsertService:LoadAsset) into ReplicatedStorage.Assets (contract v2
	§5.3). Never blocks Start; hit rules never depend on it. Ids come from Shared.AssetIds (Boss) and
	Shared.GunAssetIds (guns by key or tier), owned by the world-builders; a missing module or id 0 = fallback.

	Assets.Start()       live only (Game.Test.boot skips it: fallback at once, advisor #2 item 7)
	Folder ReplicatedStorage.Assets: Model "Boss" (flat: one MeshPart per node), Folder "Guns" (Model per gun key).
	Attributes Status_Boss / Status_<GunKey> = "loading" | "mesh" | "fallback". Clients show the Part fallback at once
	and swap to the mesh when the status flips to "mesh".
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")

local Rules = require(ReplicatedStorage.Shared.Rules)

local Assets = {}

local folder: Folder? = nil

function Assets.folder(): Folder
	local f = folder or ReplicatedStorage:FindFirstChild("Assets")
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = "Assets"
		nf.Parent = ReplicatedStorage
		f = nf
	end
	if not f:FindFirstChild("Guns") then
		local g = Instance.new("Folder")
		g.Name = "Guns"
		g.Parent = f
	end
	folder = f :: Folder
	return f :: Folder
end

local function ids(name: string): any
	local m = ReplicatedStorage.Shared:FindFirstChild(name)
	if not m or not m:IsA("ModuleScript") then
		return nil
	end
	local ok, res = pcall(require, m)
	return if ok then res else nil
end

local function bossId(): number
	local t = ids("AssetIds")
	local v = if type(t) == "table" then (t.Boss or t.boss or (type(t.Mesh) == "table" and t.Mesh.Boss)) else nil
	return if type(v) == "number" then v elseif type(v) == "table" and type(v.id) == "number" then v.id else 0
end

local function gunId(tier: number): number
	local t = ids("GunAssetIds")
	if type(t) ~= "table" then
		return 0
	end
	local key = Rules.gun(tier).key
	local v = t[key] or t[tier] or (type(t.Guns) == "table" and (t.Guns[key] or t.Guns[tier])) or nil
	return if type(v) == "number" then v elseif type(v) == "table" and type(v.id) == "number" then v.id else 0
end

-- LoadAsset -> flat Model of MeshParts named by node (Model > Model > <Node>_Node > MeshPart)
local function load(id: number, name: string): Model?
	for _ = 1, 3 do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local m = Instance.new("Model")
			m.Name = name
			for _, d in res:GetDescendants() do
				if d:IsA("MeshPart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
					pcall(function()
						d.CollisionFidelity = Enum.CollisionFidelity.Box
						d.RenderFidelity = Enum.RenderFidelity.Precise
					end)
					d.Parent = m
				end
			end
			res:Destroy()
			m.WorldPivot = CFrame.new() -- authored with the grip / floor pivot at the origin
			if #m:GetChildren() > 0 then
				return m
			end
		end
		task.wait(2)
	end
	return nil
end

local function verifyBoss(m: Model): boolean
	local head = m:FindFirstChild("Head")
	local legs = m:FindFirstChild("Legs")
	if head and legs and head:IsA("BasePart") and legs:IsA("BasePart") then
		return head.Position.Z < legs.Position.Z -- the Z mirror landed right (style.md)
	end
	return false
end

function Assets.Start()
	local f = Assets.folder()
	f:SetAttribute("Status_Boss", "loading")
	for i = 1, Rules.gunCount() do
		f:SetAttribute("Status_" .. Rules.gun(i).key, "loading")
	end
	task.spawn(function()
		local id = bossId()
		local m = if id > 0 then load(id, "Boss") else nil
		if m and verifyBoss(m) then
			m.Parent = f
			f:SetAttribute("Status_Boss", "mesh")
		else
			if m then
				m:Destroy()
			end
			f:SetAttribute("Status_Boss", "fallback")
		end
	end)
	task.spawn(function()
		for i = 1, Rules.gunCount() do
			local key = Rules.gun(i).key
			local id = gunId(i)
			local m = if id > 0 then load(id, key) else nil
			if m then
				m.Parent = f:FindFirstChild("Guns")
				f:SetAttribute("Status_" .. key, "mesh")
			else
				f:SetAttribute("Status_" .. key, "fallback")
			end
		end
	end)
end

function Assets.fallbackNow()
	local f = Assets.folder()
	f:SetAttribute("Status_Boss", "fallback")
	for i = 1, Rules.gunCount() do
		f:SetAttribute("Status_" .. Rules.gun(i).key, "fallback")
	end
end

return Assets
