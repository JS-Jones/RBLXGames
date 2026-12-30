--!strict
--[[
	Models/Fork: the giant telescoping duel fork (owner: world-builder). Mesh: assets/fork/build.py (MeshIds.Fork),
	with a part fallback built from the same nodes and numbers (Fork.Spec).

	FRAME: Root = the PIVOT (where the seated avatar holds it). The fork points along the Root's -Z (LookVector),
	+Y up, tines spread along X (flat, so they read from the duel camera above). The grip and pommel sit BEHIND
	the pivot (+Z); the telescoping shaft runs forward from the grip collar to the neck; the head (neck, palm and
	four curved tines) ends at the TIP.

	Fork.build(skin?): Model                    ANCHORED (Root anchored, every part welded to it)
		skin: nil | 1 | 2 (side: Theme.Side[n].Accent) | Color3 (accent) | { Accent: Color3?, Steel: Color3? }
		Nodes: Pommel, Grip (accent wrap), Collar, Seg1..3 (telescoping tubes), Joint1..2 (collars between them),
		Head (neck + palm + tines), Gem (accent band on the neck). Attributes: Source ("mesh" | "fallback"),
		Length, Down, Accent.
	Fork.pose(model, pivotCFrame, tipWorld, down)
		Moves the Root to pivotCFrame.Position and aims the fork so the tine TIP lands exactly on tipWorld (the
		reach |tipWorld - pivot| is clamped to Fork.Reach; beyond that the tip stops on the same line).
		down 0..1 is the stab: the head tips its tines down by up to Fork.Spec.MaxPitch degrees about the tip (a
		wrist bend at the neck; the tip itself stays on tipWorld). The rest of pivotCFrame's rotation is ignored.
	Fork.setAccent(model, color)                recolours the grip wrap and the neck band
	Fork.Reach = { 3, 16 }                      pivot-to-tip length range (Config.Table.ReachMin / Reach)
	Fork.Spec                                   the shape numbers (shared with assets/fork/build.py)
]]

local Theme = require(script.Parent.Parent.Theme)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Fork = {}

Fork.Reach = { 3, 16 }
Fork.Spec = {
	Front = 2.75, -- tip to the back of the neck (the head node's length)
	TineLen = 1.35, -- tip to the tine roots
	PalmBack = 2.0, -- tip to the back of the palm
	HeadWidth = 2.2,
	GripBack = 2.1, -- the grip runs from the pivot (0) back to +GripBack
	GripR = 0.4,
	CollarZ = -0.25, -- the shaft starts here (front face of the grip collar)
	SegR = { 0.34, 0.29, 0.245 },
	MaxPitch = 22,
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

local function buildFallback(m: Model, accent: Color3, steel: Color3)
	-- grip (behind the pivot), pommel, collar
	local g = Util.part(m, "Grip", "Cylinder", Vector3.new(S.GripBack - 0.1, S.GripR * 2, S.GripR * 2), along(0.05, S.GripBack - 0.05), accent, Enum.Material.SmoothPlastic)
	g:SetAttribute("Role", "Accent")
	for i = 0, 2 do
		local z = 0.35 + i * 0.6
		metal(Util.part(m, "Grip", "Cylinder", Vector3.new(0.12, S.GripR * 2 + 0.08, S.GripR * 2 + 0.08), along(z - 0.06, z + 0.06), steel))
	end
	metal(Util.part(m, "Pommel", "Ball", Vector3.one * 1.05, CFrame.new(0, 0, S.GripBack + 0.35), steel))
	metal(Util.part(m, "Pommel", "Cylinder", Vector3.new(0.2, 0.9, 0.9), along(S.GripBack - 0.1, S.GripBack + 0.1), steel))
	metal(Util.part(m, "Collar", "Cylinder", Vector3.new(0.3, 1.0, 1.0), along(S.CollarZ, S.CollarZ + 0.3), steel))
	-- telescoping tubes (unit length, centred at z = -0.5; Fork.pose sizes them) and the joints between them
	for i, n in SEG_NODES do
		local r = S.SegR[i]
		local p = Util.part(m, n, "Cylinder", Vector3.new(1, r * 2, r * 2), along(-1, 0), steel)
		metal(p)
		p:SetAttribute("LenAxis", "X")
	end
	for i = 1, 2 do
		local r = S.SegR[i] + 0.06
		metal(Util.part(m, "Joint" .. i, "Cylinder", Vector3.new(0.16, r * 2, r * 2), along(-0.08, 0.08), steel))
	end
	-- head, in the head frame (origin = the tip, +Z = back toward the pivot)
	local nr = S.SegR[3]
	metal(Util.part(m, "Head", "Cylinder", Vector3.new(S.Front - S.PalmBack + 0.1, nr * 2.2, nr * 2.2), along(S.PalmBack - 0.1, S.Front), steel))
	metal(Util.part(m, "Head", "Ball", Vector3.new(1, 1, 1) * 0.72, CFrame.new(0, 0, S.PalmBack - 0.05), steel))
	local palm = Util.part(m, "Head", "Block", Vector3.new(S.HeadWidth, 0.2, S.PalmBack - S.TineLen + 0.1), CFrame.new(0, 0, (S.TineLen + S.PalmBack) / 2), steel)
	metal(palm)
	for _, x in { -0.78, -0.26, 0.26, 0.78 } do
		local w = 0.3
		metal(Util.part(m, "Head", "Block", Vector3.new(w, 0.18, S.TineLen - 0.12), CFrame.new(x, -0.02, (S.TineLen + 0.12) / 2), steel))
		metal(Util.part(m, "Head", "Ball", Vector3.new(w, 0.18, 0.3), CFrame.new(x, -0.03, 0.15), steel))
	end
	local gem = Util.part(m, "Gem", "Cylinder", Vector3.new(0.22, nr * 2.5, nr * 2.5), along(S.Front - 0.45, S.Front - 0.23), accent, Enum.Material.SmoothPlastic)
	gem:SetAttribute("Role", "Accent")
end

local MESH_NODES = { "Pommel", "Grip", "Collar", "Seg1", "Seg2", "Seg3", "Joint1", "Joint2", "Head", "Gem" }

local function buildMesh(m: Model, accent: Color3, steel: Color3): boolean
	for _, n in MESH_NODES do
		if not Mesh.template("Fork", n) then
			return false
		end
	end
	for _, n in MESH_NODES do
		local p = Util.mesh(m, "Fork", n) :: MeshPart
		if n == "Grip" or n == "Gem" then
			p.Color = accent
			p:SetAttribute("Role", "Accent")
		elseif steel ~= TF.Steel then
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
	local neckBack = tip - headDir * S.Front
	local shaft = neckBack - pivot
	local rootCF = CFrame.lookAt(pivot, pivot + shaft.Unit)
	local headWorld = CFrame.lookAt(tip, tip + headDir)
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
