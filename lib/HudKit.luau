--!strict
--[[
	Lib.HudKit: quick, consistent, mobile-friendly UI building blocks (client).

	HudKit.SetTheme({ font = Enum.Font.GothamBold, text = Color3, panel = Color3, accent = Color3,
	                   radius = 12, stroke = Color3?, panelTransparency = 0.15 })
	HudKit.screen(name): ScreenGui                       -- ResetOnSpawn = false, under PlayerGui
	HudKit.panel(parent, props?): Frame                  -- rounded, themed, with optional UIStroke
	HudKit.label(parent, text, props?): TextLabel        -- TextScaled, themed
	HudKit.button(parent, text, onClick, props?): TextButton   -- ≥ 44 px, press animation
	HudKit.list(parent, padding?, horizontal?): UIListLayout
	HudKit.pop(guiObject, scale?)                        -- a quick "boing" for feedback
	HudKit.toast(screen, text, seconds?, color?)         -- a temporary message at the top centre
	HudKit.flash(screen, color, seconds?)                -- a full-screen colour flash
	HudKit.floatText(screen, worldPos, text, color?)     -- a number or text pop-up that rises from a world position

	Additions (Standard Game Kit feedback; all optional, client only):
	HudKit.corner(inst, radius?) / HudKit.stroke(inst, color?, thickness?, transparency?)   -- themed decorations
	HudKit.floatScreen(screen, pos: Vector2, text, color?, size?)   -- floatText from a screen point (px)
	HudKit.banner(screen, text, color?, seconds?, sub?)  -- a big centre banner that pops in and fades out
	HudKit.countUp(label, from, to, seconds?, fmt?)      -- animates label.Text from one number to another
	HudKit.shake(amplitude?, seconds?)                   -- camera shake (studs, decays); stacks by max amplitude
	HudKit.confetti(screen, count?, colors?)             -- falling confetti squares
	HudKit.bar(parent, props?, fillColor?): (Frame, (fraction: number) -> ())   -- a rounded progress bar + setter
	HudKit.pulse(obj, color?): () -> ()                  -- a pulsing UIStroke glow; returns stop()

	props tables set any properties on the created instance (Position, Size, AnchorPoint...).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local HudKit = {}

local theme = {
	font = Enum.Font.GothamBold,
	text = Color3.fromRGB(245, 245, 250),
	panel = Color3.fromRGB(25, 25, 35),
	accent = Color3.fromRGB(255, 200, 60),
	radius = 12,
	stroke = Color3.fromRGB(0, 0, 0) :: Color3?,
	panelTransparency = 0.15,
}

function HudKit.SetTheme(t: { [string]: any })
	for k, v in t do
		(theme :: any)[k] = v
	end
end

local function apply(inst: Instance, props: { [string]: any }?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or theme.radius)
	c.Parent = parent
end

function HudKit.screen(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function HudKit.panel(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = theme.panel
	f.BackgroundTransparency = theme.panelTransparency
	f.BorderSizePixel = 0
	corner(f)
	if theme.stroke then
		local s = Instance.new("UIStroke")
		s.Color = theme.stroke :: Color3
		s.Thickness = 2
		s.Transparency = 0.3
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	apply(f, props)
	f.Parent = parent
	return f
end

function HudKit.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = theme.font
	l.TextColor3 = theme.text
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Transparency = 0.4
	s.Parent = l
	apply(l, props)
	l.Parent = parent
	return l
end

function HudKit.pop(obj: GuiObject, scale: number?)
	local uiScale = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	uiScale.Parent = obj
	uiScale.Scale = scale or 1.15
	TweenService:Create(uiScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function HudKit.button(parent: Instance, text: string, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = theme.accent
	b.Font = theme.font
	b.TextColor3 = theme.panel
	b.TextScaled = true
	b.Text = text
	b.Size = UDim2.new(0, 160, 0, 52)
	corner(b)
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(44, 44)
	c.Parent = b
	apply(b, props)
	b.Activated:Connect(function()
		HudKit.pop(b, 0.9)
		onClick()
	end)
	b.Parent = parent
	return b
end

function HudKit.list(parent: Instance, padding: number?, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 8)
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function HudKit.toast(screen: ScreenGui, text: string, seconds: number?, color: Color3?)
	local p = HudKit.panel(screen, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.new(0.5, 0, 0, 48),
	})
	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(520, 48)
	c.Parent = p
	HudKit.label(p, text, { TextColor3 = color or theme.text, Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4) })
	HudKit.pop(p)
	task.delay(seconds or 2.5, function()
		local t = TweenService:Create(p, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		p:Destroy()
	end)
end

function HudKit.flash(screen: ScreenGui, color: Color3, seconds: number?)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.4
	f.BorderSizePixel = 0
	f.ZIndex = 50
	f.Parent = screen
	local t = TweenService:Create(f, TweenInfo.new(seconds or 0.4), { BackgroundTransparency = 1 })
	t.Completed:Once(function()
		f:Destroy()
	end)
	t:Play()
end

function HudKit.floatText(screen: ScreenGui, worldPos: Vector3, text: string, color: Color3?)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(worldPos)
	if not onScreen then
		return
	end
	local l = HudKit.label(screen, text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(point.X, point.Y),
		Size = UDim2.fromOffset(160, 40),
		TextColor3 = color or theme.accent,
		ZIndex = 40,
	})
	local t = TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad), {
		Position = UDim2.fromOffset(point.X, point.Y - 70),
		TextTransparency = 1,
	})
	t.Completed:Once(function()
		l:Destroy()
	end)
	t:Play()
end

function HudKit.corner(inst: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or theme.radius)
	c.Parent = inst
	return c
end

function HudKit.stroke(inst: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or theme.stroke or Color3.new(0, 0, 0)
	s.Thickness = thickness or 2
	s.Transparency = transparency or 0.2
	s.ApplyStrokeMode = if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")
		then Enum.ApplyStrokeMode.Border
		else Enum.ApplyStrokeMode.Contextual
	s.Parent = inst
	return s
end

function HudKit.floatScreen(screen: ScreenGui, pos: Vector2, text: string, color: Color3?, size: number?)
	local h = size or 40
	local l = HudKit.label(screen, text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(pos.X, pos.Y),
		Size = UDim2.fromOffset(h * 4, h),
		TextColor3 = color or theme.accent,
		ZIndex = 40,
	})
	HudKit.pop(l, 1.4)
	local t = TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad), {
		Position = UDim2.fromOffset(pos.X, pos.Y - h * 1.8),
		TextTransparency = 1,
	})
	t.Completed:Once(function()
		l:Destroy()
	end)
	t:Play()
