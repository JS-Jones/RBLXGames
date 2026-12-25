--!strict
--[[
	Lib.Kit.UI.Feedback: toasts, floating numbers, banners, flashes, confetti and camera shake (client only). Built on
	the Lib.HudKit juice helpers; styled by ctx.theme. Kit.UI.Start starts it first and puts it at ctx.fx.

	Feedback.Start(ctx, settings?)   creates the "KitFx" ScreenGui (IgnoreGuiInset, DisplayOrder 20)
		settings = { toastSeconds = 2.4, maxToasts = 3, shake = true (false = never shake the camera) }
	Feedback.toast(text, kind?, seconds?)   kind "info" (default) | "good" | "bad" | "gold"; stacks, newest on top,
	                                        the same text within 0.6 s is dropped
	Feedback.float(worldPos, text, color?)  a number pop that rises from a world point
	Feedback.floatScreen(pos: Vector2, text, color?, size?)   the same from a screen point (absolute px)
	Feedback.floatAt(gui: GuiObject, text, color?, size?)     the same from the centre of a GuiObject
	Feedback.banner(text, color?, seconds?, sub?)             a big centre banner
	Feedback.flash(color?, seconds?)        Feedback.shake(amplitude?, seconds?)     Feedback.confetti(count?)
	Feedback.pop(gui, scale?)
	Feedback.dock(holder: GuiObject?, maxToasts?)   moves the toast column into a game's own HUD frame (it fills it,
	                                        toasts stack from its top); nil puts it back in the default spot
	Feedback.screen: ScreenGui?
]]

local GuiService = game:GetService("GuiService")

local HudKit = require(script.Parent.Parent.Parent.HudKit)
local Widgets = require(script.Parent.Widgets)

local Feedback = {}
Feedback.screen = nil :: ScreenGui?

type Map = { [string]: any }

local ctx: Map = { theme = { Colors = {} } }
local settings: Map = { toastSeconds = 2.4, maxToasts = 3, shake = true }
local column: Frame? = nil
local order = 0
local recent: { [string]: number } = {}

local function C(): Map
	return ctx.theme.Colors or {}
end

-- the default column spot (Start): a game can dock it in its own HUD frame instead (a HudLayout-placed holder),
-- so toasts never land on the game's top-centre panels
local function placeDefault(col: Frame)
	col.AnchorPoint = Vector2.new(0.5, 0)
	col.Position = UDim2.fromScale(0.5, 0.24)
	col.Size = UDim2.fromScale(0.6, 0.3)
end

function Feedback.Start(c: Map, s: Map?)
	ctx = c
	if s then
		for k, v in s do
			settings[k] = v
		end
	end
	local gui = Widgets.screen("KitFx", 20, true)
	Feedback.screen = gui
	local col = Instance.new("Frame")
	col.Name = "Toasts"
	col.BackgroundTransparency = 1
	placeDefault(col)
	local cons = Instance.new("UISizeConstraint")
	cons.MaxSize = Vector2.new(560, 200)
	cons.Parent = col
	local layout = HudKit.list(col, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	col.Parent = gui
	column = col
end

function Feedback.dock(holder: GuiObject?, maxToasts: number?)
	local col = column
	if maxToasts then
		settings.maxToasts = math.max(1, math.floor(maxToasts))
	end
	if not col then
		return
	end
	if holder then
		col.AnchorPoint = Vector2.zero
		col.Position = UDim2.fromScale(0, 0)
		col.Size = UDim2.fromScale(1, 1)
		col.Parent = holder
	else
		placeDefault(col)
		col.Parent = Feedback.screen
	end
end

local function kindColor(kind: string?): Color3
	local c = C()
	if kind == "good" then
		return c.Good
	elseif kind == "bad" then
		return c.Bad
	elseif kind == "gold" then
		return c.Gold
	end
	return c.Text
end

function Feedback.toast(text: string, kind: string?, seconds: number?)
	local col = column
	if not col or text == "" then
		return
	end
	local now = os.clock()
	if recent[text] and now - recent[text] < 0.6 then
		return
	end
	recent[text] = now
	order -= 1
	local p = Widgets.panel(col, {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = order,
	}, true)
	p.BackgroundTransparency = 0.1
	local stroke = p:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = kindColor(kind)
		stroke.Transparency = 0.2
	end
	Widgets.text(p, text, {
		Size = UDim2.new(1, -20, 1, -10),
		Position = UDim2.fromOffset(10, 5),
		TextColor3 = kindColor(kind),
	}, { max = 24 })
	HudKit.pop(p, 1.12)
	local toasts = {}
	for _, ch in col:GetChildren() do
		if ch:IsA("Frame") then
			table.insert(toasts, ch)
		end
	end
	table.sort(toasts, function(a: Frame, b: Frame): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = (settings.maxToasts or 3) + 1, #toasts do
		toasts[i]:Destroy()
	end
	task.delay(seconds or settings.toastSeconds or 2.4, function()
		if p.Parent then
			p:Destroy()
		end
	end)
end

function Feedback.float(worldPos: Vector3, text: string, color: Color3?)
	local gui = Feedback.screen
	if gui then
		HudKit.floatText(gui, worldPos, text, color or C().Accent)
	end
end

function Feedback.floatScreen(pos: Vector2, text: string, color: Color3?, size: number?)
	local gui = Feedback.screen
	if gui then
		HudKit.floatScreen(gui, pos, text, color or C().Accent, size)
	end
end

function Feedback.floatAt(obj: GuiObject, text: string, color: Color3?, size: number?)
	local gui = Feedback.screen
	if not gui or not obj.Parent then
		return
	end
	local root = obj:FindFirstAncestorOfClass("ScreenGui")
	local p = obj.AbsolutePosition + obj.AbsoluteSize / 2
	if root and not root.IgnoreGuiInset then
		-- the FX layer ignores the top bar inset; HUD layers that don't are shifted down by it
		local inset = GuiService:GetGuiInset()
		p += inset
	end
	HudKit.floatScreen(gui, p, text, color or C().Accent, size)
end

function Feedback.banner(text: string, color: Color3?, seconds: number?, sub: string?)
	local gui = Feedback.screen
	if not gui then
		return
	end
	for _, ch in gui:GetChildren() do
		if ch.Name == "Banner" then
			ch:Destroy()
		end
	end
	HudKit.banner(gui, text, color or C().Accent, seconds, sub)
end

function Feedback.flash(color: Color3?, seconds: number?)
	local gui = Feedback.screen
	if gui then
		HudKit.flash(gui, color or Color3.new(1, 1, 1), seconds)
	end
end

function Feedback.shake(amplitude: number?, seconds: number?)
	if settings.shake ~= false then
		HudKit.shake(amplitude, seconds)
	end
end

function Feedback.confetti(count: number?)
	local gui = Feedback.screen
	if gui then
		local c = C()
		HudKit.confetti(gui, count, { c.Accent, c.Accent2, c.Good, c.Bad, c.Gold })
	end
end

function Feedback.pop(gui: GuiObject, scale: number?)
	HudKit.pop(gui, scale)
end

return Feedback
