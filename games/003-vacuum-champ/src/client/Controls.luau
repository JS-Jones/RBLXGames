--!strict
--[[
	Controls: every player intent, on keyboard, gamepad AND on-screen buttons (ui-engineer). Intents only; the server
	decides (contract §4).
	- ACTION (hold E / X / the big round button): Action(true) on press, Action(false) on release. The label is the
	  client's PREDICTION of the server context (HudMath.actionContext): RESCUE near the latch while anyone is
	  binned, CRANK near an idle crank you fit, else ACTION.
	- SHOVE (F / B / button): Shove(); the cooldown ring reads ShoveReadyAt; refused locally with a toast in the
	  first 10 s of the round or while recharging (the server re-checks).
	- Binned: the BinPad (< > + EJECT). Steer(-1|0|1) from the buttons, or from the move stick / WASD
	  (Humanoid.MoveDirection vs the camera's right vector), sent only on change.
	- EJECT shows only when it can work: the EjectUse remote exists AND (a saved credit, attribute EjectCredit, or the
	  SelfEject product has a real id) AND not used this round. The server spends a credit first, else prompts the
	  product. A tooltip and a one-time toast show the offer.
	- The reset button is disabled while in a round (contract §10, adv. 8).
	Controls.Start()
]]

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)

local Controls = {}

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local HudLayout: any = nil
local HudKit: any = nil

local actionHeld = false
local actionSources: { [any]: boolean } = {}
local steerButton = 0
local lastSteer = 0
local ejectRemote = false

local function device(): string
	local t = UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(t.Name, "Gamepad") then
		return "Gamepad"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
end

local function toast(text: string, kind: string?)
	local fx = Ctx.kit.fx
	if fx then
		fx.toast(text, kind or "info")
	end
end

-- ACTION hold, from any number of sources (key, gamepad, touch): down while any source is held
local function setAction(src: any, down: boolean)
	if down then
		actionSources[src] = true
	else
		actionSources[src] = nil
	end
	local any = next(actionSources) ~= nil
	if any and not Ctx.free() then
		any = false
	end
	if any ~= actionHeld then
		actionHeld = any
		Ctx.fire("Action", any)
		Ctx.emit("Action", any)
	end
end

local function roundElapsed(): number
	local client = Ctx.kit.client
	local cat = client and client.catalog()
	local roundTime = (cat and tonumber(cat.roundTime)) or Ctx.cfg("Rounds.roundTime", 180)
	local endsAt = tonumber(workspace:GetAttribute("KitPhaseEndsAt")) or 0
	if endsAt <= 0 then
		return 999
	end
	return roundTime - (endsAt - Ctx.now())
end

local function tryShove()
	if not Ctx.free() then
		return
	end
	local readyAt = tonumber(Ctx.player:GetAttribute("ShoveReadyAt")) or 0
	if readyAt > Ctx.now() + 0.1 then
		toast(Content.Toasts.ShoveCooldown)
		return
	end
	if roundElapsed() < Ctx.cfg("Shove.OffFirst", 10) then
		toast(Content.Toasts.ShoveTooSoon)
		return
	end
	Ctx.fire("Shove")
	Ctx.sound("Shove")
	Ctx.emit("ShoveSent")
end

-- the predicted ACTION context (display only)
local function predictContext(): string?
	local hrp = Ctx.hrp()
	if not hrp then
		return nil
	end
	local pos = hrp.Position
	local root = Ctx.root()
	local view = Ctx.nozzle
	local nearLatch = false
	if view and view.latch then
		nearLatch = (view.latch - pos).Magnitude <= Ctx.cfg("Bin.LatchReach", 7)
	end
	local binCount = root and tonumber(root:GetAttribute("BinCount")) or 0
	local down = root ~= nil and root:GetAttribute("State") == "KNOCKED_DOWN"
	local nearCrank, idle, gateOk = false, false, true
	local den = Ctx.den()
	local gloves = den and den:FindFirstChild("Gloves")
	if gloves then
		for _, g in gloves:GetChildren() do
			local cp = g:FindFirstChild("CrankPoint", true)
			if cp and cp:IsA("BasePart") and (cp.Position - pos).Magnitude <= Ctx.cfg("Gloves.CrankReach", 6) then
				nearCrank = true
				local st = g:GetAttribute("State")
				idle = st == nil or st == "idle"
				local gate = g:GetAttribute("Gate")
				local s = Ctx.size()
				gateOk = gate == nil or gate == "" or (gate == "Small" and s ~= "Normal") or (gate == "Tiny" and s == "Tiny")
				break
			end
		end
	end
	return HudMath.actionContext({
		nearLatch = nearLatch,
		binCount = binCount,
		nozzleDown = down,
		nearCrank = nearCrank,
		gloveIdle = idle,
		gateOk = gateOk,
	})
end

