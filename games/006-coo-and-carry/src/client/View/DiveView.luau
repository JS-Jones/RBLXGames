--!strict
--[[
	View/DiveView: the Dive (decision 38: hold DASH after the dash = tuck and dive, let go = swoop) for EVERY bird.
	Input: your own bird from Control (Pilot.diving(), at once) or the public player attr `Diving` (true, or a
	number > 0); everyone else from `Diving`. Per bird a tuck 0..1 (eases in fast, out slower) and, after letting go,
	a swoop for Config.Dive.Swoop seconds:
	  pose     PigeonView blends to a TUCK (wings folded back, head down, tail up) and tips the body nose-down on its
	           RootJoint; the swoop opens the wings WIDE and lifts the nose (DiveView.get)
	  tower    TowerView.dive: the stack bends back against the drop and rattles
	  wings    white -> DashCyan Trails from both wing tips while tucked (everyone sees them)
	  you      wind lines sweeping in from the screen edges (light, edge-only, so hawks, glints, crates stay
	           visible), a cyan wind ring + feather burst on the release swoop; the camera FOV / pitch is Control/Cam's
	  DASH     a small down-chevron under the DASH label tells touch players "hold me to dive"; while you hold it
	           the chevron fills and pulses, while diving the button rim turns white
	DiveView.Start()
	DiveView.get(player): { tuck: number, swoop: number }   swoop 1 -> 0 over the swoop window
	DiveView.step(s, on, dt, now, swoopTime): (s)            PURE state step (tests)
]]
local Ctx = require(script.Parent.Parent.UI.Ctx)
local Players = Ctx.Players
local RunService = Ctx.RunService
local TowerView = require(script.Parent.TowerView)
local Fx = require(script.Parent.Fx)
local AudioView = require(script.Parent.AudioView)

local DiveView = {}

export type State = { tuck: number, swoop: number, on: boolean, swoopUntil: number }

local Theme = Ctx.Theme
local C = Theme.Colors
local DV = Ctx.Config.Dive or {}
local SWOOP = DV.Swoop or 1
local TUCK_IN, TUCK_OUT = 7, 4

local states: { [any]: State } = {}
local trails: { [any]: { Trail } } = {}

function DiveView.step(s: State, on: boolean, dt: number, now: number, swoopTime: number?): State
	local was = s.on
	s.on = on
	if was and not on then
		s.swoopUntil = now + (swoopTime or SWOOP)
	elseif on then
		s.swoopUntil = 0
	end
	local want = if on then 1 else 0
	local rate = if on then TUCK_IN else TUCK_OUT
	s.tuck += (want - s.tuck) * math.min(1, dt * rate)
	if s.tuck < 0.005 then
		s.tuck = 0
	end
	local left = s.swoopUntil - now
	s.swoop = if left > 0 then math.clamp(left / (swoopTime or SWOOP), 0, 1) else 0
	return s
end

local function newState(): State
	return { tuck = 0, swoop = 0, on = false, swoopUntil = 0 }
end

function DiveView.get(p: any): { tuck: number, swoop: number }
	local s = states[p]
	return if s then { tuck = s.tuck, swoop = s.swoop } else { tuck = 0, swoop = 0 }
end

local function isDiving(p: any): boolean
	if p == Players.LocalPlayer and Ctx.ctl("Pilot", "root") ~= nil then
		-- Control is flying this bird: its local state is instant (the attr follows a round trip later)
		local v = Ctx.ctl("Pilot", "diving")
		if v ~= nil then
			return v == true
		end
	end
	local a = p:GetAttribute("Diving")
	return a == true or (type(a) == "number" and a > 0)
end

---------------------------------------------------------------- wing-tip trails
local function tipTrails(p: any, on: boolean)
	local list = trails[p]
	if on and not list then
		local ch = p.Character
		local look = ch and ch:FindFirstChild("Look")
		if not look then
			return
		end
		local made = {}
		for _, wn in { "WingL", "WingR" } do
			local w = look:FindFirstChild(wn)
			if w and w:IsA("BasePart") then
				local side = if wn == "WingL" then -1 else 1
				local a0 = Instance.new("Attachment")
				a0.Name = "CooDiveTip0"
				a0.Position = Vector3.new(side * w.Size.X * 0.45, 0, 0.1)
				a0.Parent = w
				local a1 = Instance.new("Attachment")
				a1.Name = "CooDiveTip1"
				a1.Position = Vector3.new(side * w.Size.X * 0.45, 0, 0.5)
				a1.Parent = w
				local t = Instance.new("Trail")
				t.Name = "CooDiveTrail"
				t.Attachment0 = a0
				t.Attachment1 = a1
				t.Color = ColorSequence.new(C.White, C.DashCyan)
				t.Transparency = NumberSequence.new(0.2, 1)
				t.Lifetime = 0.35
				t.LightEmission = 0.6
				t.FaceCamera = true
				t.WidthScale = NumberSequence.new(1, 0.2)
				t.Parent = w
				table.insert(made, t)
			end
		end
		trails[p] = made
	elseif not on and list then
		for _, t in list do
			local a0, a1 = t.Attachment0, t.Attachment1
			t.Enabled = false
			task.delay(0.4, function()
				t:Destroy()
				if a0 then
					a0:Destroy()
				end
				if a1 then
					a1:Destroy()
				end
			end)
		end
		trails[p] = nil
	end
