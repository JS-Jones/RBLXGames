--!strict
--[[
	UI.LightingFx: tweens Theme.Lighting.Phases on CyclePhase (style.md "Atmosphere, ColorCorrection, Bloom per phase").
	Applied per client, so game-1 clients skip the Rampage look (they get the Rising look instead) while still getting
	the Surge fog. The moon prop turns red-orange from RampageWarning (not for game-1 clients).

	LightingFx.Start()
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local LightingFx = {}

local current = "Calm"
local applied = ""
local tweens: { Tween } = {}

local function findOrMake(className: string, name: string): Instance
	local found = Lighting:FindFirstChildOfClass(className)
	if found then
		return found
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

local function moonParts(): { BasePart }
	local list = {}
	local world = Workspace:FindFirstChild("World")
	local moon = world and world:FindFirstChild("Moon", true)
	if moon then
		if moon:IsA("BasePart") then
			table.insert(list, moon)
		end
		for _, d in moon:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
				table.insert(list, d)
			end
		end
	end
	return list
end

local function tweenMoon(color: Color3, seconds: number)
	for _, p in moonParts() do
		table.insert(tweens, TweenService:Create(p, TweenInfo.new(seconds), { Color = color }))
		tweens[#tweens]:Play()
	end
end

local function apply(phase: string, instant: boolean?)
	local name = phase
	if name == "Rampage" and Ctx.isGame1() then
		name = "Rising"
	end
	if name == applied then
		return
	end
	local look = (Theme.Lighting.Phases :: any)[name]
	if not look then
		return
	end
	applied = name
	for _, t in tweens do
		t:Cancel()
	end
	table.clear(tweens)
	local info = TweenInfo.new(if instant then 0 else look.TweenIn, Enum.EasingStyle.Sine)
	local function tw(inst: Instance?, goal: { [string]: any })
		if inst then
			local t = TweenService:Create(inst, info, goal)
			table.insert(tweens, t)
			t:Play()
		end
	end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local a = look.Atmosphere
	tw(atmo, { Density = a.Density, Offset = a.Offset, Haze = a.Haze, Glare = a.Glare, Color = a.Color, Decay = a.Decay })
	local cc = look.ColorCorrection
	tw(findOrMake("ColorCorrectionEffect", "PhaseColorCorrection"), {
		Brightness = cc.Brightness,
		Contrast = cc.Contrast,
		Saturation = cc.Saturation,
		TintColor = cc.TintColor,
	})
	local b = look.Bloom
	tw(findOrMake("BloomEffect", "PhaseBloom"), { Intensity = b.Intensity, Size = b.Size, Threshold = b.Threshold })
	tw(Lighting, { Brightness = look.Lighting.Brightness, Ambient = look.Lighting.Ambient })
	-- the moon: Rampage colour already started on RampageWarning; every other phase eases to its own colour
	if name ~= "Rampage" or instant then
		tweenMoon(look.Moon, if instant then 0 else look.TweenIn)
	end
end

function LightingFx.Start()
	Ctx.on("CyclePhase", function(p)
		if type(p.phase) == "string" then
			current = p.phase
			apply(current)
		end
	end)
	Ctx.on("RampageWarning", function()
		if not Ctx.isGame1() then
			tweenMoon((Theme.Lighting.Phases :: any).Rampage.Moon, 5)
		end
	end)
	-- game 1 ends mid-cycle: re-apply the real phase look
	Ctx.Player:GetAttributeChangedSignal("Game1"):Connect(function()
		applied = ""
		apply(current)
	end)
	task.spawn(function()
		local deadline = os.clock() + 30
		while os.clock() < deadline do
			local phase = Ctx.gameState("CyclePhase")
			if type(phase) == "string" and phase ~= "" then
				current = phase
				apply(current, true)
				return
			end
			task.wait(1)
		end
	end)
end

return LightingFx
