--!strict
--[[
	Slide (client): the ride down the east-tower spiral after your drop (decisions.md, owner's slide note).
	Contract §1.6: player attributes SlideT0 (server time) and SlideDeck (the entry floor, 0 = not riding); this client
	drives its own HRP by Motion.slidePos(deck, dt); at T0 + Motion.slideTime(deck) the server PivotTos it to the exit.
	- Ride camera: chases the rider from behind and above, FOV 82, eased in over 0.35 s; speed lines every 0.45 s.
	- SKIP button (bottom centre, >= 56 px, clear of the thumbstick and jump button): fires Remotes.SkipSlide
	  (the existing Home teleport on the server); hidden if that remote doesn't exist.
	- A cloud puff on landing.

	Slide.Start()     Slide.riding(): boolean
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local FallMath = require(script.Parent.FallMath)
local Fx = require(script.Parent.Fall.Fx)
local Home = require(script.Parent.Home)
local FallCam = require(script.Parent.Fall.Camera)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudLayout = require(script.Parent.HudLayout)

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Slide = {}

local riding = false
local camOn = false
local blend = 0
local startCF: CFrame? = nil
local lastPos: Vector3? = nil
local look = Vector3.new(0, 0, -1)
local linesAt = 0
local skipBtn: TextButton? = nil
local skipTip: TextLabel? = nil
local xpSnap: { [string]: number }? = nil

local function attr(name: string): any
	return LocalPlayer:GetAttribute(name)
end

function Slide.riding(): boolean
	return riding
end

local function skipRemote(): RemoteEvent?
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild("SkipSlide")
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function puff(pos: Vector3)
	for _ = 1, 10 do
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 1.5
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Theme.Colors.Cloud
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Position = pos + Vector3.new(math.random(-2, 2), -2, math.random(-2, 2))
		p.Parent = workspace
		TweenService:Create(p, TweenInfo.new(0.5), { Size = Vector3.one * 4, Transparency = 1, Position = p.Position + Vector3.new(0, 2, 0) }):Play()
		Debris:AddItem(p, 0.6)
	end
end

local function drive(hrp: BasePart): boolean
	local Motion: any = Ctx.Motion
	local t0, deck = attr("SlideT0"), attr("SlideDeck")
	if not Motion or type(Motion.slidePos) ~= "function" or type(t0) ~= "number" or type(deck) ~= "number" then
		return false
	end
	local ok, pos = pcall(Motion.slidePos, deck, Ctx.now() - t0)
	if not ok or typeof(pos) ~= "Vector3" then
		return false
	end
	local p = pos :: Vector3
	local prev = lastPos or p
	local d = p - prev
	if d.Magnitude > 0.05 then
		look = d.Unit
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = hrp.CFrame.LookVector
	end
	hrp.CFrame = CFrame.lookAt(p, p + flat.Unit)
	hrp.AssemblyLinearVelocity = Vector3.zero
	lastPos = p
	return true
end

local function camera(dt: number, hrp: BasePart)
	local cam = workspace.CurrentCamera
	if not cam or FallCam.active() then
		return -- the Fall Cam is still showing the slam; take over after it hands back
	end
	if not camOn then
		camOn = true
		blend = 0
		startCF = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
	end
	if not lastPos then
		local v = hrp.AssemblyLinearVelocity
		if v.Magnitude > 2 then
			look = v.Unit
		end
	end
	blend = math.min(1, blend + dt / 0.35)
	local fwd = Vector3.new(look.X, 0, look.Z)
	if fwd.Magnitude < 0.05 then
		fwd = Vector3.new(0, 0, -1)
	end
	fwd = fwd.Unit
	local eye = hrp.Position - fwd * 13 + Vector3.new(0, 7, 0)
	local cf = CFrame.lookAt(eye, hrp.Position + fwd * 6 - Vector3.new(0, 2, 0))
	local s = startCF
	if blend < 1 and s then
		cf = s:Lerp(cf, 1 - (1 - blend) * (1 - blend))
	end
	cam.CFrame = cf
	cam.FieldOfView = 70 + 12 * blend
	if os.clock() - linesAt > 0.45 and not Ctx.reducedMotion() then
		linesAt = os.clock()
		Fx.speedLines()
	end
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

local function step(dt: number)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local deck = attr("SlideDeck")
	local on = type(deck) == "number" and deck > 0 and hrp ~= nil and hrp:IsA("BasePart")
	if on and hrp and hrp:IsA("BasePart") then
		if not riding then
			riding = true
			lastPos = nil
			xpSnap = nil
			Audio.play("Whoosh", 0.9, 0.6)
			Ctx.emit("Sliding", true)
		end
		camera(dt, hrp)
	elseif riding then
		riding = false
		lastPos = nil
		if hum then
			hum.PlatformStand = false
		end
		releaseCamera()
		Ctx.emit("Sliding", false)
		if hrp and hrp:IsA("BasePart") then
			puff(hrp.Position)
		end
	end
	local b = skipBtn
	if b then
		local show = riding and skipRemote() ~= nil
		if b.Visible ~= show then
			b.Visible = show
			local tip = skipTip
			if tip then
				tip.Visible = show
			end
			if show then
				Feedback.pop(b, 1.2)
			end
		end
	end
end

-- rev 5: the slide trains you. While riding, every XP gain in a pushed State pops "+N XP" over your head.
local function total(s: any): { [string]: number }?
	if type(s) ~= "table" then
		return nil
	end
	local out = {}
	for _, stat in { "strength", "speed", "jump" } do
		local v = s[stat]
		if type(v) == "table" then
			-- level * 1e9 keeps a level-up from reading as a loss
			out[stat] = (tonumber(v.level) or 0) * 1e9 + (tonumber(v.xp) or 0)
		end
	end
	return out
end

local function onState(s: any)
	local now = total(s)
	if not riding or not now then
		xpSnap = now
		return
	end
	local prev = xpSnap
	xpSnap = now
	if not prev then
		return
	end
	local gain = 0
	for stat, v in now do
		local d = v - (prev[stat] or v)
		if d > 0 and d < 1e9 then
			gain += d
		elseif d >= 1e9 then
			gain += (tonumber(s[stat] and s[stat].xp) or 0) -- levelled up: count the new level's XP
		end
	end
	local char = LocalPlayer.Character
	local headPart = char and char:FindFirstChild("Head")
	if gain >= 1 and headPart and headPart:IsA("BasePart") then
		local S = Theme.Stats or {}
		Feedback.float(headPart.Position + Vector3.new(0, 2.5, 0), FallMath.fill(Content.Training.SlideXp, Ctx.Format.short(math.floor(gain + 0.5))), S.Speed or Theme.Colors.Gold)
	end
end

function Slide.Start()
	local gui = Widgets.screen("MBDSlide", 7, false)
	local b = Widgets.button(gui, Content.Buttons.Skip, function()
		local r = skipRemote()
		if r and riding then
			Home.skip(function()
				r:FireServer()
			end)
		end
	end, "Dark", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.fromOffset(150, UI.ButtonHeight),
		Visible = false,
	})
	skipBtn = b
	HudLayout.bind(b, "skip")
	local tip = Widgets.text(gui, Content.Training.SkipTip, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28 - UI.ButtonHeight - 6),
		Size = UDim2.fromOffset(340, 26),
		Visible = false,
	}, { body = true, max = UI.TextSizes.Small, color = Theme.Colors.TextDim })
	skipTip = tip
	HudLayout.bind(tip, "skipTip")
	Ctx.on("State", onState)
	RunService:BindToRenderStep("MBDSlide", Enum.RenderPriority.Camera.Value + 1, step)
	-- Drive the rider before physics (like the Drop Rail), so the character never fights the path.
	RunService.PreSimulation:Connect(function()
		local deck = attr("SlideDeck")
		if type(deck) ~= "number" or deck <= 0 then
			return
		end
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hrp:IsA("BasePart") and drive(hrp) and hum then
			hum.PlatformStand = true
		end
	end)
end

return Slide
