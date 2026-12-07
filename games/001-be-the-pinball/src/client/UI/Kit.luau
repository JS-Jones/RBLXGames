--!strict
--[[
	UI.Kit: themed building blocks on top of Lib.HudKit, using only Theme.UI tokens (style.md "UI look").

	Kit.screen(name, order, ignoreInset?): ScreenGui
	Kit.text(parent, text, props?, opts?): TextLabel        -- opts { size = max px, body = GothamBold, stroke = px, color }
	Kit.corner(inst, px?) / Kit.round(inst)                  -- radius in px, or fully round
	Kit.stroke(inst, color, thickness, transparency?)
	Kit.pad(inst, px)
	Kit.panel(parent, props?): Frame                         -- Panel colour, 2 px Bone stroke at T 0.55, radius 16
	Kit.button(parent, text, onClick, style?, props?): TextButton
		style: "Accent" | "Secondary" | "Social" | "Danger" | "Dark" | "Lantern"; ≥ 48 px; tap sound + AFK input
	Kit.glow(gui): () -> ()                                  -- the "newly unlocked" pulsing Glow stroke; returns stop
	Kit.bar(parent, props?, fill?): (Frame, (number) -> ())  -- a rounded progress bar and its setter (0..1)
	Kit.fossil(parent, size, props?): Frame                  -- the Fossil glyph (two circles and a bar)
	Kit.viewport(parent, model, props?): ViewportFrame?      -- a framed, static 3D view of a model (nil model = nil)
	Kit.models(): any?                                       -- ReplicatedStorage.Shared.Models, if it exists
	Kit.list(parent, padding, horizontal): UIListLayout      -- centred, LayoutOrder-sorted
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local HudKit = require(Lib:WaitForChild("HudKit"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Audio)

local UI = Theme.UI
local C = UI.Colors

local Kit = {}

-- a cool moonlit fill for model previews (round-1 F14; the old grey-green washed the tier colours out)
local VIEWPORT_AMBIENT = Color3.fromRGB(150, 160, 180)
Kit.UI = UI
Kit.C = C

function Kit.screen(name: string, order: number, ignoreInset: boolean?): ScreenGui
	local existing = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if existing then
		local old = existing:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local gui = HudKit.screen(name)
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.IgnoreGuiInset = ignoreInset == true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

function Kit.corner(inst: Instance, px: number?): UICorner
	local c = inst:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or UI.Radius.Card)
	c.Parent = inst
	return c
end

function Kit.round(inst: Instance): UICorner
	local c = inst:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = inst
	return c
end

function Kit.stroke(inst: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	if inst:IsA("GuiButton") or inst:IsA("Frame") or inst:IsA("ImageLabel") or inst:IsA("CanvasGroup") then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = inst
	return s
end

function Kit.pad(inst: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = inst
end

local function apply(inst: Instance, props: { [string]: any }?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

export type TextOpts = { size: number?, body: boolean?, stroke: number?, color: Color3?, strokeColor: Color3? }

function Kit.text(parent: Instance, text: string, props: { [string]: any }?, opts: TextOpts?): TextLabel
	local o = opts or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = if o.body then UI.FontBody else UI.Font
	l.TextColor3 = o.color or C.Text
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	l.BorderSizePixel = 0
	local s = Instance.new("UIStroke")
	s.Color = o.strokeColor or C.TextStroke
	s.Thickness = o.stroke or UI.Stroke.Text
	s.Transparency = 0.1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = l
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = math.clamp(math.floor(o.size or UI.TextSize.Body), 8, 100) -- TextScaled caps at 100 px
	tc.MinTextSize = 8
	tc.Parent = l
	apply(l, props)
	l.Parent = parent
	return l
end

function Kit.panel(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = C.Panel
	f.BackgroundTransparency = UI.PanelTransparency
	f.BorderSizePixel = 0
	Kit.corner(f, UI.Radius.Panel)
	Kit.stroke(f, C.PanelStroke, UI.Stroke.Panel, UI.PanelStrokeTransparency)
	apply(f, props)
	f.Parent = parent
	return f
end

local STYLES: { [string]: { bg: Color3, fg: Color3 } } = {
	Accent = { bg = C.Accent, fg = C.AccentText },
	Secondary = { bg = C.Secondary, fg = C.SecondaryText },
	Social = { bg = C.Social, fg = C.SocialText },
	Danger = { bg = C.Danger, fg = C.SocialText },
	Dark = { bg = C.PanelLight, fg = C.Text },
	Lantern = { bg = C.Lantern, fg = C.SecondaryText },
}

function Kit.button(
	parent: Instance,
	text: string,
	onClick: () -> (),
	style: string?,
	props: { [string]: any }?
): TextButton
	local st = STYLES[style or "Accent"] or STYLES.Accent
	local b = HudKit.button(parent, text, function()
		Audio.Ui("Tap")
		Ctx.input()
		local ok, err = pcall(onClick)
		if not ok then
			Ctx.warnOnce("button:" .. text, "button handler failed: " .. tostring(err))
		end
	end)
	b.BackgroundColor3 = st.bg
	b.TextColor3 = st.fg
	b.Font = UI.Font
	b.AutoButtonColor = true
	b.Selectable = true
	b.Size = UDim2.new(1, 0, 0, UI.Sizes.MinTouch)
	Kit.corner(b, UI.Radius.Button)
	local sc = b:FindFirstChildOfClass("UISizeConstraint")
	if sc then
		sc.MinSize = Vector2.new(UI.Sizes.MinTouch, UI.Sizes.MinTouch)
	end
	Kit.stroke(b, C.TextStroke, UI.Stroke.Button, 0.2)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 30
	tc.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	apply(b, props)
	return b
end

function Kit.glow(gui: GuiObject): () -> ()
	local s = Kit.stroke(gui, C.Accent, 3, 0)
	s.Name = "NewGlow"
	local alive = true
	task.spawn(function()
		while alive and s.Parent do
			local t1 = TweenService:Create(s, TweenInfo.new(UI.Motion.GlowPulse / 2, Enum.EasingStyle.Sine), { Thickness = 6 })
			t1:Play()
			t1.Completed:Wait()
			if not alive or not s.Parent then
				break
			end
			local t2 = TweenService:Create(s, TweenInfo.new(UI.Motion.GlowPulse / 2, Enum.EasingStyle.Sine), { Thickness = 3 })
			t2:Play()
			t2.Completed:Wait()
		end
	end)
	return function()
		alive = false
		s:Destroy()
	end
end

function Kit.bar(parent: Instance, props: { [string]: any }?, fillColor: Color3?): (Frame, (number) -> ())
	local back = Instance.new("Frame")
	back.BackgroundColor3 = C.Panel
	back.BorderSizePixel = 0
	back.Size = UDim2.new(1, 0, 0, UI.Sizes.NextGoalBar)
	Kit.round(back)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = fillColor or C.Accent
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Kit.round(fill)
	fill.Parent = back
	apply(back, props)
	back.Parent = parent
	local function set(v: number)
		local f = math.clamp(if v == v then v else 0, 0, 1)
		fill.Visible = f > 0.001
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(f, 1) }):Play()
	end
	return back, set
end

function Kit.fossil(parent: Instance, size: number, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.Name = "Fossil"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(size, size)
	local function part(pos: UDim2, sz: UDim2, round: boolean)
		local p = Instance.new("Frame")
		p.BackgroundColor3 = C.Fossil
		p.BorderSizePixel = 0
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = pos
		p.Size = sz
		if round then
			Kit.round(p)
		else
			Kit.corner(p, 2)
		end
		local s = Instance.new("UIStroke")
		s.Color = C.TextStroke
		s.Thickness = 1.5
		s.Transparency = 0.2
		s.Parent = p
		p.Parent = f
	end
	part(UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.7, 0.26), false)
	part(UDim2.fromScale(0.18, 0.5), UDim2.fromScale(0.36, 0.36), true)
	part(UDim2.fromScale(0.82, 0.5), UDim2.fromScale(0.36, 0.36), true)
	f.Rotation = -30
	apply(f, props)
	f.Parent = parent
	return f
end

local modelsMod: any = nil
local modelsTried = false
function Kit.models(): any?
	if modelsMod then
		return modelsMod
	end
	local m = Shared:FindFirstChild("Models")
	if not m then
		return nil
	end
	if modelsTried then
		return nil
	end
	modelsTried = true
	local ok, result = pcall(require, m)
	if ok and type(result) == "table" then
		modelsMod = result
		return result
	end
	Ctx.warnOnce("models", "Models unavailable for UI previews: " .. tostring(result))
	return nil
end

-- Builds a model with Models.<builder>(...) in a pcall. Returns nil on any failure (the caller shows a fallback).
function Kit.build(builder: string, ...: any): Model?
	local M = Kit.models()
	if not M or type(M[builder]) ~= "function" then
		return nil
	end
	local ok, model = pcall(M[builder], ...)
	if ok and typeof(model) == "Instance" and model:IsA("Model") then
		return model
	end
	return nil
end

function Kit.call(fnName: string, ...: any): boolean
	local M = Kit.models()
	if not M or type(M[fnName]) ~= "function" then
		return false
	end
	local ok = pcall(M[fnName], ...)
	return ok
end

function Kit.viewport(parent: Instance, model: Model?, props: { [string]: any }?, yaw: number?): ViewportFrame?
	if not model then
		return nil
	end
	local vf = Instance.new("ViewportFrame")
	vf.BackgroundTransparency = 1
	vf.Size = UDim2.fromScale(1, 1)
	vf.LightColor = C.Text
	vf.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vf.Ambient = VIEWPORT_AMBIENT
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Light") or d:IsA("Script") then
			d:Destroy()
		end
	end
	-- centre the bounding box on the origin, then turn it toward the camera (models face -Z)
	pcall(function()
		local bb = model:GetBoundingBox()
		model:PivotTo(CFrame.Angles(0, math.rad(yaw or 35), 0) * (bb:Inverse() * model:GetPivot()))
	end)
	model.Parent = vf
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local cf, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) * 0.6 + 0.1
	local dist = radius / math.tan(math.rad(15)) * 1.05
	local center = cf.Position
	cam.CFrame = CFrame.lookAt(center + Vector3.new(0, radius * 0.35, dist), center)
	cam.Parent = vf
	vf.CurrentCamera = cam
	apply(vf, props)
	vf.Parent = parent
	return vf
end

function Kit.list(parent: Instance, padding: number, horizontal: boolean): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding)
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

return Kit
