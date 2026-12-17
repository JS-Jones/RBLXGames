--!strict
--[[
	Models/Elements: the peg types on the cliff board (owner: world-builder). Ported from game 002's Models/Elements,
	retinted from Theme.Elements. Built IN PLACE on the ball plane (z = Anchors.Board.Z) from a Layout slot
	{ id, x, y, el, (ax, ay, bx, by for BouncePad), dir?, exit? }. Static and non-colliding (the sim does the physics);
	the client flashes, pops and spins them.

	Elements.build(parent, slot): BasePart   the element body, named Peg_<id> (attributes PegId, Element, Dir?, Spin?).
	        Decoration parts are CHILDREN of the body, so Board.Pegs keeps one direct-child BasePart per slot.
	Elements.buildPortalExit(parent, slot): BasePart   "PortalExit_<entry id>" at slot.exit
	Elements.radius(el): number              collider radius (slot.r, else Config.Elements[el].r, else 002's value)
	Kinds: Bumper, Spinner, BouncePad, GoldPeg, Splitter, Portal (+ exit), CometPeg, Vortex.
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)

local M = Mk.M
local Theme = Mk.Theme
local C = Theme.Colors
local T: any = table.clone(Theme.Elements)
T.GoldPeg = T.GoldPeg or { Body = C.Gold }

-- 002's radii; Config.Elements (gameplay-engineer) wins when it exists
local DEFAULT: { [string]: { [string]: number } } = {
	Bumper = { r = 1.3 },
	Spinner = { r = 2, Half = 2 },
	BouncePad = { r = 0.4, Half = 1.5 },
	GoldPeg = { r = 0.8 },
	Splitter = { r = 1.0 },
	Portal = { r = 1.6 },
	CometPeg = { r = 0.9 },
	Vortex = { r = 2.5 },
}
local function cfgElements(): any
	local mod = Shared:FindFirstChild("Config")
	if mod and mod:IsA("ModuleScript") then
		local ok, cfg = pcall(require, mod)
		if ok and type(cfg) == "table" and type((cfg :: any).Elements) == "table" then
			return (cfg :: any).Elements
		end
	end
	return {}
end
local E: any = setmetatable({}, {
	__index = function(_, k)
		local c = cfgElements()[k]
		local d = DEFAULT[k] or { r = 1 }
		local out = table.clone(d)
		if type(c) == "table" then
			for key, v in c do
				if type(v) == "number" then
					out[key] = v
				end
			end
		end
		return out
	end,
})

local DEPTH = 6
local AXIS_Z = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder's X axis turned to world Z
local Z0 = Anchors.Board.Z

local Elements = {}

function Elements.radius(el: string): number
	return E[el].r
end

local function at(slot: any, dz: number?): CFrame
	return CFrame.new(slot.x, slot.y, Z0 + (dz or 0))
end

local function quiet(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function cyl(parent: Instance, name: string, len: number, d: number, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Mk.cyl(parent, name, len, d, cf * AXIS_Z, color, mat or M.Default, false)
	quiet(p)
	return p
end

local function blk(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Mk.block(parent, name, size, cf, color, mat or M.Default, false)
	quiet(p)
	return p
end

local function ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Mk.ball(parent, name, d, cf, color, mat or M.Default, false)
	quiet(p)
	return p
end

-- an 8-block ring in the board plane (Portal), radius r to the tube centre
local function ring(parent: Instance, name: string, cf: CFrame, r: number, tube: number, color: Color3)
	local n = 8
	local side = 2 * r * math.tan(math.pi / n) + tube * 0.6
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		blk(parent, name, Vector3.new(tube, side, 0.8), cf * CFrame.Angles(0, 0, a) * CFrame.new(r, 0, 0), color, M.Neon)
	end
end

local builders: { [string]: (slot: any, parent: Instance) -> BasePart } = {}

builders.Bumper = function(slot, parent)
	local d = E.Bumper.r * 2
	-- the red body is a little smaller than the collider; the white Neon disc behind it fills the collider's edge, so
	-- the art never reaches past what the balls bounce off
	local body = cyl(parent, "Body", DEPTH, d - 0.6, at(slot), T.Bumper.Body)
	cyl(body, "Ring", 0.6, d, at(slot, -DEPTH / 2 + 0.3), T.Bumper.Ring, M.Neon)
	cyl(body, "Cap", 0.4, 1.2, at(slot, DEPTH / 2 + 0.2), T.Bumper.Ring, M.Neon)
	return body
end

builders.Spinner = function(slot, parent)
	local half: number = E.Spinner.Half
	-- inside the round collider (r = Half) at every angle of the client's spin
	local body = blk(parent, "Bar", Vector3.new(half * 2 - 0.2, 0.8, DEPTH - 1), at(slot), T.Spinner.Bar)
	for _, s in { -1, 1 } do
		blk(body, "Tip", Vector3.new(0.8, 0.8, DEPTH - 0.8), at(slot) * CFrame.new(s * (half - 0.5), 0, 0), T.Spinner.Tips, M.Neon)
	end
	ball(body, "Pin", 1.4, at(slot, DEPTH / 2 - 0.4), T.Spinner.Pin)
	body:SetAttribute("Spin", T.Spinner.DegPerSec)
	return body
end

builders.BouncePad = function(slot, parent)
	local a = Vector3.new(slot.ax, slot.ay, Z0)
	local b = Vector3.new(slot.bx, slot.by, Z0)
	local mid = (a + b) / 2
	local tilt = math.atan2(b.Y - a.Y, b.X - a.X)
	local cf = CFrame.new(mid) * CFrame.Angles(0, 0, tilt)
	-- exactly the capsule's core: a+b long, 2r thick (no springs: they hung 1.2 studs below the collider)
	local r: number = E.BouncePad.r
	local len = (b - a).Magnitude
	local body = blk(parent, "Pad", Vector3.new(len, r * 2, DEPTH), cf, T.BouncePad.Body)
	-- the Neon strip along the top's front edge, inside the pad's thickness
	blk(body, "Strip", Vector3.new(len, r, 0.8), cf * CFrame.new(0, r / 2 + 0.01, DEPTH / 2 - 0.3), T.BouncePad.Strip, M.Neon)
	return body
end

builders.GoldPeg = function(slot, parent)
	local body = cyl(parent, "Body", DEPTH, E.GoldPeg.r * 2, at(slot), T.GoldPeg.Body, M.Neon)
	local sp = Instance.new("Sparkles")
	sp.SparkleColor = T.GoldPeg.Body
	sp.Parent = body
	return body
end

builders.Splitter = function(slot, parent)
	local s = E.Splitter.r * math.sqrt(2)
	local body = blk(parent, "Diamond", Vector3.new(s, s, DEPTH), at(slot) * CFrame.Angles(0, 0, math.rad(45)), T.Splitter.Body, M.Neon)
	-- a white "Y" fork on the front face
	local f = at(slot, DEPTH / 2 + 0.1)
	blk(body, "Glyph", Vector3.new(0.25, 0.6, 0.2), f * CFrame.new(0, -0.28, 0), T.Splitter.Glyph, M.Neon)
	for _, d in { -1, 1 } do
		blk(body, "Glyph", Vector3.new(0.25, 0.6, 0.2), f * CFrame.new(d * 0.22, 0.2, 0) * CFrame.Angles(0, 0, -d * math.rad(35)), T.Splitter.Glyph, M.Neon)
	end
	return body
end

local function portal(parent: Instance, cf: CFrame, color: Color3, name: string): BasePart
	local r: number = E.Portal.r
	local body = cyl(parent, name, 0.6, r * 2, cf * CFrame.new(0, 0, -1), T.Portal.Disc)
	ring(body, "Rim", cf * CFrame.new(0, 0, 0.5), r, 0.6, color)
	body:SetAttribute("Spin", 120)
	return body
end

builders.Portal = function(slot, parent)
	return portal(parent, at(slot), T.Portal.Entry, "Body")
end

builders.CometPeg = function(slot, parent)
	local r: number = E.CometPeg.r
	local body = ball(parent, "Core", r * 1.2, at(slot, DEPTH / 2 - 0.5), T.CometPeg.Body, M.Neon)
	for _, a in { 45, -45 } do
		-- corner distance sqrt(0.83^2 + 0.3^2) < r: the star stays inside the round collider
		blk(body, "Point", Vector3.new(1.66, 0.6, DEPTH), at(slot) * CFrame.Angles(0, 0, math.rad(a)), T.CometPeg.Body, M.Neon)
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Tail"
	pe.Color = ColorSequence.new(T.CometPeg.Tail)
	pe.LightEmission = 1
	pe.Rate = 6
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Speed = NumberRange.new(2, 3)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Size = NumberSequence.new(0.5, 0)
	pe.Parent = body
	return body
end

builders.Vortex = function(slot, parent)
	local r: number = E.Vortex.r
	local body = cyl(parent, "Disc", 0.6, r * 2, at(slot, -1), T.Vortex.Disc)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		blk(body, "Arm", Vector3.new(r * 0.9, 0.5, 0.6), at(slot, -0.4) * CFrame.Angles(0, 0, a) * CFrame.new(r * 0.45, 0, 0) * CFrame.Angles(0, 0, 0.5), T.Vortex.Arms, M.Neon)
	end
	ball(body, "Core", 1.2, at(slot, 0), T.Vortex.Core, M.Neon)
	body:SetAttribute("Spin", T.Vortex.DegPerSec)
	return body
end

function Elements.build(parent: Instance, slot: any): BasePart
	local f = builders[slot.el]
	assert(f, "no element builder for " .. tostring(slot.el))
	local body = f(slot, parent)
	body.Name = "Peg_" .. slot.id
	body:SetAttribute("PegId", slot.id)
	body:SetAttribute("Element", slot.el)
	body:SetAttribute("Floor", slot.shaft)
	if slot.dir then
		body:SetAttribute("Dir", slot.dir)
	end
	return body
end

function Elements.buildPortalExit(parent: Instance, slot: any): BasePart
	local e = slot.exit
	local body = portal(parent, CFrame.new(e.x, e.y, Z0), T.Portal.Exit, "PortalExit_" .. slot.id)
	body:SetAttribute("PortalOf", slot.id)
	body:SetAttribute("Element", "PortalExit")
	return body
end

return Elements
