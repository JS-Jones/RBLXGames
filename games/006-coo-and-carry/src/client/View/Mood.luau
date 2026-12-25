--!strict
--[[
	View/Mood: the client lighting layers over the world's Base preset (style.md "Lighting", Theme.Lighting).
	M1 (U1): HighSky above the Cloud Line (crisper, cooler, thinner air) and LowSky (= Base) below it, tweened over
	the preset's Tween. One own ColorCorrectionEffect "CooMood" (it multiplies with the world's Base effect, so it
	holds only the difference), one own BloomEffect "CooMoodBloom" (adds to the world's Bloom: holds only the extra)
	and the Atmosphere's Density. Never replaces the world-builder's effects.
	Layers (U4/U5): a pushed preset overrides only the parts it has (Delivery = Bloom only, so the sky tint stays;
	Home = its own ColorCorrection), and in the last BigOrder.LastSeconds of an unfilled Big Order the tint pulses
	between BigOrder.TintColor and TintPulse at PulseHz (workspace OrderTown / OrderUntil / OrderGot / OrderNeed).

	Mood.Start()
	Mood.high(): boolean                    your bird is above the Cloud Line now (from its real height)
	Mood.push(name, seconds)                hold a Theme.Lighting preset for a while (later packages)
	Ctx.emit("sky", { high = boolean })     fires on every Cloud Line crossing (AirFx bursts wisps on it)
]]
local Lighting = game:GetService("Lighting")
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Mood = {}

local L = Ctx.Theme.Lighting
local BASE = L.Base
local LINE = (Ctx.Config.Sky and Ctx.Config.Sky.CloudLineY) or Ctx.Theme.Sky.CloudLineY or 180
local HYST = 3 -- studs: no flicker when skimming the Cloud Line

local cc: ColorCorrectionEffect? = nil
local bloom: BloomEffect? = nil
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

-- the layered target: the sky layer (HighSky / LowSky) gives ColorCorrection + Atmosphere; a pushed preset
-- (Delivery, Home ...) overrides only the parts it HAS (Delivery has only Bloom: the sky tint stays)
local function apply(sky: string, pushed: string?)
	local key = sky .. "|" .. (pushed or "")
	if key == current then
		return
	end
	current = key
	local base = L[sky] or L.LowSky or {}
	local over = if pushed then L[pushed] else nil
	local c = (over and over.ColorCorrection) or base.ColorCorrection or {}
	local b = BASE.ColorCorrection
	local info = TweenInfo.new((over and over.Tween) or base.Tween or 0.6, Enum.EasingStyle.Sine)
	local e = cc
	if e then
		TweenService:Create(e, info, {
			Saturation = (c.Saturation or b.Saturation) - b.Saturation,
			Contrast = (c.Contrast or b.Contrast) - b.Contrast,
			Brightness = (c.Brightness or b.Brightness) - b.Brightness,
			TintColor = tintDelta(c.TintColor),
		}):Play()
	end
	-- Bloom: our own BloomEffect adds to the world's, so it holds only the extra over Base
	local bl = bloom
	if bl then
		local want = (over and over.Bloom and over.Bloom.Intensity) or nil
		local baseI = (BASE.Bloom and BASE.Bloom.Intensity) or 0
		TweenService:Create(bl, info, { Intensity = if want then math.max(0, want - baseI) else 0 }):Play()
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local wantD = (over and over.Atmosphere and over.Atmosphere.Density) or (base.Atmosphere and base.Atmosphere.Density) or BASE.Atmosphere.Density
	if atm and type(wantD) == "number" then
		TweenService:Create(atm, info, { Density = wantD }):Play()
	end
end

-- the last 30 s of a Big Order: the tint pulses (Theme.Lighting.BigOrder), straight on top of the current tint
local BO = L.BigOrder
local pulsing = false
local function orderPulse(): boolean
	if not BO then
		return false
	end
	local town = Ctx.wattr("OrderTown")
	local untilAt = Ctx.wattr("OrderUntil")
	if not (type(town) == "string" and town ~= "" and type(untilAt) == "number") then
		return false
	end
	local left = untilAt - Ctx.now()
	return left > 0 and left <= (BO.LastSeconds or 30) and (Ctx.wattr("OrderGot") or 0) < (Ctx.wattr("OrderNeed") or math.huge)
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
	local bl = Instance.new("BloomEffect")
	bl.Name = "CooMoodBloom"
	bl.Intensity = 0
	bl.Size = (BASE.Bloom and BASE.Bloom.Size) or 24
	bl.Threshold = (BASE.Bloom and BASE.Bloom.Threshold) or 1.4
	bl.Parent = Lighting
	bloom = bl
	apply("LowSky", nil)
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
			if h and os.clock() >= h.untilAt then
				held = nil
				h = nil
			end
			local skyName = if isHigh then "HighSky" else "LowSky"
			local p = orderPulse()
			if p and not (h and L[h.name] and L[h.name].ColorCorrection) then
				-- the pulse drives TintColor directly every frame
				pulsing = true
				current = "pulse"
				local k = (math.sin(os.clock() * math.pi * 2 * (BO.PulseHz or 1)) + 1) / 2
				local a = BO.ColorCorrection.TintColor
				local b = BO.TintPulse or a
				local fx = cc
				if fx then
					fx.TintColor = tintDelta(a:Lerp(b, k))
				end
			else
				if pulsing then
					pulsing = false
					current = ""
				end
				apply(skyName, if h then h.name else nil)
			end
		end)
		if not ok then
			Ctx.warnOnce("Mood", err)
		end
	end)
end

return Mood
