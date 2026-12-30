--!strict
--[[
	World/Table: one duel table (owner: world-builder). Contract (design/contract.md "Table space"):
		table frame: x = across, z = along, the top surface at y = 0. Side 1 sits at z = -SeatZ facing +z, side 2 at
		z = +SeatZ facing -z. The play area is |x| <= HalfWidth, |z| <= HalfLength: the table top IS the play area,
		so its edges are the splat line. Side n scores at |z| >= PlateZ on its own end.

	Table.build(id, origin: CFrame, parent): Model "Table<id>"
		PrimaryPart "Origin": invisible, anchored, its CFrame = the centre of the top surface (world =
		Origin.CFrame * Vector3.new(x, y, z)).
		Children the contract names: Seat1, Seat2 (Seats, facing the table), Plate1 (z = -PlateCentre), Plate2 (z =
		+PlateCentre) (Parts; the plate's top face is Table.PlateTop above the table top).
		Visual children: Top (the play surface), Rim (the red-trimmed edge), Zone1/Zone2 (the side-coloured scoring
		bands), MidLine, Legs, Chair1/Chair2, Lamp. Attributes: TableId.
		Read table numbers: Table.Dims.
	Table.dress(model): boolean   swaps the part look for the Cafe mesh pack when it is loaded (painted cloth, the
	                       chocolate rim, turned legs, china plates and cushioned chairs in the side colours, all in a
	                       child Model "Look"). The contract children (Origin, Seats, Plates, Top for collision) stay:
	                       Top and the Plates just turn invisible. No-op (false) until the pack is ready.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Mesh = require(ReplicatedStorage.Shared.Models.Mesh)

local Table = {}

local C = Theme.Colors

Table.Dims = {
	HalfWidth = 5,
	HalfLength = 10,
	SeatZ = 12,
	PlateZ = 7.5,
	PlateCentre = 8.75,
	PlateRadius = 1.3,
	PlateTop = 0.1,
	TopHeight = 3.0, -- table top above the floor
	SeatTop = -0.6, -- seat surface relative to the table top
	Thick = 0.6,
}
local D = Table.Dims

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = parent
	return p
end

local function deco(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function cylY(r: number, h: number): (Vector3, CFrame)
	return Vector3.new(h, r * 2, r * 2), CFrame.Angles(0, 0, math.rad(90))
end

local function chair(parent: Model, o: CFrame, side: number): Model
	-- o = the seat's own frame (LookVector toward the table)
	local m = Instance.new("Model")
	m.Name = "Chair" .. side
	local acc = Theme.Side[side].Accent
	local wood = C.WoodDark
	part(m, "Cushion", Vector3.new(3.0, 0.35, 3.0), o * CFrame.new(0, 0.12, 0), acc, Enum.Material.Fabric)
	part(m, "Frame", Vector3.new(3.2, 0.3, 3.2), o * CFrame.new(0, -0.2, 0), wood, Enum.Material.Wood)
	part(m, "Back", Vector3.new(3.2, 3.2, 0.35), o * CFrame.new(0, 1.6, 1.55), wood, Enum.Material.Wood)
	part(m, "BackPad", Vector3.new(2.6, 2.2, 0.2), o * CFrame.new(0, 1.7, 1.3), acc, Enum.Material.Fabric)
	local legH = D.TopHeight + D.SeatTop - 0.3 - 0.35
	for _, s in { { -1.35, -1.35 }, { 1.35, -1.35 }, { -1.35, 1.35 }, { 1.35, 1.35 } } do
		part(m, "Leg", Vector3.new(0.35, legH, 0.35), o * CFrame.new(s[1], -0.35 - legH / 2, s[2]), wood, Enum.Material.Wood)
	end
	m.Parent = parent
	return m
end

function Table.build(id: number, origin: CFrame, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "Table" .. id
	local o = part(m, "Origin", Vector3.new(0.4, 0.4, 0.4), origin, C.White)
	o.Transparency = 1
	deco(o)
	m.PrimaryPart = o
	local W, L = D.HalfWidth, D.HalfLength
	-- the play surface (exactly the play area) and the frame under it
	local top = part(m, "Top", Vector3.new(W * 2, D.Thick, L * 2), origin * CFrame.new(0, -D.Thick / 2, 0), C.Cream, Enum.Material.Fabric)
	top.CastShadow = true
	part(m, "Apron", Vector3.new(W * 2 - 0.6, 0.8, L * 2 - 0.6), origin * CFrame.new(0, -D.Thick - 0.4, 0), C.Wood, Enum.Material.Wood)
	-- the deadly edge: a red trim band hugging the rim (below the top so nothing sits on it)
	local rim = Instance.new("Model")
	rim.Name = "Rim"
	rim.Parent = m
	local rt = 0.3
	for _, s in { -1, 1 } do
		deco(part(rim, "EdgeX", Vector3.new(rt, D.Thick + 0.06, L * 2 + rt * 2), origin * CFrame.new(s * (W + rt / 2), -D.Thick / 2 + 0.02, 0), C.Danger))
		deco(part(rim, "EdgeZ", Vector3.new(W * 2, D.Thick + 0.06, rt), origin * CFrame.new(0, -D.Thick / 2 + 0.02, s * (L + rt / 2)), C.Danger))
	end
	-- markings (paper-thin, on the top): side-coloured scoring bands, the dashed middle line
	for side = 1, 2 do
		local s = if side == 1 then -1 else 1
		local band = L - D.PlateZ
		deco(part(m, "Zone" .. side, Vector3.new(W * 2, 0.02, band), origin * CFrame.new(0, 0.01, s * (D.PlateZ + band / 2)), Theme.Side[side].Light, Enum.Material.Fabric))
		deco(part(m, "ZoneLine" .. side, Vector3.new(W * 2, 0.03, 0.18), origin * CFrame.new(0, 0.015, s * (D.PlateZ + 0.09)), Theme.Side[side].Accent))
		-- the plate (a contract anchor)
		local sz, rot = cylY(D.PlateRadius, D.PlateTop)
		local plate = part(m, "Plate" .. side, sz, origin * CFrame.new(0, D.PlateTop / 2, s * D.PlateCentre) * rot, C.Plate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		plate.CanCollide = false
		local rsz, rrot = cylY(D.PlateRadius + 0.12, D.PlateTop * 0.6)
		deco(part(plate, "PlateRim", rsz, origin * CFrame.new(0, D.PlateTop * 0.3, s * D.PlateCentre) * rrot, Theme.Side[side].Accent))
	end
	local mid = Instance.new("Model")
	mid.Name = "MidLine"
	mid.Parent = m
	for i = 0, 6 do
		local x = -W + 0.45 + i * ((W * 2 - 0.9) / 6)
		deco(part(mid, "Dash", Vector3.new(0.9, 0.03, 0.22), origin * CFrame.new(x, 0.015, 0), C.Ink))
	end
	deco(part(mid, "Dot", Vector3.new(0.04, 0.7, 0.7), origin * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), C.CakePink, Enum.Material.Neon, Enum.PartType.Cylinder))
	-- legs
	local legH = D.TopHeight - D.Thick - 0.8
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "Leg", Vector3.new(0.9, legH, 0.9), origin * CFrame.new(sx * (W - 1), -D.Thick - 0.8 - legH / 2, sz * (L - 1.5)), C.WoodDark, Enum.Material.Wood)
		end
	end
	-- seats (contract anchors) and chairs
	for side = 1, 2 do
		local s = if side == 1 then -1 else 1
		local pos = origin * Vector3.new(0, D.SeatTop - 0.3, s * D.SeatZ)
		local look = origin * Vector3.new(0, D.SeatTop - 0.3, 0)
		local scf = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
		local seat = Instance.new("Seat")
		seat.Name = "Seat" .. side
		seat.Anchored = true
		seat.Size = Vector3.new(2.6, 0.6, 2.6)
		seat.CFrame = scf
		seat.Transparency = 1
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.BottomSurface = Enum.SurfaceType.Smooth
		seat:SetAttribute("Side", side)
		seat.Parent = m
		chair(m, scf, side)
	end
	m:SetAttribute("TableId", id)
	m.Parent = parent
	return m
end

local function meshAt(parent: Instance, node: string, frame: CFrame, color: Color3?): MeshPart?
	local t = Mesh.template("Cafe", node)
	if not t then
		return nil
	end
	local p = t:Clone()
	p.Name = node
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = frame * t.CFrame
	if color then
		p.Color = color
	end
	p.Parent = parent
	return p
end
Table.meshAt = meshAt

function Table.dress(model: Model): boolean
	if model:GetAttribute("Dressed") then
		return true
	end
	if not Mesh.ready("Cafe") then
		return false
	end
	local origin = (model.PrimaryPart :: BasePart).CFrame
	local look = Instance.new("Model")
	look.Name = "Look"
	if not (meshAt(look, "Cloth", origin) and meshAt(look, "TableRim", origin) and meshAt(look, "TableBase", origin)) then
		look:Destroy()
		return false
	end
	-- the play surface keeps its invisible collision part (Top); the part markings give way to the painted cloth
	local top = model:FindFirstChild("Top") :: BasePart
	top.Transparency = 1
	for _, n in { "Apron", "Rim", "MidLine", "Zone1", "Zone2", "ZoneLine1", "ZoneLine2", "Chair1", "Chair2" } do
		local c = model:FindFirstChild(n)
		while c do
			c:Destroy()
			c = model:FindFirstChild(n)
		end
	end
	for _, c in model:GetChildren() do
		if c.Name == "Leg" then
			c:Destroy()
		end
	end
	for side = 1, 2 do
		local plate = model:FindFirstChild("Plate" .. side) :: BasePart
		local s = if side == 1 then -1 else 1
		plate.Transparency = 1
		local rim = plate:FindFirstChild("PlateRim")
		if rim then
			rim:Destroy()
		end
		meshAt(look, "Plate", origin * CFrame.new(0, 0, s * D.PlateCentre), Theme.Side[side].Accent)
		local seat = model:FindFirstChild("Seat" .. side) :: BasePart
		local floorY = origin.Position.Y - D.TopHeight
		local chairCF = CFrame.new(seat.Position.X, floorY, seat.Position.Z) * seat.CFrame.Rotation
		local chairM = Instance.new("Model")
		chairM.Name = "Chair" .. side
		meshAt(chairM, "ChairFrame", chairCF)
		meshAt(chairM, "ChairCushion", chairCF, Theme.Side[side].Accent)
		chairM.Parent = look
	end
	look.Parent = model
	model:SetAttribute("Dressed", true)
	return true
end

return Table
