--!strict
--[[
	Controls: on-screen buttons, keys and the shooter camera (ui-engineer; GDD §12.1).
	- FireBtn (slot BR, touch only): a 120 px round red FIRE button, hold to fire (Gun.setHeld("touch")); it sits
	  above the default jump button (HudLayout reserves the jump zone). It pulses until the first shot.
	- GunsBtn (slot BL): opens the GUNS panel; key G, gamepad ButtonY. It pulses gold when the next gun is affordable.
	- Shooter camera out of the Corner (and not KO'd / ragdolled / in a panel): over-the-shoulder CameraOffset,
	  the mouse locked to the crosshair (desktop), the avatar turned to face the aim (AutoRotate off). In the Corner,
	  in menus or KO'd everything goes back to normal.
	- The Backpack CoreGui is hidden (the gun Tool is equipped / holstered by the server).

	Controls.Start()   Controls.gunsButton: GuiButton?   Controls.fireButton: GuiButton?
]]

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local Gun = require(script.Parent.Gun)
local Panels = require(script.Parent.Panels)

local Controls = {}
Controls.gunsButton = nil :: GuiButton?
Controls.fireButton = nil :: GuiButton?

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local Shooter = UI.Shooter

local HudLayout: any = nil
local HudKit: any = nil
local Widgets: any = nil

local SHOULDER = Vector3.new(1.8, 0.6, 0)

local function bindSlot(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local function hintText(key: string): string
	local t = Content.Input[key]
	if not t then
		return ""
	end
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return ""
	elseif string.sub(last.Name, 1, 7) == "Gamepad" then
		return t.Gamepad
	end
	return t.Keyboard
end

local function touchHold(button: GuiButton, onDown: () -> (), onUp: () -> ())
	button.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			onDown()
			local conn: RBXScriptConnection? = nil
			conn = UserInputService.InputEnded:Connect(function(i2: InputObject)
				if i2 == input or (t == Enum.UserInputType.MouseButton1 and i2.UserInputType == t) then
					if conn then
						conn:Disconnect()
					end
					onUp()
				end
			end)
		end
	end)
end

local function hideBackpack()
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			if ok then
				return
			end
			task.wait(1)
		end
	end)
end

-- the shooter camera ------------------------------------------------------------------------------------------------
local aiming = false
local function stepCamera()
	local hum = Ctx.humanoid()
	local hrp = Ctx.hrp()
	local cam = workspace.CurrentCamera
	if not (hum and hrp and cam) then
		return
	end
	local modalOpen = Widgets and Widgets.anyOpen()
	local want = not Ctx.inCorner() and not Ctx.kod() and not Ctx.bagged() and not Ctx.ragdolled() and not modalOpen
		and hum.Health > 0 and Ctx.bossRoot() ~= nil
	if want ~= aiming then
		aiming = want
		hum.AutoRotate = not want
		hum.CameraOffset = if want then SHOULDER else Vector3.zero
		if not want then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end
	if not want then
		return
	end
	if not Ctx.touch() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	if not hrp.Anchored then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			local pos = hrp.Position
			hrp.CFrame = CFrame.lookAt(pos, pos + flat.Unit)
		end
	end
end

function Controls.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
	Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	hideBackpack()

	local screen = Style.screen("KOVControls", 7, false)

	-- FIRE (touch) ------------------------------------------------------------------------------------------------------
	local fire, fireHint = Style.roundButton(screen, Content.Buttons.Fire, Shooter.FireColor, Shooter.FireText, {
		Name = "FireBtn",
		Visible = false,
	})
	Controls.fireButton = fire
	bindSlot(fire, "FireBtn")
	local fireScale = fire:FindFirstChildOfClass("UIScale")
	touchHold(fire, function()
		Gun.setHeld("touch", true)
		if fireScale then
			fireScale.Scale = 0.92
		end
	end, function()
		Gun.setHeld("touch", false)
		if fireScale then
			fireScale.Scale = 1
		end
	end)
	local stopFirePulse: (() -> ())? = HudKit.pulse(fire, Theme.Colors.ChampGold)
	Ctx.on("Fired", function()
		if stopFirePulse then
			stopFirePulse()
			stopFirePulse = nil
		end
	end)

	-- GUNS ----------------------------------------------------------------------------------------------------------------
	local guns = Widgets.button(screen, Content.Buttons.Guns, function()
		Panels.toggle("Guns")
	end, "Gold", { Name = "GunsBtn" })
	guns.Font = UI.Font
	Controls.gunsButton = guns
	bindSlot(guns, "GunsBtn")
	local gunsHint = Style.text(guns, "", {
		Name = "Hint",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -3, 1, -2),
		Size = UDim2.fromOffset(26, 16),
		TextColor3 = UI.BuyText,
		TextStrokeTransparency = 1,
	}, UI.FontBody)
	local stopGunsPulse: (() -> ())? = nil
	local function updateGunsPulse()
		local owned = Ctx.gunsOwned()
		local nextTier = owned + 1
		local g = if nextTier <= Ctx.maxTier() then Ctx.gun(nextTier) else nil
		local can = g ~= nil and Ctx.coins() >= (tonumber(g.price) or math.huge)
		if can and not stopGunsPulse then
			stopGunsPulse = HudKit.pulse(guns, Theme.Colors.ChampGold)
			Ctx.emit("CanBuy", nextTier)
		elseif not can and stopGunsPulse then
			stopGunsPulse()
			stopGunsPulse = nil
		end
	end
	for _, a in { "KitCoins", "GunsOwned" } do
		Ctx.player:GetAttributeChangedSignal(a):Connect(updateGunsPulse)
	end
	updateGunsPulse()

	ContextActionService:BindAction("KOVGuns", function(_name: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			Panels.toggle("Guns")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G, Enum.KeyCode.ButtonY)

	local function refreshHints()
		fireHint.Text = ""
		gunsHint.Text = hintText("Guns")
		gunsHint.Visible = gunsHint.Text ~= ""
		if Ctx.touch() then
			fire.Visible = Ctx.playing() and not Ctx.inCorner() and not Ctx.kod() and not Ctx.bagged()
		else
			fire.Visible = false
		end
	end
	UserInputService.LastInputTypeChanged:Connect(refreshHints)
	for _, a in { "InCorner", "KOUntil", "Bagged" } do
		Ctx.player:GetAttributeChangedSignal(a):Connect(refreshHints)
	end
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(refreshHints)
	task.spawn(function()
		while true do
			task.wait(0.5)
			pcall(refreshHints)
		end
	end)
	refreshHints()

	RunService:BindToRenderStep("KOVCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local ok, err = pcall(stepCamera)
		if not ok then
			Ctx.warnOnce("Controls.camera", err)
		end
	end)
end

return Controls
