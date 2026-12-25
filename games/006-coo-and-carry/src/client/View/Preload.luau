--!strict
--[[
	View/Preload: fetch the meshes and textures a new player sees first WHILE the intro plays (advice core gate), so
	the pigeon, the crates, the hawk and Crumbsby don't pop in grey. It never holds the player up: a background task,
	small batches of ContentProvider:PreloadAsync, errors ignored.
	  what    ReplicatedStorage.Assets (Pigeon, PigeonPlain, Hawk, the Pack_* templates: Gear = crates + postie gear,
	          Folk, Roost ...) and every mesh / texture of workspace.World within Crumbsby's reach (the kit placed there)
	  when    the intro event (first join), else 4 s after start (returning players: still worth it)
	Preload.Start()
	Preload.collect(roots, near?, radius?, cap?): { string }   PURE-ish (reads Instances): unique content ids of the
	        MeshParts (MeshId, TextureID), SurfaceAppearances, Decals / Textures under roots; a BasePart farther than
	        radius from near is skipped (near nil = everything); at most cap (default 400)
	Preload.done(): number   ids preloaded so far (tests)
]]
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Preload = {}

local BATCH = 40
local count = 0

function Preload.done(): number
	return count
end

local function add(out: { string }, seen: { [string]: boolean }, id: any)
	if type(id) == "string" and id ~= "" and not seen[id] then
		seen[id] = true
		table.insert(out, id)
	end
end

function Preload.collect(roots: { Instance }, near: Vector3?, radius: number?, cap: number?): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local max = cap or 400
	local r2 = if radius then radius * radius else math.huge
	for _, root in roots do
		for _, d in root:GetDescendants() do
			if #out >= max then
				return out
			end
			local base = if d:IsA("BasePart") then d else d:FindFirstAncestorWhichIsA("BasePart")
			if near and base then
				local dx, dz = base.Position.X - near.X, base.Position.Z - near.Z
				if dx * dx + dz * dz > r2 then
					continue
				end
			end
			if d:IsA("MeshPart") then
				add(out, seen, d.MeshId)
				add(out, seen, d.TextureID)
			elseif d:IsA("SurfaceAppearance") then
				add(out, seen, (d :: any).ColorMap)
			elseif d:IsA("Decal") then
				add(out, seen, d.Texture)
			end
		end
	end
	return out
end

local function run()
	local roots: { Instance } = {}
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets then
		table.insert(roots, assets)
	end
	local list = Preload.collect(roots)
	local world = workspace:FindFirstChild("World")
	if world then
		local W = Ctx.Config.World or {}
		local cr = W.Towns and W.Towns.Crumbsby
		local extra = Preload.collect({ world }, if cr then cr.center else nil, 700, 400)
		local seen: { [string]: boolean } = {}
		for _, id in list do
			seen[id] = true
		end
		for _, id in extra do
			if not seen[id] then
				table.insert(list, id)
			end
		end
	end
	for i = 1, #list, BATCH do
		local batch = {}
		for k = i, math.min(#list, i + BATCH - 1) do
			table.insert(batch, list[k])
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, batch)
		count += #batch
		task.wait(0.1)
	end
end

local started = false
local ran = false
function Preload.Start()
	if started or not Ctx.RunService:IsClient() then
		return -- headless tests: collect() is tested directly
	end
	started = true
	local function go()
		if ran then
			return
		end
		ran = true
		task.spawn(function()
			pcall(run)
		end)
	end
	Ctx.on("intro", go)
	task.delay(4, go)
end

return Preload
