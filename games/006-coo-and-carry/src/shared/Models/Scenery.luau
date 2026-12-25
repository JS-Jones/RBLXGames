--!strict
--[[
	Models/Scenery: mesh packs + nature (owner: world-builder 2, W3/W4; decisions 22-24).

	MESH PACKS (one GLB upload each, our own meshes from assets/<set>/build.py; ids in MeshIds.luau):
		"Gear"    Cap, Satchel, Tube, TubeCap, Crate<Good> (assets/gear)
		"Folk"    <Id>_Body/_Head/_ArmL/_ArmR(/_Legs) for the 12 recipients, Pupils, LidHalf, LidClosed (assets/folk)
		"Nature"  trees, bushes, crops, haystacks, rocks, reeds, washing poles + laundry (assets/nature)
		"Sky"     Crag (rock + nest), Cloud1..3 (assets/nature, --only Sky)
		"Roost"   Roost Row: PostOffice, Plot, NamePost, Twig, Nest, Loft, Dovecote, Lane, Lantern, SpotSill, ShutterL/R
		          (assets/roost; Models/Roost + Townsfolk.dressSpot)
	Every node arrives at its AUTHORED position (the GLB is exported "rot180", which Roblox's import undoes), so a
	template's CFrame is its offset from the authoring origin.

	Scenery.load(pack, tries?): Folder?     SERVER, YIELDS (LoadAsset, about 0.2-1.2 s). Templates go to
	                                        ReplicatedStorage.Assets.Pack_<pack> (replicates to clients). Cached; nil on failure.
	Scenery.loadAll(): (number, { [string]: boolean })   SERVER, YIELDS: every pack in parallel; returns seconds + ok per pack
	Scenery.ready(pack): boolean            no yield: the pack's templates are present (server or client)
	Scenery.template(pack, node): BasePart? no yield
	Scenery.place(pack, node, frame, opts?): BasePart?   a clone at frame * template.CFrame (opts.scale, opts.parent,
	                                        opts.color, opts.shadow); anchored, CanCollide/CanQuery/CanTouch false
	Scenery.changed: BindableEvent          fires (pack) when a pack finishes loading on this machine

	POSTIE GEAR AND CRATES (for Models.Pigeon / Models.Goods / TowerView; part versions stay the fallback):
	Scenery.crate(good): BasePart?          a 1.6 x 1.2 x 1.6 crate MeshPart (unanchored, Massless, no collision), nil if
	                                        the Gear pack isn't loaded. Name "Crate", attribute Good.
	Scenery.dressPigeon(model, keepCap?): boolean   swaps a built pigeon's part gear (CapCrown/CapBrim/CapBadge, Satchel/
	                                        SatchelStrap, Tube1..3, TubeCap1..3) for the Gear meshes, keeping names,
	                                        welds, "Gear"/"Tube" attributes and visibility, so setTubes/setLetters still
	                                        work. keepCap = true leaves the part cap (NPC Postbirds' Cream
	                                        cap). false (nothing changed) if the pack isn't loaded.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")

local MeshIds = require(script.Parent.Parent.MeshIds)

local Scenery = {}

Scenery.PackNames = { "Gear", "Folk", "Nature", "Sky", "Roost" }
Scenery.changed = Instance.new("BindableEvent")

local loaded: { [string]: Folder } = {}
local failed: { [string]: boolean } = {}
local loading: { [string]: boolean } = {}

local function packId(pack: string): number
	local id = (MeshIds :: any)["Pack" .. pack]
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

function Scenery.ready(pack: string): boolean
	return folderOf(pack) ~= nil
end

function Scenery.template(pack: string, node: string): BasePart?
	local f = folderOf(pack)
	local p = f and f:FindFirstChild(node)
	return if p and p:IsA("BasePart") then p else nil
end

local function flatten(res: Instance, pack: string): Folder
	local f = Instance.new("Folder")
	f.Name = "Pack_" .. pack
	for _, d in res:GetDescendants() do
		if d:IsA("MeshPart") then
			local nm = string.gsub(d.Name, "_Node$", "")
			d.Name = nm
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.Material = Enum.Material.SmoothPlastic
			if d.TextureID ~= "" then
				d.Color = Color3.new(1, 1, 1)
			end
			pcall(function()
				d.CollisionFidelity = Enum.CollisionFidelity.Box
				d.RenderFidelity = Enum.RenderFidelity.Automatic
			end)
			d.Parent = f
		end
	end
	return f
end

function Scenery.load(pack: string, tries: number?): Folder?
	local have = folderOf(pack)
	if have then
		return have
	end
	if failed[pack] or not RunService:IsServer() then
		return nil
	end
	while loading[pack] do
		task.wait(0.1)
	end
	have = folderOf(pack)
	if have then
		return have
	end
	local id = packId(pack)
	if id <= 0 then
		failed[pack] = true
		return nil
	end
	loading[pack] = true
	local n = tries or 3
	for i = 1, n do
		local ok, res = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and res then
			local f = flatten(res, pack)
			res:Destroy()
			f:SetAttribute("Ready", true)
			f.Parent = assets(true)
			loaded[pack] = f
			loading[pack] = false
			Scenery.changed:Fire(pack)
			return f
		end
		if i < n then
			task.wait(2)
		end
	end
	loading[pack] = false
	failed[pack] = true
	return nil
end

function Scenery.loadAll(): (number, { [string]: boolean })
	local t0 = os.clock()
	local result: { [string]: boolean } = {}
	local left = 0
	for _, pack in Scenery.PackNames do
		if packId(pack) > 0 then
			left += 1
			task.spawn(function()
				result[pack] = Scenery.load(pack) ~= nil
				left -= 1
			end)
		else
			result[pack] = false
		end
	end
	local guard = os.clock()
	while left > 0 and os.clock() - guard < 30 do
		task.wait(0.05)
	end
	return os.clock() - t0, result
end

export type PlaceOpts = { scale: number?, parent: Instance?, color: Color3?, shadow: boolean?, name: string? }

function Scenery.place(pack: string, node: string, frame: CFrame, opts: PlaceOpts?): BasePart?
	local t = Scenery.template(pack, node)
	if not t then
		return nil
	end
	local o: PlaceOpts = opts or {}
	local c = t:Clone()
	local s = o.scale or 1
	local rel = t.CFrame
	if s ~= 1 then
		c.Size = t.Size * s
		rel = rel.Rotation + rel.Position * s
	end
	c.CFrame = frame * rel
	if o.color then
		c.Color = o.color
	end
	if o.shadow ~= nil then
		c.CastShadow = o.shadow
	end
	if o.name then
		c.Name = o.name
	end
	c.Parent = o.parent
	return c
end

---------------------------------------------------------------- postie gear and crates
function Scenery.crate(good: string): BasePart?
	local t = Scenery.template("Gear", "Crate" .. good)
	if not t then
		return nil
	end
	local c = t:Clone()
	c.Name = "Crate"
	c.CFrame = CFrame.new()
	c.Anchored = false
	c:SetAttribute("Good", good)
	return c
end

local HAT = CFrame.new(0, 4.38, -1.47) * CFrame.Angles(math.rad(23), 0, 0) -- 004 HatAttach (pigeon model space)

local function swapFor(old: BasePart, new: BasePart, keepName: boolean)
	if keepName then
		new.Name = old.Name
	end
	for _, a in { "Gear", "Tube" } do
		local v = old:GetAttribute(a)
		if v ~= nil then
			new:SetAttribute(a, v)
		end
	end
	new.Transparency = old.Transparency
	new.Anchored = old.Anchored
	new.CanCollide = false
	new.CanQuery = false
	new.CanTouch = false
	new.Massless = true
	local w = old:FindFirstChildOfClass("WeldConstraint")
	if w then
		local nw = Instance.new("WeldConstraint")
		nw.Part0 = w.Part0
		nw.Part1 = new
		nw.Parent = new
	end
	new.Parent = old.Parent
end

function Scenery.dressPigeon(model: Model, keepCap: boolean?): boolean
	if not Scenery.ready("Gear") or model:GetAttribute("GearMesh") then
		return false
	end
	local crown = model:FindFirstChild("CapCrown")
	local sat = model:FindFirstChild("Satchel")
	if not (crown and crown:IsA("BasePart") and sat and sat:IsA("BasePart")) or crown:IsA("MeshPart") then
		return false
	end
	-- the model's scale (the part satchel is built 1.9 wide) and its model frame (satchel built at (0, 3.45, 0.55))
	local s = sat.Size.X / 1.9
	local frame = sat.CFrame * CFrame.new(-Vector3.new(0, 3.45, 0.55) * s)
	local hat = HAT.Rotation + HAT.Position * s
	local cap = if keepCap then nil else Scenery.place("Gear", "Cap", frame * hat, { scale = s })
	local bag = Scenery.place("Gear", "Satchel", frame, { scale = s })
	if not bag or not (cap or keepCap) then
		if cap then
			cap:Destroy()
		end
		if bag then
			bag:Destroy()
		end
		return false
	end
	if cap then
		swapFor(crown, cap, true)
		crown:Destroy()
	end
	swapFor(sat, bag, true)
	sat:Destroy()
	for _, n in if keepCap then { "SatchelStrap" } else { "CapBrim", "CapBadge", "SatchelStrap" } do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			p:Destroy()
		end
	end
	-- tubes: the mesh is authored along +X like the Cylinder part; caps centred on the ball
	for i = 1, 3 do
		for _, pair in { { "Tube" .. i, "Tube" }, { "TubeCap" .. i, "TubeCap" } } do
			local old = model:FindFirstChild(pair[1])
			local t = Scenery.template("Gear", pair[2])
			if old and old:IsA("BasePart") and not old:IsA("MeshPart") and t then
				local m = t:Clone()
				m.Size = t.Size * s
				m.CFrame = old.CFrame * CFrame.new(t.Position * s)
				m.Color = old.Color
				m.Material = old.Material
				swapFor(old, m, true)
				old:Destroy()
			end
		end
	end
	model:SetAttribute("GearMesh", true)
	return true
end

return Scenery
