--!strict
--[[
	View/AirFx: the air around YOUR bird (style.md "The sky"): what tells you where you are and how fast you go.
	  Cloud Line crossing: a burst of 20 white wisps round the camera (Theme.Sky.Wisps) + Mood's HighSky tween.
	  High sky: faint white wind streaks drifting past (Theme.Sky.Streaks), denser the faster you fly.
	  Tailwind ribbon (Control's Pilot.inRibbon): DashCyan and white speed streaks rushing past, a cyan wind-ring burst
	  and screen speed lines when you enter one (Theme.Sky.Tailwind core colour). The FOV widening is Control/Cam's.
	All particles come from one invisible client part that rides in front of the camera (world-space particles, so
	your own speed sweeps them past). Nothing here reads world instances (streaming-safe).
	AirFx.Start()
]]
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local Fx = require(script.Parent.Fx)
local Mood = require(script.Parent.Mood)

local AirFx = {}

local Theme = Ctx.Theme
local C = Theme.Colors
local SKY = Theme.Sky
local MAXH = (Ctx.Config.Flight and Ctx.Config.Flight.MaxH) or 55

local function emitter(parent: BasePart, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.LightInfluence = 0
	e.LockedToPart = false
	e.Rate = 0
	e.Parent = parent
	return e
end

local started = false
function AirFx.Start()
	if started then
		return
	end
	started = true
	local carrier = Instance.new("Part")
	carrier.Name = "CooAirFx"
	carrier.Anchored = true
	carrier.CanCollide = false
	carrier.CanQuery = false
	carrier.CanTouch = false
	carrier.CastShadow = false
	carrier.Transparency = 1
	carrier.Size = Vector3.new(44, 26, 10)
	carrier.Parent = Fx.folder()

	-- high-sky streaks: thin white lines aligned with the flow
	local streaks = emitter(carrier, "Streaks")
	streaks.Color = ColorSequence.new(SKY.Streaks.Color)
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, SKY.Streaks.Transparency or 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	streaks.Size = NumberSequence.new(0.12)
	streaks.Squash = NumberSequence.new(-3)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.EmissionDirection = Enum.NormalId.Back
	streaks.Speed = NumberRange.new(18, 26)
	streaks.Lifetime = NumberRange.new(0.6, 1)
	streaks.SpreadAngle = Vector2.new(4, 4)
	streaks.Enabled = true

	-- ribbon speed: brighter, faster, cyan + white
	local rush = emitter(carrier, "Rush")
	rush.Color = ColorSequence.new(SKY.Tailwind.Core, SKY.Tailwind.Edge)
	rush.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	rush.Size = NumberSequence.new(0.18)
	rush.Squash = NumberSequence.new(-3)
	rush.LightEmission = 0.6
	rush.Orientation = Enum.ParticleOrientation.VelocityParallel
	rush.EmissionDirection = Enum.NormalId.Back
	rush.Speed = NumberRange.new(40, 60)
	rush.Lifetime = NumberRange.new(0.3, 0.5)
	rush.SpreadAngle = Vector2.new(3, 3)
	rush.Enabled = true

	-- Cloud Line wisps: soft white puffs (emitted in bursts)
	local wisps = emitter(carrier, "Wisps")
	wisps.Color = ColorSequence.new(SKY.Wisps.Color)
	wisps.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	wisps.Speed = NumberRange.new(4, 12)
	wisps.SpreadAngle = Vector2.new(180, 180)
	wisps.Lifetime = NumberRange.new(0.7, 1.2)
	wisps.Drag = 2

	local wasRibbon = false
	Ctx.on("sky", function(d: any)
		wisps:Emit((SKY.Wisps and SKY.Wisps.Count) or 20)
		if d and d.high then
			Fx.speedLines(C.White, 10)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			carrier.CFrame = cam.CFrame * CFrame.new(0, 0, -34)
			local Pilot = Ctx.control("Pilot")
			local speed, inRibbon = 0, false
			if Pilot then
				if type(Pilot.speed) == "function" then
					speed = tonumber(Pilot.speed()) or 0
				end
				if type(Pilot.inRibbon) == "function" then
					inRibbon = Pilot.inRibbon() == true
				end
			end
			local high = Mood.high()
			local fast = math.clamp(speed / MAXH, 0, 2.5)
			streaks.Rate = if high then 6 + 10 * fast else 0
			rush.Rate = if inRibbon then 50 + 20 * fast else 0
			if inRibbon and not wasRibbon then
				-- entering a ribbon: a cyan wind ring round the bird + a burst of streaks + screen lines
				local root = Pilot and type(Pilot.root) == "function" and Pilot.root()
				if root and root:IsA("BasePart") then
					Fx.ring(root.Position, SKY.Tailwind.Core, 9, root.CFrame.LookVector)
				end
				rush:Emit(25)
				Fx.speedLines(SKY.Tailwind.Core, 14)
			end
			wasRibbon = inRibbon
		end)
		if not ok then
			Ctx.warnOnce("AirFx", err)
		end
	end)
end

return AirFx
