--!strict
--[[
	UI.Juice: screen juice (contract 4.5). Camera effects go through TableClient (only Table/Camera writes the camera).

	Juice.Start()
	Juice.Shake(amplitude, seconds) / Juice.Punch(fovDeg, seconds) / Juice.SlowMo(scale, seconds)
	Juice.Flash(color, startTransparency?, seconds?)       -- full-screen colour flash
	Juice.EdgeGlow(color, startTransparency, seconds)       -- glowing screen edges (Ember reveal, Drain in red)
	Juice.Vignette(color, startTransparency, seconds)       -- the Shadow ink vignette (edges dark, centre clear)
	Juice.Confetti(count?, colors?)                         -- falling confetti frames (bonks, Golden)
	Juice.Float(world, text, color, opts?)                  -- a number/word pop that rises 3 studs from a world point
		opts { size = px (default 30), time = s (default 0.9), rise = studs (default 3), font = body? }
	Juice.FloatScreen(pos: Vector2, text, color, size?)     -- the same, from a screen point
	Juice.Pop(gui, scale?)                                  -- HudKit.pop
	Juice.screen: ScreenGui                                 -- the FX layer (IgnoreGuiInset = true)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local HudKit = require(Lib:WaitForChild("HudKit"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Kit = require(script.Parent.Kit)

local Juice = {}
Juice.screen = nil :: ScreenGui?

local MAX_FLOATS = 14

type Float = {
	label: TextLabel,
	world: Vector3?,
	screen: Vector2?,
	t0: number,
	time: number,
	rise: number,
}
local floats: { Float } = {}
local pool: { TextLabel } = {}
local conn: RBXScriptConnection? = nil

function Juice.Shake(amplitude: number, seconds: number)
	if amplitude > 0 then
		Ctx.tableCall("Shake", amplitude, seconds)
	end
end

function Juice.Punch(fov: number, seconds: number)
	if fov > 0 then
		Ctx.tableCall("Punch", fov, seconds)
	end
end

function Juice.SlowMo(scale: number, seconds: number)
	if scale < 1 and seconds > 0 then
		Ctx.tableCall("SetTimeScale", scale, seconds)
	end
end

function Juice.Pop(gui: GuiObject, scale: number?)
	HudKit.pop(gui, scale)
end

local function fxScreen(): ScreenGui?
	return Juice.screen
end

function Juice.Flash(color: Color3, startTransparency: number?, seconds: number?)
	local screen = fxScreen()
	if not screen then
		return
	end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = startTransparency or 0.4
	f.BorderSizePixel = 0
	f.ZIndex = 50
	f.Active = false
	f.Parent = screen
	local t = TweenService:Create(f, TweenInfo.new(seconds or 0.3, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	t.Completed:Once(function()
		f:Destroy()
	end)
	t:Play()
end

-- Four edge bands with a transparency gradient (opaque at the screen edge). thickness = fraction of the short side.
local function edges(color: Color3, startTransparency: number, seconds: number, thickness: number)
	local screen = fxScreen()
	if not screen then
		return
	end
	local group = Instance.new("CanvasGroup")
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.GroupTransparency = startTransparency
	group.ZIndex = 45
	group.Parent = screen
	local short = math.min(screen.AbsoluteSize.X, screen.AbsoluteSize.Y)
	local px = math.max(24, math.floor(short * thickness))
	local specs = {
		{ UDim2.new(1, 0, 0, px), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0, px), UDim2.new(0, 0, 1, -px), -90 },
		{ UDim2.new(0, px, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0, px, 1, 0), UDim2.new(1, -px, 0, 0), 180 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Size = s[1]
		f.Position = s[2]
		local g = Instance.new("UIGradient")
		g.Rotation = s[3]
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = group
	end
	local t = TweenService:Create(group, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		GroupTransparency = 1,
	})
	t.Completed:Once(function()
		group:Destroy()
	end)
	t:Play()
end

function Juice.EdgeGlow(color: Color3, startTransparency: number, seconds: number)
	edges(color, startTransparency, seconds, 0.12)
end

function Juice.Vignette(color: Color3, startTransparency: number, seconds: number)
	edges(color, startTransparency, seconds, 0.3)
end

function Juice.Confetti(count: number?, colors: { Color3 }?)
	local screen = fxScreen()
	if not screen then
		return
	end
	local list = colors or Theme.Fx.Confetti
	local size = screen.AbsoluteSize
	local n = math.min(count or 40, 60)
	for _ = 1, n do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = list[math.random(1, #list)]
		f.Size = UDim2.fromOffset(math.random(6, 10), math.random(10, 16))
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = math.random() * size.X
		f.Position = UDim2.fromOffset(x, -20 - math.random() * 60)
		f.Rotation = math.random(0, 360)
		f.ZIndex = 48
		f.Parent = screen
		local dur = 1.1 + math.random() * 0.8
		local t = TweenService:Create(f, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(x + (math.random() - 0.5) * 160, size.Y * (0.55 + math.random() * 0.5)),
			Rotation = f.Rotation + math.random(-540, 540),
			BackgroundTransparency = 1,
		})
		t.Completed:Once(function()
			f:Destroy()
		end)
		t:Play()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Floating pops (pooled, one RenderStepped connection while any are alive)
---------------------------------------------------------------------------------------------------------------------
local function takeLabel(): TextLabel?
	local screen = fxScreen()
	if not screen then
		return nil
	end
	local l = table.remove(pool)
	if not l then
		l = Kit.text(screen, "", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(260, 40),
			ZIndex = 40,
		}, { size = 30, stroke = Theme.UI.Stroke.TextBig })
	end
	local label = l :: TextLabel
	label.Visible = true
	label.TextTransparency = 0
	local s = label:FindFirstChildOfClass("UIStroke")
	if s then
		s.Transparency = 0.1
	end
	return label
end

local function release(l: TextLabel)
	l.Visible = false
	table.insert(pool, l)
end

local function step()
	local now = os.clock()
	local i = 1
	while i <= #floats do
		local f = floats[i]
		local a = (now - f.t0) / f.time
		if a >= 1 then
			release(f.label)
			table.remove(floats, i)
		else
			local pos: Vector2? = nil
			if f.world then
				local p, visible = Ctx.project((f.world :: Vector3) + Vector3.new(0, f.rise * a, 0))
				if visible then
					pos = p
				end
			elseif f.screen then
				pos = (f.screen :: Vector2) - Vector2.new(0, 60 * a)
			end
			if pos then
				f.label.Visible = true
				f.label.Position = UDim2.fromOffset(pos.X, pos.Y)
			else
				f.label.Visible = false
			end
			local fade = math.clamp((a - 0.55) / 0.45, 0, 1)
			f.label.TextTransparency = fade
			local s = f.label:FindFirstChildOfClass("UIStroke")
			if s then
				s.Transparency = 0.1 + 0.9 * fade
			end
			-- a quick pop-in scale
			local sc = f.label:FindFirstChildOfClass("UIScale")
			if sc then
				sc.Scale = if a < 0.12 then 0.6 + (a / 0.12) * 0.55 elseif a < 0.22 then 1.15 - ((a - 0.12) / 0.1) * 0.15 else 1
			end
			i += 1
		end
	end
	if #floats == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

type FloatOpts = { size: number?, time: number?, rise: number?, body: boolean? }

local function addFloat(world: Vector3?, screenPos: Vector2?, text: string, color: Color3, opts: FloatOpts?)
	local o = opts or {}
	if #floats >= MAX_FLOATS then
		local oldest = table.remove(floats, 1)
		if oldest then
			release(oldest.label)
		end
	end
	local l = takeLabel()
	if not l then
		return
	end
	l.Text = text
	l.TextColor3 = color
	l.Font = if o.body then Theme.UI.FontBody else Theme.UI.Font
	local px = o.size or 30
	l.Size = UDim2.fromOffset(math.max(120, px * 9), px + 8)
	local tc = l:FindFirstChildOfClass("UITextSizeConstraint")
	if tc then
		tc.MaxTextSize = px
	end
	if not l:FindFirstChildOfClass("UIScale") then
		Instance.new("UIScale").Parent = l
	end
	table.insert(floats, {
		label = l,
		world = world,
		screen = screenPos,
		t0 = os.clock(),
		time = o.time or 0.9,
		rise = o.rise or 3,
	})
	if not conn then
		conn = RunService.RenderStepped:Connect(function()
			local ok, err = pcall(step)
			if not ok then
				Ctx.warnOnce("juiceStep", tostring(err))
			end
		end)
	end
end

function Juice.Float(world: Vector3?, text: string, color: Color3, opts: FloatOpts?)
	if not world then
		return
	end
	addFloat(world, nil, text, color, opts)
end

function Juice.FloatScreen(pos: Vector2, text: string, color: Color3, opts: FloatOpts?)
	addFloat(nil, pos, text, color, opts)
end

function Juice.Start()
	Juice.screen = Kit.screen("BTP_Fx", 9, true)
end

return Juice
