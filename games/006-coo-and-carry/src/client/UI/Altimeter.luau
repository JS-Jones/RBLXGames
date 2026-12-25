--!strict
--[[
	UI/Altimeter: the thin right-edge height bar (style.md "The sky", way 3 of showing the Cloud Line).
	  bar        sea level (bottom) to Top studs
	  ground     a Meadow tick at the ground under you (Shared/Sky.groundY, pure: works before the ground streams in)
	  ribbons    a faint DashCyan band at Config.Sky.RibbonY (the fast lanes live there)
	  Cloud Line a white tick with an Ink edge and a cloud puff at Config.Sky.CloudLineY
	  hawk       an Ink hawk glyph above the line (danger lives up there)
	  bird       your PostBlue dot; it gets a white ring while you're above the line
	Altimeter.Start(gui, bind)
]]
local Players = (require(script.Parent.Ctx) :: any).Players
local RunService = (require(script.Parent.Ctx) :: any).RunService

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local Altimeter = {}

local Theme = Ctx.Theme
local C = Theme.Colors
local A = Theme.UI.Hud.Altimeter
local SKY = Ctx.Config.Sky or {}
local LINE = SKY.CloudLineY or Theme.Sky.CloudLineY or 180
local RIB = SKY.RibbonY or { 200, 280 }
local TOP = 320

local function tick(parent: Instance, name: string, frac: number, color: Color3, h: number, w: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 1 - frac)
	f.Size = UDim2.new(w or 1, 0, 0, h)
	f.ZIndex = 4
	f.Parent = parent
	return f
end

function Altimeter.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	local slot = Instance.new("Frame")
	slot.Name = "Altimeter"
	slot.BackgroundTransparency = 1
	slot.Parent = gui
	bind(slot, "Altimeter")
	local bar = Style.panel(slot, "Bar", { color = C.Cream, transparency = 0.35, round = 0.5, thick = 2, shadow = false })
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0)
	bar.Size = UDim2.new(0, A.Width or 10, 1, 0)
	-- ribbon band
	local r0, r1 = HudMath.alt(RIB[1], TOP), HudMath.alt(RIB[2], TOP)
	local band = Instance.new("Frame")
	band.Name = "Ribbons"
	band.BackgroundColor3 = C.DashCyan
	band.BackgroundTransparency = 0.45
	band.BorderSizePixel = 0
	band.AnchorPoint = Vector2.new(0.5, 1)
	band.Position = UDim2.fromScale(0.5, 1 - r0)
	band.Size = UDim2.fromScale(1, r1 - r0)
	band.ZIndex = 3
	band.Parent = bar
	-- the Cloud Line: tick + a cloud puff beside the bar
	local lf = HudMath.alt(LINE, TOP)
	local line = tick(slot, "CloudLine", lf, A.Line, 3, 1)
	Style.stroke(line, C.Ink, 1)
	for i, sz in { 0.55, 0.75 } do
		local puff = Instance.new("Frame")
		puff.Name = "Puff" .. i
		puff.BackgroundColor3 = C.White
		puff.AnchorPoint = Vector2.new(0.5, 1)
		puff.SizeConstraint = Enum.SizeConstraint.RelativeXX
		puff.Size = UDim2.fromScale(sz * 0.6, sz * 0.6)
		puff.Position = UDim2.new(if i == 1 then 0.3 else 0.65, 0, 1 - lf, -1)
		puff.ZIndex = 5
		Style.round(puff, 0.5)
		Style.stroke(puff, C.Ink, 1)
		puff.Parent = slot
	end
	-- hawk glyph above the line: two swept Ink wings
	local hawk = Instance.new("Frame")
	hawk.Name = "Hawk"
	hawk.BackgroundTransparency = 1
	hawk.AnchorPoint = Vector2.new(0.5, 0.5)
	hawk.SizeConstraint = Enum.SizeConstraint.RelativeXX
	hawk.Size = UDim2.fromScale(0.9, 0.45)
	hawk.Position = UDim2.fromScale(0.5, 1 - HudMath.alt(LINE + (TOP - LINE) * 0.72, TOP))
	hawk.ZIndex = 6
	hawk.Parent = slot
	for _, s in { -1, 1 } do
		local w = Instance.new("Frame")
		w.BackgroundColor3 = A.Hawk
		w.BorderSizePixel = 0
		w.AnchorPoint = Vector2.new(0.5, 0.5)
		w.Size = UDim2.new(0.55, 0, 0, 3)
		w.Position = UDim2.fromScale(0.5 + s * 0.22, 0.5)
		w.Rotation = s * 25
		w.ZIndex = 6
		w.Parent = hawk
	end
	-- ground under you
	local ground = tick(slot, "Ground", 0, C.Meadow, 3, 0.9)
	Style.stroke(ground, C.Ink, 1)
	-- your bird
	local dot = Instance.new("Frame")
	dot.Name = "Bird"
	dot.BackgroundColor3 = A.Bird
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeXX
	dot.Size = UDim2.fromScale(0.62, 0.62)
	dot.ZIndex = 8
	Style.round(dot, 0.5)
	local ring = Style.stroke(dot, C.Ink, 2)
	dot.Parent = slot

	local SkyMod: any = nil
	pcall(function()
		SkyMod = require(Ctx.Shared:WaitForChild("Sky", 5) :: any)
	end)
	local shownY = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(function()
			local ch = Players.LocalPlayer.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return
			end
			local p = root.Position
			shownY += (p.Y - shownY) * math.min(1, dt * 10)
			dot.Position = UDim2.fromScale(0.5, 1 - HudMath.alt(shownY, TOP))
			local high = p.Y > LINE
			ring.Color = if high then C.White else C.Ink
			ring.Thickness = if high then 3 else 2
			if SkyMod and type(SkyMod.groundY) == "function" then
				local okG, gy = pcall(SkyMod.groundY, p.X, p.Z)
				if okG and type(gy) == "number" then
					ground.Position = UDim2.fromScale(0.5, 1 - HudMath.alt(gy, TOP))
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("Altimeter", err)
		end
	end)
end

return Altimeter
