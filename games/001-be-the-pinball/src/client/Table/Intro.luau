--!strict
--[[
	Table/Intro: the intro swoop (GDD 18.2; design/contract.md 4.2, 8.1, 8.2). Owner: gameplay-engineer (WP-Table).
	"First": Onboarding.IntroTime s along Anchors.IntroPath Cam1 -> Cam2 -> Cam3, blending into the live Plunger camera
	over the last quarter; skippable by a tap / click / key after Onboarding.IntroSkipAfter.
	"Return": an Onboarding.ReturnSwoopTime s swoop Cam2 -> Cam3 (skippable after 0.5 s), then the caller shows the hub.
	A client-only Models.DemoOrb rides Layout.rampPath, and a client-only Models.GhostRex in Theme.RexEcho flickers
	beside the ramp. Fires Bus "IntroSwoop" {kind}. The callback ALWAYS runs exactly once: at the end, on a skip, on
	Intro.stop(), or from a safety timer (duration + 1.5 s) if the camera never ticks.

	Intro.init()
	Intro.play(kind: "First" | "Return", onDone: () -> ())
	Intro.stop()          -- ends at once (the callback still runs; TableClient's callbacks check Ctx.inGame)
	Intro.isPlaying(): boolean
]]

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local Models = require(Shared:WaitForChild("Models"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Camera = require(script.Parent.Camera)

local Intro = {}

local O = Config.Onboarding
local DEMO_LAP = 1.6

local inited = false
local playing = false
local token = 0
local startAt = 0
local duration = 0
local skipAfter = 0
local keys: { CFrame } = {}
local isFirst = false
local callback: (() -> ())? = nil
local props: { Instance } = {}
local demo: Model? = nil
local rex: Model? = nil
local rexParts: { BasePart } = {}
local flickerAt = 0

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function pathKeys(kind: string): { CFrame }
	local out: { CFrame } = {}
	local names = if kind == "Return" then { "Cam2", "Cam3" } else { "Cam1", "Cam2", "Cam3" }
	for _, n in names do
		local a = Ctx.anchor(n)
		if a then
			table.insert(out, a.CFrame)
		end
	end
	if #out == 0 then
		local target = Layout.toWorld(0, 200, 0)
		table.insert(out, CFrame.lookAt(Layout.toWorld(-60, 430, 120), target))
		table.insert(out, CFrame.lookAt(Layout.toWorld(20, 150, 45), Layout.toWorld(0, 228, 8)))
	end
	return out
end

local function clearProps()
	for _, p in props do
		p:Destroy()
	end
	table.clear(props)
	demo = nil
	rex = nil
	table.clear(rexParts)
end

local function spawnProps()
	local parent: Instance = workspace
	local fx = Ctx.fx
	local f = fx and fx:FindFirstChild("Fx")
	if f then
		parent = f
	end
	local ok, m = pcall(Models.DemoOrb, nil)
	if ok and m then
		m:ScaleTo(Config.Ball.Radius / 4)
		m.Parent = parent
		demo = m
		table.insert(props, m)
	end
	local ok2, r = pcall(function()
		local g = Models.GhostRex()
		Models.ApplyGhostLook(g, Theme.RexEcho)
		return g
	end)
	if ok2 and r then
		-- beside the ramp's high bend, facing the ramp
		local pos = Layout.toWorld(-125, 236, 0)
		local look = Layout.toWorld(-92, 240, 0)
		r:PivotTo(CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z)))
		r.Parent = parent
		rex = r
		table.insert(props, r)
		for _, d in r:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(rexParts, d)
			end
		end
	end
end

local function finish(myToken: number)
	if myToken ~= token or not playing then
		return
	end
	playing = false
	token += 1
	clearProps()
	Camera.setDriver("Intro", nil)
	local cb = callback
	callback = nil
	if cb then
		local ok, err = pcall(cb)
		if not ok then
			Ctx.warnOnce("intro:cb", "intro callback failed: " .. tostring(err))
		end
	end
	if Camera.getMode() == "Intro" then
		Camera.setMode(if Ctx.inGame then "Play" else Ctx.idleCameraMode())
	end
end

local function pose(): (CFrame?, number?)
	local el = os.clock() - startAt
	local u = math.clamp(el / math.max(0.1, duration), 0, 1)
	-- the props
	if demo then
		local p = Layout.rampPoint((el % DEMO_LAP) / DEMO_LAP)
		demo:PivotTo(CFrame.new(Layout.toWorld(p.X, p.Y, p.Z)))
	end
	if rex and os.clock() >= flickerAt then
		flickerAt = os.clock() + 0.06 + math.random() * 0.12
		local ltm = if math.random() < 0.35 then 0.85 else 0
		for _, part in rexParts do
			part.LocalTransparencyModifier = ltm
		end
	end
	if u >= 1 then
		local my = token
		task.defer(finish, my)
	end
	-- the path: keys spread over the first 75 %, then blend into the live Plunger camera (First only)
	local pathEnd = if isFirst and #keys > 1 then 0.75 else 1
	local cf: CFrame
	local n = #keys
	if n == 1 then
		cf = keys[1]
	else
		local pu = math.clamp(u / pathEnd, 0, 1) * (n - 1)
		local i = math.min(n - 1, math.floor(pu) + 1)
		cf = keys[i]:Lerp(keys[i + 1], smooth(pu - (i - 1)))
	end
	local fov = Config.Camera.FovDesktop
	if pathEnd < 1 and u > pathEnd then
		local live, liveFov = Camera.playPose()
		local w = smooth((u - pathEnd) / (1 - pathEnd))
		cf = cf:Lerp(live, w)
		fov = fov + (liveFov - fov) * w
	end
	return cf, fov
end

function Intro.init()
	if inited then
		return
	end
	inited = true
	UserInputService.InputBegan:Connect(function(io: InputObject)
		if not playing then
			return
		end
		local t = io.UserInputType
		local tap = t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.Keyboard
			or string.sub(t.Name, 1, 7) == "Gamepad"
		if tap and os.clock() - startAt >= skipAfter then
			finish(token)
		end
	end)
end

function Intro.play(kind: string, onDone: () -> ())
	if playing then
		finish(token)
	end
	token += 1
	local myToken = token
	playing = true
	callback = onDone
	startAt = os.clock()
	if kind == "Return" then
		duration = O.ReturnSwoopTime
		skipAfter = 0.5
	else
		duration = O.IntroTime
		skipAfter = O.IntroSkipAfter
	end
	keys = pathKeys(kind)
	isFirst = kind ~= "Return"
	local ok, err = pcall(spawnProps)
	if not ok then
		Ctx.warnOnce("intro:props", "intro props failed: " .. tostring(err))
	end
	Camera.setDriver("Intro", pose)
	Camera.setMode("Intro")
	if Ctx.bus then
		Ctx.bus.Fire("IntroSwoop", { kind = kind })
	end
	-- safety: the callback runs even if the camera never ticks
	task.delay(duration + 1.5, function()
		finish(myToken)
	end)
end

function Intro.stop()
	if playing then
		finish(token)
	end
end

function Intro.isPlaying(): boolean
	return playing
end

return Intro
