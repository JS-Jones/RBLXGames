--!strict
--[[
	Bodies: the visible character, loaded by name on top of the shared rig (gameplay engineer). Bodies are pure
	visuals: anchored, no collisions, no queries. They never change the physics, so every unlockable character plays
	exactly the same. The art pass adds bodies here (a grumpy walrus first); each one only needs Build and Pose.

	Bodies.Build(name, parent): Body     unknown names fall back to "StandIn"
	body:Pose(pose: IK.Pose)             place every part for this frame
	body.model: Model, body.mouth: Vector3
	Bodies.Names: { string }
	StandIn: a round, chubby blob body (big belly) so leaning and bending around a belly is tested from day one.
]]

local Bodies = {}

export type Body = {
	model: Model,
	mouth: Vector3,
	Pose: (Body, any) -> (),
	parts: { [string]: BasePart },
}

local function vis(model: Model, name: string, size: Vector3, shape: Enum.PartType, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = true -- taps find the body part (pokes); nothing else queries bodies
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- A cylinder from a to b (a Cylinder's axis is its X).
local function limb(p: BasePart, a: Vector3, b: Vector3, thick: number)
	local d = b - a
	local len = math.max(d.Magnitude, 0.05)
	p.Size = Vector3.new(len, thick, thick)
	if d.Magnitude < 1e-3 then
		p.CFrame = CFrame.new(a)
	else
		p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	end
end

local function torsoFrame(hip: Vector3, d: Vector3): CFrame
	local fwd = Vector3.new(-1, 0, 0)
	local f = fwd - d * fwd:Dot(d)
	if f.Magnitude < 1e-3 then
		f = Vector3.new(0, -1, 0)
	end
	f = f.Unit
	-- X = forward, Y = up the torso
	return CFrame.fromMatrix(hip, f, d)
end

local builders: { [string]: (Model) -> Body } = {}

builders.StandIn = function(model: Model): Body
	local fur = Color3.fromRGB(132, 108, 96)
	local belly = Color3.fromRGB(196, 168, 146)
	local parts: { [string]: BasePart } = {}
	parts.Torso = vis(model, "Torso", Vector3.one * 4.6, Enum.PartType.Ball, fur)
	parts.Belly = vis(model, "Belly", Vector3.one, Enum.PartType.Block, belly)
	local bm = Instance.new("SpecialMesh")
	bm.MeshType = Enum.MeshType.Sphere
	bm.Scale = Vector3.new(5.2, 4.4, 6.4) -- Mortimer's belly: 6.4 wide
	bm.Parent = parts.Belly
	parts.Head = vis(model, "Head", Vector3.one * 2.6, Enum.PartType.Ball, fur)
	parts.Snout = vis(model, "Snout", Vector3.new(0.9, 0.7, 1.1), Enum.PartType.Ball, belly)
	parts.EyeL = vis(model, "EyeL", Vector3.one * 0.28, Enum.PartType.Ball, Color3.fromRGB(30, 26, 24))
	parts.EyeR = vis(model, "EyeR", Vector3.one * 0.28, Enum.PartType.Ball, Color3.fromRGB(30, 26, 24))
	parts.Upper = vis(model, "Upper", Vector3.one, Enum.PartType.Cylinder, fur)
	parts.Fore = vis(model, "Fore", Vector3.one, Enum.PartType.Cylinder, fur)
	parts.Shoulder = vis(model, "Shoulder", Vector3.one * 1.0, Enum.PartType.Ball, fur)
	parts.Elbow = vis(model, "Elbow", Vector3.one * 0.8, Enum.PartType.Ball, fur)
	parts.RestArm = vis(model, "RestArm", Vector3.one, Enum.PartType.Cylinder, fur)
	parts.ThighL = vis(model, "ThighL", Vector3.new(2.2, 1.3, 1.3), Enum.PartType.Ball, fur)
	parts.ThighR = vis(model, "ThighR", Vector3.new(2.2, 1.3, 1.3), Enum.PartType.Ball, fur)
	parts.FootL = vis(model, "FootL", Vector3.new(1.0, 1.4, 1.0), Enum.PartType.Ball, fur)
	parts.FootR = vis(model, "FootR", Vector3.new(1.0, 1.4, 1.0), Enum.PartType.Ball, fur)
	local body: Body = {
		model = model,
		mouth = Vector3.zero,
		parts = parts,
		Pose = function(self: Body, pose: any)
			local d: Vector3 = pose.torsoDir
			local hip: Vector3 = pose.hip
			local tf = torsoFrame(hip, d)
			local fwd = tf.XVector
			local p = self.parts
			p.Torso.CFrame = CFrame.new(hip + d * 1.7)
			p.Belly.CFrame = CFrame.lookAt(pose.belly, pose.belly + fwd)
			local h: Vector3 = pose.head
			local look: Vector3 = pose.headLook
			p.Head.CFrame = CFrame.lookAt(h, h + look)
			p.Snout.CFrame = CFrame.lookAt(h + look * 0.85 + Vector3.new(0, -0.25, 0), h + look * 2)
			local side = look:Cross(Vector3.new(0, 1, 0))
			if side.Magnitude < 1e-3 then
				side = Vector3.new(0, 0, 1)
			end
			side = side.Unit
			p.EyeL.CFrame = CFrame.new(h + look * 0.75 + side * 0.38 + Vector3.new(0, 0.3, 0))
			p.EyeR.CFrame = CFrame.new(h + look * 0.75 - side * 0.38 + Vector3.new(0, 0.3, 0))
			p.Shoulder.CFrame = CFrame.new(pose.shoulder)
			p.Elbow.CFrame = CFrame.new(pose.elbow)
			limb(p.Upper, pose.shoulder, pose.elbow, 0.85)
			limb(p.Fore, pose.elbow, pose.hand, 0.7)
			-- the other arm rests on the belly, riding the lean
			local s2 = hip + d * 2.4 - Vector3.new(0, 0, 0.9)
			limb(p.RestArm, s2, hip + d * 0.9 + fwd * 1.9 - Vector3.new(0, 0, 0.5), 0.8)
			-- legs stay on the seat
			local seat = Vector3.new(hip.X, 0, hip.Z)
			p.ThighL.CFrame = CFrame.new(seat + Vector3.new(-1.0, 2.5, -0.6))
			p.ThighR.CFrame = CFrame.new(seat + Vector3.new(-1.0, 2.5, 0.8))
			p.FootL.CFrame = CFrame.new(seat + Vector3.new(-2.2, 1.2, -0.6))
			p.FootR.CFrame = CFrame.new(seat + Vector3.new(-2.2, 1.2, 0.8))
		end,
	}
	return body
end

Bodies.Names = { "StandIn" }

function Bodies.Build(name: string, parent: Instance): Body
	local b = builders[name] or builders.StandIn
	local m = Instance.new("Model")
	m.Name = "Body"
	m:SetAttribute("Body", name)
	m.Parent = parent
	return b(m)
end

return Bodies
