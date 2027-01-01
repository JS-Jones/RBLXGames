--!strict
--[[
	Weather: the draught you can see (ui-engineer). Reads session.gust ("calm" | "warn" | "blow").
	Weather.Step(session, dt)     the curtains stir on "warn" and stream on "blow"; wisps rush toward the window
	Only moves scenery (no physics).
]]
local Weather = {}

local curtains: BasePart? = nil
local home = CFrame.new()
local amount = 0
local t = 0
local wisps: ParticleEmitter? = nil

local function find(): BasePart?
	if curtains and curtains.Parent then
		return curtains
	end
	curtains = nil
	local world = workspace:FindFirstChild("World")
	local sc = world and world:FindFirstChild("Scenery")
	local meshes = sc and sc:FindFirstChild("Meshes")
	local c = meshes and meshes:FindFirstChild("Curtains")
	if c and c:IsA("BasePart") then
		curtains = c
		home = c.CFrame
	end
	return curtains
end

local function emitter(): ParticleEmitter
	local have = wisps
	if have and have.Parent then
		return have
	end
	local p = Instance.new("Part")
	p.Name = "Draught"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(6, 6, 0.2)
	p.CFrame = CFrame.new(4, 4, 2.6)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 26
	e.Lifetime = NumberRange.new(0.5, 0.8)
	e.Speed = NumberRange.new(0)
	e.Acceleration = Vector3.new(-34, 1, 0)
	e.Size = NumberSequence.new(0.16, 0.05)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(255, 244, 220))
	e.Squash = NumberSequence.new(-1.5)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Parent = p
	wisps = e
	return e
end

function Weather.Step(session: any, dt: number)
	local gust = if session then session.gust else "calm"
	local want = if gust == "blow" then 1 elseif gust == "warn" then 0.35 else 0
	if want == 0 and amount < 0.005 then
		if wisps then
			wisps.Enabled = false
		end
		return
	end
	t += dt
	amount += (want - amount) * math.min(1, dt * 5)
	local c = find()
	if c then
		-- hung from the rail: turn about the top edge, out toward the window, with a flutter
		local top = CFrame.new(0, c.Size.Y / 2, 0)
		local lean = amount * 0.1 + amount * 0.05 * math.sin(t * 11)
		c.CFrame = if want == 0 and amount < 0.02 then home else home * top * CFrame.Angles(amount * 0.03 * math.sin(t * 7), 0, -lean) * top:Inverse()
	end
	emitter().Enabled = gust == "blow"
end

return Weather
