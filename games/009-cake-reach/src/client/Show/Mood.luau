--!strict
--[[
	Mood: how bright the room is, and the things nobody explains (ui-engineer; design/lore.md). Scenery only.
	Mood.Step(session, progress, dt)     every frame: eases the light to the act's (act.light), and keeps the day's small
	                                     things in their places: the calendar, the fog outside (nearer each scene), the
	                                     lighthouse that never lights, and the gap where somebody used to be
	Mood.Lamp(on)                        the lighthouse lamp (the last scene flickers it once; the secret ending lights it)
	Mood.Fog(k?)                         0 = clear, 1 = at the glass; nil = by the scene
	Mood.Calendar(day, number)
	Mood.light: number                   the light now, 0..1
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content: any = require(Shared:WaitForChild("Content"))

local Mood = {}

Mood.light = 1

local base: { Brightness: number, Ambient: Color3, Outdoor: Color3 }? = nil
local folder: Folder? = nil
local fog: Model? = nil
local lamp: BasePart? = nil
local lampOff: Color3 = Color3.fromRGB(150, 160, 166)
local house: Model? = nil
local calendar: Model? = nil
local boat: Model? = nil
local fogNow, fogSet = 0, nil :: number?
local t = 0

local function props(): any
	local m = Shared:WaitForChild("Models"):FindFirstChild("DayProps")
	return if m then require(m) :: any else nil
end

local function setup()
	local P = props()
	if folder or not P then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Lore"
	f.Parent = workspace
	folder = f
	local function put(kind: string, cf: CFrame): Model
		local m = P.Build(kind)
		m:PivotTo(cf)
		m.Parent = f
		return m
	end
	-- outside the window, in front of the painted day
	house = put("Lighthouse", CFrame.new(-1.45, 6.5, -5.95))
	lamp = (house :: Model):FindFirstChild("Lamp", true) :: BasePart?
	if lamp then
		lampOff = lamp.Color
	end
	boat = put("Boat", CFrame.new(-3.6, 30, -5.95))
	fog = put("FogBank", CFrame.new(-3, 7.2, -5.75))
	calendar = put("Calendar", CFrame.new(10.9, 8.3, -4.85))
	P.Calendar(calendar, Content.Lore.Day, Content.Lore.Number)
end

function Mood.Lamp(on: boolean)
	local l = lamp
	if not l then
		return
	end
	l.Color = if on then Color3.fromRGB(255, 232, 150) else lampOff
	l.Material = if on then Enum.Material.Neon else Enum.Material.Glass
end

function Mood.Fog(k: number?)
	fogSet = k
end

function Mood.Boat(x: number?)
	if boat then
		boat:PivotTo(CFrame.new(x or -3.6, if x then 6.55 else 30, -5.95))
	end
end

function Mood.Calendar(day: string, number: string)
	local P = props()
	if calendar and P then
		P.Calendar(calendar, day, number)
	end
end

-- How near the fog is in scene n (0 far, 1 at the glass). Dolores's singing pushes it back for a while.
function Mood.FogAt(n: number): number
	if n == 13 then
		return 0.3
	end
	return math.clamp((n - 1) / 14, 0, 1)
end

function Mood.Step(s: any, dt: number)
	t += dt
	setup()
	if not base then
		base = { Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, Outdoor = Lighting.OutdoorAmbient }
	end
	local b = base :: any
	local act = s and s.act
	local want = if s and s.bridge and s.bridge.light then s.bridge.light elseif act and act.light then act.light else 1
	local was = Mood.light
	Mood.light += (want - Mood.light) * (1 - math.exp(-5 * dt))
	if math.abs(Mood.light - was) > 1e-4 then
		local k = Mood.light
		local night = Color3.fromRGB(38, 42, 66)
		Lighting.Brightness = b.Brightness * (0.12 + 0.88 * k)
		Lighting.Ambient = night:Lerp(b.Ambient, k)
		Lighting.OutdoorAmbient = night:Lerp(b.Outdoor, k)
	end
	local f = folder
	if not (f and s) then
		return
	end
	-- only at Mortimer's: elsewhere the window is somebody else's
	local home = s.visiting == nil and s.bodyName == "Mortimer"
	f.Parent = if home then workspace else nil
	local k = if fogSet then fogSet else Mood.FogAt(s.level)
	fogNow += (k - fogNow) * (1 - math.exp(-0.8 * dt))
	if fog then
		fog:PivotTo(CFrame.new(-3 + math.sin(t * 0.13) * 0.5, 7.2 + (1 - fogNow) * -1.3, -5.95 + 0.3 * fogNow))
		for _, p in fog:GetDescendants() do
			if p:IsA("BasePart") then
				local own = p:GetAttribute("T0")
				if own == nil then
					own = p.Transparency
					p:SetAttribute("T0", own)
				end
				p.Transparency = math.clamp(1 - (1 - (own :: number)) * (0.15 + 1.1 * fogNow), 0, 1)
			end
		end
	end
end

return Mood
