--!strict
--[[
	World/Sky: applies Theme.Lighting.Base to Lighting (owner: environment-artist).
	Exactly one Atmosphere named "Atmosphere" (contract 9), plus one ColorCorrectionEffect "ColorCorrection", one
	BloomEffect "Bloom" and one Sky "Sky" (the client LightingFx tweens these by name). Idempotent.
	Lighting.Technology can't be set from a script; it belongs in default.project.json.
]]

local Lighting = game:GetService("Lighting")

local Util = require(script.Parent.Util)

local Sky = {}

local function single(className: string, name: string): Instance
	local keep: Instance? = nil
	for _, child in Lighting:GetChildren() do
		if child.ClassName == className then
			if child.Name == name and not keep then
				keep = child
			else
				child:Destroy()
			end
		end
	end
	if keep then
		return keep
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

function Sky.Apply()
	local L = Util.Theme.Lighting
	for key, value in L.Base do
		pcall(function()
			(Lighting :: any)[key] = value
		end)
	end

	local atmo = single("Atmosphere", "Atmosphere") :: Atmosphere
	atmo.Density = L.Atmosphere.Density
	atmo.Offset = L.Atmosphere.Offset
	atmo.Haze = L.Atmosphere.Haze
	atmo.Glare = L.Atmosphere.Glare
	atmo.Color = L.Atmosphere.Color
	atmo.Decay = L.Atmosphere.Decay

	local cc = single("ColorCorrectionEffect", "ColorCorrection") :: ColorCorrectionEffect
	cc.Brightness = L.ColorCorrection.Brightness
	cc.Contrast = L.ColorCorrection.Contrast
	cc.Saturation = L.ColorCorrection.Saturation
	cc.TintColor = L.ColorCorrection.TintColor
	cc.Enabled = true

	local bloom = single("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = L.Bloom.Intensity
	bloom.Size = L.Bloom.Size
	bloom.Threshold = L.Bloom.Threshold
	bloom.Enabled = true

	local sky = single("Sky", "Sky") :: Sky
	sky.StarCount = L.Sky.StarCount
	sky.CelestialBodiesShown = L.Sky.CelestialBodiesShown

	-- No SunRays, DepthOfField or Blur (style.md: phones and readability).
	for _, child in Lighting:GetChildren() do
		if child:IsA("SunRaysEffect") or child:IsA("DepthOfFieldEffect") or child:IsA("BlurEffect") then
			child:Destroy()
		end
	end
end

return Sky
