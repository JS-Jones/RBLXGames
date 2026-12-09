--!strict
--[[
	World/Sky: applies Theme.Lighting.Base (owner: world-builder; adapted from 001's World/Sky).
	Keeps exactly one Atmosphere "Atmosphere", ColorCorrectionEffect "ColorCorrection", BloomEffect "Bloom",
	SunRaysEffect "SunRays" and Sky "Sky" (the client tweens these by name for Golden Hour and FEVER). Idempotent.
	Lighting.Technology is set in default.project.json (scripts can't set it).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme") :: ModuleScript)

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

function Sky.Apply()
	local L = Theme.Lighting.Base
	set(Lighting, L.Lighting)
	set(single("Atmosphere", "Atmosphere"), L.Atmosphere)
	set(single("ColorCorrectionEffect", "ColorCorrection"), L.ColorCorrection)
	set(single("BloomEffect", "Bloom"), L.Bloom)
	set(single("SunRaysEffect", "SunRays"), L.SunRays)
	local sky = single("Sky", "Sky") :: Sky
	sky.CelestialBodiesShown = true
	-- no DepthOfField or Blur (phones and readability)
	for _, child in Lighting:GetChildren() do
		if child:IsA("DepthOfFieldEffect") or child:IsA("BlurEffect") then
			child:Destroy()
		end
	end
end

return Sky
