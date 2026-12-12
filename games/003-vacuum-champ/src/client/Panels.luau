--!strict
--[[
	Panels: the GUNS panel (ui-engineer; GDD §8, §12.4; style.md "UI look"). A kit Widgets.modal with one card per
	gun tier: tier-band frame (steel / copper / violet / gold), a slowly turning ViewportFrame of Models.GunParts(tier)
	(a tier swatch if the model is missing), the name, a DPS bar, and the button:
	EQUIPPED / EQUIP (GunEquip) / BUY $price (GunBuy; only the next gun, bought in order, auto-equips) / LOCKED.
	The client only sends intents; a "funds" click shows "Need $X more!" without sending. The world Gun Rack prompt
	(attribute OpenPanel = "Guns") opens it too.

	Panels.Start()   Panels.open(name?)   Panels.toggle(name?)   Panels.isOpen(): boolean   Panels.refresh()
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local HudMath = require(script.Parent.HudMath)

local Panels = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local Widgets: any = nil
local Tooltip: any = nil
local modal: Map? = nil
local cards: { [number]: Map } = {}
local pending: { [number]: number } = {}
local spinners: { { cam: Camera, centre: Vector3, dist: number } } = {}

local function band(tier: number): Color3
	local T = UI.Shooter.TierFrame
	if tier >= 10 then
		return T.Title
	elseif tier >= 7 then
		return T.Late
	elseif tier >= 4 then
		return T.Mid
	end
	return T.Early
end

local function viewport(parent: Instance, tier: number)
	local vf = Instance.new("ViewportFrame")
	vf.Name = "View"
	vf.BackgroundColor3 = UI.PanelColor
	vf.BackgroundTransparency = 0
	vf.Size = UDim2.new(1, -12, 0.42, 0)
	vf.Position = UDim2.fromOffset(6, 6)
	vf.Ambient = Color3.fromRGB(200, 190, 180)
	vf.LightColor = Color3.fromRGB(255, 236, 210)
	vf.LightDirection = Vector3.new(-1, -1, -1)
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, UI.CardRadius)
	cr.Parent = vf
	vf.Parent = parent
	local M = Ctx.models()
	local model: Model? = nil
	if M and M.GunParts then
		local ok, res = pcall(M.GunParts, tier)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
		end
	end
	if not model then
		-- a tier badge when the gun model is missing
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = UI.Font
		l.TextScaled = true
		l.TextColor3 = band(tier)
		l.Text = string.format(Content.Guns.Tier, tier)
		l.Parent = vf
		return
	end
	local m = model :: Model
	m.Parent = vf
	local cf, size = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vf
	vf.CurrentCamera = cam
	local dist = math.max(size.X, size.Y, size.Z) * 1.6 + 0.5
	table.insert(spinners, { cam = cam, centre = cf.Position, dist = dist })
end

local function buildCard(parent: Instance, tier: number): Map
	local g = Ctx.gun(tier) or {}
	local text = Ctx.gunText(tier)
	local card = Instance.new("Frame")
	card.Name = "Gun" .. tier
	card.BackgroundColor3 = UI.PanelColor
	card.BorderSizePixel = 0
	card.LayoutOrder = tier
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, UI.Radius)
	cr.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = band(tier)
	st.Thickness = UI.StrokeThickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = card
	card.Parent = parent
	viewport(card, tier)
	local name = Widgets.text(card, string.upper(text.Name), {
		Name = "GunName",
		Position = UDim2.new(0, 6, 0.44, 0),
		Size = UDim2.new(1, -12, 0.12, 0),
		TextColor3 = band(tier),
	}, { max = 22 })
	name.Font = UI.FontLabel
	local dps = tonumber(g.dps) or ((tonumber(g.damage) or 0) * (tonumber(g.rate) or 0))
	Widgets.text(card, string.format(Content.Guns.Dps, HudMath.money(dps)), {
		Name = "Dps",
		Position = UDim2.new(0, 6, 0.57, 0),
		Size = UDim2.new(1, -12, 0.09, 0),
		TextColor3 = C.Text,
	}, { body = true, max = 16 })
	local barBack = Instance.new("Frame")
	barBack.Name = "DpsBar"
	barBack.BackgroundColor3 = UI.Shooter.BossBar.Back
	barBack.BorderSizePixel = 0
	barBack.Position = UDim2.new(0, 8, 0.67, 0)
	barBack.Size = UDim2.new(1, -16, 0.04, 0)
	barBack.Parent = card
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = band(tier)
	fill.BorderSizePixel = 0
	local maxDps = 1
	for t = 1, Ctx.maxTier() do
		local gg = Ctx.gun(t)
		maxDps = math.max(maxDps, tonumber(gg and gg.dps) or 0)
	end
	-- log scale so the early guns still show a bar next to the late ones
	fill.Size = UDim2.fromScale(math.clamp(math.log(1 + dps) / math.log(1 + maxDps), 0.05, 1), 1)
	fill.Parent = barBack
	local btn = Widgets.button(card, "", function()
		Panels.press(tier)
	end, "Gold", {
		Name = "Action",
		Position = UDim2.new(0, 8, 0.75, 0),
		Size = UDim2.new(1, -16, 0.22, 0),
	})
	pcall(Tooltip.attach, name, function()
		return text.Name, text.Desc
	end)
	return { card = card, button = btn, stroke = st, tier = tier }
