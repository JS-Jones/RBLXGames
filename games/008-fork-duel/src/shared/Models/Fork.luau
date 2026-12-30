--!strict
--[[
	Models/Fork: the giant telescoping duel fork (owner: world-builder). Mesh: assets/fork/build.py (MeshIds.Fork),
	with a part fallback built from the same nodes and numbers (Fork.Spec).

	LOOK: an exaggerated, elegant dinner fork: a polished silver head (2.4 wide, 4 long: four evenly tapered tines,
	an S-curve side profile, a dished palm, shoulders flowing into a slim neck), three fluted silver telescoping
	sections with gold collar rings, a flared glossy enamel handle in the side colour (side 1 blueberry blue, side 2
	strawberry red) with gold bands and a gem-cut gold end cap. Renders: reviews/renders/fork.png, fork_duel.png.

	FRAME: Root = the PIVOT (where the seated avatar holds it). The fork points along the Root's -Z (LookVector),
	+Y up, tines spread along X (flat, so they read from the duel camera above). The handle and end cap sit BEHIND
	the pivot (+Z, about 3 studs): hold it at the avatar's side (pivot x about 1.3 studs off centre), not at the
	chest. The telescoping shaft runs forward from the collar to the neck; the head ends at the TIP. Below a reach of
	Front + 0.3 (4.3) the neck slides back into the collar (the shaft is fully closed).

	Fork.build(skin?): Model                    ANCHORED (Root anchored, every part welded to it)
		skin: nil | 1 | 2 (side: Theme.Side[n].Accent) | Color3 (accent) | { Accent: Color3?, Steel: Color3? }
		Nodes: Pommel (gold end cap), Grip (enamel, the side colour), Trim (gold bands), Collar (gold), Seg1..3
		(telescoping silver tubes), Joint1..2 (gold collars between them), Head (silver), Gem (gold neck ring).
		Attributes: Source ("mesh" | "fallback"), Length, Down, Accent.
	Fork.pose(model, pivotCFrame, tipWorld, down)
		Moves the Root to pivotCFrame.Position and aims the fork so the tine TIP lands exactly on tipWorld (the
		reach |tipWorld - pivot| is clamped to Fork.Reach; beyond that the tip stops on the same line).
		down 0..1 is the stab: the head tips its tines down by up to Fork.Spec.MaxPitch degrees about the tip (a
		wrist bend at the neck; the tip itself stays on tipWorld). The rest of pivotCFrame's rotation is ignored.
	Fork.setAccent(model, color)                recolours the enamel handle
	Fork.Reach = { 3, 16 }                      pivot-to-tip length range (Config.Table.ReachMin / Reach)
	Fork.Spec                                   the shape numbers (shared with assets/fork/build.py)
]]

local Theme = require(script.Parent.Parent.Theme)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Fork = {}

