--!strict
--[[
	Pointer (client): the tutorial's on-screen "tap here" pointer (owner 2026-12-14: "pointing out which buttons to click
	in the UI ... smoother"). One pointer at a time:
	- a big bouncing arrow with a short label, placed on the side of the target that has the most room
	- a pulsing gold ring around the target button
	- it glides to a new target (critically damped) and fades in / out instead of popping
	Targets are live GuiObjects (Hud buttons, a menu's BUY button, a shop tab ...). It sits above every menu.

	Pointer.Start()
	Pointer.set(target: GuiObject?, text: string?)   nil = hide (fades out)
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any

local Theme = Ctx.Theme
local C = Theme.Colors
local UI = Theme.UI

local Pointer = {}

local gui: ScreenGui? = nil
local holder: Frame? = nil
local glyph: TextLabel? = nil
local label: TextLabel? = nil
local ring: Frame? = nil
local ringStroke: UIStroke? = nil

local target: GuiObject? = nil
local text = ""
local alpha = 0 -- 0 hidden .. 1 shown
local pos = Vector2.zero -- the arrow tip, smoothed
local vel = Vector2.zero
local placed = false

function Pointer.set(t: GuiObject?, s: string?)
	target = t
	if s then
		text = s
	end
end

-- owner 2026-12-14 ("the helper inside the UIs is always above the actual button"): menus and the HUD use different
-- screen insets, so the pointer's own ScreenGui copies the TARGET's inset settings; then AbsolutePosition matches 1:1.
local function screenPos(g: GuiObject): Vector2
	local sg = g:FindFirstAncestorWhichIsA("ScreenGui")
	local mine = gui
	if sg and mine then
		if mine.IgnoreGuiInset ~= sg.IgnoreGuiInset then
			mine.IgnoreGuiInset = sg.IgnoreGuiInset
		end
		if mine.ScreenInsets ~= sg.ScreenInsets then
			mine.ScreenInsets = sg.ScreenInsets
		end
		if mine.SafeAreaCompatibility ~= sg.SafeAreaCompatibility then
			mine.SafeAreaCompatibility = sg.SafeAreaCompatibility
		end
	end
	return g.AbsolutePosition
end

local function visible(g: GuiObject): boolean
	if not g.Visible or not g:IsDescendantOf(game) then
		return false
	end
	local p = g.Parent
	while p and p:IsA("GuiObject") do
		if not p.Visible then
			return false
		end
		p = p.Parent
	end
	local sg = g:FindFirstAncestorWhichIsA("ScreenGui")
	return sg == nil or sg.Enabled
end

local function step(dt: number)
	local h, gl, lb, rg, st = holder, glyph, label, ring, ringStroke
	if not h or not gl or not lb or not rg or not st then
		return
	end
	local t = target
	local want = t ~= nil and visible(t)
	alpha += ((if want then 1 else 0) - alpha) * math.min(1, dt * 8)
	if alpha < 0.02 and not want then
		h.Visible = false
		rg.Visible = false
		placed = false
		return
	end
	h.Visible = true
	rg.Visible = want
	local sg = gui
	local screen = if sg then sg.AbsoluteSize else Vector2.new(1000, 600)
	local small = Widgets.small()
	local now = os.clock()
	if want and t then
		local tp, ts = screenPos(t), t.AbsoluteSize
		-- the side with the most room: below / above for wide strips, else left / right
		local cx, cy = tp.X + ts.X / 2, tp.Y + ts.Y / 2
		local room = {
			down = screen.Y - (tp.Y + ts.Y),
			up = tp.Y,
			left = tp.X,
			right = screen.X - (tp.X + ts.X),
		}
		local side = "down"
		local best = room.down * 1.15 -- prefer pointing up from below
		for k, v in room do
			if v > best then
				side, best = k, v
			end
		end
		local bounce = math.abs(math.sin(now * 5)) * (if small then 8 else 12)
		local tip: Vector2
		if side == "down" then
			tip = Vector2.new(cx, tp.Y + ts.Y + 4 + bounce)
			gl.Text, gl.Rotation = "▲", 0
		elseif side == "up" then
			tip = Vector2.new(cx, tp.Y - 4 - bounce)
			gl.Text, gl.Rotation = "▼", 0
		elseif side == "left" then
			tip = Vector2.new(tp.X - 4 - bounce, cy)
			gl.Text, gl.Rotation = "►", 0
		else
			tip = Vector2.new(tp.X + ts.X + 4 + bounce, cy)
			gl.Text, gl.Rotation = "◄", 0
		end
		if not placed then
			pos, vel, placed = tip, Vector2.zero, true
		end
		-- critically damped glide to the tip
		local w = 14
		local acc = (tip - pos) * w * w - vel * 2 * w
		vel += acc * dt
		pos += vel * dt
		local gw = if small then 44 else 60
		local lw, lh = (if small then 170 else 240), (if small then 26 else 34)
		if side == "down" then
			gl.Position = UDim2.fromOffset(pos.X - gw / 2, pos.Y)
			lb.Position = UDim2.fromOffset(pos.X - lw / 2, pos.Y + gw * 0.8)
		elseif side == "up" then
			gl.Position = UDim2.fromOffset(pos.X - gw / 2, pos.Y - gw)
			lb.Position = UDim2.fromOffset(pos.X - lw / 2, pos.Y - gw - lh)
		elseif side == "left" then
			gl.Position = UDim2.fromOffset(pos.X - gw, pos.Y - gw / 2)
			lb.Position = UDim2.fromOffset(pos.X - gw - lw, pos.Y - lh / 2)
		else
			gl.Position = UDim2.fromOffset(pos.X, pos.Y - gw / 2)
			lb.Position = UDim2.fromOffset(pos.X + gw, pos.Y - lh / 2)
		end
		-- keep the label on screen
		local lp = lb.Position
		lb.Position = UDim2.fromOffset(math.clamp(lp.X.Offset, 4, screen.X - lw - 4), math.clamp(lp.Y.Offset, 4, screen.Y - lh - 4))
		gl.Size = UDim2.fromOffset(gw, gw)
		lb.Size = UDim2.fromOffset(lw, lh)
		lb.Text = text
		lb.Visible = text ~= ""
		-- the ring hugs the target and pulses
		local pad = 6 + 3 * math.sin(now * 6)
		rg.Position = UDim2.fromOffset(tp.X - pad, tp.Y - pad)
		rg.Size = UDim2.fromOffset(ts.X + pad * 2, ts.Y + pad * 2)
		st.Transparency = 1 - alpha * (0.55 + 0.45 * math.abs(math.sin(now * 4)))
	end
	gl.TextTransparency = 1 - alpha
	gl.TextStrokeTransparency = 1 - alpha
	lb.TextTransparency = 1 - alpha
	lb.TextStrokeTransparency = 1 - alpha
end

function Pointer.Start()
	local g = Widgets.screen("MBDPointer", 90, false)
	gui = g
	local h = Instance.new("Frame")
	h.Name = "Pointer"
	h.BackgroundTransparency = 1
	h.Size = UDim2.fromScale(1, 1)
	h.Visible = false
	h.Parent = g
	holder = h
	local gl = Instance.new("TextLabel")
	gl.Name = "Glyph"
	gl.BackgroundTransparency = 1
	gl.Font = UI.Font
	gl.TextScaled = true
	gl.TextColor3 = C.Gold
	gl.TextStrokeColor3 = UI.TextStroke
	gl.Text = "▲"
	gl.ZIndex = 3
	gl.Parent = h
	glyph = gl
	local lb = Instance.new("TextLabel")
	lb.Name = "Label"
	lb.BackgroundTransparency = 1
	lb.Font = UI.Font
	lb.TextScaled = true
	lb.TextColor3 = C.Flash
	lb.TextStrokeColor3 = UI.TextStroke
	lb.ZIndex = 3
	lb.Parent = h
	label = lb
	local r = Instance.new("Frame")
	r.Name = "Ring"
	r.BackgroundTransparency = 1
	r.Visible = false
	r.ZIndex = 2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = r
	local s = Instance.new("UIStroke")
	s.Color = C.Gold
	s.Thickness = 4
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = r
	r.Parent = h
	ring = r
	ringStroke = s
	RunService.RenderStepped:Connect(step)
end

return Pointer
