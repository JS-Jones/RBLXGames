--!strict
--[[
	Mood: the client-side lighting layers over the world's Base preset (style.md "Lighting", Theme.Lighting):
	Draft (draft + reveal: calmer colour, blur behind the cards), Crossing (back to Base), Sweep (a 1 Hz warm-red tint
	pulse in the last 10 s), Results. One own ColorCorrectionEffect ("DSPMood", deltas from Base) + BlurEffect
	("DSPBlur") in Lighting; never touches the world-builder's effects.
	Mood.Start()
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Mood = {}

local L = Ctx.Theme.Lighting
local BASE = L.Base.ColorCorrection

function Mood.Start()
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "DSPMood"
	cc.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "DSPBlur"
	blur.Size = 0
	blur.Parent = Lighting

	local current = ""
	local function apply(name: string)
		if name == current then
			return
		end
		current = name
		local preset = L[name] or L.Crossing
		local c = preset.ColorCorrection or {}
		local t = TweenInfo.new(preset.Tween or 0.4)
		TweenService:Create(cc, t, {
			Saturation = (c.Saturation or BASE.Saturation) - BASE.Saturation,
			Contrast = (c.Contrast or BASE.Contrast) - BASE.Contrast,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		local b = preset.Blur
		TweenService:Create(blur, t, { Size = if b then b.Size else 0 }):Play()
	end

	local function want(): string
		local kp = Ctx.kitPhase()
		if kp == "Results" then
			return "Results"
		end
		local ph = Ctx.phase()
		if ph == "Draft" or ph == "Reveal" then
			return "Draft"
		end
		if ph == "Crossing" then
			local at = tonumber(Ctx.wattr("SweepAt")) or 0
			if at > 0 and Ctx.now() >= at then
				return "Sweep"
			end
		end
		return "Crossing"
	end

	local S = L.Sweep
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(function()
			local w = want()
			if w == "Sweep" then
				current = "Sweep"
				local k = (math.sin(os.clock() * math.pi * 2 * (S.PulseHz or 1)) + 1) / 2
				cc.TintColor = S.TintPulse:Lerp(S.ColorCorrection.TintColor, k)
				blur.Size = 0
			else
				apply(w)
			end
		end)
		if not ok then
			Ctx.warnOnce("Mood", err)
		end
	end)
end

return Mood
