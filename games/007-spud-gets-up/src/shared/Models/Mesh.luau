--!strict
--[[
	Models/Mesh: loads our mesh packs and hands out templates (owner: world-builder). 006's Scenery pack loader,
	trimmed for 007.

	Every pack is one GLB upload (MeshIds.luau). Nodes arrive at their AUTHORED positions (the GLBs are exported
	"rot180", which Roblox's import undoes; verified on a server for all four packs: 0.0005 stud error).

	Mesh.Packs: { string }                 "Spud", "Chair", "Fork", "Cakes"
	Mesh.load(pack, tries?): Folder?        SERVER, YIELDS (LoadAsset). Templates go to ReplicatedStorage.Assets.Pack_<pack>
	                                        (replicates to clients). Cached; nil on failure (the builders then use parts).
	Mesh.loadAll(): (number, { [string]: boolean })   SERVER, YIELDS: every pack in parallel; seconds + ok per pack.
	                                        Idempotent. Requiring Models on the server starts it in the background.
	Mesh.ready(pack): boolean               no yield: the templates are present (server or client)
	Mesh.template(pack, node): MeshPart?    no yield
	Mesh.changed: BindableEvent             fires (pack) when a pack becomes ready on this machine (client: when the
	                                        replicated folder arrives). Rebuild fallback models then if you want meshes.
	Template MeshParts: Anchored, CanCollide/CanQuery/CanTouch false, Massless, SmoothPlastic, Color white (the texture
	carries the look; tinted nodes take their colour from MeshPart.Color, set by the builders).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")

local MeshIds = require(script.Parent.MeshIds)

local Mesh = {}

Mesh.Packs = { "Spud", "Chair", "Fork", "Cakes" }
Mesh.changed = Instance.new("BindableEvent")

local loaded: { [string]: Folder } = {}
local failed: { [string]: boolean } = {}
local loading: { [string]: boolean } = {}
local watching = false

local function packId(pack: string): number
	local id = (MeshIds :: any)[pack]
	return if type(id) == "number" then id else 0
end

local function assets(create: boolean): Folder?
	local f = ReplicatedStorage:FindFirstChild("Assets")
	if not f and create then
		local nf = Instance.new("Folder")
		nf.Name = "Assets"
		nf.Parent = ReplicatedStorage
		f = nf
	end
	return f :: Folder?
end

local function folderOf(pack: string): Folder?
	local have = loaded[pack]
	if have and have.Parent then
		return have
	end
	local a = assets(false)
	local f = a and a:FindFirstChild("Pack_" .. pack)
	if f and f:IsA("Folder") and f:GetAttribute("Ready") then
		loaded[pack] = f
		return f
	end
	return nil
end

-- client side: fire Mesh.changed when a replicated pack folder becomes ready
local function watch()
	if watching or RunService:IsServer() then
		return
	end
	watching = true
	task.spawn(function()
		local a = ReplicatedStorage:WaitForChild("Assets", 120)
		if not a then
			return
		end
		local function hook(f: Instance)
			if not f:IsA("Folder") or string.sub(f.Name, 1, 5) ~= "Pack_" then
				return
			end
			local pack = string.sub(f.Name, 6)
			local function check()
				if f:GetAttribute("Ready") and not loaded[pack] then
					loaded[pack] = f :: Folder
					Mesh.changed:Fire(pack)
				end
			end
			f:GetAttributeChangedSignal("Ready"):Connect(check)
			check()
		end
		a.ChildAdded:Connect(hook)
		for _, f in a:GetChildren() do
			hook(f)
		end
	end)
end

function Mesh.ready(pack: string): boolean
	watch()
	return folderOf(pack) ~= nil
end

function Mesh.template(pack: string, node: string): MeshPart?
	local f = folderOf(pack)
	local p = f and f:FindFirstChild(node)
	return if p and p:IsA("MeshPart") then p else nil
end

local function flatten(res: Instance, pack: string): Folder
	local f = Instance.new("Folder")
	f.Name = "Pack_" .. pack
	for _, d in res:GetDescendants() do
		if d:IsA("MeshPart") then
			local nm = string.gsub(d.Name, "_Node$", "")
			if nm == "MeshPart" or nm == "" then
				local p = d.Parent
				nm = if p then (string.gsub(p.Name, "_Node$", "")) else nm
			end
			d.Name = nm
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = true
			d.Material = Enum.Material.SmoothPlastic
			d.Color = Color3.new(1, 1, 1)
			pcall(function()
				d.CollisionFidelity = Enum.CollisionFidelity.Box
				d.RenderFidelity = Enum.RenderFidelity.Automatic
			end)
			d.Parent = f
		end
	end
	return f
end

function Mesh.load(pack: string, tries: number?): Folder?
	local have = folderOf(pack)
	if have then
		return have
	end
	if failed[pack] or not RunService:IsServer() then
		return nil
	end
	local id = packId(pack)
	if id <= 0 then
		failed[pack] = true
		return nil
	end
	while loading[pack] do
		task.wait(0.1)
	end
	have = folderOf(pack)
	if have then
		return have
	end
	loading[pack] = true
	local n = tries or 3
	for i = 1, n do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local f = flatten(res, pack)
			res:Destroy()
			if #f:GetChildren() > 0 then
				f:SetAttribute("Ready", true)
				f.Parent = assets(true)
				loaded[pack] = f
				loading[pack] = false
				Mesh.changed:Fire(pack)
				return f
			end
			f:Destroy()
		end
		if i < n then
			task.wait(2)
		end
	end
	loading[pack] = false
	failed[pack] = true
	return nil
end

function Mesh.loadAll(): (number, { [string]: boolean })
	local t0 = os.clock()
	local ok: { [string]: boolean } = {}
	local left = #Mesh.Packs
	local done = Instance.new("BindableEvent")
	for _, pack in Mesh.Packs do
		task.spawn(function()
			ok[pack] = Mesh.load(pack) ~= nil
			left -= 1
			if left == 0 then
				done:Fire()
			end
		end)
	end
	if left > 0 then
		done.Event:Wait()
	end
	done:Destroy()
	return os.clock() - t0, ok
end

return Mesh