end

local function price(tier: number): number
	local g = Ctx.gun(tier)
	return tonumber(g and g.price) or 0
end

function Panels.refresh()
	local owned = Ctx.gunsOwned()
	local equipped = Ctx.gunTier()
	local coins = Ctx.coins()
	local B = Content.Buttons
	for tier, c in cards do
		local p = price(tier)
		local s = HudMath.gunCard(tier, owned, equipped, coins, p, Ctx.maxTier())
		local btn: TextButton = c.button
		if s == "equipped" then
			btn.Text = B.Equipped
			Widgets.restyle(btn, "Good")
		elseif s == "equip" then
			btn.Text = B.Equip
			Widgets.restyle(btn, "Accent2")
		elseif s == "buy" or s == "funds" then
			btn.Text = B.Buy .. " " .. string.format(Content.Guns.Price, if p > 0 then HudMath.money(p) else Content.Guns.Free)
			Widgets.restyle(btn, if s == "buy" then "Gold" else "Dark")
		else
			btn.Text = B.Locked
			Widgets.restyle(btn, "Dark")
		end
		c.card.BackgroundTransparency = if s == "locked" then 0.35 else 0
		btn:SetAttribute("State", s)
	end
end

function Panels.press(tier: number)
	local c = cards[tier]
	local s = c and c.button:GetAttribute("State")
	if s == "equip" then
		Ctx.fire("GunEquip", tier)
		Ctx.sound("Equip", { volume = 0.5 })
	elseif s == "buy" then
		if (pending[tier] or 0) > os.clock() then
			return
		end
		pending[tier] = os.clock() + 1.5
		Ctx.fire("GunBuy", tier)
		Ctx.sound("Buy", { volume = 0.6 })
	elseif s == "funds" then
		local need = price(tier) - Ctx.coins()
		Ctx.toast(string.format(Content.Toasts.NeedMore, HudMath.money(need)), "bad")
	elseif s == "locked" then
		Ctx.toast(Ctx.kit.content and Ctx.kit.content.Reasons and Ctx.kit.content.Reasons.notOwned or Content.Buttons.Locked, "info")
	end
end

local function build()
	modal = Widgets.modal("KOVGuns", Content.Buttons.Guns)
	local m = modal :: Map
	local small = Widgets.small()
	local cell = if small then UDim2.fromOffset(150, 210) else UDim2.fromOffset(176, 250)
	local grid, layout = Widgets.grid(m.body, cell)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	for tier = 1, math.max(#Ctx.guns(), Ctx.maxTier()) do
		cards[tier] = buildCard(grid, tier)
	end
	Panels.refresh()
end

function Panels.isOpen(): boolean
	return modal ~= nil and (modal :: Map).isOpen()
end

function Panels.open(_name: string?)
	if not modal then
		local ok, err = pcall(build)
		if not ok then
			Ctx.warnOnce("Panels.build", err)
			return
		end
	end
	Panels.refresh()
	;(modal :: Map).open()
	Ctx.emit("PanelOpen", "Guns")
end

function Panels.toggle(name: string?)
	if Panels.isOpen() then
		(modal :: Map).close()
	else
		Panels.open(name)
	end
end

function Panels.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
	pcall(Tooltip.init, Ctx.KitTheme)
	for _, a in { "GunsOwned", "GunTier", "KitCoins" } do
		Ctx.player:GetAttributeChangedSignal(a):Connect(function()
			if modal then
				pcall(Panels.refresh)
			end
		end)
	end
	-- the world Gun Rack (and any prompt tagged OpenPanel = "Guns")
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == Ctx.player and prompt:GetAttribute("OpenPanel") == "Guns" then
			Panels.open("Guns")
		end
	end)
	RunService.RenderStepped:Connect(function()
		if #spinners == 0 or not Panels.isOpen() then
			return
		end
		local a = os.clock() * 0.8
		for _, s in spinners do
			s.cam.CFrame = CFrame.lookAt(s.centre + Vector3.new(math.sin(a) * s.dist, s.dist * 0.25, math.cos(a) * s.dist), s.centre)
		end
	end)
end

return Panels
