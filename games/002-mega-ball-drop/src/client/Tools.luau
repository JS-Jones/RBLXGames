--!strict
--[[
	Tools (client): the pass tools (contract-monetization §3, §4, §6; GDD §17).
	- Toggles (Speed Coil, Jump Coil, Auto-Pour): a row of 56 px buttons on the right, under the event lines, shown
	  only while Pass_<Key> is true; tap -> the Tool remote (key, on). Lit from Tool_<Key> (server-confirmed).
	- CARPET (Flying Carpet pass): a bottom-centre button, shown at the Pile or on a Jump Pad (Layout.padAt) while not
	  on a deck, sliding or flying; "CARPET 5s" while cooling down (state.carpetReadyAt / GameEvent Carpet). Tap -> a
	  floor picker (unlocked floors only: state.topFloor) -> Carpet(floor) RemoteFunction; refusals toast by reason.
	- Flight: while CarpetT0 > 0 this client drives its HRP by Motion.carpetPos(CarpetFrom, CarpetDest, now - T0)
	  (the server pivots it at the end); a chase camera (FOV 82, speed lines) and a low-poly carpet (Theme.Tools.Carpet)
	  under every flying player, for everyone. GameEvent CarpetLanded { floor } -> a gem banner + a puff.
	- VIP: a gold "VIP" tag over the head of every player whose VIP attribute is true.

	Tools.Start()     Tools.flying(): boolean
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local FallCam = require(script.Parent.Fall.Camera)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors
local W = Content.Robux
local LocalPlayer = Players.LocalPlayer

local Tools = {}

local TOGGLES = { "SpeedCoil", "JumpCoil", "AutoPour" }
local TOGGLE_COLOR = { SpeedCoil = C.Stairs, JumpCoil = C.Mint, AutoPour = C.Violet }
local toggleBtns: { [string]: TextButton } = {}
local pending: { [string]: { on: boolean, at: number } } = {}

local carpetBtn: TextButton? = nil
local picker: any = nil
local pickerGrid: ScrollingFrame? = nil
local readyAt = 0
local asking = false

local flying = false
local camOn = false
local blend = 0
local startCF: CFrame? = nil
local linesAt = 0
local carpets: { [Player]: Model } = {}

local function attr(name: string): any
	return LocalPlayer:GetAttribute(name)
end

function Tools.flying(): boolean
	return flying
end

-- Toggles ---------------------------------------------------------------------------------------------------------
local function toolOn(key: string): boolean
	local p = pending[key]
	if p and os.clock() - p.at < 2 then
		return p.on
	end
	local a = attr("Tool_" .. key)
	if type(a) == "boolean" then
		return a
	end
	local s = Ctx.state
	return type(s) == "table" and type(s.tools) == "table" and s.tools[key] == true
end

local function paintToggles()
	local n = 0
	for _, key in TOGGLES do
		local b = toggleBtns[key]
		if not b then
			continue
		end
		local owned = attr("Pass_" .. key) == true
		b.Visible = owned
		if owned then
			b.LayoutOrder = n
			n += 1
			local on = toolOn(key)
			local col = TOGGLE_COLOR[key]
			b.BackgroundColor3 = if on then col else C.Backboard
			local st = b:FindFirstChild("State")
			if st and st:IsA("TextLabel") then
				st.Text = if on then W.Toggle.On else W.Toggle.Off
				st.TextColor3 = if on then UI.TextStroke else C.Metal
			end
			local nm = b:FindFirstChild("Name")
			if nm and nm:IsA("TextLabel") then
				nm.TextColor3 = if on then UI.TextStroke else col
			end
		end
	end
end

local function toggle(key: string)
	local r = Ctx.remote("Tool")
	if not r or not r:IsA("RemoteEvent") then
		return
	end
	local on = not toolOn(key)
	pending[key] = { on = on, at = os.clock() }
	r:FireServer(key, on)
	Audio.play("Click", if on then 1.2 else 0.9, 0.6)
	paintToggles()
	local b = toggleBtns[key]
	if b then
		HudKit.pop(b, 1.15)
	end
end

local function buildToggles(gui: ScreenGui)
	local row = Instance.new("Frame")
	row.Name = "Toggles"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(1, 0)
	row.Position = UDim2.new(1, -12, 0, 8 + 2 * (UI.ButtonHeight + 8) + 92)
	row.Size = UDim2.fromOffset(3 * 82, 56)
	row.Parent = gui
	local l = HudKit.list(row, 6, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Right
	for _, key in TOGGLES do
		local b = Instance.new("TextButton")
		b.Name = key
		b.Text = ""
		b.AutoButtonColor = false
		b.Size = UDim2.fromOffset(76, 56)
		b.BackgroundColor3 = C.Backboard
		b.Visible = false
		HudKit.corner(b, 14)
		HudKit.stroke(b, TOGGLE_COLOR[key], 3, 0)
		local nm = Widgets.text(b, string.upper((W.Passes[key] or { Name = key }).Name), {
			Name = "Name",
			Position = UDim2.fromScale(0.05, 0.06),
			Size = UDim2.fromScale(0.9, 0.4),
		}, { max = 13 })
		nm.Name = "Name"
		local st = Widgets.text(b, W.Toggle.Off, {
			Position = UDim2.fromScale(0.05, 0.46),
			Size = UDim2.fromScale(0.9, 0.48),
		}, { max = 22 })
		st.Name = "State"
		st.Font = UI.Font
		b.Activated:Connect(function()
			toggle(key)
		end)
		b.Parent = row
		toggleBtns[key] = b
	end
	paintToggles()
end

-- Carpet: where can I fly from? -----------------------------------------------------------------------------------
local function hrpOf(plr: Player): BasePart?
	local char = plr.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

local function atLaunch(): boolean
	local hrp = hrpOf(LocalPlayer)
	if not hrp then
		return false
	end
	local deck, slide = attr("Deck"), attr("SlideDeck")
	if (type(deck) == "number" and deck > 0) or (type(slide) == "number" and slide > 0) then
		return false
	end
	local t0 = attr("JumpT0")
	if type(t0) == "number" and t0 > 0 then
		return false
	end
	local pos = hrp.Position
	local L = Ctx.Layout
	local pile = L.Pile
	if pile and typeof(pile.Center) == "Vector3" then
		local r = (pile.Radius or 8) + Ctx.cfg("Pile.Reach", 10)
		local dx, dz = pos.X - pile.Center.X, pos.Z - pile.Center.Z
		if dx * dx + dz * dz <= r * r and pos.Y < Ctx.cfg("Pile.MaxY", 14) then
			return true
		end
	end
	if type(L.padAt) == "function" then
		local ok, side = pcall(L.padAt, pos)
		if ok and side ~= nil then
			return true
		end
	end
	return false
end

local function topFloor(): number
	local s = Ctx.state
	return if type(s) == "table" then tonumber(s.topFloor) or 1 else 1
end

local function refuse(reason: string?)
	local R = (W :: any).CarpetRefused -- REQUEST for game-designer: Content.Robux.CarpetRefused[reason]
	local text = (type(R) == "table" and R[reason or ""]) or Content.AbilityRefused[reason or ""] or Content.AbilityRefused.Default
	Feedback.toast(text, "error", 2.5)
	Audio.play("Deny", 1, 0.6)
end

local function fly(floor: number)
	if asking then
		return
	end
	local r = Ctx.remote("Carpet")
	if not r or not r:IsA("RemoteFunction") then
		return
	end
	asking = true
	if picker then
		picker.close()
	end
	task.spawn(function()
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer(floor)
		end)
		asking = false
		if not ok or type(res) ~= "table" then
			refuse(nil)
		elseif res.ok ~= true then
			refuse(if type(res.reason) == "string" then res.reason else nil)
		end
	end)
end

local function fillPicker()
	local grid = pickerGrid
	if not grid then
		return
	end
	for _, ch in grid:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local top = topFloor()
	for k = 1, Ctx.floors() do
		local open = k <= top
		local gem = Ctx.gem(k)
		local b = Widgets.button(grid, "", function()
			if open then
				fly(k)
			else
				Audio.play("Deny", 1, 0.5)
			end
		end, "Dark", { LayoutOrder = k })
		b.BackgroundColor3 = if open then C.Backboard else Color3.fromRGB(40, 40, 52)
		HudKit.stroke(b, if open then gem else C.Metal, 3, if open then 0 else 0.6)
		Widgets.text(b, tostring(k), {
			Position = UDim2.fromScale(0, 0),
			Size = UDim2.fromScale(1, 0.5),
			TextColor3 = if open then gem else C.Metal,
		}, { max = 30 }).Font = UI.Font
		Widgets.text(b, if open then string.upper(Ctx.floorName(k)) else "🔒", {
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromScale(1, 0.45),
			TextColor3 = if open then C.Flash else C.Metal,
		}, { body = true, max = 16 })
	end
end

local function openPicker()
	if not picker or asking then
		return
	end
	if Ctx.now() < readyAt then
		refuse("cooldown")
		return
	end
	fillPicker()
	picker.open()
end

local function buildCarpetUi(gui: ScreenGui)
	local b = Widgets.button(gui, W.Carpet, openPicker, "Accent", {
		Name = "Carpet",
		BackgroundColor3 = (Theme.Tools and Theme.Tools.Carpet and Theme.Tools.Carpet.Body) or C.Pink,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.fromOffset(170, UI.ButtonHeight),
		Visible = false,
	})
	HudKit.stroke(b, C.Gold, 3, 0)
	carpetBtn = b
	picker = Widgets.modal("CarpetPicker", W.CarpetPick)
	local grid = Widgets.grid(picker.body, if Widgets.small() then UDim2.fromOffset(110, 74) else UDim2.fromOffset(140, 90))
	pickerGrid = grid
	local close = Widgets.button(picker.header, "X", function()
		picker.close()
	end, "Bad", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(48, 46),
	})
	close.Name = "Close"
end

local lastShow = false
local function paintCarpet()
	local b = carpetBtn
	if not b then
		return
	end
	local show = attr("Pass_FlyingCarpet") == true and not flying and atLaunch()
	if show ~= lastShow then
		lastShow = show
		b.Visible = show
		if show then
			HudKit.pop(b, 1.2)
		elseif picker and picker.isOpen() and not asking then
			picker.close()
		end
	end
	if show then
		local s = Ctx.state
		local ra = math.max(readyAt, if type(s) == "table" then tonumber(s.carpetReadyAt) or 0 else 0)
		local left = ra - Ctx.now()
		b.Text = if left > 0 then W.Carpet .. " " .. math.ceil(left) .. "s" else W.Carpet
		b.BackgroundTransparency = if left > 0 then 0.4 else 0
	end
end

-- Carpet visuals (everyone) -----------------------------------------------------------------------------------------
local function makeCarpet(): Model
	local T = (Theme.Tools and Theme.Tools.Carpet) or { Body = C.Pink, Inner = C.Violet, Centre = C.Gold, Trim = C.Gold }
	local m = Instance.new("Model")
	m.Name = "FlyingCarpet"
	local function part(size: Vector3, cf: CFrame, color: Color3, neon: boolean?, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		return p
	end
	local body = part(Vector3.new(6, 0.4, 9), CFrame.new(), T.Body)
	m.PrimaryPart = body
	part(Vector3.new(4.4, 0.42, 7.4), CFrame.new(0, 0.02, 0), T.Inner)
	part(Vector3.new(2, 0.44, 3), CFrame.new(0, 0.04, 0), T.Centre)
	for _, s in { -1, 1 } do
		part(Vector3.new(0.3, 0.46, 9), CFrame.new(s * 2.95, 0.03, 0), T.Trim, true)
		part(Vector3.new(6, 0.46, 0.3), CFrame.new(0, 0.03, s * 4.45), T.Trim, true)
		for _, z in { -1, 1 } do
			part(Vector3.new(0.7, 0.7, 0.7), CFrame.new(s * 3, -0.2, z * 4.5), T.Trim, false, Enum.PartType.Ball)
		end
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-2.5, 0.2, 4.4)
	a0.Parent = body
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(2.5, 0.2, 4.4)
	a1.Parent = body
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.5
	trail.Color = ColorSequence.new(C.Flash)
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = 1
	trail.Parent = body
	m.Parent = workspace
	return m
end

local function puff(pos: Vector3, color: Color3)
	for _ = 1, 10 do
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 1.4
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Position = pos + Vector3.new(math.random(-3, 3), math.random(-1, 1), math.random(-3, 3))
		p.Parent = workspace
		TweenService:Create(p, TweenInfo.new(0.5), { Size = Vector3.one * 3.5, Transparency = 1 }):Play()
		Debris:AddItem(p, 0.6)
	end
end

local function carpetVisuals()
	local now = Ctx.now()
	for _, plr in Players:GetPlayers() do
		local t0 = plr:GetAttribute("CarpetT0")
		local hrp = hrpOf(plr)
		local on = type(t0) == "number" and t0 > 0 and hrp ~= nil
		local m = carpets[plr]
		if on and hrp then
			if not m then
				m = makeCarpet()
				carpets[plr] = m
			end
			local bob = math.sin((now - (t0 :: number)) * math.pi * 2 / 1.5) * 0.3
			local look = hrp.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude < 0.05 then
				flat = Vector3.new(0, 0, -1)
			end
			local pos = hrp.Position - Vector3.new(0, 3.1 - bob, 0)
			if m then
				m:PivotTo(CFrame.lookAt(pos, pos + flat.Unit))
			end
		elseif m then
			carpets[plr] = nil
			local pv = m:GetPivot().Position
			m:Destroy()
			puff(pv, C.Gold)
		end
	end
	for plr, m in carpets do
		if plr.Parent == nil then
			m:Destroy()
			carpets[plr] = nil
		end
	end
end

-- Flight (own HRP + camera) ---------------------------------------------------------------------------------------
local function drive(hrp: BasePart): boolean
	local Motion: any = Ctx.Motion
	local t0, from, dest = attr("CarpetT0"), attr("CarpetFrom"), attr("CarpetDest")
	if not Motion or type(t0) ~= "number" or t0 <= 0 or typeof(from) ~= "Vector3" or typeof(dest) ~= "Vector3" then
		return false
	end
	local ok, pos = pcall(Motion.carpetPos, from, dest, Ctx.now() - t0)
	if not ok or typeof(pos) ~= "Vector3" then
		return false
	end
	local d = Vector3.new(dest.X - from.X, 0, dest.Z - from.Z)
	if d.Magnitude < 0.1 then
		d = Vector3.new(0, 0, -1)
	end
	hrp.CFrame = CFrame.lookAt(pos, pos + d.Unit)
	hrp.AssemblyLinearVelocity = Vector3.zero
	return true
end

local function releaseCamera()
	if not camOn then
		return
	end
	camOn = false
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
	end
end

local function camera(dt: number, hrp: BasePart)
	local cam = workspace.CurrentCamera
	if not cam or FallCam.active() then
		return
	end
	if not camOn then
		camOn = true
		blend = 0
		startCF = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
	end
	blend = math.min(1, blend + dt / 0.4)
	local fwd = hrp.CFrame.LookVector
	fwd = Vector3.new(fwd.X, 0, fwd.Z)
	fwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.new(0, 0, -1)
	local eye = hrp.Position - fwd * 16 + Vector3.new(0, 9, 0)
	local cf = CFrame.lookAt(eye, hrp.Position + fwd * 8 + Vector3.new(0, 2, 0))
	local s = startCF
	if blend < 1 and s then
		cf = s:Lerp(cf, 1 - (1 - blend) * (1 - blend))
	end
	cam.CFrame = cf
	cam.FieldOfView = 70 + 12 * blend
	if os.clock() - linesAt > 0.4 and not Ctx.reducedMotion() then
		linesAt = os.clock()
		Fx.speedLines()
	end
end

local function step(dt: number)
	local hrp = hrpOf(LocalPlayer)
	local t0 = attr("CarpetT0")
	local on = type(t0) == "number" and t0 > 0 and hrp ~= nil
	if on and hrp then
		if not flying then
			flying = true
			Audio.play("Whoosh", 1.1, 0.7)
			Audio.play("JumpPad", 0.9, 0.5)
			Ctx.emit("Flying", true)
		end
		camera(dt, hrp)
	elseif flying then
		flying = false
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
		releaseCamera()
		Ctx.emit("Flying", false)
	end
	carpetVisuals()
end

-- VIP tags ----------------------------------------------------------------------------------------------------------
local function vipTag(plr: Player)
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("MBDVip")
	local on = plr:GetAttribute("VIP") == true
	if not on then
		if old then
			old:Destroy()
		end
		return
	end
	if old then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "MBDVip"
	bb.Size = UDim2.fromOffset(70, 26)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundColor3 = C.Gold
	l.Text = "VIP"
	l.Font = UI.Font
	l.TextScaled = true
	l.TextColor3 = UI.TextStroke
	HudKit.corner(l, 8)
	HudKit.stroke(l, C.Flash, 2, 0.2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	l.Parent = bb
	bb.Parent = head
end

local function watchPlayer(plr: Player)
	plr:GetAttributeChangedSignal("VIP"):Connect(function()
		vipTag(plr)
	end)
	plr.CharacterAdded:Connect(function(char: Model)
		char:WaitForChild("Head", 10)
		vipTag(plr)
	end)
	if plr.Character then
		task.spawn(vipTag, plr)
	end
end

function Tools.Start()
	local gui = Widgets.screen("MBDTools", 7, false)
	buildToggles(gui)
	buildCarpetUi(gui)
	LocalPlayer.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 5) == "Pass_" or string.sub(name, 1, 5) == "Tool_" then
			if string.sub(name, 1, 5) == "Tool_" then
				pending[string.sub(name, 6)] = nil
			end
			paintToggles()
		end
	end)
	Ctx.on("State", function()
		paintToggles()
		if picker and picker.isOpen() then
			fillPicker()
		end
	end)
	Ctx.on("GE:Carpet", function(p: any)
		local t0 = if type(p) == "table" then tonumber(p.t0) else nil
		readyAt = (t0 or Ctx.now()) + Ctx.cfg("Tools.CarpetCooldown", 8)
		local to = if type(p) == "table" then tonumber(p.to) else nil
		if to then
			Feedback.toast(string.upper(Ctx.floorName(to)) .. "!", "gold", 2)
		end
	end)
	Ctx.on("GE:CarpetLanded", function(p: any)
		local floor = if type(p) == "table" then tonumber(p.floor) else nil
		if floor then
			Feedback.banner(string.upper(Ctx.floorName(floor)), Ctx.gem(floor), 1.6, Content.Onboarding.HoldDrop)
			Feedback.flash(Ctx.gem(floor), 0.2)
			local hrp = hrpOf(LocalPlayer)
			if hrp then
				puff(hrp.Position - Vector3.new(0, 2.5, 0), Ctx.gem(floor))
			end
			Audio.play("Whump", 1, 0.6)
		end
	end)
	for _, plr in Players:GetPlayers() do
		watchPlayer(plr)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(plr: Player)
		local m = carpets[plr]
		if m then
			m:Destroy()
			carpets[plr] = nil
		end
	end)
	RunService:BindToRenderStep("MBDCarpet", Enum.RenderPriority.Camera.Value + 2, step)
	RunService.PreSimulation:Connect(function()
		local t0 = attr("CarpetT0")
		if type(t0) ~= "number" or t0 <= 0 then
			return
		end
		local char = LocalPlayer.Character
		local hrp = hrpOf(LocalPlayer)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and drive(hrp) and hum then
			hum.PlatformStand = true
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			paintCarpet()
		end
	end)
end

return Tools