Fork.Reach = { 3, 16 }
Fork.Spec = {
	Front = 4.0, -- tip to the back of the neck (the head node's length; the shaft starts there)
	TineLen = 2.0, -- tip to the tine roots
	PalmBack = 3.1, -- tip to the narrowest point of the neck sweep
	HeadWidth = 2.4,
	GripBack = 2.0, -- the enamel handle runs from the pivot (0) back to +GripBack; the gold end cap to about +2.95
	GripR = 0.45,
	CollarZ = -0.3, -- the shaft starts here (front face of the gold collar)
	SegR = { 0.36, 0.31, 0.265 },
	MaxPitch = 22,
	TipDrop = 0.33, -- the tine tips hang this far below the head frame's origin (the side S-curve)
}
local S = Fork.Spec
local TF = Theme.Fork
local SEG_NODES = { "Seg1", "Seg2", "Seg3" }

local function along(z0: number, z1: number): CFrame
	-- a Cylinder part's axis is its X: turn it onto Z, centred between z0 and z1
	return CFrame.new(0, 0, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(90), 0)
end

local function metal(p: BasePart)
	p.Material = Enum.Material.Metal
	p.Reflectance = TF.Reflectance
end

local GOLD = Color3.fromRGB(255, 200, 92)

local function gold(p: BasePart)
	p.Material = Enum.Material.Metal
	p.Reflectance = 0.15
	p.Color = GOLD
end

local function buildFallback(m: Model, accent: Color3, steel: Color3)
	-- handle (behind the pivot): flared enamel, gold bands, a gold end cap
	local g = Util.part(m, "Grip", "Cylinder", Vector3.new(S.GripBack - 0.05, S.GripR * 2, S.GripR * 2), along(0.05, S.GripBack), accent, Enum.Material.SmoothPlastic)
	g:SetAttribute("Role", "Accent")
	for _, z in { 0.5, 1.3 } do
		gold(Util.part(m, "Trim", "Cylinder", Vector3.new(0.12, S.GripR * 2 + 0.1, S.GripR * 2 + 0.1), along(z - 0.06, z + 0.06), GOLD))
	end
	gold(Util.part(m, "Pommel", "Cylinder", Vector3.new(0.2, 1.2, 1.2), along(S.GripBack - 0.1, S.GripBack + 0.1), GOLD))
	gold(Util.part(m, "Pommel", "Ball", Vector3.one * 0.95, CFrame.new(0, 0, S.GripBack + 0.55), GOLD))
	gold(Util.part(m, "Collar", "Cylinder", Vector3.new(0.4, 0.9, 0.9), along(S.CollarZ, S.CollarZ + 0.4), GOLD))
	-- telescoping tubes (unit length, centred at z = -0.5; Fork.pose sizes them) and the gold joints between them
	for i, n in SEG_NODES do
		local r = S.SegR[i]
		local p = Util.part(m, n, "Cylinder", Vector3.new(1, r * 2, r * 2), along(-1, 0), steel)
		metal(p)
		p:SetAttribute("LenAxis", "X")
	end
	for i = 1, 2 do
		local r = S.SegR[i] + 0.07
		gold(Util.part(m, "Joint" .. i, "Cylinder", Vector3.new(0.28, r * 2, r * 2), along(-0.14, 0.14), GOLD))
	end
	-- head, in the head frame (origin = the tip, +Z = back toward the pivot)
	local nr = S.SegR[3]
	metal(Util.part(m, "Head", "Cylinder", Vector3.new(S.Front - S.PalmBack + 0.3, nr * 1.8, nr * 1.8), along(S.PalmBack - 0.3, S.Front), steel))
	local palmLen = S.PalmBack - S.TineLen + 0.1
	metal(Util.part(m, "Head", "Block", Vector3.new(S.HeadWidth, 0.2, palmLen * 0.6), CFrame.new(0, -0.3, S.TineLen + palmLen * 0.3 - 0.05), steel))
	metal(Util.part(m, "Head", "Block", Vector3.new(S.HeadWidth * 0.55, 0.2, palmLen * 0.6), CFrame.new(0, -0.25, S.TineLen + palmLen * 0.75), steel))
	for i, x in { -0.975, -0.325, 0.325, 0.975 } do
		local xt = ({ -0.69, -0.23, 0.23, 0.69 })[i]
		local mid = (x + xt) / 2
		local yaw = math.atan2(x - xt, S.TineLen)
		local len = math.sqrt((x - xt) ^ 2 + S.TineLen ^ 2)
		metal(Util.part(m, "Head", "Block", Vector3.new(0.34, 0.18, len - 0.1), CFrame.new(mid, -0.37, S.TineLen / 2 + 0.05) * CFrame.Angles(0, yaw, 0), steel))
		metal(Util.part(m, "Head", "Ball", Vector3.new(0.26, 0.18, 0.26), CFrame.new(xt, -0.37, 0.13), steel))
	end
	gold(Util.part(m, "Gem", "Cylinder", Vector3.new(0.36, nr * 2.4, nr * 2.4), along(S.Front - 0.2, S.Front + 0.16), GOLD))
end

local MESH_NODES = { "Pommel", "Grip", "Trim", "Collar", "Seg1", "Seg2", "Seg3", "Joint1", "Joint2", "Head", "Gem" }

local function buildMesh(m: Model, accent: Color3, steel: Color3): boolean
	for _, n in MESH_NODES do
		if not Mesh.template("Fork", n) then
			return false
		end
	end
	for _, n in MESH_NODES do
		local p = Util.mesh(m, "Fork", n) :: MeshPart
		if n == "Grip" then
			p.Color = accent
			p:SetAttribute("Role", "Accent")
		elseif steel ~= TF.Steel and (n == "Head" or string.sub(n, 1, 3) == "Seg") then
			p.Color = steel
		end
		if string.sub(n, 1, 3) == "Seg" then
			p:SetAttribute("LenAxis", "Z")
		end
	end
	return true
end

local function skinOf(skin: any): (Color3, Color3)
	if type(skin) == "number" then
		local s = Theme.Side[skin]
		return (if s then s.Accent else TF.Accent), TF.Steel
	elseif typeof(skin) == "Color3" then
		return skin, TF.Steel
	elseif type(skin) == "table" then
		return skin.Accent or TF.Accent, skin.Steel or TF.Steel
	end
	return TF.Accent, TF.Steel
end

function Fork.setAccent(model: Model, color: Color3)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Role") == "Accent" then
			p.Color = color
		end
	end
	model:SetAttribute("Accent", color)
end

-- places a unit-length tube part between z0 and z1 (z1 < z0, forward is -Z) in the Root frame
local function placeSeg(p: BasePart, z0: number, len: number, frame: CFrame)
	local rest = p:GetAttribute("Rest") :: CFrame
	local b = p:GetAttribute("BaseSize") :: Vector3
	local k = math.max(len, 0.02)
	if p:GetAttribute("LenAxis") == "X" then
		p.Size = Vector3.new(b.X * k, b.Y, b.Z)
	else
		p.Size = Vector3.new(b.X, b.Y, b.Z * k)
	end
	local a = p:GetAttribute("Alpha")
	p.Transparency = if len > 0.03 then (if type(a) == "number" then a else 0) else 1
	-- rest is authored for the unit tube from z = 0 to z = -1: scale its offset along Z
	Util.placePart(p, frame * CFrame.new(rest.X, rest.Y, z0 + rest.Z * k) * rest.Rotation)
end

function Fork.pose(model: Model, pivotCFrame: CFrame, tipWorld: Vector3, down: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local pivot = pivotCFrame.Position
	local off = tipWorld - pivot
	local L = off.Magnitude
	local dir = if L > 1e-4 then off / L else pivotCFrame.LookVector
	L = math.clamp(L, Fork.Reach[1], Fork.Reach[2])
	local tip = pivot + dir * L
	local d = math.clamp(down, 0, 1)
	-- head direction: dir pitched down about the fork's right axis
	local right = dir:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-4 then
		right = Vector3.xAxis
	end
	right = right.Unit
	local pitch = math.rad(S.MaxPitch) * d
	local headDir = CFrame.fromAxisAngle(right, -pitch):VectorToWorldSpace(dir)
	-- the head frame's origin sits TipDrop above the tine tips (the S-curve), so the tips land exactly on tipWorld
	local headWorld = CFrame.lookAt(tip, tip + headDir) * CFrame.new(0, S.TipDrop, 0)
	local neckBack = headWorld.Position - headDir * S.Front
	local shaft = neckBack - pivot
	if shaft:Dot(dir) < 0.3 then
		-- shorter than the head: keep the fork straight; the neck slides back into the collar
		shaft = dir * 0.3
	end
	local rootCF = CFrame.lookAt(pivot, pivot + shaft.Unit)
	root.CFrame = rootCF
	Util.place(model, "Head", rootCF:ToObjectSpace(headWorld))
	Util.place(model, "Gem", rootCF:ToObjectSpace(headWorld))
	-- telescope: the three tubes share the run from the collar to the neck, each overlapping into the next
	local run = math.max(shaft.Magnitude + S.CollarZ, 0) -- from z = CollarZ to z = -shaft length
	local each = run / 3
	local nodes = Util.nodes(model)
	for i, n in SEG_NODES do
		local z0 = S.CollarZ - each * (i - 1)
		for _, p in nodes[n] or {} do
			placeSeg(p, z0 + (if i > 1 then 0.12 else 0), each + (if i > 1 then 0.12 else 0) + 0.1, CFrame.identity)
		end
		if i < 3 then
			local jz = z0 - each
			Util.place(model, "Joint" .. i, CFrame.new(0, 0, jz))
			Util.visible(model, "Joint" .. i, each > 0.25)
		end
	end
	model:SetAttribute("Length", L)
	model:SetAttribute("Down", d)
end

function Fork.build(skin: any?): Model
	local accent, steel = skinOf(skin)
	local m, root = Util.newModel("Fork", { anchored = true })
	local ok = Mesh.ready("Fork") and buildMesh(m, accent, steel)
	if not ok then
		m:Destroy()
		m, root = Util.newModel("Fork", { anchored = true })
		buildFallback(m, accent, steel)
	end
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	m:SetAttribute("Accent", accent)
	Util.finish(m, root, true)
	Fork.pose(m, CFrame.identity, Vector3.new(0, -1, -8), 0)
	return m
end

return Fork
