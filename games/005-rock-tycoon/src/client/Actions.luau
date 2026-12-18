--!strict
--[[
	Actions (client, Rock Tycoon M2): the two M2 action buttons; every key action has an on-screen button.
	- ability (HUD slot BR, beside DROP / MINE): the equipped Kit Shop ability (Rock Magnet / Sprint). Name + "Q",
	  a cooldown sweep and "12s" from KitAbilityReadyAt, READY pop when it recharges. Tap / Q / gamepad Y sends
	  KitAction UseAbility (the server decides). Hidden until an ability is equipped.
	- auto (HUD slot BC): AUTO ON / AUTO OFF for the Cliff Belt (owners of the `autobelt` pad or the Auto Carry pass).
	  Tap sends SetAuto(bool); the state comes back as workspace AutoDrop. Hidden during your fall (SKIP CAM's spot).

	Actions.Start()
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Audio = require(script.Parent.Fall.Audio)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Actions = {}

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UI.Radius)
	c.Parent = f
end

local function text(parent: Instance, max: number, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or UI.Font
	l.TextColor3 = color or C.Flash
	l.TextScaled = true
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.Text = ""
	l.ZIndex = 3
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = max
	c.Parent = l
	l.Parent = parent
	return l
end

local function button(name: string, color: Color3, slot: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Visible = false
	corner(b, 16)
	local st = Instance.new("UIStroke")
	st.Color = UI.ButtonStroke
	st.Transparency = UI.ButtonStrokeTransparency
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	b.Parent = Hud.screen
	Hud.slot(b, slot)
	return b
end

-- Ability -------------------------------------------------------------------------------------------------------------
local function equippedAbility(): string?
	local st = Ctx.kit and Ctx.kit.client and Ctx.kit.client.state()
	local shop = type(st) == "table" and st.shop
	local eq = type(shop) == "table" and shop.equipped
	local id = type(eq) == "table" and eq.ability
	return if type(id) == "string" and id ~= "" then id else nil
end

local function buildAbility()
	local b = button("Ability", UI.Secondary, "ability")
	local sweep = Instance.new("Frame")
	sweep.Name = "Cooldown"
	sweep.BackgroundColor3 = UI.PanelColor
	sweep.BackgroundTransparency = 0.35
	sweep.BorderSizePixel = 0
	sweep.AnchorPoint = Vector2.new(0, 1)
	sweep.Position = UDim2.fromScale(0, 1)
	sweep.Size = UDim2.fromScale(1, 0)
	sweep.ZIndex = 2
	corner(sweep, 16)
	sweep.Parent = b
	local name = text(b, 22)
	name.Size = UDim2.new(1, -8, 0.58, 0)
	name.Position = UDim2.fromOffset(4, 2)
	local sub = text(b, 16, C.Flash, UI.FontBody)
	sub.Size = UDim2.new(1, -8, 0.36, 0)
	sub.Position = UDim2.new(0, 4, 0.6, 0)
	Tooltip.attach(b, function()
		local id = equippedAbility()
		if not id then
			return nil, nil
		end
		return Content.ShopItems[id], Content.ShopDesc[id]
	end)
	local function use()
		local id = equippedAbility()
		if not id then
			return
		end
		HudKit.pop(b, 0.9)
		Ctx.kit.client.actAsync("UseAbility", nil, nil, function(r: any)
			if type(r) == "table" and r.ok then
				local line = Content.AbilityUsed[id]
				if line then
					Feedback.banner(line, UI.Secondary, 1.6)
				end
				Audio.play("AbilityActivate", 1, 0.7)
			end
		end)
	end
	b.Activated:Connect(use)
	ContextActionService:BindAction("RTAbility", function(_n, state, _i)
		if state == Enum.UserInputState.Begin and equippedAbility() then
			use()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	local wasReady = true
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local id = equippedAbility()
		b.Visible = id ~= nil
		if not id then
			return
		end
		local item = nil
		local cat = Ctx.kit.client.catalog()
		for _, it in (type(cat) == "table" and cat.shop or {}) :: { any } do
			if it.id == id then
				item = it
			end
		end
		name.Text = string.upper(Content.ShopItems[id] or Content.Buttons.Ability)
		local readyAt = tonumber(LocalPlayer:GetAttribute("KitAbilityReadyAt")) or 0
		local left = readyAt - Ctx.now()
		local cd = (item and tonumber(item.cooldown)) or 120
		if left > 0 then
			sweep.Size = UDim2.fromScale(1, math.clamp(left / cd, 0, 1))
			sub.Text = FallMath.fill(Content.Hud.AbilityCooldown, math.ceil(left))
			wasReady = false
		else
			sweep.Size = UDim2.fromScale(1, 0)
			sub.Text = Hud.inputLabel("Ability")
			if not wasReady then
				wasReady = true
				HudKit.pop(b, 1.2)
				Audio.play("Chime", 1.6, 0.35)
			end
		end
	end)
end

-- AUTO toggle ----------------------------------------------------------------------------------------------------------
local function buildAuto()
	local b = button("Auto", UI.Buy, "auto")
	local l = text(b, 24)
	l.Size = UDim2.new(1, -8, 1, -6)
	l.Position = UDim2.fromOffset(4, 3)
	Tooltip.attach(b, function()
		return Content.Hud.AutoDrop, Content.AutoDrop.Tip
	end)
	local inFall = false
	local function owned(): boolean
		local s = Ctx.state
		local d = type(s) == "table" and s.derived
		return (type(d) == "table" and d.autobelt == true) or LocalPlayer:GetAttribute("KitPass_AutoCarry") == true
	end
	local function refresh()
		local on = workspace:GetAttribute("AutoDrop") == true
		b.Visible = owned() and not inFall
		l.Text = if on then Content.Buttons.AutoOn else Content.Buttons.AutoOff
		b.BackgroundColor3 = if on then UI.Buy else UI.PanelColor
	end
	b.Activated:Connect(function()
		local on = workspace:GetAttribute("AutoDrop") == true
		Ctx.send("SetAuto", not on)
		Audio.play("Click", 1, 0.4)
		HudKit.pop(b, 1.1)
	end)
	workspace:GetAttributeChangedSignal("AutoDrop"):Connect(function()
		refresh()
		local on = workspace:GetAttribute("AutoDrop") == true
		if b.Visible then
			Feedback.toast(if on then Content.AutoDrop.On else Content.AutoDrop.Off, "info", 2.5)
		end
	end)
	Ctx.on("FallCam", function(on: boolean)
		inFall = on == true
		refresh()
	end)
	Ctx.on("State", refresh)
	refresh()
end

function Actions.Start()
	for name, fn in { ability = buildAbility, auto = buildAuto } do
		local ok, err = pcall(fn)
		if not ok then
			Ctx.report("Actions." .. name, err)
		end
	end
end

return Actions