end

---------------------------------------------------------------- your DASH button: "hold me to dive"
local cue: Frame? = nil
local function dashCue(diving: boolean, holding: boolean)
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local cb = pg and pg:FindFirstChild("ControlButtons")
	local dash = cb and cb:FindFirstChild("DashBtn")
	if not (dash and dash:IsA("GuiObject")) then
		return
	end
	local f = cue
	if not (f and f.Parent == dash) then
		-- a down-chevron of two pills at the bottom of the button (no text: it reads on any language)
		local n = Instance.new("Frame")
		n.Name = "CooDiveCue"
		n.BackgroundTransparency = 1
		n.AnchorPoint = Vector2.new(0.5, 1)
		n.Position = UDim2.fromScale(0.5, 0.94)
		n.Size = UDim2.fromScale(0.34, 0.2)
		n.ZIndex = 4
		for _, rot in { -35, 35 } do
			local b = Instance.new("Frame")
			b.Name = "Bar"
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Position = UDim2.fromScale(0.5 + (if rot < 0 then -0.16 else 0.16), 0.45)
			b.Size = UDim2.fromScale(0.5, 0.22)
			b.Rotation = -rot
			b.BackgroundColor3 = Theme.UI.DashButton.Glyph
			b.ZIndex = 4
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = b
			b.Parent = n
		end
		n.Parent = dash
		cue = n
		f = n
	end
	local ff = f :: Frame
	local t = os.clock()
	local pulse = if diving then 1 + 0.18 * math.sin(t * 20) elseif holding then 1.1 else 1
	ff.Size = UDim2.fromScale(0.34 * pulse, 0.2 * pulse)
	for _, b in ff:GetChildren() do
		if b:IsA("Frame") then
			b.BackgroundColor3 = if diving then C.White else Theme.UI.DashButton.Glyph
			b.BackgroundTransparency = if diving or holding then 0 else 0.35
		end
	end
	local stroke = dash:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if diving then C.White else Theme.UI.DashButton.Stroke
	end
end

---------------------------------------------------------------- the frame
local lineAcc = 0
local function frame(dt: number)
	local now = Ctx.now()
	local seen: { [any]: boolean } = {}
	for _, p in Players:GetPlayers() do
		seen[p] = true
		local s = states[p]
		if not s then
			s = newState()
			states[p] = s
		end
		local st = s :: State
		local wasOn = st.on
		DiveView.step(st, isDiving(p), dt, now)
		TowerView.dive("p" .. tostring(p.UserId), st.tuck)
		tipTrails(p, st.on)
		local me = p == Players.LocalPlayer
		if me then
			if st.on then
				-- wind lines from the edges, a few at a time (never a full-screen wash)
				lineAcc += dt
				if lineAcc > 0.22 then
					lineAcc = 0
					pcall(Fx.speedLines, C.White, 6)
				end
			end
			local Input = Ctx.control("Input")
			local holding = false
			if Input and type(Input.dashHeld) == "function" then
				holding = Ctx.ctl("Input", "dashHeld") == true
			end
			dashCue(st.on, holding)
		end
		if me and st.on and not wasOn then
			AudioView.play("DiveWind")
		end
		if wasOn and not st.on then
			if me then
				AudioView.play("Swoop")
			end
			-- the release swoop: a cyan wind ring and a feather burst behind the bird
			local ch = p.Character
			local r = ch and ch:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				Fx.ring(r.Position, C.DashCyan, 7, r.CFrame.LookVector)
				Fx.feathers(r.Position - r.CFrame.LookVector * 2, 6, nil, 8, -r.CFrame.LookVector)
				if me then
					pcall(Fx.speedLines, C.DashCyan, 10)
				end
			end
		end
	end
	for p in states do
		if not seen[p] then
			states[p] = nil
			tipTrails(p, false)
		end
	end
end

local started = false
function DiveView.Start()
	if started then
		return
	end
	started = true
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(frame, dt)
		if not ok then
			Ctx.warnOnce("DiveView", err)
		end
	end)
end

return DiveView