local function bindSlot(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local function touchPress(button: GuiButton, onDown: () -> (), onUp: () -> ())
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

local function setReset(enabled: boolean)
	task.spawn(function()
		for _ = 1, 8 do
			local ok = pcall(function()
				StarterGui:SetCore("ResetButtonCallback", enabled)
			end)
			if ok then
				return
			end
			task.wait(1)
		end
	end)
end

function Controls.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
	local Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
	pcall(Tooltip.init, Ctx.KitTheme)

	local screen = Style.screen("VCControls", 7, false)

	-- ACTION ---------------------------------------------------------------------------------------------------------
	local action, actionHint = Style.roundButton(screen, Content.Buttons.Action, UI.Team, UI.TeamText, {
		Name = "ActionBtn",
		Visible = false,
	})
	bindSlot(action, "ActionBtn")
	local actionLabel = action:FindFirstChild("Label") :: TextLabel
	touchPress(action, function()
		setAction(action, true)
		HudKit.pop(action, 0.9)
	end, function()
		setAction(action, false)
	end)

	-- SHOVE ----------------------------------------------------------------------------------------------------------
	local shove, shoveHint = Style.roundButton(screen, Content.Buttons.Shove, UI.Primary, UI.PrimaryText, {
		Name = "ShoveBtn",
		Visible = false,
	})
	bindSlot(shove, "ShoveBtn")
	local cool = Instance.new("Frame")
	cool.Name = "Cooldown"
	cool.BackgroundColor3 = C.Ink
	cool.BackgroundTransparency = 0.45
	cool.BorderSizePixel = 0
	cool.AnchorPoint = Vector2.new(0, 1)
	cool.Position = UDim2.fromScale(0, 1)
	cool.Size = UDim2.fromScale(1, 0)
	cool.ZIndex = 1
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = cool
	cool.Parent = shove
	shove.Activated:Connect(function()
		HudKit.pop(shove, 0.9)
		tryShove()
	end)

	-- BIN PAD: < > EJECT ---------------------------------------------------------------------------------------------
	local pad = Instance.new("Frame")
	pad.Name = "BinPad"
	pad.BackgroundTransparency = 1
	pad.Visible = false
	pad.Parent = screen
	bindSlot(pad, "BinPad")
	local padList = Instance.new("UIListLayout")
	padList.FillDirection = Enum.FillDirection.Horizontal
	padList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	padList.VerticalAlignment = Enum.VerticalAlignment.Center
	padList.Padding = UDim.new(0, 8)
	padList.SortOrder = Enum.SortOrder.LayoutOrder
	padList.Parent = pad
	local function steerBtn(text: string, dir: number, order: number): TextButton
		local b = Style.roundButton(pad, text, C.SuctionBlue, C.Cream, {
			Name = if dir < 0 then "SteerLeft" else "SteerRight",
			LayoutOrder = order,
			Size = UDim2.fromScale(0.33, 1),
		})
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = b
		local lab = b:FindFirstChild("Label") :: TextLabel
		lab.Size = UDim2.fromScale(0.7, 0.6)
		lab.Position = UDim2.fromScale(0.15, 0.12)
		touchPress(b, function()
			steerButton = dir
			HudKit.pop(b, 0.9)
		end, function()
			if steerButton == dir then
				steerButton = 0
			end
		end)
		return b
	end
	local leftBtn = steerBtn(Content.Buttons.SteerLeft, -1, 1)
	local rightBtn = steerBtn(Content.Buttons.SteerRight, 1, 2)
	local steerHint = Style.text(screen, "", {
		Name = "SteerHint",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(160, 20),
		TextColor3 = C.Cream,
	}, UI.FontBody)
	local eject, ejectHint = Style.roundButton(pad, Content.Buttons.SelfEject, UI.Buy, UI.BuyText, {
		Name = "EjectBtn",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0.3, 0.9),
		Visible = false,
	})
	local ear = Instance.new("UIAspectRatioConstraint")
	ear.AspectRatio = 1
	ear.Parent = eject
	local ejectLabel = eject:FindFirstChild("Label") :: TextLabel
	ejectLabel.Size = UDim2.fromScale(0.84, 0.3)
	ejectLabel.Position = UDim2.fromScale(0.08, 0.26)
	pcall(Tooltip.attach, eject, function()
		return Content.Store.SelfEject.Name, Content.Store.SelfEject.Desc
	end)
	local function productReady(): boolean
		local client = Ctx.kit.client
		local cat = client and client.catalog()
		local robux = cat and cat.robux
		if type(robux) ~= "table" then
			return false
		end
		for _, p in robux.products or {} do
			if p.key == "SelfEject" and (tonumber(p.id) or 0) > 0 then
				return true
			end
		end
		return false
	end
	task.spawn(function()
		local folder = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 30)
		if folder and folder:FindFirstChild("EjectUse") then
			ejectRemote = true
		elseif folder then
			folder.ChildAdded:Connect(function(ch: Instance)
				if ch.Name == "EjectUse" then
					ejectRemote = true
				end
			end)
		end
	end)
	eject.Activated:Connect(function()
		if not Ctx.binned() then
			return
		end
		HudKit.pop(eject, 0.9)
		-- the server spends a credit first, else prompts the product (its grant re-checks, contract 1.5)
		Ctx.fire("EjectUse")
	end)

	-- keyboard / gamepad --------------------------------------------------------------------------------------------
	ContextActionService:BindAction("VCAction", function(_name: string, state: Enum.UserInputState, input: InputObject)
		if state == Enum.UserInputState.Begin then
			setAction(input.KeyCode, true)
			if action.Visible then
				HudKit.pop(action, 0.9)
			end
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			setAction(input.KeyCode, false)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	ContextActionService:BindAction("VCShove", function(_name: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			if shove.Visible then
				HudKit.pop(shove, 0.9)
			end
			tryShove()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonB)

	-- per-frame state -------------------------------------------------------------------------------------------------
	local lastCtx: string? = "none"
	local lastInRound = false
	local acc = 0
	local ejectOffered = false
	local stopPulse: (() -> ())? = nil
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			local free = Ctx.free()
			local binned = Ctx.binned() and Ctx.player:GetAttribute("KitInRound") == true
			local inRound = Ctx.player:GetAttribute("KitInRound") == true and Ctx.phase() == "Playing"
			if inRound ~= lastInRound then
				lastInRound = inRound
				setReset(not inRound)
			end
			action.Visible = free
			shove.Visible = free
			pad.Visible = binned
			if not free and actionHeld then
				table.clear(actionSources)
				setAction("reset", false)
			end
			local dev = device()
			-- ACTION label + hint
			local ctx = if free then predictContext() else nil
			if ctx ~= lastCtx then
				lastCtx = ctx
				if ctx == "Rescue" then
					actionLabel.Text = Content.Buttons.Rescue
					action.BackgroundColor3 = UI.Team
					HudKit.pop(action, 1.2)
				elseif ctx == "Crank" then
					actionLabel.Text = Content.Buttons.Crank
					action.BackgroundColor3 = UI.Team
					HudKit.pop(action, 1.2)
					Ctx.emit("Tip", "FirstCrank")
				else
					actionLabel.Text = Content.Buttons.Action
					action.BackgroundColor3 = C.Brass
				end
				Ctx.emit("ActionContext", ctx)
			end
			local inputs = if ctx == "Rescue" then Content.Input.Rescue else Content.Input.Crank
			actionHint.Text = inputs[dev] or ""
			shoveHint.Text = Content.Input.Shove[dev] or ""
			-- shove cooldown fill
			local readyAt = tonumber(Ctx.player:GetAttribute("ShoveReadyAt")) or 0
			local cd = Ctx.cfg("Shove.Cooldown", 12)
			local cdLeft = math.max(0, readyAt - Ctx.now())
			cool.Size = UDim2.fromScale(1, math.clamp(cdLeft / cd, 0, 1))
			-- binned: steer + eject
			if binned then
				local hum = Ctx.humanoid()
				local cam = workspace.CurrentCamera
				local moveX = 0
				if hum and cam then
					local r = cam.CFrame.RightVector
					local flat = Vector3.new(r.X, 0, r.Z)
					if flat.Magnitude > 0.01 then
						moveX = hum.MoveDirection:Dot(flat.Unit)
					end
				end
				local keys = 0
				if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
					keys -= 1
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
					keys += 1
				end
				local dir = HudMath.steerDir(if keys ~= 0 then keys else moveX, steerButton)
				if dir ~= lastSteer then
					lastSteer = dir
					Ctx.fire("Steer", dir)
				end
				leftBtn.BackgroundColor3 = if dir < 0 then C.ChampGold else C.SuctionBlue
				rightBtn.BackgroundColor3 = if dir > 0 then C.ChampGold else C.SuctionBlue
				local credit = tonumber(Ctx.player:GetAttribute("EjectCredit")) or 0
				local canEject = ejectRemote
					and (credit > 0 or productReady())
					and Ctx.player:GetAttribute("EjectUsed") ~= true
				eject.Visible = canEject
				if canEject then
					ejectHint.Text = if credit > 0 then Content.Store.Owned .. " x" .. credit else ""
					if not ejectOffered then
						ejectOffered = true
						stopPulse = HudKit.pulse(eject, C.ChampGold)
						if Ctx.kit.fx then
							Ctx.kit.fx.toast(Content.Store.SelfEject.Desc, "gold")
						end
					end
				end
				steerHint.Visible = dev ~= "Touch" and pad.AbsoluteSize.X > 0
				if steerHint.Visible then
					steerHint.Text = Content.Input.Steer[dev] or ""
					steerHint.Position = UDim2.fromOffset(
						pad.AbsolutePosition.X + pad.AbsoluteSize.X / 2,
						pad.AbsolutePosition.Y - 4
					)
				end
			else
				steerHint.Visible = false
				ejectOffered = false
				if stopPulse then
					stopPulse()
					stopPulse = nil
				end
				if lastSteer ~= 0 then
					lastSteer = 0
					steerButton = 0
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("Controls", err)
		end
	end)
end

return Controls
