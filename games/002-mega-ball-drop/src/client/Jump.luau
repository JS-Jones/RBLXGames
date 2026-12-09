--!strict
--[[
	Jump (client): Super Jump (contract §1.7). When you stand on a Jump Pad (Layout.padAt) the pad prompt appears:
	a SUPER JUMP button (56 px circle, above the DROP spot, clear of the thumbstick and the jump button) plus a world
	tag over the pad saying where it takes you. Space / gamepad A also jump while you're on a pad. Below Speed 6 the
	tag shows the lock ("SPEED 6") instead. The press only sends the intent (SuperJump remote); when the server sets
	JumpT0/JumpFrom/JumpTo/JumpSide, this client flies its own HRP along Motion.jumpPos for Jump.Time, then the server
	PivotTos it onto the target pad (authoritative).

	Jump.Start()      Jump.flying(): boolean
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Jump = {}

local button: TextButton? = nil
local tag: BillboardGui? = nil
local tagText: TextLabel? = nil
local tagAnchor: BasePart? = nil
local padSide: number? = nil
local padFloor: number? = nil
local flying = false
local busy = false
local lastPress = 0

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

function Jump.flying(): boolean
	return flying
end

local function unlocked(): boolean
	local s = Ctx.state
	return type(s) == "table" and s.jumpUnlocked == true
end

local function target(f: number): number
	local s = Ctx.state
	local per = if type(s) == "table" then tonumber(s.jumpFloors) or 1 else 1
	local top = if type(s) == "table" then tonumber(s.topFloor) or 1 else 1
	return math.min(f + per, top)
end

local function reasonText(reason: any): string?
	if reason == "locked" then
		return FallMath.fill(Content.Training.DeckLocked, Ctx.cfg("Jump.UnlockSpeed", 6))
	elseif reason == "top" then
		return Content.Training.JumpLocked
	end
	return nil -- pad / cooldown / busy: just the deny sound
end

local function press()
	if busy or flying or os.clock() - lastPress < 0.3 then
		return
	end
	lastPress = os.clock()
	busy = true
	local b = button
	if b then
		Feedback.pop(b, 0.9)
	end
	task.spawn(function()
		local r = Ctx.remote("SuperJump")
		local ok, res = false, nil
		if r and r:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (r :: RemoteFunction):InvokeServer()
			end)
		end
		busy = false
		if ok and type(res) == "table" and res.ok then
			Audio.play("JumpPad", 0.95 + math.random() * 0.1, 0.7)
			Fx.speedLines()
		else
			local reason = if ok and type(res) == "table" then res.reason else nil
			local txt = reasonText(reason)
			if txt then
				Feedback.toast(txt, "bad")
			end
			Audio.play("Deny", 1, 0.5)
		end
	end)
end

local function onPad(): (number?, number?)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local Layout = Ctx.Layout
	if not hrp or not hrp:IsA("BasePart") or type(Layout.padAt) ~= "function" then
		return nil, nil
	end
	if num("Deck") > 0 or (LocalPlayer:GetAttribute("Station") or "") ~= "" then
		return nil, nil
	end
	local ok, side, f = pcall(Layout.padAt, hrp.Position)
	if ok and side and f then
		return side, f
	end
	return nil, nil
end

-- Flight: drive our own HRP along Motion.jumpPos from the server's attributes.
local function fly()
	local Motion = Ctx.Motion
	local t0 = LocalPlayer:GetAttribute("JumpT0")
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local active = Motion and type(t0) == "number" and t0 > 0 and hrp and hrp:IsA("BasePart")
	if active then
		local dt = Ctx.now() - (t0 :: number)
		local ok, pos, done = pcall(Motion.jumpPos, num("JumpSide"), num("JumpFrom"), num("JumpTo"), dt)
		if ok and typeof(pos) == "Vector3" and not done and dt >= 0 then
			if not flying then
				flying = true
				Ctx.emit("Jumping", true)
			end
			if hum and not hum.PlatformStand then
				hum.PlatformStand = true
			end
			local h = hrp :: BasePart
			local flat = Vector3.new(h.CFrame.LookVector.X, 0, h.CFrame.LookVector.Z)
			if flat.Magnitude < 0.05 then
				flat = Vector3.new(0, 0, -1)
			end
			h.CFrame = CFrame.lookAt(pos, pos + flat.Unit)
			h.AssemblyLinearVelocity = Vector3.zero
			return
		end
	end
	if flying then
		flying = false
		if hum then
			hum.PlatformStand = false
		end
		Ctx.emit("Jumping", false)
	end
end

local function step()
	fly()
	local side, f = onPad()
	padSide, padFloor = side, f
	local show = side ~= nil and f ~= nil and not flying
	local can = show and unlocked() and target(f :: number) > (f :: number)
	local b = button
	if b and b.Visible ~= (can == true) then
		b.Visible = can == true
		if can then
			Feedback.pop(b, 1.25)
		end
	end
	local g = tag
	if g then
		g.Enabled = show
		if show and f then
			local anchor = tagAnchor
			local Layout = Ctx.Layout
			if anchor and type(Layout.padPos) == "function" then
				local okP, p = pcall(Layout.padPos, side, f)
				if okP and typeof(p) == "Vector3" then
					anchor.Position = p + Vector3.new(0, 7, 0)
				end
			end
			local tt = tagText
			if tt then
				if not unlocked() then
					tt.Text = FallMath.fill(Content.Signs.DeckLocked, Ctx.cfg("Jump.UnlockSpeed", 6))
					tt.TextColor3 = Theme.Colors.Warn
				elseif target(f) > f then
					tt.Text = Content.Signs.JumpPad .. "\n" .. string.upper(Ctx.floorName(target(f)))
					tt.TextColor3 = Ctx.gem(target(f))
				else
					tt.Text = Content.Training.JumpLocked
					tt.TextColor3 = Theme.Colors.TextDim
				end
			end
		end
	end
end

function Jump.Start()
	local gui = Widgets.screen("MBDJump", 7, false)
	local size = 96
	local b = Instance.new("TextButton")
	b.Name = "SuperJump"
	b.AutoButtonColor = false
	b.Text = ""
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(size, size)
	b.Position = if UserInputService.TouchEnabled then UDim2.new(1, -40, 1, -170) else UDim2.new(1, -56, 1, -70)
	b.BackgroundColor3 = (Theme.Stats and Theme.Stats.Jump) or Theme.Colors.Mint
	b.Visible = false
	HudKit.corner(b, size)
	HudKit.stroke(b, Theme.Colors.Flash, 4, 0.2)
	local l = Widgets.text(b, Content.Buttons.SuperJump, {
		Position = UDim2.fromScale(0.1, 0.22),
		Size = UDim2.fromScale(0.8, 0.4),
		TextColor3 = Theme.Colors.Flash,
	}, { max = UI.TextSizes.Body })
	l.Font = UI.Font
	local sub = Widgets.text(b, "", {
		Position = UDim2.fromScale(0.15, 0.62),
		Size = UDim2.fromScale(0.7, 0.2),
		TextColor3 = Theme.Colors.Flash,
	}, { max = UI.TextSizes.Small })
	sub.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then Content.Input.Jump.Touch else Content.Input.Jump.Keyboard
	b.Activated:Connect(press)
	b.Parent = gui
	button = b

	local anchor = Instance.new("Part")
	anchor.Name = "JumpPadTag"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = Vector3.new(0, -300, 0)
	anchor.Parent = workspace
	tagAnchor = anchor
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 70)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = anchor
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = UI.Font
	t.TextScaled = true
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = UI.TextStroke
	t.TextColor3 = Theme.Colors.Flash
	t.Parent = bb
	bb.Parent = anchor
	tag = bb
	tagText = t

	-- Space / gamepad A: Super Jump only while on a pad (higher priority than the normal jump), else pass through.
	ContextActionService:BindActionAtPriority("MBDSuperJump", function(_name, state, _input)
		if padSide == nil or padFloor == nil or not unlocked() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			press()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

	Ctx.on("GE:Jumped", function(p: any)
		if type(p) == "table" and type(p.to) == "number" then
			Feedback.banner(string.upper(Ctx.floorName(p.to)), Ctx.gem(p.to), 1.2)
			Fx.shake(0.2, 0.2)
		end
	end)
	RunService.PreSimulation:Connect(step)
end

return Jump
