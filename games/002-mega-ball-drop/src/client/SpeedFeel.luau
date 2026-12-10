--!strict
--[[
	SpeedFeel (client): makes the Speed stat FEEL fast (GDD rev 8 §6; QA-30). Reads your Humanoid's WalkSpeed (set by
	the server from Formula.walkSpeed) while you run on the ground:
	- footstep dust at your feet that grows with WalkSpeed (Rate and size scale from 16 to 56)
	- speed lines (Fx.speedLines) every 1.4 s while running at WalkSpeed >= 30
	- a "whoosh" FOV +4 at WalkSpeed >= 40 (only with the normal player camera, never in the Fall Cam)
	The "26 -> 27" readout on level-up lives in Hud (GE:LevelUp).

	SpeedFeel.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Fx = require(script.Parent.Fall.Fx)

local Theme = Ctx.Theme
local LocalPlayer = Players.LocalPlayer

local SpeedFeel = {}

local LINES_AT = 30
local FOV_AT = 40
local FOV_BOOST = 4

local dust: ParticleEmitter? = nil
local dustChar: Model? = nil
local linesAt = 0
local boosted = false
local baseFov = 70

local function ensureDust(char: Model): ParticleEmitter?
	if dust and dustChar == char and dust.Parent then
		return dust
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return nil
	end
	local a = Instance.new("Attachment")
	a.Name = "MBDFeet"
	a.Position = Vector3.new(0, -2.9, 0.4)
	a.Parent = hrp
	local e = Instance.new("ParticleEmitter")
	e.Name = "SpeedDust"
	e.Color = ColorSequence.new(Theme.Colors.PlazaAlt or Theme.Colors.Flash, Theme.Colors.Flash)
	e.LightEmission = 0.1
	e.Lifetime = NumberRange.new(0.35, 0.55)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(50, 50)
	e.EmissionDirection = Enum.NormalId.Back
	e.Acceleration = Vector3.new(0, 4, 0)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Size = NumberSequence.new(0.5, 1.2)
	e.Rate = 0
	e.Enabled = false
	e.Parent = a
	dust = e
	dustChar = char
	return e
end

local function step()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum then
		return
	end
	local ws = hum.WalkSpeed
	local moving = hum.MoveDirection.Magnitude > 0.3 and hum.FloorMaterial ~= Enum.Material.Air
		and (LocalPlayer:GetAttribute("Deck") or 0) == 0
	local e = ensureDust(char)
	if e then
		local k = math.clamp((ws - 16) / 40, 0, 1)
		e.Enabled = moving and ws > 17
		e.Rate = 6 + 34 * k
		e.Size = NumberSequence.new(0.4 + 0.5 * k, 1 + 1.4 * k)
	end
	local now = os.clock()
	if moving and ws >= LINES_AT and now - linesAt > 1.4 and not Ctx.reducedMotion() then
		linesAt = now
		Fx.speedLines()
	end
	local cam = workspace.CurrentCamera
	if cam then
		local want = moving and ws >= FOV_AT and cam.CameraType == Enum.CameraType.Custom
		if boosted and cam.CameraType ~= Enum.CameraType.Custom then
			boosted = false -- the Fall Cam owns the FOV now; don't tween against it
		elseif want ~= boosted then
			if want then
				baseFov = cam.FieldOfView
			end
			boosted = want
			TweenService:Create(cam, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { FieldOfView = if want then baseFov + FOV_BOOST else baseFov }):Play()
		end
	end
end

function SpeedFeel.Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
end

return SpeedFeel
