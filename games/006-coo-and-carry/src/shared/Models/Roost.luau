--!strict
--[[
	Models/Roost: Roost Row, Gus's Post Office and the four roost tiers (owner: world-builder; W5, style.md "Roost Row",
	contract §6). Our own textured meshes from the "Roost" pack (assets/roost/build.py, MeshIds.PackRoost) with
	part fallbacks; every mesh piece is a "Vis_<Node>" Model that Roost.upgrade swaps to the mesh when the pack
	arrives after the build (Scenery.loadAll runs in the background). Never yields; headless-safe.

	Roost.tier(n, opts?): Model         "Tier": 1 Twig (a cardboard box and a sock), 2 Nest (straw nest on a stump),
	                                     3 Loft (pigeon loft on stilts), 4 Dovecote (cream tower, two blue cones,
	                                     pigeon holes, brass vane, gold pennant). Pivot = the plot's base centre, front -Z
	                                     (toward the lane). Attribute Tier = n. Anchored by default (opts.anchored =
	                                     false welds it unanchored); one invisible "Collider" (CanQuery) per tier.
	Roost.setTier(plot, n): Model        replaces plot's child "RoostTier" with tier(n) pivoted at plot:GetPivot() (the plot
	                                     base, Layout.Roost.plots[i].cframe); sets plot attribute Tier. (Game/Home builds tier(n) as
	                                     "RoostTier" itself and clears it when the owner leaves: free plots are bare.)
	Roost.plot(i?, opts?): Model         a 24 x 24 plot (lawn, kerb, stepping stones, the perch post whose bar top is
	                                     at (0, 3.5, -9) = Layout perch) + its name post; PrimaryPart "Tile" (invisible
	                                     collider, top y 0.4); pivot = base centre. opts.tier builds a tier too.
	Roost.postOffice(opts?): Model       Gus's Post Office (pivot = Layout.Roost.postOffice, front -Z): the shopfront,
	                                     the serving hatch with the counter (top y 8, Layout.Roost.counter), the sign
	                                     (Content.Places.PostOffice.Sign[1] on "SignAnchor"), invisible colliders.
	Roost.row(): Model                   "Roost" in world space at Layout.Roost: the Post Office, the lane, 6 lantern
	                                     posts, a ROOST ROW sign, Plot1..12 (Atomic) at Layout.Roost.plots.
	Roost.upgrade(root): number          swaps every pending Vis_* under root to its mesh once Scenery.ready("Roost");
	                                     returns how many swapped.
	Roost.Tiers: { string }              { "Twig", "Nest", "Loft", "Dovecote" } (Config.Roost names)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Scenery = require(script.Parent.Scenery)

local Roost = {}
Roost.Tiers = { "Twig", "Nest", "Loft", "Dovecote" }

local C = Theme.Colors
local W = Theme.Materials.Wood
local V = Vector3.new
local PACK = "Roost"

local function content(): any
	local ok, mod = pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local c = shared and shared:FindFirstChild("Content")
		return if c then require(c :: ModuleScript) else nil
	end)
	return if ok then mod else nil
end

local function model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- a visual piece: the mesh node when the pack is ready, else the fallback parts (built by fb into the holder)
local function vis(parent: Instance, node: string, frame: CFrame, fb: (Model, CFrame) -> ()): Model
	local h = model("Vis_" .. node, parent)
	h:SetAttribute("Node", node)
	if not Scenery.place(PACK, node, frame, { parent = h, name = node, shadow = true }) then
		fb(h, frame)
		-- "Ref" moves with the model (PivotTo), so a late upgrade lands the mesh where the fallback is now
		local ref = Util.add(h, "Ref", "Block", V(0.2, 0.2, 0.2), frame, C.Cream)
		ref.Transparency = 1
		ref.CastShadow = false
		ref:SetAttribute("Ref", true)
		h:SetAttribute("Pending", true)
	end
	return h
end

function Roost.upgrade(root: Instance): number
	if not Scenery.ready(PACK) then
		return 0
	end
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Pending") then
			local node = d:GetAttribute("Node")
			local ref = d:FindFirstChild("Ref")
			if type(node) == "string" and ref and ref:IsA("BasePart") then
				local frame = ref.CFrame
				local anchored = ref.Anchored
				for _, c in d:GetChildren() do
					c:Destroy()
				end
				local p = Scenery.place(PACK, node, frame, { parent = d, name = node, shadow = true })
				if p then
					p.Anchored = anchored
					if not anchored then
						local root0 = d.Parent and d.Parent:IsA("Model") and (d.Parent :: Model).PrimaryPart
						if root0 then
							local w = Instance.new("WeldConstraint")
							w.Part0 = root0
							w.Part1 = p
							w.Parent = p
						end
					end
				end
				d:SetAttribute("Pending", nil)
				n += 1
			end
		end
	end
	return n
