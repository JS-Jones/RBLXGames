--!strict
--[[
	Game/Assets: loads the hero meshes into ReplicatedStorage.Assets (contract §1.3, adapted from 003). Never blocks
	Start; no rule depends on it. The loader is the world-builder's Shared/Models/Mesh (LoadAsset, flatten, re-centre).

	Assets.Start()          live only: loads Pigeon and Turret in tasks; Status_<key> = "loading" | "mesh" | "fallback"
	Assets.fallbackNow()    tests: every status "fallback" at once
	Assets.folder(): Folder ReplicatedStorage.Assets (Model "Pigeon", Model "Turret" once loaded)
	Assets.loadNow(key): Model?   YIELDS: load one mesh now (smoke tests), parented into the folder
	Assets.changed: BindableEvent  fires (key, status) when a status flips
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = {}

Assets.Keys = { "Pigeon", "Turret" } -- replaced by Models.Mesh.AllKeys below (birds, helmet, turret skins)
do
	local models = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mesh = models and models:FindFirstChild("Mesh")
	if mesh and mesh:IsA("ModuleScript") then
		local ok, M = pcall(require, mesh)
		if ok and type(M) == "table" and type((M :: any).AllKeys) == "table" then
			Assets.Keys = (M :: any).AllKeys
		end
	end
end
Assets.changed = Instance.new("BindableEvent")

local folder: Folder? = nil

function Assets.folder(): Folder
	local f = folder or ReplicatedStorage:FindFirstChild("Assets")
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = "Assets"
		nf.Parent = ReplicatedStorage
		f = nf
	end
	folder = f :: Folder
	return f :: Folder
end

local function mesh(): any
	local models = ReplicatedStorage.Shared:FindFirstChild("Models")
	local m = models and models:FindFirstChild("Mesh")
	if not m or not m:IsA("ModuleScript") then
		return nil
	end
	local ok, res = pcall(require, m)
	return if ok then res else nil
end

local function setStatus(key: string, status: string)
	Assets.folder():SetAttribute("Status_" .. key, status)
	Assets.changed:Fire(key, status)
end

function Assets.loadNow(key: string): Model?
	local f = Assets.folder()
	local have = f:FindFirstChild(key)
	if have and have:IsA("Model") then
		return have
	end
	local M = mesh()
	local m: Model? = nil
	if M then
		local ok, res = pcall(M.load, key, 3)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			m = res:Clone()
		end
	end
	if m then
		m.Name = key
		m.Parent = f
		setStatus(key, "mesh")
	else
		setStatus(key, "fallback")
	end
	return m
end

function Assets.Start()
	local f = Assets.folder()
	for _, key in Assets.Keys do
		if f:GetAttribute("Status_" .. key) == nil then
			f:SetAttribute("Status_" .. key, "loading")
		end
	end
	for _, key in Assets.Keys do
		task.spawn(Assets.loadNow, key)
	end
end

function Assets.fallbackNow()
	for _, key in Assets.Keys do
		setStatus(key, "fallback")
	end
end

function Assets.status(key: string): string
	local v = Assets.folder():GetAttribute("Status_" .. key)
	return if type(v) == "string" then v else "loading"
end

return Assets