end

function HudKit.banner(screen: ScreenGui, text: string, color: Color3?, seconds: number?, sub: string?)
	local holder = Instance.new("Frame")
	holder.Name = "Banner"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.36)
	holder.Size = UDim2.fromScale(0.8, 0.16)
	holder.ZIndex = 30
	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(900, 150)
	c.Parent = holder
	local main = HudKit.label(holder, text, {
		Size = UDim2.fromScale(1, if sub then 0.68 else 1),
		TextColor3 = color or theme.accent,
		ZIndex = 31,
	})
	local stroke = main:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = 3
		stroke.Transparency = 0
	end
	local subLabel: TextLabel? = nil
	if sub then
		subLabel = HudKit.label(holder, sub, {
			Position = UDim2.fromScale(0.1, 0.7),
			Size = UDim2.fromScale(0.8, 0.3),
			ZIndex = 31,
		})
	end
	holder.Parent = screen
	HudKit.pop(holder, 1.6)
	task.delay(seconds or 1.4, function()
		if not holder.Parent then
			return
		end
		local info = TweenInfo.new(0.35)
		TweenService:Create(main, info, { TextTransparency = 1 }):Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
		local sl = subLabel
		if sl then
			TweenService:Create(sl, info, { TextTransparency = 1 }):Play()
		end
		task.wait(0.4)
		holder:Destroy()
	end)