end

local function collider(m: Model, size: Vector3, cf: CFrame): BasePart
	local p = Util.add(m, "Collider", "Block", size, cf, C.Cream)
	p.Transparency = 1
	p.CastShadow = false
	Util.solid(p)
	return p
end

---------------------------------------------------------------- tiers
local FALLBACK: { [number]: (Model, CFrame) -> () } = {
	[1] = function(h, f)
		Util.add(h, "Box", "Block", V(5, 3.4, 4.4), f * CFrame.new(0, 1.7, 0.6) * CFrame.Angles(0, math.rad(8), 0), C.Straw:Lerp(C.Bark, 0.3))
		Util.add(h, "Sock", "Ball", V(2.6, 0.9, 1.4), f * CFrame.new(0, 0.5, 0.3), C.SealRed:Lerp(C.Cream, 0.3))
		Util.add(h, "Stick", "Block", V(0.35, 0.35, 4.4), f * CFrame.new(0, 0.3, -2.8) * CFrame.Angles(0, math.rad(60), 0), C.Bark, W)
	end,
	[2] = function(h, f)
		Util.add(h, "Stump", "Cylinder", V(2.8, 5.2, 5.2), f * Util.vcyl(0, 1.4, 0), C.Bark, W)
		Util.add(h, "Straw", "Cylinder", V(1.8, 6.6, 6.6), f * Util.vcyl(0, 3.7, 0), C.Straw)
		Util.add(h, "Cushion", "Ball", V(3, 1, 2.4), f * CFrame.new(0, 4.6, 0.2), (C :: any).Rose or C.SealRed)
	end,
	[3] = function(h, f)
		for _, s in { { -4.4, -3 }, { 4.4, -3 }, { -4.4, 3 }, { 4.4, 3 } } do
			Util.add(h, "Stilt", "Block", V(0.7, 4, 0.7), f * CFrame.new(s[1], 2, s[2]), C.Bark, W)
		end
		Util.add(h, "Shed", "Block", V(10, 6.6, 7.2), f * CFrame.new(0, 7.5, 0), C.Straw:Lerp(C.Bark, 0.4), W)
		Util.add(h, "RoofF", "Wedge", V(11, 3.2, 4.4), f * CFrame.new(0, 12.4, -2.2), C.PostBlue)
		Util.add(h, "RoofB", "Wedge", V(11, 3.2, 4.4), f * CFrame.new(0, 12.4, 2.2) * CFrame.Angles(0, math.pi, 0), C.PostBlue)
		Util.add(h, "Ramp", "Block", V(1.6, 0.3, 6), f * CFrame.new(0, 3, -6.4) * CFrame.Angles(math.rad(35), 0, 0), C.Bark, W)
	end,
	[4] = function(h, f)
		Util.add(h, "Base", "Cylinder", V(1.8, 10.8, 10.8), f * Util.vcyl(0, 0.9, 0), C.Straw:Lerp(C.Cream, 0.5))
		Util.add(h, "Tower", "Cylinder", V(10.4, 8.6, 8.6), f * Util.vcyl(0, 7, 0), C.Cream)
		Util.add(h, "Skirt", "Cylinder", V(1.6, 12, 12), f * Util.vcyl(0, 12.6, 0), C.PostBlue)
		Util.add(h, "Drum", "Cylinder", V(5.2, 6.4, 6.4), f * Util.vcyl(0, 16.2, 0), C.Cream)
		Util.add(h, "Cap1", "Cylinder", V(2.4, 8, 8), f * Util.vcyl(0, 19.8, 0), C.PostBlue)
		Util.add(h, "Cap2", "Cylinder", V(2.4, 4.6, 4.6), f * Util.vcyl(0, 22.2, 0), C.PostBlue)
		Util.add(h, "Cap3", "Cylinder", V(2.2, 1.8, 1.8), f * Util.vcyl(0, 24.4, 0), C.PostBlue)
		Util.add(h, "Vane", "Block", V(0.25, 4, 0.25), f * CFrame.new(0, 27.4, 0), C.Brass, Theme.Materials.Brass)
		Util.add(h, "Flag", "Wedge", V(0.15, 1.4, 2.4), f * CFrame.new(0, 26.3, 1.2) * CFrame.Angles(0, 0, 0), C.CoinGold)
		for i = 0, 5 do
			local a = i * math.pi / 3 + math.pi / 6
			Util.add(h, "Hole", "Block", V(1.1, 1.5, 0.3), f * CFrame.Angles(0, -a, 0) * CFrame.new(0, 15.6, -3.15), C.Ink)
		end
	end,
}
local COLLIDE: { [number]: { Vector3 } } = { -- collider size and centre per tier
	{ V(5, 3.4, 4.4), V(0, 1.7, 0.6) },
	{ V(6, 5, 6), V(0, 2.5, 0) },
	{ V(11, 13, 8), V(0, 6.5, 0) },
	{ V(10, 24, 10), V(0, 12, 0) },
}

