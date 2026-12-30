--!strict
--[[
	Models/Chair: the plump wheelie chair whose casters are wrapped by roots (the wheels never roll)
	(owner: world-builder). Mesh: assets/chair/build.py (MeshIds.Chair); part fallback (about 40 parts), same nodes.

	FRAME: the RIG frame (Root = the chair's centre of mass = the fork pivot, front = -Z). The floor under the casters
	is y = -2.05 (the sim's wheel circles touch it), so WorldPivot = (0, -2.05, 0): PivotTo(cf) stands it on cf.

	Chair.build(opts?): Model
		opts { skin: Color3? (seat + back colour, default Theme.Chair.Seat), anchored: boolean? (default false),
		       mesh: boolean? (false = force the fallback), roots: boolean? (default true), flower: boolean?,
		       goldRim: boolean? }
		Nodes: Seat, Back (tinted), Arms, Lift, Base, Casters, Roots, GoldRim, Flower. Attribute Source.
	Chair.setSkin(model, color)               tints Seat and Back
	Chair.setPerks(model, { flower: boolean?, goldRim: boolean?, roots: boolean? })   shows/hides those nodes
	Chair.Floor = -2.05
]]

local Theme = require(script.Parent.Parent.Theme)
local MeshData = require(script.Parent.MeshData)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Chair = {}

local D: any = MeshData.Nodes.Chair
local P: any = MeshData.Pivots.Chair
local TC = Theme.Chair
local C = Theme.Colors
local rad = math.rad

Chair.Floor = P.Floor :: number

-- mirrors assets/chair/build.py
local SEAT_C, SEAT_S = Vector3.new(0, -0.75, 0.08), Vector3.new(3.32, 0.56, 3.04)
local BACK_C = Vector3.new(0, 1.02, 1.42)
local HUB = Vector3.new(0, -1.38, 0.1)
local LEG_Y = -1.42
local PAD = Color3.fromRGB(84, 54, 84)
local STEEL = C.ForkSteel

local function seg(m: Model, node: string, a: Vector3, b: Vector3, r: number, color: Color3, mat: Enum.Material?)
	local d = b - a
	Util.part(m, node, "Cylinder", Vector3.new(d.Magnitude, r * 2, r * 2), Util.frameAlong((a + b) / 2, d), color, mat)
end

local function buildFallback(m: Model, skin: Color3)
	Util.part(m, "Seat", "Block", SEAT_S, CFrame.new(SEAT_C), skin, Enum.Material.Fabric)
	local back = CFrame.new(BACK_C) * CFrame.Angles(rad(-8), 0, 0)
	Util.part(m, "Back", "Block", Vector3.new(3.24, 2.3, 0.48), back * CFrame.new(0, -0.15, 0), skin, Enum.Material.Fabric)
	Util.part(m, "Back", "Ellipsoid", Vector3.new(3.24, 1.3, 0.48), back * CFrame.new(0, 0.95, 0), skin, Enum.Material.Fabric)
	seg(m, "Back", Vector3.new(0, -0.95, 0.95), Vector3.new(0, -0.2, 1.38), 0.12, STEEL, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		seg(m, "Arms", Vector3.new(s * 1.5, -0.8, 0.35), Vector3.new(s * 1.58, 0.12, 0.3), 0.1, STEEL, Enum.Material.Metal)
		Util.part(m, "Arms", "Block", Vector3.new(0.4, 0.22, 1.44), CFrame.new(s * 1.6, 0.24, 0.15), PAD)
	end
	seg(m, "Lift", HUB + Vector3.new(0, 0.1, 0), Vector3.new(0, -1.0, 0.1), 0.15, STEEL, Enum.Material.Metal)
	seg(m, "Lift", HUB + Vector3.new(0, 0.12, 0), HUB + Vector3.new(0, 0.3, 0), 0.21, STEEL:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Metal)
	Util.part(m, "Lift", "Block", Vector3.new(1.1, 0.1, 1.0), CFrame.new(0, -1.05, 0.1), STEEL, Enum.Material.Metal)
	seg(m, "Base", HUB - Vector3.new(0, 0.1, 0), HUB + Vector3.new(0, 0.12, 0), 0.3, STEEL, Enum.Material.Metal)
	for i, c: Vector3 in P.Casters do
		local e = Vector3.new(c.X, LEG_Y, c.Z)
		local d = e - HUB
		Util.part(m, "Base", "Block", Vector3.new(d.Magnitude, 0.2, 0.24), Util.frameAlong((HUB + e) / 2, d), STEEL, Enum.Material.Metal)
		local radial = Vector3.new(c.X, 0, c.Z - HUB.Z)
		radial = if radial.Magnitude > 1e-3 then radial.Unit else Vector3.zAxis
		local axle = radial:Cross(Vector3.yAxis)
		Util.part(m, "Casters", "Cylinder", Vector3.new(0.2, 0.54, 0.54), Util.frameAlong(c, axle), TC.Casters)
		-- roots: down the leg, over the wheel, out across the floor
		local over = c + Vector3.new(0, 0.33, 0)
		local tip = c + radial * 0.85 + Vector3.new(0, Chair.Floor - c.Y + 0.05, 0) + axle * 0.2
		seg(m, "Roots", Vector3.new(0, -1.15, 0.1), over, 0.07, Theme.Spud.Roots, Enum.Material.Wood)
		seg(m, "Roots", over + radial * 0.25 - Vector3.new(0, 0.4, 0), tip, 0.05, Theme.Spud.Roots, Enum.Material.Wood)
		if i == 1 then
			seg(m, "Roots", over, over + radial * 0.25 - Vector3.new(0, 0.4, 0), 0.06, Theme.Spud.Roots, Enum.Material.Wood)
		end
	end
	for _, s in { -1, 1 } do
		seg(m, "Roots", Vector3.new(s * 0.32, -0.47, -1.15), Vector3.new(s * 0.4, -0.55, -1.6), 0.07, Theme.Spud.Roots, Enum.Material.Wood)
		seg(m, "Roots", Vector3.new(s * 0.4, -0.55, -1.6), Vector3.new(s * 0.34, -1.05, -1.55), 0.055, Theme.Spud.Roots, Enum.Material.Wood)
	end
	-- perks
	local top = SEAT_C.Y + SEAT_S.Y / 2 - 0.04
	for _, z in { -1, 1 } do
		Util.part(m, "GoldRim", "Block", Vector3.new(SEAT_S.X + 0.06, 0.1, 0.1), CFrame.new(0, top, SEAT_C.Z + z * (SEAT_S.Z / 2 + 0.02)), TC.GoldRim, Enum.Material.Metal)
		Util.part(m, "GoldRim", "Block", Vector3.new(0.1, 0.1, SEAT_S.Z + 0.06), CFrame.new(z * (SEAT_S.X / 2 + 0.02), top, SEAT_C.Z), TC.GoldRim, Enum.Material.Metal)
	end
	local fb, ft = Vector3.new(-1.3, 2.25, 1.55), Vector3.new(-1.55, 3.0, 1.45)
	seg(m, "Flower", fb, ft, 0.05, C.LeafGreen)
	for i = 0, 4 do
		local a = rad(90 + i * 72)
		Util.part(m, "Flower", "Ball", Vector3.one * 0.26, CFrame.new(ft + Vector3.new(math.cos(a) * 0.2, math.sin(a) * 0.2, -0.05)), TC.Flower)
	end
	Util.part(m, "Flower", "Ball", Vector3.one * 0.2, CFrame.new(ft + Vector3.new(0, 0, -0.1)), C.FlowerYolk)
end

local function buildMesh(m: Model, skin: Color3): boolean
	for node in D do
		local p = Util.mesh(m, "Chair", node)
		if not p then
			return false
		end
		if node == "Seat" or node == "Back" then
			p.Color = skin
		end
	end
	return true
end

function Chair.setSkin(model: Model, color: Color3)
	for _, n in { "Seat", "Back" } do
		for _, p in Util.nodes(model)[n] or {} do
			if p:GetAttribute("Node") == n and (p:IsA("MeshPart") or p.Material == Enum.Material.Fabric) then
				p.Color = color
			end
		end
	end
end

function Chair.setPerks(model: Model, perks: { flower: boolean?, goldRim: boolean?, roots: boolean? })
	if perks.flower ~= nil then
		Util.visible(model, "Flower", perks.flower)
	end
	if perks.goldRim ~= nil then
		Util.visible(model, "GoldRim", perks.goldRim)
	end
	if perks.roots ~= nil then
		Util.visible(model, "Roots", perks.roots)
	end
end

function Chair.build(opts: { skin: Color3?, anchored: boolean?, mesh: boolean?, roots: boolean?, flower: boolean?, goldRim: boolean? }?): Model
	local o = opts or {}
	local skin = o.skin or TC.Seat
	local m, root = Util.newModel("Chair", { anchored = true })
	local ok = o.mesh ~= false and Mesh.ready("Chair") and buildMesh(m, skin)
	if not ok then
		m:Destroy()
		m, root = Util.newModel("Chair", { anchored = true })
		buildFallback(m, skin)
	end
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	Chair.setPerks(m, { flower = o.flower == true, goldRim = o.goldRim == true, roots = o.roots ~= false })
	Util.finish(m, root, o.anchored, CFrame.new(0, Chair.Floor, 0))
	return m
end

return Chair
