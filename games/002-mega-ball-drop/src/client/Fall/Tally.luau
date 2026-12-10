--!strict
--[[
	Fall/Tally: the live tally (top centre, rolls like a ticket counter), the hits ticker under it, and the
	combo ladder on the left edge (rungs 10, 25, 50, 100, 200, 400, 800).

	Tally.Start()
	Tally.show()                    Tally.hide(delay?)
	Tally.set(value)                the target value; the label rolls toward it
	Tally.hits(n)                   the ticker ("x37 HITS")
	Tally.light(rung)               light a rung (index into FallMath.Rungs), with a pop
	Tally.slam(total, target: GuiObject?, onArrive: () -> (), lines: { string }?)   fly to centre (1.6 -> 1), then burst
	                                tickets into target; `lines` (review F5: rings threaded, HOME x3 balls) under the total
	Tally.label: TextLabel?
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI

local Tally = {}
Tally.label = nil :: TextLabel?

local gui: ScreenGui? = nil
local holder: Frame? = nil
local label: TextLabel? = nil
local linesLabel: TextLabel? = nil
local scaleObj: UIScale? = nil
local ticker: TextLabel? = nil
local ladder: Frame? = nil
local rungs: { Frame } = {}
local shown = 0
local target = 0
local visible = false
local hideToken = 0

local function rungColor(i: number): Color3
	local list = Theme.Combo
	local c = list[1].color
	for _, r in list do
		if FallMath.Rungs[i] >= r.at then
			c = r.color
		end
	end
	return c
end

local function text(parent: Instance, t: string, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = UI.Font
	l.Text = t
	l.TextColor3 = color or Theme.Colors.Flash
	l.TextScaled = true
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	l.Parent = parent
	return l
end

function Tally.Start()
	local g = Instance.new("ScreenGui")
	g.Name = "MBDTally"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 8
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g

	local h = Instance.new("Frame")
	h.Name = "Tally"
	h.BackgroundTransparency = 1
	h.AnchorPoint = Vector2.new(0.5, 0)
	h.Position = UDim2.fromScale(0.5, 0.16)
	h.Size = UDim2.new(0.5, 0, 0, 96)
	h.Visible = false
	h.Parent = g
	holder = h
	local sc = Instance.new("UIScale")
	sc.Parent = h
	scaleObj = sc
	local l = text(h, "+0", UI.TextSizes.Tally, Theme.Colors.Gold)
	l.Size = UDim2.new(1, 0, 0, 70)
	label = l
	Tally.label = l
	local t = text(h, "", UI.TextSizes.Body, Theme.Colors.Flash)
	t.Font = UI.FontBody
	t.Position = UDim2.new(0, 0, 0, 70)
	t.Size = UDim2.new(1, 0, 0, 26)
	ticker = t

	local lad = Instance.new("Frame")
	lad.Name = "ComboLadder"
	lad.BackgroundTransparency = 1
	lad.AnchorPoint = Vector2.new(0, 0.5)
	lad.Position = UDim2.new(0, 10, 0.46, 0)
	lad.Size = UDim2.new(0, 66, 0.36, 0)
	lad.Visible = false
	lad.Parent = g
	ladder = lad
	local list = HudKit.list(lad, 4)
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	local n = #FallMath.Rungs
	for i = 1, n do
		local r = Instance.new("Frame")
		r.Name = "Rung" .. i
		r.LayoutOrder = n - i
		r.Size = UDim2.new(1, 0, 1 / n, -4)
		r.BackgroundColor3 = UI.PanelColor
		r.BackgroundTransparency = 0.25
		HudKit.corner(r, 8)
		local s = HudKit.stroke(r, rungColor(i), 2, 0.6)
		s.Name = "Glow"
		local lab = text(r, tostring(FallMath.Rungs[i]), 22, Theme.Colors.TextDim)
		lab.Size = UDim2.fromScale(1, 1)
		lab.Name = "Num"
		r.Parent = lad
		rungs[i] = r
	end

	RunService.RenderStepped:Connect(function(dt)
		if not visible then
			return
		end
		if shown ~= target then
			-- Ticket-counter roll: fast catch-up, always visibly ticking.
			local diff = target - shown
			local stepAmt = math.max(math.abs(diff) * math.min(1, dt * 10), dt * 30)
			if math.abs(diff) <= stepAmt then
				shown = target
			else
				shown += math.sign(diff) * stepAmt
			end
			local lb = label
			if lb then
				lb.Text = FallMath.fill(Content.Hud.Tally, Format.short(math.floor(shown + 0.5)))
			end
		end
	end)
end

function Tally.show()
	hideToken += 1
	visible = true
	shown = 0
	target = 0
	local h = holder
	local l = label
	local ll = linesLabel
	if ll then
		ll.Visible = false
	end
	if h and l then
		h.Visible = true
		h.Position = UDim2.fromScale(0.5, 0.16)
		l.Text = FallMath.fill(Content.Hud.Tally, "0")
		l.TextColor3 = Theme.Colors.Gold
	end
	if scaleObj then
		scaleObj.Scale = 1
	end
	if ticker then
		ticker.Text = ""
	end
	local lad = ladder
	if lad then
		lad.Visible = true
	end
	for i, r in rungs do
		r.BackgroundColor3 = UI.PanelColor
		local g = r:FindFirstChild("Glow") :: UIStroke?
		if g then
			g.Transparency = 0.6
			g.Color = rungColor(i)
		end
		local num = r:FindFirstChild("Num") :: TextLabel?
		if num then
			num.TextColor3 = Theme.Colors.TextDim
		end
	end
end

function Tally.set(v: number)
	target = v
end

function Tally.hits(n: number)
	local t = ticker
	if t then
		t.Text = FallMath.fill(Content.Hud.Combo, n)
	end
end

function Tally.light(i: number)
	local r = rungs[i]
	if not r then
		return
	end
	local c = rungColor(i)
	r.BackgroundColor3 = c
	local g = r:FindFirstChild("Glow") :: UIStroke?
	if g then
		g.Color = Theme.Colors.Flash
		g.Transparency = 0
	end
	local num = r:FindFirstChild("Num") :: TextLabel?
	if num then
		num.TextColor3 = UI.TextStroke
	end
	HudKit.pop(r, 1.35)
	local l = label
	if l then
		l.TextColor3 = c:Lerp(Theme.Colors.Gold, 0.3)
		HudKit.pop(l, 1.15)
	end
	local g2 = gui
	if g2 then
		local ap = r.AbsolutePosition + r.AbsoluteSize / 2
		HudKit.floatScreen(g2, Vector2.new(ap.X + 80, ap.Y), FallMath.fill(Content.Hud.Combo, FallMath.Rungs[i]), c, 30)
	end
end

function Tally.hide(delay: number?)
	hideToken += 1
	local token = hideToken
	task.delay(delay or 0, function()
		if token ~= hideToken then
			return
		end
		visible = false
		if holder then
			holder.Visible = false
		end
		if ladder then
			ladder.Visible = false
		end
	end)
end

-- Ticket squares fly from the tally into the HUD Tickets counter.
local function burst(from: Vector2, to: GuiObject?, onArrive: () -> ())
	local g = gui
	if not g then
		onArrive()
		return
	end
	local dest = if to then to.AbsolutePosition + to.AbsoluteSize / 2 else Vector2.new(from.X, 30)
	local sg = to and to:FindFirstAncestorOfClass("ScreenGui")
	if sg and not sg.IgnoreGuiInset then
		local inset = game:GetService("GuiService"):GetGuiInset()
		dest += Vector2.new(0, inset.Y)
	end
	local rng = Random.new()
	local colors = Theme.Fall.Tickets
	local count = 18
	for i = 1, count do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(18, 11)
		f.BackgroundColor3 = colors[(i % #colors) + 1]
		f.Position = UDim2.fromOffset(from.X, from.Y)
		f.Rotation = rng:NextNumber(-40, 40)
		f.ZIndex = 6
		HudKit.corner(f, 3)
		f.Parent = g
		local mid = from + Vector2.new(rng:NextNumber(-160, 160), rng:NextNumber(-120, 60))
		local t1 = TweenService:Create(f, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(mid.X, mid.Y),
			Rotation = rng:NextNumber(-180, 180),
		})
		local t2 = TweenService:Create(f, TweenInfo.new(0.38 + i * 0.012, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(dest.X, dest.Y),
			Size = UDim2.fromOffset(10, 6),
		})
		t1.Completed:Once(function()
			t2:Play()
		end)
		if i == 1 then
			t2.Completed:Once(onArrive)
		end
		t1:Play()
		Debris:AddItem(f, 1.2)
	end
end

function Tally.slam(total: number, targetGui: GuiObject?, onArrive: () -> (), lines: { string }?)
	visible = true
	target = total
	shown = total
	local h = holder
	local l = label
	if not h or not l then
		onArrive()
		return
	end
	if lines and #lines > 0 then
		local ll = linesLabel
		if not ll or ll.Parent ~= h then
			local n = Instance.new("TextLabel")
			n.Name = "SlamLines"
			n.BackgroundTransparency = 1
			n.AnchorPoint = Vector2.new(0.5, 0)
			n.Position = UDim2.new(0.5, 0, 1, 4)
			n.Size = UDim2.fromOffset(380, 52)
			n.Font = UI.FontBody
			n.TextSize = UI.TextSizes.Small + 2
			n.TextColor3 = Theme.Colors.Flash
			n.TextStrokeColor3 = UI.TextStroke
			n.TextStrokeTransparency = 0
			n.TextWrapped = true
			n.ZIndex = 5
			n.Parent = h
			linesLabel = n
			ll = n
		end
		local lab = ll :: TextLabel
		lab.Text = table.concat(lines, "\n")
		lab.Visible = true
		HudKit.pop(lab, 1.2)
	end
	l.Text = FallMath.fill(Content.Fall.Slam, Format.short(total))
	l.TextColor3 = Theme.Colors.Gold
	h.Visible = true
	TweenService:Create(h, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.36) }):Play()
	local sc = scaleObj
	if sc then
		sc.Scale = 1.6
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	local lad = ladder
	if lad then
		lad.Visible = false
	end
	task.delay(0.35, function()
		local p = l.AbsolutePosition + l.AbsoluteSize / 2
		burst(p, targetGui, onArrive)
	end)
end

return Tally
