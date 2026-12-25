--!strict
--[[
	World/Edge: the world's edge beyond the +-1,500 play square (owner: world-builder; core-gate must-fix 3,
	decisions 51 + 55). Always loaded (Persistent), visual only, never in the raycast set.

	Edge.build(world): Model   never yields; headless-safe. World.Edge with the part fallback: a flat meadow ring
		(behind every coast) and the outer bay sea (top SeaY - 0.3, under Ground.sea where they overlap). All parts are
		CanCollide / CanQuery / CanTouch false: the soft bounds (Layout.Bounds) keep birds inside.
	Edge.dress(world): boolean SERVER, YIELDS (Kit.load "edgenear" + "edgefar"): the edge meshes (assets/edge/build.py):
		rolling hill rings with painted fields, hedges and woods (W, N, S), a ring of hazy mountains (every crest
		>= 700, so no view from y 600 reaches an empty plane), the bay with low sea cliffs, coves and 5 islands (E),
		far mountains across the water. Nodes are authored in world space. ~59k tris in total, <= 36k in view.
	Edge.async(world)          server + running only: task -> Edge.dress; World attribute EdgeDressed (true/false)
]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Layout = require(Shared:WaitForChild("Layout") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)

local Edge = {}

local C = Theme.Colors
local V = Vector3.new
local MAX = 2048

-- tiles a rect (x0, z0) .. (x1, z1) with parts <= 2,048 wide, top at y
local function slab(parent: Instance, name: string, x0: number, z0: number, x1: number, z1: number, y: number, color: Color3, mat: Enum.Material)
	local nx = math.ceil((x1 - x0) / MAX)
	local nz = math.ceil((z1 - z0) / MAX)
	local w, d = (x1 - x0) / nx, (z1 - z0) / nz
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Size = V(w, 2, d)
			p.CFrame = CFrame.new(x0 + (i + 0.5) * w, y - 1, z0 + (j + 0.5) * d)
			p.Color = color
			p.Material = mat
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Parent = parent
		end
	end
end

function Edge.build(world: Model): Model
	local have = world:FindFirstChild("Edge")
	if have and have:IsA("Model") then
		return have
	end
	local m = Instance.new("Model")
	m.Name = "Edge"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local far = 6500
	local land = C.Meadow:Lerp(C.Hedge, 0.35)
	local grass = Theme.Materials.Grass or Enum.Material.Grass
	-- the meadow ring, kept behind the coasts (the bay reaches about x 5,700 and z +-2,800)
	slab(m, "Floor", -far, -far, -1500, far, -1, land, grass)
	slab(m, "Floor", -1500, -far, 1000, -1500, -1, land, grass)
	slab(m, "Floor", -1500, 1500, 1000, far, -1, land, grass)
	slab(m, "Floor", 1000, -far, far, -3000, -1, land, grass)
	slab(m, "Floor", 1000, 3000, far, far, -1, land, grass)
	slab(m, "Floor", 6000, -3000, far, 3000, -1, land, grass)
	-- the outer bay (Ground.sea covers x 1,100..2,700 near the coast; this sits 0.3 under it)
	slab(m, "Sea", 1100, -3000, 6000, 3000, Layout.SeaY - 0.3, C.SeaDeep, Enum.Material.SmoothPlastic)
	m.Parent = world
	return m
end

function Edge.dress(world: Model): boolean
	local m = world:FindFirstChild("Edge")
	if not m or m:GetAttribute("Dressed") then
		return m ~= nil and m:GetAttribute("Dressed") == true
	end
	local Kit = Models.Kit
	local any = false
	for _, set in { "edgenear", "edgefar" } do
		if Kit.load(set) then
			for node, _ in (Models.KitInfo :: any)[set] do
				Kit.place(set, node, m, CFrame.new(), { shadow = false })
			end
			any = true
		end
	end
	if Kit.loaded("edgenear") and Kit.loaded("edgefar") then
		-- the meadow ring lies fully under the meshes: no longer needed (QA Q1: part budget; the sea stays)
		for _, p in m:GetChildren() do
			if p:IsA("Part") and p.Name == "Floor" then
				p:Destroy()
			end
		end
	end
	m:SetAttribute("Dressed", any)
	return any
end

function Edge.async(world: Model)
	if not (RunService:IsServer() and RunService:IsRunning()) then
		return
	end
	task.spawn(function()
		local ok, res = pcall(Edge.dress, world)
		if not ok then
			warn("[World] Edge dress failed: " .. tostring(res))
		end
		world:SetAttribute("EdgeDressed", ok and res == true)
	end)
end

return Edge
