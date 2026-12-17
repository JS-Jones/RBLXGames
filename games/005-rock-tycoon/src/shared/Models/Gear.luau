--!strict
--[[
	Models/Gear: the tool rack, pickaxes and backpacks (owner: world-builder; style.md "Model list").

	Gear.rack(opts?): Model "Rack"   a Wood stand 6 W x 6 H x 2 D: base, 2 uprights, a crossbar with an Attachment
	        "Display" (where World hangs the owned pickaxe), a "TOOL RACK" sign. Front = +Z (World places it unrotated,
	        so it faces south toward the gear pads). Parts: 5.
	Gear.pickaxe(level, opts?): Model "Pickaxe"   level 1..6 (Wood .. Diamond, Theme.Pickaxes): Wood Cylinder
	        handle 4.5 long (vertical), 2 Wedge head halves + a Block cap in the level colour. PrimaryPart "Handle".
	        Pivot = the handle's bottom end (the grip is 1 stud above it). Attribute Level. Parts: 4.
	Gear.backpack(level, opts?): Model "Backpack"   level 0.. (pack upgrades owned): Block body 2.4 x 3 x 1.4,
	        Wedge flap, 2 straps; colour by level (Theme.Backpacks). PrimaryPart "Body". Pivot = the bottom of its
	        front (+Z) face, i.e. the point that sits on the character's back. Ghost parts (no collide, massless).
	        Attribute Level. Parts: 4.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme

local Gear = {}

local function ghost(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

function Gear.rack(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Rack"
	local base = Mk.block(m, "Base", Vector3.new(6, 0.6, 2), CFrame.new(0, 0.3, 0), C.Wood, M.Default)
	for _, s in { -1, 1 } do
		Mk.block(m, "Upright", Vector3.new(0.6, 6, 0.6), CFrame.new(s * 2.6, 3.3, -0.4), C.Wood, M.Default)
	end
	local bar = Mk.block(m, "Bar", Vector3.new(6, 0.6, 0.6), CFrame.new(0, 6, -0.4), C.Wood, M.Default)
	local a = Instance.new("Attachment")
	a.Name = "Display"
	a.Position = Vector3.new(0, -5.2, 0.6)
	a.Parent = bar
	local sign = Mk.block(m, "Sign", Vector3.new(4.4, 1.2, 0.3), CFrame.new(0, 7.1, -0.4), C.Board, M.Default)
	Mk.surface(sign, Enum.NormalId.Back, { Content.Signs.ToolRack }, { C.Gold })
	Mk.pivotAt(m, base, CFrame.new())
	return Mk.finish(m, base, opts)
end

function Gear.pickaxe(level: number?, opts: Opts?): Model
	local lv = math.clamp(math.floor(level or 1), 1, #Theme.Pickaxes)
	local look = Theme.Pickaxes[lv]
	local m = Instance.new("Model")
	m.Name = "Pickaxe"
	local handle = Mk.cyl(m, "Handle", 4.5, 0.4, CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.pi / 2), Theme.PickaxeHandle, M.Default, false)
	ghost(handle)
	-- the head: two wedges pointing out either side of the handle top, and a cap block between them
	for _, s in { -1, 1 } do
		local w = Mk.wedge(m, "Head", Vector3.new(0.5, 0.7, 1.6), CFrame.new(s * 1.1, 4.3, 0) * CFrame.Angles(0, s * math.pi / 2, 0), look.Head, look.Material, false)
		ghost(w)
	end
	local cap = Mk.block(m, "Cap", Vector3.new(0.7, 0.8, 0.7), CFrame.new(0, 4.3, 0), look.Head, look.Material, false)
	ghost(cap)
	m:SetAttribute("Level", lv)
	handle.PivotOffset = handle.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, handle, opts)
end

function Gear.backpack(level: number?, opts: Opts?): Model
	local lv = math.max(0, math.floor(level or 0))
	local color = Theme.Backpacks[math.min(#Theme.Backpacks, 1 + math.floor(lv / 2))]
	local m = Instance.new("Model")
	m.Name = "Backpack"
	local body = Mk.block(m, "Body", Vector3.new(2.4, 3, 1.4), CFrame.new(0, 1.5, -0.7), color, M.Default, false)
	ghost(body)
	local flap = Mk.wedge(m, "Flap", Vector3.new(2.5, 0.8, 1.5), CFrame.new(0, 3.4, -0.7) * CFrame.Angles(0, math.pi, 0), color, M.Default, false)
	ghost(flap)
	for _, s in { -1, 1 } do
		local st = Mk.block(m, "Strap", Vector3.new(0.35, 3.2, 0.2), CFrame.new(s * 0.75, 1.6, 0.1), Theme.BackpackStrap, M.Default, false)
		ghost(st)
	end
	m:SetAttribute("Level", lv)
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, body, opts)
end

return Gear
