--!strict
--[[
	Models/Rig: Spud + chair + fork as one model, posed straight from the fork simulation (owner: world-builder).
	This is what the client draws every frame.

	The rig's PrimaryPart "Root" is the chair's centre of mass = the fork pivot (the sim's chair origin, Fork/Tuning).
	Children: models "Chair", "Spud", "Fork" (each welded to Root; the fork's plane is z = -1.45, in front of Spud).

	Rig.build(opts?): Model
		opts { skin: string? | Color3 (Spud), chairSkin: Color3?, forkSkin: Color3?, face: string?, anchored: boolean?
		       (default false; pass true to draw the simulation), mesh: boolean? (false = force part fallbacks),
		       length: number?, aim: number? }
		Attribute Source = "mesh" when all three parts are meshes, else "fallback".
	Rig.setPose(rig, x, y, angle)        the chair's centre of mass at world (x, y, 0), turned `angle` radians about +Z
	Rig.setFork(rig, length, aim)        fork length (2.5..9, clamped) and aim angle in radians in the WORLD frame (the
	                                     sim's convention); the arms follow. Call after setPose when both change.
	Rig.setFace(rig, expr, opts?) / Rig.look(rig, dir) / Rig.setSkin(rig, skin)   pass through to Models.Spud
	Rig.flash(rig)                       the fork's tip flash
	Rig.get(rig): (Model, Model, Model)  the Spud, Chair and Fork models
	Rig.MouthOffset: Vector3             Spud's mouth in the rig frame (for eat effects)

	Camera note: a camera at -Z looking +Z (style.md) shows world +X on the SCREEN'S LEFT. If the sim's +x should be
	screen right, map world X = -sim x and angle = pi - sim angle (or place the camera at +Z looking -Z and turn the
	rig 180 degrees about Y). The models themselves are left/right neutral except the Strain tongue and the sweat drop.
]]

local MeshData = require(script.Parent.MeshData)
local Util = require(script.Parent.Util)
local Spud = require(script.Parent.Spud)
local Chair = require(script.Parent.Chair)
local Fork = require(script.Parent.Fork)

local Rig = {}

local P: any = MeshData.Pivots.Spud
local FORK_Z = P.ForkZ :: number
Rig.MouthOffset = Vector3.new((P.Mouth :: { number })[1], (P.Mouth :: { number })[2], -1.1)

local function mount(rig: Model, root: BasePart, child: Model, c0: CFrame)
	local croot = child.PrimaryPart :: BasePart
	croot.Anchored = false
	croot.Massless = true
	croot.CFrame = root.CFrame * c0
	local w = Instance.new("Weld")
	w.Name = "RigWeld"
	w.Part0 = root
	w.Part1 = croot
	w.C0 = c0
	w.Parent = croot
	child.Parent = rig
end

function Rig.get(rig: Model): (Model, Model, Model)
	return rig:FindFirstChild("Spud") :: Model, rig:FindFirstChild("Chair") :: Model, rig:FindFirstChild("Fork") :: Model
end

function Rig.setPose(rig: Model, x: number, y: number, angle: number)
	rig:PivotTo(CFrame.new(x, y, 0) * CFrame.Angles(0, 0, angle))
	rig:SetAttribute("ChairAngle", angle)
end

function Rig.setFork(rig: Model, length: number, aim: number)
	local spud, _, fork = Rig.get(rig)
	local ca = rig:GetAttribute("ChairAngle")
	local a = aim - (if type(ca) == "number" then ca else 0)
	Fork.setPose(fork, length, a)
	Spud.setArms(spud, a)
end

function Rig.setFace(rig: Model, expr: string, opts: { tween: number? }?)
	Spud.setFace((Rig.get(rig)), expr, opts)
end

function Rig.look(rig: Model, dir: Vector3)
	Spud.look((Rig.get(rig)), dir)
end

function Rig.setSkin(rig: Model, skin: any)
	Spud.setSkin((Rig.get(rig)), skin)
end

function Rig.flash(rig: Model)
	local _, _, fork = Rig.get(rig)
	Fork.flash(fork)
end

function Rig.build(opts: { skin: any?, chairSkin: Color3?, forkSkin: Color3?, face: string?, anchored: boolean?, mesh: boolean?, length: number?, aim: number? }?): Model
	local o = opts or {}
	local rig, root = Util.newModel("SpudRig", { anchored = true })
	local chair = Chair.build({ skin = o.chairSkin, mesh = o.mesh })
	local spud = Spud.build({ skin = o.skin, face = o.face, mesh = o.mesh })
	local fork = Fork.build({ skin = o.forkSkin, mesh = o.mesh })
	mount(rig, root, chair, CFrame.identity)
	mount(rig, root, spud, CFrame.identity)
	mount(rig, root, fork, CFrame.new(0, 0, FORK_Z))
	local allMesh = chair:GetAttribute("Source") == "mesh" and spud:GetAttribute("Source") == "mesh" and fork:GetAttribute("Source") == "mesh"
	rig:SetAttribute("Source", if allMesh then "mesh" else "fallback")
	rig:SetAttribute("ChairAngle", 0)
	Rig.setFork(rig, o.length or 4, o.aim or 0)
	Util.finish(rig, root, o.anchored)
	return rig
end

return Rig
