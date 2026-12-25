--!strict
--[[
	View/RoostView: the name labels over Roost Row's 12 plots (gdd §13: "visible to everyone with your name post").
	For every player with a Plot attr (1..12): a floating label over Layout.Roost.plots[i] reading "Ana's Loft"
	(Content.Misc.RoostPlot, the tier name from Content.Upgrades.Roost.Tiers[Roost attr]), white with an Ink stroke;
	YOUR plot's label sits on a SproutGreen (safety / home) pill so you can find home from the air. Free plots show
	nothing. Client-side anchors, so streaming never drops them; refreshed every 0.5 s.
	RoostView.Start()
	RoostView.label(name, tier): string     PURE: the label text (tests)
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players

local Ctx = require(script.Parent.Parent.UI.Ctx)

local RoostView = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local TIERS = (Content.Upgrades and Content.Upgrades.Roost and Content.Upgrades.Roost.Tiers) or { "Twig", "Nest", "Loft", "Dovecote" }

function RoostView.label(name: string, tier: any): string
	local n = if type(tier) == "number" and tier == tier then math.clamp(math.floor(tier), 1, #TIERS) else 1
	return Ctx.fmt(Content.Misc.RoostPlot, { name = name, item = TIERS[n] })
end

type Label = { anchor: Part, gui: BillboardGui, text: TextLabel, plot: number }
local labels: { [Player]: Label } = {}

local function build(plot: number, pos: Vector3): Label
	local a = Instance.new("Part")
	a.Name = "CooRoostLabel" .. plot
	a.Size = Vector3.one * 0.2
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.CFrame = CFrame.new(pos)
	a.Parent = workspace:FindFirstChild("CooClientFx") or workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 34)
	bb.LightInfluence = 0
	bb.MaxDistance = 420
	bb.Adornee = a
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.AutomaticSize = Enum.AutomaticSize.None
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.TextColor3 = Theme.UI.TextOnWorld
	t.TextStrokeColor3 = Theme.UI.TextStroke
	t.TextStrokeTransparency = 0
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = t
	t.Parent = bb
	bb.Parent = a
	return { anchor = a, gui = bb, text = t, plot = plot }
end

local function refresh()
	local L = Ctx.layout()
	local plots = L and L.Roost and L.Roost.plots
	if type(plots) ~= "table" then
		return
	end
	for _, p in Players:GetPlayers() do
		local plot = p:GetAttribute("Plot")
		local spec = type(plot) == "number" and plots[plot]
		local cur = labels[p]
		if not spec then
			if cur then
				cur.anchor:Destroy()
				labels[p] = nil
			end
			continue
		end
		if cur and cur.plot ~= plot then
			cur.anchor:Destroy()
			cur = nil
		end
		if not cur then
			cur = build(plot :: number, (spec.cframe :: CFrame).Position + Vector3.new(0, 14, 0))
			labels[p] = cur
		end
		local lb = cur :: Label
		lb.text.Text = RoostView.label(p.DisplayName, p:GetAttribute("Roost"))
		local mine = p == Players.LocalPlayer
		lb.text.BackgroundTransparency = if mine then 0.1 else 1
		lb.text.BackgroundColor3 = Theme.UI.HomeButton.Stroke
		lb.text.TextColor3 = if mine then C.Ink else Theme.UI.TextOnWorld
		lb.text.TextStrokeTransparency = if mine then 1 else 0
		lb.gui.AlwaysOnTop = mine
		lb.gui.MaxDistance = if mine then 2000 else 420
	end
	for p, lb in labels do
		if p.Parent == nil then
			lb.anchor:Destroy()
			labels[p] = nil
		end
	end
end

local started = false
function RoostView.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				Ctx.warnOnce("RoostView", err)
			end
			task.wait(0.5)
		end
	end)
end

return RoostView
