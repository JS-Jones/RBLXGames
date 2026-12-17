--!strict
--[[
	Banner (client, Rock Tycoon): the full-width area unlock ribbon (style "Banner"; GDD §17: buying Cave Door plays
	"CRYSTAL CAVE"). GameEvent AreaOpened { area } -> a ribbon in the area's accent colour slides in (0.15 s), holds
	2.5 s with "NEW AREA" over the name, a white edge flash, Unlock + Fanfare and confetti in the accent colour.

	Banner.Start()     Banner.show(title, sub?, color?)
]]

local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local Widgets = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Widgets")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local BN = Theme.Banner or { SlideIn = 0.15, Hold = 2.5, EdgeFlash = C.Flash }

local Banner = {}

local gui: ScreenGui? = nil

local ACCENT = { edge = "Edge", quarry = "Quarry", cave = "Crystal", magma = "Magma", diamond = "Diamond" }

function Banner.show(title: string, sub: string?, color: Color3?)
	local g = gui
	if not g then
		return
	end
	local col = color or C.Gold
	local band = Instance.new("Frame")
	band.Name = "Ribbon"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(-0.6, 0.38)
	band.Size = UDim2.new(1.1, 0, 0, 120)
	band.BackgroundColor3 = col
	band.BorderSizePixel = 0
	band.Rotation = -2
	band.Parent = g
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = band
	local function lab(text: string, y: number, h: number, size: number, tc: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.Font = UI.Font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = tc
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = UI.TextStroke
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = size
		c.Parent = l
		l.Parent = band
	end
	if sub then
		lab(sub, 0.04, 0.3, 30, C.Flash)
	end
	lab(title, if sub then 0.32 else 0.1, if sub then 0.62 else 0.8, 76, C.Flash)
	TweenService:Create(band, TweenInfo.new(BN.SlideIn or 0.15, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.38) }):Play()
	Fx.edgeFlash(BN.EdgeFlash or C.Flash, 0.5, 0.25)
	task.delay((BN.SlideIn or 0.15) + (BN.Hold or 2.5), function()
		local tw = TweenService:Create(band, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(1.6, 0.38) })
		tw.Completed:Once(function()
			band:Destroy()
		end)
		tw:Play()
	end)
	HudKit.confetti(g, 60, { col, C.Gold, C.Flash })
end

function Banner.Start()
	gui = Widgets.screen("RTBanner", 30, true)
	Ctx.on("GE:AreaOpened", function(p: any)
		local id = if type(p) == "table" then tostring(p.area or "") else ""
		local a = Content.Areas[id]
		local name = if type(a) == "table" then a.Name else id
		local key = ACCENT[id]
		local col = (key and Theme.Areas[key] and Theme.Areas[key].Accent) or (Theme.Elementals.Water and Theme.Elementals.Water.Accent) or C.Gold
		Banner.show(string.upper(name), Content.Areas.NewArea, col)
		Audio.play("Unlock", 1, 0.8)
		Audio.play("Fanfare", 1, 0.7)
		Fx.shake(0.3, 0.4)
	end)
end

return Banner