function Roost.tier(n: number, opts: { [string]: any }?): Model
	local o = opts or {}
	local k = math.clamp(math.floor(tonumber(n) or 1), 1, #Roost.Tiers)
	local m = model("Tier")
	m:SetAttribute("Tier", k)
	local col = COLLIDE[k]
	local root = collider(m, col[1], CFrame.new(col[2]))
	vis(m, Roost.Tiers[k], CFrame.new(), FALLBACK[k])
	return Util.finish(m, root, { anchored = o.anchored ~= false, cframe = o.cframe })
end

function Roost.setTier(plot: Model, n: number): Model
	local old = plot:FindFirstChild("RoostTier")
	if old then
		old:Destroy()
	end
	local base = plot:GetAttribute("Base")
	local t = Roost.tier(n, { cframe = if typeof(base) == "CFrame" then base else plot:GetPivot() })
	t.Name = "RoostTier"
	t.Parent = plot
	plot:SetAttribute("Tier", t:GetAttribute("Tier"))
	return t
end

---------------------------------------------------------------- plot + name post
function Roost.plot(i: number?, opts: { [string]: any }?): Model
	local o = opts or {}
	local m = model(if i then "Plot" .. i else "Plot")
	local tile = Util.add(m, "Tile", "Block", V(24, 0.4, 24), CFrame.new(0, 0.2, 0), C.Meadow)
	tile.Transparency = 1
	Util.solid(tile)
	vis(m, "Plot", CFrame.new(), function(h, f)
		Util.add(h, "Lawn", "Block", V(23, 0.3, 23), f * CFrame.new(0, 0.15, 0), C.Meadow, Theme.Materials.Grass)
		Util.add(h, "Post", "Block", V(0.6, 3.1, 0.6), f * CFrame.new(0, 1.55, -9), C.Bark, W)
		Util.add(h, "Bar", "Block", V(3.4, 0.4, 0.4), f * CFrame.new(0, 3.3, -9), C.Bark, W)
	end)
	vis(m, "NamePost", CFrame.new(10, 0, -11), function(h, f)
		Util.add(h, "Post", "Block", V(0.7, 5.2, 0.7), f * CFrame.new(0, 2.6, 0), C.Bark, W)
		Util.add(h, "Board", "Block", V(5.2, 1.7, 0.3), f * CFrame.new(0, 4.9, -0.45), C.Cream, W)
	end)
	if i then
		m:SetAttribute("Plot", i)
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local fin = Util.finish(m, tile, { anchored = true, cframe = o.cframe })
	fin:SetAttribute("Base", fin:GetPivot())
	if o.tier then
		Roost.setTier(fin, o.tier)
	end
	return fin
end

---------------------------------------------------------------- the Post Office
local function sign(m: Model, cf: CFrame, size: Vector3, lines: { string }, color: Color3)
	local a = Util.add(m, "SignAnchor", "Block", size, cf, C.CoinGold)
	a.Transparency = 1
	a.CastShadow = false
	local t = Util.text(a, Enum.NormalId.Front, lines[1] or "", color, { ppu = 30, name = "Sign" })
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	return a
end

function Roost.postOffice(opts: { [string]: any }?): Model
	local o = opts or {}
	local m = model("PostOffice")
	local body = collider(m, V(34, 25, 22), CFrame.new(0, 12.5, 2))
	body.Name = "Body"
	collider(m, V(13.2, 0.6, 6), CFrame.new(0, 7.7, -11.6)).Name = "Counter"
	collider(m, V(36, 9, 25), CFrame.new(0, 29.5, 2)).Name = "Roof"
	vis(m, "PostOffice", CFrame.new(), function(h, f)
		Util.add(h, "Shop", "Block", V(34, 16, 4), f * CFrame.new(0, 8.5, -7), C.PostBlue, W)
		Util.add(h, "Walls", "Block", V(34, 25, 18), f * CFrame.new(0, 13, 4), C.Cream)
		Util.add(h, "Counter", "Block", V(13.2, 0.6, 6), f * CFrame.new(0, 7.7, -11.6), C.Bark, W)
		Util.add(h, "RoofF", "Wedge", V(36, 9, 12.6), f * CFrame.new(0, 30, -4.3), C.PostBlue)
		Util.add(h, "RoofB", "Wedge", V(36, 9, 12.6), f * CFrame.new(0, 30, 8.3) * CFrame.Angles(0, math.pi, 0), C.PostBlue)
		Util.add(h, "SignBoard", "Block", V(13.8, 3.6, 0.3), f * CFrame.new(0, 21.1, -10.1), C.CoinGold, W)
	end)
	local cn = content()
	local lines = (cn and cn.Places and cn.Places.PostOffice and cn.Places.PostOffice.Sign) or { "POST OFFICE" }
	sign(m, CFrame.new(0, 21.1, -10.6), V(13, 3.0, 0.2), lines, C.PostBlue)
	return Util.finish(m, body, { anchored = true, cframe = o.cframe })
end

---------------------------------------------------------------- the row
function Roost.row(): Model
	local Layout = require(script.Parent.Parent.Layout) :: any
	local R = Layout.Roost
	local m = model("Roost")
	local po = Roost.postOffice({ cframe = R.postOffice })
	po.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	po.Parent = m
	-- the lane between the plot rows (centre z = R.center.Z), from in front of the Post Office to the last plot
	local y = R.center.Y
	local x0, x1 = R.postOffice.Position.X + 22, 0
	for _, p in R.plots do
		x1 = math.max(x1, p.cframe.Position.X + 16)
	end
	local lane = model("Lane", m)
	local n = math.ceil((x1 - x0) / 60)
	for i = 0, n - 1 do
		local cx = x0 + 30 + i * 60
		vis(lane, "Lane", CFrame.new(cx, y, R.center.Z), function(h, f)
			Util.add(h, "Path", "Block", V(60, 0.3, 10), f * CFrame.new(0, 0.15, 0), C.Cream:Lerp(C.Straw, 0.4))
		end)
	end
	for i = 0, 4 do -- lantern posts between the plots, alternating sides, their little gold signs facing the lane
		local x = R.plots[1].cframe.Position.X + 22 + i * 44
		local side = if i % 2 == 0 then -1 else 1
		vis(lane, "Lantern", CFrame.new(x, y, R.center.Z + side * 8.5) * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0), function(h, f)
			Util.add(h, "Pole", "Block", V(0.5, 8.4, 0.5), f * CFrame.new(0, 4.2, 0), C.PostBlue:Lerp(C.Ink, 0.3))
			Util.add(h, "Lamp", "Block", V(1.2, 1.4, 1.2), f * CFrame.new(0, 9.1, 0), C.CoinGold)
		end)
	end
	-- a ROOST ROW arch sign at the lane mouth (Content.Places.RoostRow.Sign)
	local cn = content()
	local rr = (cn and cn.Places and cn.Places.RoostRow and cn.Places.RoostRow.Sign) or { "ROOST ROW" }
	local gate = model("Gate", m)
	local gcf = CFrame.lookAt(V(x0 + 4, y, R.center.Z), V(x0 - 10, y, R.center.Z))
	for _, s in { -1, 1 } do
		local p = Util.add(gate, "Post", "Block", V(0.9, 12, 0.9), gcf * CFrame.new(s * 6.5, 6, 0), C.Bark, W)
		Util.solid(p)
	end
	Util.add(gate, "Board", "Block", V(14.5, 2.6, 0.5), gcf * CFrame.new(0, 11.2, 0), C.PostBlue, W)
	sign(gate, gcf * CFrame.new(0, 11.2, -0.3), V(13.6, 2.2, 0.1), rr, C.Cream)
	local back = Util.add(gate, "Back", "Block", V(13.6, 2.2, 0.1), gcf * CFrame.new(0, 11.2, 0.3) * CFrame.Angles(0, math.pi, 0), C.PostBlue)
	back.Transparency = 1
	Util.text(back, Enum.NormalId.Front, rr[1], C.Cream, { ppu = 30, name = "Sign" }).TextScaled = true
	for i, p in R.plots do
		local plot = Roost.plot(i, { cframe = p.cframe })
		plot.Parent = m
	end
	return m
end

return Roost
