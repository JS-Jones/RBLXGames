--!strict
--[[
	View/Mood: the client lighting layers over the world's Base preset (style.md "Lighting", Theme.Lighting).
	M1 (U1): HighSky above the Cloud Line (crisper, cooler, thinner air) and LowSky (= Base) below it, tweened over
	the preset's Tween. One own ColorCorrectionEffect "CooMood" (it multiplies with the world's Base effect, so it
	holds only the difference) plus the Atmosphere's Density. Never replaces the world-builder's effects.
	Later layers (Delivery, BigOrder, Home) go through Mood.push.

	Mood.Start()
	Mood.high(): boolean                    your bird is above the Cloud Line now (from its real height)
	Mood.push(name, seconds)                hold a Theme.Lighting preset for a while (later packages)
	Ctx.emit("sky", { high = boolean })     fires on every Cloud Line crossing (AirFx bursts wisps on it)
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Mood = {}

local L = Ctx.Theme.Lighting
local BASE = L.Base
local LINE = (Ctx.Config.Sky and Ctx.Config.Sky.CloudLineY) or Ctx.Theme.Sky.CloudLineY or 180
local HYST = 3 -- studs: no flicker when skimming the Cloud Line

local cc: ColorCorrectionEffect? = nil
local current = ""
local isHigh = false
local held: { name: string, untilAt: number }? = nil

-- the multiplier that turns Base's tint into the preset's tint (ColorCorrection effects multiply)
local function tintDelta(want: Color3?): Color3
	local base = BASE.ColorCorrection.TintColor
	if not want then
		return Color3.new(1, 1, 1)
	end
	local function ch(w: number, b: number): number
		return if b > 1e-3 then math.clamp(w / b, 0, 1) else 1
	end
	return Color3.new(ch(want.R, base.R), ch(want.G, base.G), ch(want.B, base.B))
end

local function apply(name: string)
	if name == current then
		return
	end
	current = name
	local preset = L[name] or L.LowSky or {}
	local c = preset.ColorCorrection or {}
	local b = BASE.ColorCorrection
	local info = TweenInfo.new(preset.Tween or 0.6, Enum.EasingStyle.Sine)
	local e = cc
	if e then
		TweenService:Create(e, info, {
			Saturation = (c.Saturation or b.Saturation) - b.Saturation,
			Contrast = (c.Contrast or b.Contrast) - b.Contrast,
			Brightness = (c.Brightness or b.Brightness) - b.Brightness,
			TintColor = tintDelta(c.TintColor),
		}):Play()
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local want = (preset.Atmosphere and preset.Atmosphere.Density) or BASE.Atmosphere.Density
	if atm and type(want) == "number" then
		TweenService:Create(atm, info, { Density = want }):Play()
	end
end

function Mood.high(): boolean
	return isHigh
end

function Mood.push(name: string, seconds: number)
	if L[name] then
		held = { name = name, untilAt = os.clock() + seconds }
	end
end

local function myHeight(): number?
	local Pilot = Ctx.control("Pilot")
	local r = Pilot and type(Pilot.root) == "function" and Pilot.root()
	if not r then
		local ch = Players.LocalPlayer.Character
		r = ch and ch:FindFirstChild("HumanoidRootPart")
	end
	return if r and r:IsA("BasePart") then r.Position.Y else nil
end

local started = false
function Mood.Start()
	if started then
		return
	end
	started = true
	local e = Instance.new("ColorCorrectionEffect")
	e.Name = "CooMood"
	e.Parent = Lighting
	cc = e
	apply("LowSky")
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(function()
			local y = myHeight()
			if y then
				local nowHigh = if isHigh then y > LINE - HYST else y > LINE + HYST
				if nowHigh ~= isHigh then
					isHigh = nowHigh
					Ctx.emit("sky", { high = nowHigh })
				end
			end
			local h = held
			if h and os.clock() < h.untilAt then
				apply(h.name)
			else
				held = nil
				apply(if isHigh then "HighSky" else "LowSky")
			end
		end)
		if not ok then
			Ctx.warnOnce("Mood", err)
		end
	end)
end

return Mood
