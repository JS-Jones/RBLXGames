--!strict
--[[
	Acts/Kit: what every act shares (gameplay engineer). An act is one scene's way of being lazy: a small model of its own
	(no physics engine), stepped by Session, drawn with Models/DayProps. It behaves the same everywhere, so tests play it.

	An act module has new(session, opts): Act. Act fields and methods Session uses:
	  Step(self, dt, input)     input = Kit.Input { at, down, pressed, released }: the cursor on the play plane, the button
	  done: boolean             the scene is won
	  hand: Vector3?            where the hand should be (nil: the cursor)
	  seat: Kit.Seat?           where the chair is and how it stands (nil: at home, facing left)
	  rig: boolean?             true: the real hand and its physics stay in charge (the fork scenes)
	  light: number?            0..1: how bright the room is (Show/Mood)
	  Leave(self, k)?           0..1: the act packs its own rigging away while the next scene is set up (Session.StepBridge)

	Kit.Prop(session, kind, variant, at: CFrame): Model       a DayProps model in this room (gone with it)
	Kit.Cord(session, color, thick): Part / Kit.Stretch(cord, a, b)      a thin line from a to b
	Kit.Tell(session, kind, data)                             tells the show: onEvent("act", { kind, data })
	Kit.Huff(session, n)                                      effort (attempt.pulls)
	Kit.Hand(session): Vector3                                where the hand is
	Kit.Tip(x, angle): CFrame                                 a tipped chair's move, for what he holds
	Kit.Ease(k) / Kit.Shift(x, d)                            slow at both ends / move a model or part along
	Kit.OnPlane(p): Vector3                                   the play-plane point that covers p for the camera at home
]]
local Shared = script.Parent.Parent.Parent
local Config: any = require(Shared.Config)
local CamMath = require(Shared.CamMath)

local Kit = {}

export type Input = { at: Vector3, down: boolean, pressed: boolean, released: boolean }
export type Seat = { x: number, yaw: number, angle: number, hop: number, dz: number? }

Kit.Z = Config.PlaneZ

function Kit.Prop(s: any, kind: string, variant: number?, at: CFrame): Model
	local mod = Shared.Models:FindFirstChild("DayProps")
	local m: Model
	if mod then
		m = (require(mod) :: any).Build(kind, variant)
	else
		m = Instance.new("Model")
		local p = Instance.new("Part")
		p.Size = Vector3.one
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = m
		m.PrimaryPart = p
	end
	m.Name = kind
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Variant", variant)
	m:PivotTo(at)
	m.Parent = s.folder
	return m
end

function Kit.Cord(s: any, color: Color3, thick: number): Part
	local p = Instance.new("Part")
	p.Name = "Cord"
	p.Shape = Enum.PartType.Cylinder
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(1, thick, thick)
	p.Parent = s.folder
	return p
end

function Kit.Stretch(p: Part, a: Vector3, b: Vector3)
	local d = b - a
	local len = math.max(d.Magnitude, 0.05)
	p.Size = Vector3.new(len, p.Size.Y, p.Size.Z)
	local x = if d.Magnitude > 1e-3 then d.Unit else Vector3.xAxis
	local up = if math.abs(x.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local z = x:Cross(up).Unit
	p.CFrame = CFrame.fromMatrix((a + b) / 2, x, z:Cross(x).Unit, z)
end

function Kit.Tell(s: any, kind: string, data: any?)
	s.onEvent("act", { kind = kind, data = data })
end

function Kit.Huff(s: any, n: number?)
	s.attempt.pulls += n or 1
end

function Kit.Hand(s: any): Vector3
	return s.rig.hand.Position
end

function Kit.OnPlane(p: Vector3): Vector3
	local eye = CamMath.frame(16 / 9, Config.CamFov).Position
	return eye + (p - eye) * ((Kit.Z - eye.Z) / (p.Z - eye.Z))
end

-- A direction in the plane as a rotation: +X of the model along d (most hand-held props point along -X: use -d).
function Kit.Along(at: Vector3, d: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
end

-- A prop that points along -X, held at `at`, pointing along d (kept upright when it points right).
function Kit.Held(at: Vector3, d: Vector3): CFrame
	if d.X > 0 then
		return CFrame.new(at) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, -math.atan2(d.Y, d.X))
	end
	return CFrame.new(at) * CFrame.Angles(0, 0, math.atan2(-d.Y, -d.X))
end

-- How a chair at x tipped by angle (radians, + right) moves what belongs to it (Session.Seat does the same to him).
function Kit.Tip(x: number, angle: number): CFrame
	local foot = x + math.sign(angle) * Config.ShimmyBase
	return CFrame.new(foot, 0, 0) * CFrame.Angles(0, 0, -angle) * CFrame.new(-foot, 0, 0)
end

-- 0..1, slow at both ends
function Kit.Ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Moves a whole model or part along by d.
function Kit.Shift(x: Instance, d: Vector3)
	if x:IsA("Model") then
		x:PivotTo(x:GetPivot() + d)
	elseif x:IsA("BasePart") then
		x.CFrame += d
	end
end

function Kit.Near(a: number, b: number, k: number, dt: number): number
	return a + (b - a) * (1 - math.exp(-k * dt))
end

return Kit
