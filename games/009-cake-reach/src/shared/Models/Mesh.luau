--!strict
--[[
	Models/Mesh: loads the mesh packs (Mortimer, Chair, Table, Fork) and hands them out (owner: world-builder).

	Mesh.Packs: { string }
	Mesh.LoadAll()                   server only, never throws, never blocks: LoadAsset every pack in parallel into
	                                 ReplicatedStorage.Assets.<Pack> (a flat Model: one MeshPart per node, placed at its
	                                 node centre in the pack's own frame, anchored, no collision / query / touch)
	Mesh.get(pack): Model?           no yield: the loaded pack, or nil
	Mesh.onReady(pack, fn)           fn(model) now if loaded, else once when it arrives (works on clients too)
	Mesh.Status(pack): string        "loading" | "mesh" | "fallback" (ReplicatedStorage.Assets attribute)
]]
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MeshIds = require(script.Parent.MeshIds)
local MeshNodes = require(script.Parent.MeshNodes)

local Mesh = {}
Mesh.Packs = { "Mortimer", "Chair", "Table", "Fork", "Prudence", "Pip", "Yuzu", "Bartleby", "Dolores" }

local function folder(): Folder
	local f = ReplicatedStorage:FindFirstChild("Assets")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Assets"
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

function Mesh.get(pack: string): Model?
	local m = folder():FindFirstChild(pack)
	return if m and m:IsA("Model") and m:GetAttribute("Pack") then m else nil
end

function Mesh.Status(pack: string): string
	return (folder():GetAttribute("Status_" .. pack) :: string?) or "loading"
end

local function flatten(res: Instance, pack: string): Model?
	local nodes = (MeshNodes :: any)[pack]
	local flat = Instance.new("Model")
	flat.Name = pack
	for _, d in res:GetDescendants() do
		if d:IsA("MeshPart") then
			local nm = string.gsub(d.Name, "_Node$", "")
			if (nm == "MeshPart" or nm == "") and d.Parent then
				nm = string.gsub(d.Parent.Name, "_Node$", "")
			end
			local info = nodes[nm]
			if info and not flat:FindFirstChild(nm) then
				d.Name = nm
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				d.CFrame = CFrame.new(info.c)
				d:SetAttribute("BaseSize", d.Size)
				d.Parent = flat
			end
		end
	end
	for nm in nodes do
		if not flat:FindFirstChild(nm) then
			flat:Destroy()
			return nil
		end
	end
	flat:SetAttribute("Pack", pack)
	return flat
end

local function loadOne(pack: string)
	local id = (MeshIds :: any)[pack] :: number
	local f = folder()
	if Mesh.get(pack) then
		return
	end
	if not id or id <= 0 then
		f:SetAttribute("Status_" .. pack, "fallback")
		return
	end
	f:SetAttribute("Status_" .. pack, "loading")
	for _ = 1, 3 do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local m = flatten(res, pack)
			res:Destroy()
			if m then
				m.Parent = f
				f:SetAttribute("Status_" .. pack, "mesh")
				return
			end
		end
		task.wait(2)
	end
	f:SetAttribute("Status_" .. pack, "fallback")
end

function Mesh.LoadAll()
	if not RunService:IsServer() then
		return
	end
	for _, p in Mesh.Packs do
		task.spawn(loadOne, p)
	end
end

-- YIELDS: load one pack now (tests)
function Mesh.loadNow(pack: string): Model?
	if RunService:IsServer() then
		loadOne(pack)
	end
	return Mesh.get(pack)
end

function Mesh.onReady(pack: string, fn: (Model) -> ())
	local have = Mesh.get(pack)
	if have then
		task.spawn(fn, have)
		return
	end
	local f = folder()
	local conn: RBXScriptConnection? = nil
	conn = f.ChildAdded:Connect(function(c)
		if c.Name == pack and c:IsA("Model") then
			task.defer(function()
				local m = Mesh.get(pack)
				if m and conn then
					conn:Disconnect()
					conn = nil
					fn(m)
				end
			end)
		end
	end)
end

return Mesh
