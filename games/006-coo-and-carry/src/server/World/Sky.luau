--!strict
--[[
	World/Sky: sunny-afternoon lighting presets (owner: world-builder; copied from 004).
	Keeps exactly one Atmosphere "Atmosphere", ColorCorrectionEffect "ColorCorrection", BloomEffect "Bloom",
	SunRaysEffect "SunRays" and Sky "Sky" (clients tween these by name). Idempotent. Lighting.Technology (Future) is
	set in default.project.json (scripts can't set it). Also sets Terrain.Clouds from Theme.Clouds (pcall: headless-safe).

	Sky.Apply(preset: string?)   "Base" (default) sets the full Base preset; "HighSky" | "LowSky" | "Delivery" | "BigOrder" | "Home" set Base
	                             and then that preset's partial layer on top (instantly; clients tween if they want).
	Sky.Presets: { string }
]]

local Lighting = game:GetService("Lighting")

local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Theme") :: ModuleScript)

local Sky = {}

Sky.Presets = { "Base", "HighSky", "LowSky", "Delivery", "BigOrder", "Home" }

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

local function set(inst: Instance, props: { [string]: any }?)
	if not props then
		return
	end
	for key, value in props do
		pcall(function()
			(inst :: any)[key] = value
		end)
	end
end

local function layer(L: { [string]: any })
	set(Lighting, L.Lighting)
	set(single("Atmosphere", "Atmosphere"), L.Atmosphere)
	set(single("ColorCorrectionEffect", "ColorCorrection"), L.ColorCorrection)
	set(single("BloomEffect", "Bloom"), L.Bloom)
	set(single("SunRaysEffect", "SunRays"), L.SunRays)
	set(single("Sky", "Sky"), L.Sky)
end

function Sky.Apply(preset: string?)
	layer(Theme.Lighting.Base)
	if preset and preset ~= "Base" and Theme.Lighting[preset] then
		layer(Theme.Lighting[preset])
	end
	for _, child in Lighting:GetChildren() do
		if child:IsA("DepthOfFieldEffect") or child:IsA("BlurEffect") then
			child:Destroy()
		end
	end
	pcall(function()
		local terrain = workspace.Terrain
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = Theme.Clouds.Cover
		clouds.Density = Theme.Clouds.Density
		clouds.Color = Theme.Clouds.Color
		clouds.Parent = terrain
	end)
end

return Sky