end

function HudKit.countUp(label: TextLabel, from: number, to: number, seconds: number?, fmt: ((number) -> string)?)
	local f = fmt or function(n: number): string
		return tostring(math.floor(n + 0.5))
	end
	local dur = math.max(seconds or 0.6, 0.01)
	local t0 = os.clock()
	label.Text = f(from)
	task.spawn(function()
		while label.Parent do
			local a = math.clamp((os.clock() - t0) / dur, 0, 1)
			local e = 1 - (1 - a) * (1 - a)
			label.Text = f(from + (to - from) * e)
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

local shakeAmp = 0
local shakeUntil = 0
local shakeLen = 0.3
local shakeBound = false

function HudKit.shake(amplitude: number?, seconds: number?)
	local amp = amplitude or 0.6
	local len = seconds or 0.3
	local now = os.clock()
	local remaining = if now < shakeUntil then shakeAmp * (shakeUntil - now) / shakeLen else 0
	if amp >= remaining then
		shakeAmp = amp
		shakeLen = len
		shakeUntil = now + len
	end
	if shakeBound then
		return
	end
	shakeBound = true
	RunService:BindToRenderStep("HudKitShake", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock()
		local camera = workspace.CurrentCamera
		if t >= shakeUntil or not camera then
			RunService:UnbindFromRenderStep("HudKitShake")
			shakeBound = false
			return
		end
		local a = shakeAmp * (shakeUntil - t) / shakeLen
		local rx = (math.noise(t * 25, 0.3) * 2) * a
		local ry = (math.noise(0.7, t * 25) * 2) * a
		camera.CFrame = camera.CFrame * CFrame.new(rx * 0.5, ry * 0.5, 0) * CFrame.Angles(ry * 0.02, rx * 0.02, 0)
	end)
end

function HudKit.confetti(screen: ScreenGui, count: number?, colors: { Color3 }?)
	local palette = colors or { theme.accent, Color3.fromRGB(64, 200, 255), Color3.fromRGB(255, 84, 140), Color3.fromRGB(88, 226, 120) }
	local rng = Random.new()
	for i = 1, count or 40 do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = palette[(i % #palette) + 1]
		local s = rng:NextInteger(8, 16)
		f.Size = UDim2.fromOffset(s, s * rng:NextNumber(0.5, 1.2))
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = rng:NextNumber(0.05, 0.95)
		f.Position = UDim2.new(x, 0, -0.05, 0)
		f.Rotation = rng:NextNumber(0, 360)
		f.ZIndex = 60
		f.Parent = screen
		local dur = rng:NextNumber(1.4, 2.4)
		local t = TweenService:Create(f, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(x + rng:NextNumber(-0.12, 0.12), 0, 1.05, 0),
			Rotation = f.Rotation + rng:NextNumber(-540, 540),
		})
		t.Completed:Once(function()
			f:Destroy()
		end)
		task.delay(rng:NextNumber(0, 0.4), function()
			t:Play()
		end)
	end
end

function HudKit.bar(parent: Instance, props: { [string]: any }?, fillColor: Color3?): (Frame, (number) -> ())
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BackgroundTransparency = 0.55
	back.BorderSizePixel = 0
	back.Size = UDim2.new(1, 0, 0, 12)
	HudKit.corner(back, 999)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = fillColor or theme.accent
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	HudKit.corner(fill, 999)
	fill.Parent = back
	apply(back, props)
	back.Parent = parent
	local function set(fraction: number)
		local f = math.clamp(if fraction ~= fraction then 0 else fraction, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(f, 1) }):Play()
	end
	return back, set
end

function HudKit.pulse(obj: GuiObject, color: Color3?): () -> ()
	local s = Instance.new("UIStroke")
	s.Name = "Pulse"
	s.Color = color or theme.accent
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
	local t = TweenService:Create(s, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Transparency = 0.85,
		Thickness = 5,
	})
	t:Play()
	return function()
		t:Cancel()
		s:Destroy()
	end
end

return HudKit
