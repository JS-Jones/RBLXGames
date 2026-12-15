--!strict
--[[
	Preview: 3D shop previews in ViewportFrames (ui-engineer; GDD §14 "tiles show a 3D turntable preview; the preview
	shows the full bird + hat + trail"). Client only. Models come from Shared.Models (world-builder) under pcall:
	  bird / hat  Models.Pigeon.build(birdKey, hatKey) (world-builder API); when a build ignores the keys, the bird
	              is tinted with item.look.color and a simple part hat (brim + crown in look.color) is added
	  turret      Models.Turret.build({ skin = id }), tinted with look.color when the skin isn't known
	  shell       a ball in look.color (look.color2 = a stripe)
	  trail/poof  ViewportFrames can't draw Trails or particles: a 2D gradient streak (trail) or a looping 2D
	              burst of dots (poof) in look colours over the bird
	Every failure falls back to a colour swatch, never an error.

	Preview.new(parent, props?): View            View = { frame, vp, show(spec), spin(on), destroy() }
		spec = { kind, id, look?, bird?, birdLook?, hat?, hatLook? }   (bird/hat = the player's equipped ones)
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Preview = {}

type Map = { [string]: any }

local C = Ctx.Theme.Colors

local modelsMod: any = nil
local function models(): any
	if modelsMod == nil then
		local m = Ctx.Shared:FindFirstChild("Models")
		modelsMod = false
		if m then
			local ok, res = pcall(require, m)
			if ok and type(res) == "table" then
				modelsMod = res
			end
		end
	end
	return if modelsMod then modelsMod else nil
end

local function colorOf(look: any, key: string, default: Color3): Color3
	if type(look) == "table" and typeof(look[key]) == "Color3" then
		return look[key]
	end
	return default
end

local function anchorAll(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("Beam") then
			d.Enabled = false
		end
	end
end

local function part(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- a simple hat on the Head when the model builder doesn't place hats yet
local HAT_HEIGHT: { [string]: number } = {
	TopHat = 1.6,
	ChefHat = 1.4,
	PartyHat = 1.5,
	MindHelmet = 0.7,
	VikingHelmet = 0.8,
	RoyalCrown = 0.8,
	ArmyBeret = 0.35,
	VipBeret = 0.35,
	PilotCap = 0.5,
	CowboyHat = 0.7,
}
local function addHat(m: Model, hat: string, look: any)
	local head = m:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local c1 = colorOf(look, "color", C.ArmyOlive)
	local c2 = colorOf(look, "color2", c1)
	local h = HAT_HEIGHT[hat] or 0.7
	local top = head.CFrame * CFrame.new(0, head.Size.Y * 0.42, 0)
	local folder = Instance.new("Model")
	folder.Name = "Hat"
	folder.Parent = m
	local brimR = if hat == "CowboyHat" or hat == "TopHat" then 2.3 else 1.7
	if hat == "PartyHat" then
		local cone = part(folder, Enum.PartType.Ball, Vector3.new(1.2, h * 1.6, 1.2), top * CFrame.new(0, h * 0.5, 0), c1)
		cone.Name = "Crown"
		part(folder, Enum.PartType.Ball, Vector3.one * 0.45, top * CFrame.new(0, h * 1.25, 0), c2)
		return
	end
	if hat == "ArmyBeret" or hat == "VipBeret" or hat == "MindHelmet" or hat == "VikingHelmet" then
		part(folder, Enum.PartType.Ball, Vector3.new(2.1, h * 2, 2.1), top * CFrame.new(0, 0, 0), c1)
		if hat == "VikingHelmet" then
			part(folder, Enum.PartType.Ball, Vector3.new(0.4, 1.2, 0.4), top * CFrame.new(-1.1, 0.5, 0) * CFrame.Angles(0, 0, 0.6), c2)
			part(folder, Enum.PartType.Ball, Vector3.new(0.4, 1.2, 0.4), top * CFrame.new(1.1, 0.5, 0) * CFrame.Angles(0, 0, -0.6), c2)
		elseif hat == "MindHelmet" then
			part(folder, Enum.PartType.Cylinder, Vector3.new(1.0, 0.12, 0.12), top * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.pi / 2), c2)
			part(folder, Enum.PartType.Ball, Vector3.one * 0.5, top * CFrame.new(0, 1.45, 0), C.BrainMagenta)
		end
		return
	end
	part(folder, Enum.PartType.Cylinder, Vector3.new(0.18, brimR * 2, brimR * 2), top * CFrame.Angles(0, 0, math.pi / 2), c2)
	local crown = part(folder, Enum.PartType.Cylinder, Vector3.new(h, 1.6, 1.6), top * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), c1)
	crown.Name = "Crown"
	if hat == "RoyalCrown" then
		for i = 0, 4 do
			local a = i * math.pi * 2 / 5
			part(folder, Enum.PartType.Ball, Vector3.one * 0.35, top * CFrame.new(0.8 * math.cos(a), h + 0.1, 0.8 * math.sin(a)), c2)
		end
	end
end

local function buildBird(bird: string?, birdLook: any, hat: string?, hatLook: any): Model?
	local M = models()
	local P = M and M.Pigeon
	if not P then
		return nil
	end
	local m: Model? = nil
	local ok, res = pcall(P.build, bird or "CityPigeon", hat)
	if ok and typeof(res) == "Instance" and res:IsA("Model") then
		m = res
	else
		local ok2, res2 = pcall(P.build, { skin = bird, anchored = true, trail = false })
		if ok2 and typeof(res2) == "Instance" and res2:IsA("Model") then
			m = res2
		end
	end
	if not m then
		return nil
	end
	local model = m :: Model
	-- the builder doesn't know this bird yet: tint the feathers with the item colour
	local skins = Ctx.Theme.Pigeon and Ctx.Theme.Pigeon.Skins
	local known = type(skins) == "table" and bird ~= nil and skins[bird] ~= nil
	local tagged = model:GetAttribute("Bird") == bird
	if bird and not known and not tagged and type(birdLook) == "table" and typeof(birdLook.color) == "Color3" then
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") or (d:IsA("BasePart") and (d.Name == "Body" or d.Name == "Head")) then
				d.Color = birdLook.color
			elseif d:IsA("BasePart") and (d.Name == "WingL" or d.Name == "WingR" or d.Name == "Tail") then
				d.Color = colorOf(birdLook, "color2", birdLook.color)
			end
		end
	end
	if hat and hat ~= "" and hat ~= "NoHat" and model:GetAttribute("Hat") ~= hat and not model:FindFirstChild("Hat", true) then
		pcall(addHat, model, hat, hatLook)
	end
	return model
end

local function buildTurret(id: string, look: any): Model?
	local M = models()
	local T = M and M.Turret
	if not T then
		return nil
	end
	local ok, res = pcall(T.build, { skin = id, anchored = true })
	if not (ok and typeof(res) == "Instance" and res:IsA("Model")) then
		return nil
	end
	local model = res :: Model
	if model:GetAttribute("Skin") ~= id and type(look) == "table" and typeof(look.color) == "Color3" then
		local c2 = colorOf(look, "color2", look.color)
		local i = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon then
				i += 1
				d.Color = if i % 3 == 0 then c2 else look.color
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
		end
	end
	return model
end

local function buildShell(look: any): Model
	local m = Instance.new("Model")
	m.Name = "Shell"
	local c1 = colorOf(look, "color", C.SplatWhite)
	local ball = part(m, Enum.PartType.Ball, Vector3.one * 3, CFrame.new(0, 1.5, 0), c1)
	ball.Name = "Ball"
	if type(look) == "table" and typeof(look.color2) == "Color3" then
		part(m, Enum.PartType.Cylinder, Vector3.new(0.5, 3.08, 3.08), CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, 0.5), look.color2)
	end
	m.PrimaryPart = ball
	return m
end

local function frameCamera(cam: Camera, m: Model)
	local cf, size = m:GetBoundingBox()
	local r = math.max(size.Magnitude / 2, 1)
	local dist = r / math.tan(math.rad(cam.FieldOfView / 2)) * 1.05
	local dir = Vector3.new(0.55, 0.3, -1).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
end

function Preview.new(parent: Instance, props: Map?): Map
	local frame = Instance.new("Frame")
	frame.Name = "Preview"
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	if props then
		for k, v in props do
			(frame :: any)[k] = v
		end
	end
	frame.Parent = parent

	local streak = Instance.new("Frame")
	streak.Name = "Streak"
	streak.AnchorPoint = Vector2.new(0.5, 0.5)
	streak.Position = UDim2.fromScale(0.5, 0.55)
	streak.Size = UDim2.fromScale(1.2, 0.16)
	streak.Rotation = -12
	streak.BorderSizePixel = 0
	streak.BackgroundColor3 = C.White
	streak.Visible = false
	streak.Parent = frame
	Style.corner(streak, 30)
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.1),
		NumberSequenceKeypoint.new(1, 0.8),
	})
	grad.Parent = streak

	local vp = Instance.new("ViewportFrame")
	vp.Name = "VP"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(150, 150, 165)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.8)
	vp.ZIndex = 2
	vp.Parent = frame
	local cam = Instance.new("Camera")
	cam.FieldOfView = 28
	cam.Parent = vp
	vp.CurrentCamera = cam
	local world = Instance.new("WorldModel")
	world.Parent = vp

	local swatch = Instance.new("Frame")
	swatch.Name = "Swatch"
	swatch.AnchorPoint = Vector2.new(0.5, 0.5)
	swatch.Position = UDim2.fromScale(0.5, 0.5)
	swatch.Size = UDim2.fromScale(0.5, 0.5)
	swatch.SizeConstraint = Enum.SizeConstraint.RelativeYY
	swatch.BorderSizePixel = 0
	swatch.Visible = false
	swatch.Parent = frame
	Style.round(swatch)
	Style.stroke(swatch, C.Ink, 3)

	local burst = Instance.new("Frame")
	burst.Name = "Burst"
	burst.BackgroundTransparency = 1
	burst.Size = UDim2.fromScale(1, 1)
	burst.ZIndex = 3
	burst.Parent = frame

	local view: Map = { frame = frame, vp = vp }
	local model: Model? = nil
	local base = CFrame.new()
	local spinning = false
	local angle = 0
	local poofLook: any = nil
	local poofAt = 0
	local conn: RBXScriptConnection? = nil

	local function clear()
		if model then
			model:Destroy()
			model = nil
		end
		for _, ch in burst:GetChildren() do
			ch:Destroy()
		end
		streak.Visible = false
		swatch.Visible = false
		poofLook = nil
	end

	local function doPoof()
		local look = poofLook
		if not look then
			return
		end
		local colors = { colorOf(look, "color", C.SplatWhite), colorOf(look, "color2", C.White), C.White }
		if model then
			vp.ImageTransparency = 1
			task.delay(0.55, function()
				vp.ImageTransparency = 0
			end)
		end
		for i = 1, 14 do
			local d = Instance.new("Frame")
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.fromScale(0.5, 0.5)
			d.Size = UDim2.fromScale(0.07, 0.07)
			d.SizeConstraint = Enum.SizeConstraint.RelativeYY
			d.BorderSizePixel = 0
			d.BackgroundColor3 = colors[(i % #colors) + 1]
			d.ZIndex = 3
			Style.round(d)
			d.Parent = burst
			local a = (i / 14) * math.pi * 2 + math.random() * 0.3
			local r = 0.28 + math.random() * 0.14
			TweenService:Create(d, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r),
				BackgroundTransparency = 1,
			}):Play()
			task.delay(0.65, function()
				d:Destroy()
			end)
		end
	end

	function view.show(spec: Map)
		clear()
		local kind = spec.kind
		local look = spec.look
		local m: Model? = nil
		local ok, err = pcall(function()
			if kind == "bird" then
				m = buildBird(spec.id, look, spec.hat, spec.hatLook)
			elseif kind == "hat" then
				m = buildBird(spec.bird, spec.birdLook, spec.id, look)
			elseif kind == "trail" or kind == "poof" then
				m = buildBird(spec.bird, spec.birdLook, spec.hat, spec.hatLook)
			elseif kind == "turret" then
				m = buildTurret(spec.id, look)
			elseif kind == "shell" then
				m = buildShell(look)
			end
		end)
		if not ok then
			Ctx.warnOnce("Preview " .. tostring(kind), err)
		end
		if kind == "trail" then
			streak.Visible = true
			grad.Color = ColorSequence.new(colorOf(look, "color", C.BrainMagenta), colorOf(look, "color2", C.White))
		elseif kind == "poof" then
			poofLook = look or {}
			poofAt = os.clock() + 0.4
		end
		if m then
			local mm = m :: Model
			anchorAll(mm)
			mm:PivotTo(CFrame.new())
			mm.Parent = world
			model = mm
			base = mm:GetPivot()
			frameCamera(cam, mm)
			if kind == "trail" then
				mm:PivotTo(base * CFrame.Angles(0, math.rad(-60), 0))
			end
		elseif kind ~= "poof" then
			swatch.Visible = true
			swatch.BackgroundColor3 = colorOf(look, "color", C.PigeonSlate)
		end
		angle = 0
	end

	function view.spin(on: boolean)
		spinning = on
		if on and not conn then
			conn = RunService.RenderStepped:Connect(function(dt: number)
				if not frame.Visible or not frame.Parent then
					return
				end
				local mm = model
				if mm and streak.Visible == false then
					angle += dt * 0.9
					mm:PivotTo(base * CFrame.Angles(0, angle, 0))
				end
				if streak.Visible then
					grad.Offset = Vector2.new(((os.clock() * 0.8) % 2) - 1, 0)
				end
				if poofLook and os.clock() >= poofAt then
					poofAt = os.clock() + 2.2
					doPoof()
				end
			end)
		elseif not on and conn then
			conn:Disconnect()
			conn = nil
		end
	end

	function view.destroy()
		view.spin(false)
		clear()
		frame:Destroy()
	end

	return view
end

return Preview
