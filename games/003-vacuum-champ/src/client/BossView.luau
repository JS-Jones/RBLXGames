--!strict
--[[
	BossView: draws K.O. Nozzle on this client (ui-engineer; contract §5.1, §5.3, §5.5, style.md "Nodes", "Effects").
	- Model: shows Models.NozzleFallback() AT ONCE, then swaps to the mesh (ReplicatedStorage.Assets.Boss) when the
	  Assets folder attribute Status_Boss flips to "mesh" (after ContentProvider:PreloadAsync). Rigged with
	  Models.NozzleMesh (Motor6Ds named as BossRig.Joints); if that is missing or makes no Motor6Ds, rigs itself from
	  BossRig.Joints (same pivots, same names).
	- Time base (advisor #2 item 1): buffers the BossRoot attributes Pivot/PivotT (20 Hz) and BossState/StateAt and
	  renders pivot AND pose at V = serverNow - Config.Shots.ViewDelay (interpolated, no smoothing).
	  Motor6D.Transform = BossRig.transforms(BossRig.pose(state, attack, V - StateAt, tellLen)) + a client-only flinch
	  (Neck <= 3 deg); the hit boxes use the un-flinched pose.
	- Hitboxes: client-local `BossHit` Parts (CanQuery, no collide) CFramed every frame from
	  BossRig.hitboxes(pivot(V), solve(pose(V)), glovesOn); never welded to the rig. Plus a local collider.
	- Telegraphs on serverNow (adv. 7): Models.Telegraph(Rules.area(attack, TellCF)) (or a built-in fan of floor
	  triangles from the same Area), fill tweened over the tell, white flash at impact, clipped at the Corner edge.
	  The Slam shockwave ring (ShockAt / ShockCF) rolls from r 12 to 60 at 30 studs/s.
	- Bagged avatars (adv. 3): every player with `Bagged` is pivoted into the drawn bin every frame.
	- The boss target (Target attribute) gets a red TARGET marker over their head on other clients.

	BossView.Start()       BossView.flinch(tier)      BossView.hitFolder(): Folder
	Fills Ctx.boss every frame: { pivot, state, attack, boxes, folder, gassed, suction, guard, model }
	Emits: "Tell"(attack, endsAt, area, tellLen), "Impact"(attack), "Shock"(center), "BossState"(state, prev)
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local HudMath = require(script.Parent.HudMath)

local BossView = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local C = Theme.Colors
local TFx = Theme.Fx.Telegraph

-- contract §3.2 joints (used only when Shared.BossRig is missing); his left = -X (he faces -Z)
local DEFAULT_JOINTS: { Map } = {
	{ name = "Axle", part0 = "Root", part1 = "Legs", pivot = Vector3.new(0, 2.4, 7.5) },
	{ name = "Hip", part0 = "Legs", part1 = "Torso", pivot = Vector3.new(0, 9.8, 4.4) },
	{ name = "Neck", part0 = "Torso", part1 = "Head", pivot = Vector3.new(0, 12.4, -10.4) },
	{ name = "ShoulderL", part0 = "Torso", part1 = "UpperArmL", pivot = Vector3.new(-5, 11.9, -9.7) },
	{ name = "ShoulderR", part0 = "Torso", part1 = "UpperArmR", pivot = Vector3.new(5, 11.9, -9.7) },
	{ name = "ElbowL", part0 = "UpperArmL", part1 = "ForearmL", pivot = Vector3.new(-4.95, 7.2, -10.6) },
	{ name = "ElbowR", part0 = "UpperArmR", part1 = "ForearmR", pivot = Vector3.new(4.95, 7.2, -10.6) },
	{ name = "Inlet", part0 = "Torso", part1 = "Wand", pivot = Vector3.new(0, 11.9, -12.4) },
}
local WELDS: { [string]: string } = {
	GloveL = "ForearmL",
	GloveR = "ForearmR",
	VacBody = "Torso",
	Bin = "Torso",
	Dust = "Torso",
	Wheels = "Root",
	ToothGlow = "Head",
	VentGlow = "VacBody",
}
local FRONT = Vector3.new(0, 0, -15.5)
local CORNER_X = 58

-- state ------------------------------------------------------------------------------------------------------------
local folder: Folder? = nil
local hitFolder: Folder? = nil
local rig: Map? = nil -- { model, root, rootRest, motors, parts, kind }
local pivots: { HudMath.Sample } = {}
local states: { HudMath.StateRec } = {}
local flinchAt, flinchAmp = 0, 0
local lastFx = ""
local collider: BasePart? = nil
local hitParts: { [string]: BasePart } = {}
local steam: ParticleEmitter? = nil

function BossView.hitFolder(): Folder?
	return hitFolder
end

function BossView.flinch(tier: number?)
	local F = Theme.NozzleMesh.Flinch
	flinchAt = os.clock()
	-- contract: Neck <= 3 deg, no Torso yaw (the tooth moves <= 0.3 stud)
	flinchAmp = math.min(3, (F and F.YawDeg or 3) * (0.5 + 0.12 * ((tier or 1) - 1)))
end

local function joints(): { Map }
	local R = Ctx.BossRig
	if R and type(R.Joints) == "table" and #R.Joints > 0 then
		return R.Joints
	end
	return DEFAULT_JOINTS
end

local function weldTarget(name: string): string?
	local R = Ctx.BossRig
	if R and type(R.Welds) == "table" and R.Welds[name] then
		return R.Welds[name]
	end
	return WELDS[name]
end

local function prepParts(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.Anchored = false
			d.CastShadow = true
		end
	end
end

-- rig the model ourselves from BossRig.Joints (only when Models.NozzleMesh is missing or made no Motor6Ds)
local function selfRig(model: Model): BasePart
	local root = model:FindFirstChild("Root")
	if not (root and root:IsA("BasePart")) then
		local r = Instance.new("Part")
		r.Name = "Root"
		r.Size = Vector3.new(15, 20, 26)
		r.CFrame = CFrame.new(0, 10, -3)
		r.Transparency = 1
		r.Parent = model
		root = r
	end
	local rootPart = root :: BasePart
	model.PrimaryPart = rootPart
	local jointed: { [string]: boolean } = { Root = true }
	for _, j in joints() do
		local name = tostring(j.name)
		local p0 = model:FindFirstChild(j.part0, true)
		local p1 = model:FindFirstChild(j.part1, true)
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and not model:FindFirstChild(name, true) then
			local m = Instance.new("Motor6D")
			m.Name = name
			m.Part0 = p0
			m.Part1 = p1
			local at = CFrame.new(j.pivot)
			m.C0 = p0.CFrame:ToObjectSpace(at)
			m.C1 = p1.CFrame:ToObjectSpace(at)
			m.Parent = p1
			jointed[p1.Name] = true
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not jointed[d.Name] and d ~= rootPart then
			local hasJoint = false
			for _, j in d:GetJoints() do
				if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
					hasJoint = true
					break
				end
			end
			if not hasJoint then
				local toName = weldTarget(d.Name)
				if not toName then
					if string.find(d.Name, "Tooth") then
						toName = "Head"
					elseif string.find(d.Name, "Led") then
						toName = "Wand"
					else
						toName = "Torso"
					end
				end
				local to = model:FindFirstChild(toName, true)
				if not (to and to:IsA("BasePart")) then
					to = rootPart
				end
				local w = Instance.new("WeldConstraint")
				w.Part0 = to :: BasePart
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	return rootPart
end

local function lastResortModel(): Model
	-- only if Shared.Models is missing entirely: a plain skin-coloured body so the fight still reads
	local m = Instance.new("Model")
	m.Name = "Boss"
	local function block(name: string, size: Vector3, pos: Vector3, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(pos)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = m
	end
	local F = Theme.NozzleMesh.Fallback
	block("Torso", Vector3.new(10, 7.2, 7), Vector3.new(0, 10.6, -8.5), F.Skin)
	block("Legs", Vector3.new(12.6, 10.9, 7.5), Vector3.new(0, 7, 5.75), F.Skin)
	block("Head", Vector3.new(4.4, 5.2, 5), Vector3.new(0, 15, -12.5), F.Skin)
	block("VacBody", Vector3.new(7.7, 7.6, 11.5), Vector3.new(0, 14, 1), F.Accent)
	block("Wand", Vector3.new(12.9, 2.4, 3.6), Vector3.new(0, 1.35, -13.4), F.Gunmetal)
	return m
end

local function buildRig(src: Model, kind: string): Map?
	local M = Ctx.models()
	local clone = src:Clone()
	local model: Model = clone
	if M and M.NozzleMesh ~= nil then
		local ok, res = pcall(function()
			local NM: any = M.NozzleMesh
			if type(NM) == "table" and type(NM.Build) == "function" then
				return NM.Build(clone)
			end
			return NM(clone)
		end)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
		elseif not ok then
			Ctx.warnOnce("BossView.NozzleMesh", res)
		end
	end
	local motors: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	local root: BasePart
	if next(motors) == nil then
		root = selfRig(model)
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") then
				motors[d.Name] = d
			end
		end
	else
		local r = model.PrimaryPart or model:FindFirstChild("Root")
		if not (r and r:IsA("BasePart")) then
			return nil
		end
		root = r
	end
	local rootRest = root.CFrame
	prepParts(model)
	root.Anchored = true
	root.Transparency = 1
	model.Name = "NozzleView"
	local parts: { [string]: BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts[d.Name] = d
		end
	end
	return { model = model, root = root, rootRest = rootRest, motors = motors, parts = parts, kind = kind }
end

local function setRig(newRig: Map?)
	if not newRig then
		return
	end
	local old = rig
	newRig.model.Parent = folder
	rig = newRig
	lastFx = ""
	if old and old.model ~= newRig.model then
		old.model:Destroy()
	end
	-- steam on the vent (GASSED)
	local att = Instance.new("Attachment")
	att.Name = "SteamAt"
	att.CFrame = newRig.rootRest:Inverse() * CFrame.new(0, 15, 1)
	att.Parent = newRig.root
	local S = Theme.Nozzle.Steam
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Steam"
	pe.Color = ColorSequence.new(S.Color)
	pe.LightEmission = 0.2
	pe.Rate = S.Rate
	pe.Speed = NumberRange.new(S.Speed * 0.6, S.Speed)
	pe.Lifetime = NumberRange.new(S.Lifetime * 0.7, S.Lifetime)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.Size), NumberSequenceKeypoint.new(1, S.Size * 3) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Enabled = false
	pe.Parent = att
	steam = pe
end

local function fallbackSource(): Model
	local M = Ctx.models()
	if M and M.NozzleFallback then
		local ok, res = pcall(M.NozzleFallback)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			return res
		end
		Ctx.warnOnce("BossView.NozzleFallback", res)
	end
	return lastResortModel()
end

local function watchMesh()
	local assets = ReplicatedStorage:WaitForChild("Assets", 60)
	if not assets then
		return
	end
	local swapping = false
	local function check()
		if swapping or (rig and rig.kind == "mesh") then
			return
		end
		if assets:GetAttribute("Status_Boss") ~= "mesh" then
			return
		end
		local src = assets:FindFirstChild("Boss")
		if not (src and src:IsA("Model")) then
			return
		end
		swapping = true
		task.spawn(function()
			local list = {}
			for _, d in src:GetDescendants() do
				if d:IsA("MeshPart") or d:IsA("SurfaceAppearance") or d:IsA("Decal") then
					table.insert(list, d)
				end
			end
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
			local ok, r = pcall(buildRig, src, "mesh")
			if ok and r then
				setRig(r)
			else
				Ctx.warnOnce("BossView.meshSwap", r)
			end
			swapping = false
		end)
	end
	assets:GetAttributeChangedSignal("Status_Boss"):Connect(check)
	assets.ChildAdded:Connect(function(c: Instance)
		if c.Name == "Boss" then
			task.defer(check)
		end
	end)
	check()
end

-- attributes -> buffers --------------------------------------------------------------------------------------------
local function readPivot(root: BasePart)
	local cf = root:GetAttribute("Pivot")
	local t = tonumber(root:GetAttribute("PivotT"))
	if typeof(cf) == "CFrame" and t then
		HudMath.pushSample(pivots, t, cf, 40)
	end
end

local function readState(root: BasePart)
	local st = root:GetAttribute("BossState")
	if type(st) ~= "string" then
		return
	end
	local at = tonumber(root:GetAttribute("StateAt")) or Ctx.now()
	local attack = root:GetAttribute("Attack")
	local ends = tonumber(root:GetAttribute("TellEndsAt"))
	local len = tonumber(root:GetAttribute("TellLen"))
	local rec: HudMath.StateRec = {
		at = at,
		state = st,
		attack = if type(attack) == "string" and attack ~= "" then attack else nil,
		tellLen = if len and len > 0 then len elseif ends then math.max(0.05, ends - at) else nil,
	}
	local prev = states[#states]
	HudMath.pushState(states, rec, 16)
	if not prev or prev.state ~= st or prev.at ~= at then
		Ctx.emit("BossState", st, prev and prev.state or "", rec.attack)
	end
end

local rootConns: { RBXScriptConnection } = {}
local boundRoot: BasePart? = nil
local function bindRoot(root: BasePart)
	if boundRoot == root then
		return
	end
	for _, c in rootConns do
		c:Disconnect()
	end
	table.clear(rootConns)
	table.clear(pivots)
	table.clear(states)
	boundRoot = root
	table.insert(rootConns, root:GetAttributeChangedSignal("Pivot"):Connect(function()
		readPivot(root)
	end))
	table.insert(rootConns, root:GetAttributeChangedSignal("BossState"):Connect(function()
		readState(root)
	end))
	table.insert(rootConns, root:GetAttributeChangedSignal("StateAt"):Connect(function()
		readState(root)
	end))
	readPivot(root)
	readState(root)
end

-- pose + hitboxes ---------------------------------------------------------------------------------------------------
local function glovesOn(state: string, attack: string?): boolean
	local R = Ctx.BossRig
	if R and R.glovesOn then
		local ok, v = pcall(R.glovesOn, state, attack)
		if ok then
			return v == true
		end
	end
	return state == "TELL" or state == "FLEX"
end

local function computePose(rec: HudMath.StateRec?, v: number): { [string]: any }
	local R = Ctx.BossRig
	if not (R and R.pose and rec) then
		return {}
	end
	local ok, pose = pcall(R.pose, rec.state, rec.attack, math.max(0, v - rec.at), rec.tellLen)
	if ok and type(pose) == "table" then
		return pose
	end
	Ctx.warnOnce("BossView.pose", pose)
	return {}
end

local function computeBoxes(pivot: CFrame, pose: { [string]: any }, gloves: boolean): { Map }
	local R = Ctx.BossRig
	if not (R and R.solve and R.hitboxes) then
		return {}
	end
	local ok, boxes = pcall(function()
		return R.hitboxes(pivot, R.solve(pose), gloves)
	end)
	if ok and type(boxes) == "table" then
		return boxes
	end
	Ctx.warnOnce("BossView.hitboxes", boxes)
	return {}
end

local function placeHitParts(boxes: { Map })
	local hf = hitFolder
	if not hf then
		return
	end
	local seen: { [string]: boolean } = {}
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	for _, b in boxes do
		local name = tostring(b.name)
		seen[name] = true
		local p = hitParts[name]
		local shape = if b.shape == "ball" then Enum.PartType.Ball else Enum.PartType.Block
		if not p then
			local np = Instance.new("Part")
			np.Name = name
			np.Anchored = true
			np.CanCollide = false
			np.CanTouch = false
			np.CanQuery = true
			np.Transparency = 1
			np.CastShadow = false
			pcall(function()
				np.CollisionGroup = "BossHit"
			end)
			np.Parent = hf
			hitParts[name] = np
			p = np
		end
		local part = p :: BasePart
		local size: Vector3 = b.size
		if shape == Enum.PartType.Ball then
			-- a Ball is uniform: use the mean diameter (inside the server's 1-stud inflate for the ellipsoid head)
			local d = (size.X + size.Y + size.Z) / 3
			size = Vector3.new(d, d, d)
		end
		if (part :: any).Shape ~= shape then
			(part :: any).Shape = shape
		end
		if part.Size ~= size then
			part.Size = size
		end
		table.insert(list, part)
		table.insert(cfs, b.cf)
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for name, p in hitParts do
		if not seen[name] then
			p:Destroy()
			hitParts[name] = nil
		end
	end
end

local function setFx(state: string, attack: string?, gloves: boolean)
	local r = rig
	if not r then
		return
	end
	local tell: string? = nil
	if state == "TELL" then
		tell = if attack == "Suction" then "blue" elseif attack == "Uppercut" then "orange" else "red"
	end
	local leds = if attack == "Suction" and (state == "TELL" or state == "ATTACK" or state == "IMPACT") then "suction"
		elseif state == "GASSED" or state == "KO" then "dim"
		else "idle"
	local key = table.concat({ tostring(gloves), leds, tostring(state == "GASSED"), tostring(tell) }, "|")
	if key == lastFx then
		return
	end
	lastFx = key
	if steam then
		steam.Enabled = state == "GASSED"
	end
	local M = Ctx.models()
	local done = false
	if M and M.NozzleMesh ~= nil then
		local ok = pcall(function()
			local NM: any = M.NozzleMesh
			NM.SetFx(r.model, { gloves = gloves, leds = leds, gassed = state == "GASSED", tell = tell, secondWind = false })
		end)
		done = ok
	end
	if not done then
		for _, name in { "GloveL", "GloveR" } do
			local g = r.parts[name]
			if g then
				g.Transparency = if gloves then 0 else 1
			end
		end
		local vent = r.parts.VentGlow
		if vent then
			local V = Theme.NozzleMesh.VentGlow
			vent.Transparency = if state == "GASSED" then V.GassedTransparency else V.IdleTransparency
		end
	end
end

-- telegraphs --------------------------------------------------------------------------------------------------------
local tele: Map? = nil -- { key, attack, model, fills = { part }, endsAt, len, cf, hideAt, style }
local shock: Map? = nil -- { parts, at, center }

local function fallbackArea(attack: string, pivot: CFrame): Map?
	local F = pivot * CFrame.new(FRONT)
	if attack == "Haymaker" then
		return { kind = "wedge", cf = F, r = 16, deg = 90 }
	elseif attack == "Slam" then
		return { kind = "disc", cf = F * CFrame.new(0, 0, -5), r = 12 }
	elseif attack == "Suction" then
		return { kind = "trapezoid", cf = F, len = 40, w0 = 13, w1 = 30 }
	end
	return nil
end

local function areaFor(attack: string, pivot: CFrame): Map?
	local R = Ctx.Rules
	if R and R.area then
		local ok, a = pcall(R.area, attack, pivot)
		if ok and type(a) == "table" and typeof(a.cf) == "CFrame" then
			return a
		end
	end
	return fallbackArea(attack, pivot)
end

local function floorPart(parent: Instance, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = TFx.Material
	p.Color = color
	p.Transparency = transparency
	p.Parent = parent
	return p
end

local function wedgeTri(parent: Instance, a: Vector3, b: Vector3, c: Vector3, color: Color3, tr: number, out: { BasePart })
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	if ac:Cross(ab).Magnitude < 1e-4 then
		return
	end
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local th = TFx.Height
	for i = 1, 2 do
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.Material = TFx.Material
		w.Color = color
		w.Transparency = tr
		if i == 1 then
			w.Size = Vector3.new(th, height, math.abs(ab:Dot(back)))
			w.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
		else
			w.Size = Vector3.new(th, height, math.abs(ac:Dot(back)))
			w.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
		end
		w.Name = "Fill"
		w.Parent = parent
		table.insert(out, w)
	end
end

local function edge(parent: Instance, a: Vector3, b: Vector3, color: Color3, width: number)
	local len = (b - a).Magnitude
	if len < 0.05 then
		return
	end
	local p = floorPart(parent, color, 0.15)
	p.Name = "Outline"
	p.Size = Vector3.new(width, TFx.Height + 0.02, len + width)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
end

-- the outline polygon of an Area on the floor (world points)
local function areaPoly(a: Map): ({ Vector3 }, Vector3?)
	local cf: CFrame = a.cf
	local y = cf.Position.Y + 0.08
	local flat = HudMath.yawOnly(cf)
	local function at(x: number, z: number): Vector3
		local p = flat:PointToWorldSpace(Vector3.new(x, 0, z))
		return Vector3.new(p.X, y, p.Z)
	end
	local pts: { Vector3 } = {}
	local kind = a.kind
	if kind == "wedge" or kind == "cone" then
		local r, deg = tonumber(a.r) or 16, tonumber(a.deg) or 90
		local n = math.max(6, math.floor(deg / 7.5))
		for i = 0, n do
			local ang = math.rad(-deg / 2 + deg * i / n)
			table.insert(pts, at(-math.sin(ang) * r, -math.cos(ang) * r))
		end
		return pts, at(0, 0)
	elseif kind == "disc" or kind == "circle" then
		local r = tonumber(a.r) or 12
		for i = 0, 31 do
			local ang = math.pi * 2 * i / 32
			table.insert(pts, at(math.sin(ang) * r, math.cos(ang) * r))
		end
		return pts, at(0, 0)
	else -- trapezoid / lane
		local len = tonumber(a.len) or 18
		local w0 = tonumber(a.w0) or tonumber(a.w) or 3
		local w1 = tonumber(a.w1) or w0
		return { at(-w0 / 2, 0), at(w0 / 2, 0), at(w1 / 2, -len), at(-w1 / 2, -len) }, nil
	end
end

local function cornerX(): number
	local den = Ctx.den()
	local corner = den and den:FindFirstChild("Corner")
	local zone = corner and corner:FindFirstChild("Zone")
	if zone and zone:IsA("BasePart") then
		return zone.Position.X - zone.Size.X / 2
	end
	return CORNER_X
end

local function styleFor(attack: string): Map
	if attack == "Suction" then
		return TFx.Suction
	elseif attack == "Slam" then
		return TFx.Slam
	end
	return TFx.Punch
end

local function buildTelegraph(attack: string, area: Map): (Model, { BasePart })
	local st = styleFor(attack)
	local fills: { BasePart } = {}
	local M = Ctx.models()
	local model: Model? = nil
	if M and M.Telegraph then
		local ok, res = pcall(M.Telegraph, area)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
			for _, d in res:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					if not string.find(d.Name, "Outline") and not string.find(d.Name, "Ring") then
						table.insert(fills, d)
					end
				end
			end
		elseif not ok then
			Ctx.warnOnce("BossView.Telegraph", res)
		end
	end
	if not model then
		local m = Instance.new("Model")
		m.Name = "Telegraph"
		local pts, apex = areaPoly(area)
		local centre = apex
		if not centre then
			local sum = Vector3.zero
			for _, p in pts do
				sum += p
			end
			centre = sum / #pts
		end
		local closed = area.kind ~= "wedge" and area.kind ~= "cone"
		for i = 1, #pts - (if closed then 0 else 1) do
			local a, b = pts[i], pts[(i % #pts) + 1]
			wedgeTri(m, centre :: Vector3, a, b, st.Color, st.Start, fills)
			edge(m, a, b, st.Outline, 0.4)
		end
		if not closed then
			edge(m, centre :: Vector3, pts[1], st.Outline, 0.4)
			edge(m, centre :: Vector3, pts[#pts], st.Outline, 0.4)
		end
		if attack == "Slam" and st.OuterRing then
			local r = (tonumber(area.r) or 12) + 1.2
			local cf: CFrame = area.cf
			local y = cf.Position.Y + 0.08
			local prev: Vector3? = nil
			for i = 0, 32 do
				local ang = math.pi * 2 * i / 32
				local p = Vector3.new(cf.Position.X + math.sin(ang) * r, y, cf.Position.Z + math.cos(ang) * r)
				if prev then
					edge(m, prev, p, st.OuterRing, st.RingWidth or 0.6)
				end
				prev = p
			end
		end
		model = m
	end
	local mm = model :: Model
	-- clip at the Corner edge: the Corner is never hit, so nothing red is drawn there
	local cx = cornerX()
	for _, d in mm:GetDescendants() do
		if d:IsA("BasePart") and d.Position.X > cx then
			d.Transparency = 1
			local i = table.find(fills, d)
			if i then
				table.remove(fills, i)
			end
		end
	end
	mm.Parent = folder
	return mm, fills
end

local function clearTelegraph(flashIt: boolean)
	local t = tele
	if not t then
		return
	end
	tele = nil
	local model: Model = t.model
	if flashIt then
		for _, p in t.fills do
			p.Color = Color3.new(1, 1, 1)
			p.Transparency = 0.1
			TweenService:Create(p, TweenInfo.new(0.18), { Transparency = 1 }):Play()
		end
		task.delay(0.2, function()
			model:Destroy()
		end)
	else
		model:Destroy()
	end
end

local function updateTelegraph(root: BasePart, now: number)
	local state = root:GetAttribute("BossState")
	local attack = root:GetAttribute("Attack")
	local endsAt = tonumber(root:GetAttribute("TellEndsAt")) or 0
	local stateAt = tonumber(root:GetAttribute("StateAt")) or now
	local tellCF = root:GetAttribute("TellCF")
	local live = type(attack) == "string" and attack ~= "" and typeof(tellCF) == "CFrame" and endsAt > 0
	-- Suction keeps its blue area during the 2.5 s pull
	local pull = tonumber(Ctx.cfg("Attacks.Suction.pull", 2.5)) or 2.5
	local holdUntil = if attack == "Suction" then endsAt + pull else endsAt
	if live and state ~= "KO" and (state == "TELL" or now < holdUntil) and now < holdUntil + 0.05 then
		local key = tostring(attack) .. "@" .. tostring(stateAt)
		local t = tele
		if not t or t.key ~= key then
			clearTelegraph(false)
			local area = areaFor(attack :: string, tellCF :: CFrame)
			if not area then
				return
			end
			local model, fills = buildTelegraph(attack :: string, area)
			t = {
				key = key,
				attack = attack,
				model = model,
				fills = fills,
				endsAt = endsAt,
				len = math.max(0.1, tonumber(root:GetAttribute("TellLen")) or (endsAt - stateAt)),
				cf = tellCF,
				style = styleFor(attack :: string),
				impacted = false,
				area = area,
			}
			tele = t
			Ctx.emit("Tell", attack, endsAt, area, endsAt - stateAt)
		end
		local tt = t :: Map
		if tt.cf ~= tellCF then
			-- Haymaker tracks for 0.6 s, then TellCF locks: move the decal by the delta
			local delta = (tellCF :: CFrame) * (tt.cf :: CFrame):Inverse()
			tt.model:PivotTo(delta * tt.model:GetPivot())
			tt.cf = tellCF
			local area = areaFor(attack :: string, tellCF :: CFrame)
			if area then
				tt.area = area
			end
		end
		tt.endsAt = endsAt
		local st = tt.style
		if now < endsAt then
			local a = HudMath.tellAlpha(endsAt, tt.len, now)
			local tr = st.Start + (st.End - st.Start) * a
			for _, p in tt.fills do
				p.Transparency = tr
			end
		elseif not tt.impacted then
			tt.impacted = true
			Ctx.emit("Impact", attack)
			if attack ~= "Suction" then
				clearTelegraph(true)
			end
		end
	elseif tele then
		local t = tele :: Map
		if not t.impacted and now >= t.endsAt - 0.05 then
			Ctx.emit("Impact", t.attack)
		end
		clearTelegraph(now >= t.endsAt - 0.05 and t.attack ~= "Suction")
	end
end

-- the Slam shockwave ring (cream, 2 studs high)
local SEGMENTS = 40
local function updateShock(root: BasePart, now: number)
	local at = tonumber(root:GetAttribute("ShockAt")) or 0
	local cf = root:GetAttribute("ShockCF")
	local r0 = tonumber(Ctx.cfg("Attacks.Slam.ring.r0", 12)) or 12
	local r1 = tonumber(Ctx.cfg("Attacks.Slam.ring.r1", 60)) or 60
	local speed = tonumber(Ctx.cfg("Attacks.Slam.ring.speed", 30)) or 30
	local height = tonumber(Ctx.cfg("Attacks.Slam.ring.height", 2)) or 2
	local r = if typeof(cf) == "CFrame" then HudMath.ringRadius(at, now, r0, r1, speed) else nil
	if not r then
		if shock then
			for _, p in shock.parts do
				p:Destroy()
			end
			shock = nil
		end
		return
	end
	local s = shock
	if not s or s.at ~= at then
		if s then
			for _, p in s.parts do
				p:Destroy()
			end
		end
		local parts = {}
		local st = TFx.Slam
		for _ = 1, SEGMENTS do
			local p = floorPart(folder :: Folder, st.Shockwave or C.Cream, 0.2)
			p.Name = "Shockwave"
			table.insert(parts, p)
		end
		s = { parts = parts, at = at, center = (cf :: CFrame).Position }
		shock = s
		Ctx.emit("Shock", (cf :: CFrame).Position)
	end
	local ss = s :: Map
	local c: Vector3 = ss.center
	local seg = 2 * math.pi * r / SEGMENTS + 0.3
	local fade = math.clamp((r - r0) / (r1 - r0), 0, 1)
	local list: { BasePart } = ss.parts
	local cfs = {}
	for i, p in list do
		local ang = 2 * math.pi * i / SEGMENTS
		local pos = Vector3.new(c.X + math.sin(ang) * r, c.Y + height / 2, c.Z + math.cos(ang) * r)
		p.Size = Vector3.new(0.7, height, seg)
		p.Transparency = 0.15 + 0.6 * fade
		cfs[i] = CFrame.lookAt(pos, pos + Vector3.new(math.cos(ang), 0, -math.sin(ang)))
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- bagged avatars and the target marker -----------------------------------------------------------------------------
local marker: BillboardGui? = nil
local function updateTargetMarker(root: BasePart)
	local id = tonumber(root:GetAttribute("Target")) or 0
	local target = if id ~= 0 and id ~= Ctx.player.UserId then Players:GetPlayerByUserId(id) else nil
	local head = target and target.Character and target.Character:FindFirstChild("Head")
	if not head then
		if marker then
			marker.Enabled = false
		end
		return
	end
	local m = marker
	if not m then
		local b = Instance.new("BillboardGui")
		b.Name = "KOVTarget"
		b.AlwaysOnTop = true
		b.LightInfluence = 0
		b.Size = UDim2.fromOffset(90, 34)
		b.StudsOffset = Vector3.new(0, 3.2, 0)
		b.MaxDistance = 250
		local l = Instance.new("TextLabel")
		l.BackgroundColor3 = C.FightRed
		l.BorderSizePixel = 0
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.TextColor3 = C.Cream
		l.Text = Ctx.Content.Hud.TargetOther
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 6)
		cr.Parent = l
		local s = Instance.new("UIStroke")
		s.Color = C.Ink
		s.Thickness = 2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = l
		l.Parent = b
		b.Parent = Ctx.player:WaitForChild("PlayerGui")
		marker = b
		m = b
	end
	local mm = m :: BillboardGui
	mm.Adornee = head :: BasePart
	mm.Enabled = true
end

local function updateBagged()
	local r = rig
	local bin = r and r.parts.Bin
	if not bin then
		return
	end
	local t = os.clock()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Bagged") == true then
			local ch = p.Character
			if ch then
				local slot = tonumber(p:GetAttribute("BinSlot")) or 1
				local ang = slot * 2.1 + t * 0.8
				local pos = bin.Position + Vector3.new(math.cos(ang) * 1.3, -0.5 + math.sin(t * 2 + slot) * 0.4, math.sin(ang) * 1.3)
				pcall(function()
					ch:PivotTo(CFrame.new(pos) * CFrame.Angles(t * 2.2 + slot, t * 1.4, t * 0.9))
				end)
			end
		end
	end
end

-- frame step ---------------------------------------------------------------------------------------------------------
local function step()
	local root = Ctx.bossRoot()
	local r = rig
	if not root then
		if r then
			r.model.Parent = nil
		end
		Ctx.boss = nil
		return
	end
	bindRoot(root)
	local now = Ctx.now()
	local v = Ctx.viewTime()
	local pivot = HudMath.pivotAt(pivots, v) or root.CFrame
	local rec = HudMath.stateAt(states, v)
	local state = if rec then rec.state else (root:GetAttribute("BossState") or "IDLE")
	local attack = if rec then rec.attack else nil
	local pose = computePose(rec, v)
	local gloves = glovesOn(state, attack)
	local boxes = computeBoxes(pivot, pose, gloves)
	placeHitParts(boxes)

	-- flinch (client-only, cosmetic): Neck pitch (degrees, pose units), decays over 0.14 s
	local fk = 1 - (os.clock() - flinchAt) / 0.14
	local drawnPose = pose
	if fk > 0 and flinchAmp > 0 then
		drawnPose = table.clone(pose)
		local n = pose.Neck
		drawnPose.Neck = (if typeof(n) == "Vector3" then n else Vector3.zero) + Vector3.new(flinchAmp * fk, 0, 0)
	end
	local drawn: { [string]: CFrame } = {}
	local BR = Ctx.BossRig
	if BR and BR.transforms and next(drawnPose) then
		local ok, tf = pcall(BR.transforms, drawnPose)
		if ok and type(tf) == "table" then
			drawn = tf
		else
			Ctx.warnOnce("BossView.transforms", tf)
		end
	end
	if r then
		if r.model.Parent ~= folder then
			r.model.Parent = folder
		end
		r.root.CFrame = pivot * r.rootRest
		for name, m in r.motors do
			local cf = drawn[name]
			m.Transform = if cf then cf else CFrame.identity
		end
		setFx(state, attack, gloves)
	end
	local col = collider
	if col then
		col.CFrame = HudMath.yawOnly(pivot) * CFrame.new(0, 5.5, -2)
		col.CanCollide = state ~= "KO"
	end

	local liveState = root:GetAttribute("BossState")
	local liveAttack = root:GetAttribute("Attack")
	Ctx.boss = {
		pivot = pivot,
		state = state,
		attack = attack,
		liveState = liveState,
		gassed = liveState == "GASSED",
		suction = liveAttack == "Suction" and liveState ~= "ROAM" and liveState ~= "GASSED" and liveState ~= "RECOVER",
		guard = liveState == "GUARD",
		boxes = boxes,
		folder = hitFolder,
		model = r and r.model,
		tele = tele and tele.area,
		teleAttack = tele and tele.attack,
		teleEnds = tele and tele.endsAt,
	}
	updateTelegraph(root, now)
	updateShock(root, now)
	updateTargetMarker(root)
end

function BossView.Start()
	local f = Instance.new("Folder")
	f.Name = "KOVClient"
	f.Parent = workspace
	folder = f
	local hf = Instance.new("Folder")
	hf.Name = "BossHit"
	hf.Parent = workspace
	hitFolder = hf

	local c = Instance.new("Part")
	c.Name = "BossCollider"
	c.Anchored = true
	c.CanCollide = true
	c.CanQuery = false
	c.CanTouch = false
	c.Transparency = 1
	c.Size = Vector3.new(12, 11, 22)
	c.CFrame = CFrame.new(0, -500, 0)
	c.Parent = f
	collider = c

	-- the fallback at once (contract §5.3), the mesh when the server's Assets folder says so
	task.spawn(function()
		local ok, r = pcall(buildRig, fallbackSource(), "fallback")
		if ok and r then
			if not rig then
				setRig(r)
			end
		else
			Ctx.warnOnce("BossView.fallback", r)
		end
		watchMesh()
	end)

	RunService.PreSimulation:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			Ctx.warnOnce("BossView.step", err)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(updateBagged)
		if not ok then
			Ctx.warnOnce("BossView.bagged", err)
		end
	end)
end

return BossView
