--!strict
--[[
	Models/Mk: tiny shared helpers for the model builders (internal; use Models/init).
	Every part is made ANCHORED here; Mk.finish welds the model to its PrimaryPart (Lib.Build.weldAll) and applies
	the caller's `anchored` option (default false), so every builder follows the studio model rules.

	Mk.Util, Mk.NeonSign, Mk.Theme, Mk.C (colours), Mk.M (materials), Mk.KitTheme (theme for Kit World builders)
	Mk.block(parent, name, size, cf, color, material?, solid?): Part
	Mk.wedge(parent, name, size, cf, color, material?, solid?): WedgePart
	Mk.ball(parent, name, d, cf, color, material?, solid?): Part
	Mk.cyl(parent, name, length, d, cf, color, material?, solid?): Part   axis = the CFrame's X axis
	Mk.neon(parent, name, size, cf, color, transparency?): Part
	Mk.beam(parent, name, a, b, w, h, color, material?, solid?, up?): Part   a block from a to b (any slope), w wide
	Mk.finish(model, primary, opts?): Model
]]

local RS = game:GetService("ReplicatedStorage")
local Shared = script.Parent.Parent

local Lib = RS:WaitForChild("Lib")
local Kit = Lib:WaitForChild("Kit")
local World = Kit:WaitForChild("World")
local Util: any = require(World:WaitForChild("Util") :: ModuleScript)
local NeonSign: any = require(World:WaitForChild("NeonSign") :: ModuleScript)
local Build: any = require(Lib:WaitForChild("Build") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)

local Mk = {}

Mk.Util = Util
Mk.NeonSign = NeonSign
Mk.Build = Build
Mk.Theme = Theme
Mk.C = Theme.Colors
Mk.M = Theme.Materials
Mk.KitTheme = Util.theme(Theme)

local function props(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): { [string]: any }
	return { Name = name, Size = size, CFrame = cf, Color = color, Material = material or Theme.Materials.Default }
end

function Mk.block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = props(name, size, cf, color, material)
	if solid == false then
		return Util.deco(parent, p)
	end
	return Util.part(parent, p)
end

function Mk.wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): WedgePart
	return Util.wedge(parent, props(name, size, cf, color, material), solid ~= false)
end

function Mk.ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	return Util.ball(parent, props(name, Vector3.new(d, d, d), cf, color, material), solid ~= false)
end

-- A cylinder whose axis is the CFrame's X axis (Roblox's native cylinder axis).
function Mk.cyl(
	parent: Instance,
	name: string,
	length: number,
	d: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = Build.part({
		Name = name,
		Shape = "Cylinder",
		Size = Vector3.new(length, d, d),
		CFrame = cf,
		Color = color,
		Material = material or Theme.Materials.Default,
	})
	if solid == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	p.Parent = parent
	return p
end

function Mk.neon(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number?): Part
	local p = Util.neon(parent, { Name = name, Size = size, CFrame = cf, Color = color })
	p.Transparency = transparency or 0
	return p
end

-- A block whose length runs from a to b (any slope), `w` wide and `h` tall; its TOP face passes through a and b.
function Mk.beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?,
	extra: number?
): Part
	local dir = b - a
	local len = dir.Magnitude
	local mid = (a + b) / 2
	local cf = if len > 1e-3 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	cf = cf * CFrame.new(0, -h / 2, 0)
	return Mk.block(parent, name, Vector3.new(w, h, len + (extra or 0)), cf, color, material, solid)
end

function Mk.finish(model: Model, primary: BasePart, opts: { anchored: boolean? }?): Model
	model.PrimaryPart = primary
	Build.weldAll(model, (opts and opts.anchored) == true)
	return model
end

return Mk
