--!strict
--[[
	View/PigeonView: how every pigeon moves on this client (contract §2 View; style.md "The pigeon"). Copied from game
	004's PigeonView and rebuilt for the open world. Driven by real movement (root velocity, heading change) and the
	public attrs, for your own bird and everyone else's:
	  Dash   (DashAt within Dash.Time, or Control's Pilot.dashed for your own bird at once)
	  Perch  (PerchAt set, or nearly still near the ground): wings folded, head bob
	  Flap   (rising, or holding FLAP): flap rate +20 % per 25 % load (Theme.Pigeon.Poses.Strain), so a heavy
	         tower looks like hard work; the head dips and the body bobs more with load
	  Dive   (falling fast)          Glide (everything else)
	  Bank   the inner wing dips into turns (on top of the Pilot's body bank); the head and tail steer
	Wing poses ease per field. Plus: leg-tube caps turn SealRed for a letter (attr Tubes, everyone sees it), the
	Fledgling sprout (attr Fledgling), Dizzy stars (DizzyUntil) and Ruffled feathers (RuffledUntil).
	PigeonView.Start()
]]

local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local DiveView = require(script.Parent.DiveView)

local PigeonView = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local Config = Ctx.Config
local TP = Theme.Pigeon
local STRAIN = (TP.Poses and TP.Poses.Strain and TP.Poses.Strain.FlapRatePerQuarterLoad) or 0.2
local DASH_T = (Config.Dash and Config.Dash.Time) or 0.3

local PigeonModel: any = nil
local state: { [Player]: Map } = {}

local FIELDS = { "wingRoll", "wingYaw", "headPitch", "tailPitch", "bodyBob", "bank" }
-- the Dive's two poses (degrees, the 004 rig rule): wings folded back along the body / spread wide and forward
local TUCK = { wingRoll = 26, wingYaw = 82, headPitch = -20, tailPitch = 14, bodyBob = 0 }
local SWOOP = { wingRoll = 18, wingYaw = -12, headPitch = 10, tailPitch = -22, bodyBob = 0 }
local rad = math.rad

-- the 004 rig rule (Motor6D Transforms in Body), with an asymmetric bank roll on the wings and a tail rudder
local function applyPose(look: Model, p: Map)
	local body = look:FindFirstChild("Body")
	if not body then
		return
	end
	local roll, yaw, bank = p.wingRoll or 0, p.wingYaw or 0, p.bank or 0
	for _, wing in { "WingL", "WingR" } do
		local j = body:FindFirstChild(wing)
		if j and j:IsA("Motor6D") then
			local s = if wing == "WingL" then -1 else 1
			-- bank > 0 = turning right: the right (inner) wing dips further into the turn, the left lifts
			local r = roll - bank * s
			j.Transform = CFrame.Angles(0, rad(-yaw * s), 0) * CFrame.Angles(0, 0, rad(r * s))
		end
	end
	local h = body:FindFirstChild("Head")
	if h and h:IsA("Motor6D") then
		h.Transform = CFrame.new(0, p.bodyBob or 0, 0) * CFrame.Angles(rad(p.headPitch or 0), rad(-(bank) * 0.5), 0)
	end
	local t = body:FindFirstChild("Tail")
	if t and t:IsA("Motor6D") then
		t.Transform = CFrame.Angles(rad(p.tailPitch or 0), rad(bank * 0.8), 0)
	end
end

local function dizzyStars(s: Map, look: Model, on: boolean)
	local bb = s.dizzy :: BillboardGui?
	if on and not bb then
		local head = look:FindFirstChild("Head")
		if not (head and head:IsA("BasePart")) then
			return
		end
		local g = Instance.new("BillboardGui")
		g.Name = "CooDizzy"
		g.Size = UDim2.fromOffset(90, 40)
		g.StudsOffset = Vector3.new(0, 1.8, 0)
		g.LightInfluence = 0
		g.MaxDistance = 200
		g.Adornee = head
		for i = 1, (TP.Dizzy and TP.Dizzy.Count) or 3 do
			local st = Instance.new("TextLabel")
			st.Name = "Star" .. i
			st.BackgroundTransparency = 1
			st.AnchorPoint = Vector2.new(0.5, 0.5)
			st.Size = UDim2.fromOffset(22, 22)
			st.Font = Theme.UI.Font
			st.Text = "*"
			st.TextScaled = true
			st.TextColor3 = TP.Dizzy.Stars
			st.TextStrokeColor3 = Theme.Colors.Ink
			st.TextStrokeTransparency = 0
			st.Parent = g
		end
		g.Parent = head
		s.dizzy = g
		bb = g
	elseif not on and bb then
		bb:Destroy()
		s.dizzy = nil
		return
	end
	if bb then
		local n = #bb:GetChildren()
		for i, c in bb:GetChildren() do
			if c:IsA("TextLabel") then
				local a = os.clock() * 5 + (i / n) * math.pi * 2
				c.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.38, 0.5 + math.sin(a) * 0.3)
			end
		end
	end
end

local function ruffledFeathers(s: Map, look: Model, on: boolean)
	local e = s.ruffled :: ParticleEmitter?
	if on and not e then
		local body = look:FindFirstChild("Body")
		if not (body and body:IsA("BasePart")) then
			return
		end
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "CooRuffled"
		pe.Color = ColorSequence.new(TP.Ruffled.Feathers)
		pe.Size = NumberSequence.new(0.35, 0.2)
		pe.Transparency = NumberSequence.new(0.1, 1)
		pe.Lifetime = NumberRange.new(1.2, 1.8)
		pe.Rate = 3
		pe.Speed = NumberRange.new(1, 2.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Acceleration = Vector3.new(0, -2, 0)
		pe.RotSpeed = NumberRange.new(-90, 90)
		pe.Rotation = NumberRange.new(0, 360)
		pe.LightInfluence = 0.5
		pe.Parent = body
		s.ruffled = pe
	elseif not on and e then
		e:Destroy()
		s.ruffled = nil
	end
end

local function gearSync(s: Map, look: Model, p: Player)
	if not PigeonModel then
		return
	end
	local tubes = Ctx.str("Tubes", p)
	if s.tubesStr ~= tubes or s.gearLook ~= look then
		s.tubesStr = tubes
		if type(PigeonModel.setLetters) == "function" then
			pcall(PigeonModel.setLetters, look, tubes)
		end
	end
	local fl = Ctx.attr("Fledgling", p) == true
	if s.sprout ~= fl or s.gearLook ~= look then
		s.sprout = fl
		if type(PigeonModel.setSprout) == "function" then
			pcall(PigeonModel.setSprout, look, fl)
		end
	end
	s.gearLook = look
end

local function step(p: Player, dt: number, now: number)
	local s = state[p]
	if not s then
		s = { pose = {}, t = 0, phase = 0, lastLook = nil, turn = 0 }
		state[p] = s
	end
	local ch = p.Character
	local look = ch and ch:FindFirstChild("Look")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not (look and look:IsA("Model") and root and root:IsA("BasePart")) then
		s.dizzy, s.ruffled = nil, nil
		return
	end
	local lk = look :: Model
	local rt = root :: BasePart
	gearSync(s, lk, p)
	dizzyStars(s, lk, Ctx.num("DizzyUntil", 0, p) > now)
	ruffledFeathers(s, lk, Ctx.num("RuffledUntil", 0, p) > now)
	if not PigeonModel then
		return
	end
	local P = PigeonModel.Poses
	local vel = rt.AssemblyLinearVelocity
	local hs = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local fill = math.clamp(Ctx.num("Fill", 0, p), 0, 1)
	local me = p == Players.LocalPlayer
	s.t += dt
	-- turn rate (rad/s, + = right) from the flat heading change: drives the bank pose
	local lv = rt.CFrame.LookVector
	local flat = Vector3.new(lv.X, 0, lv.Z)
	if flat.Magnitude > 1e-3 then
		flat = flat.Unit
		local prev = s.lastLook :: Vector3?
		if prev then
			local ang = math.atan2(-prev:Cross(flat).Y, prev:Dot(flat)) / math.max(dt, 1 / 240)
			s.turn += (math.clamp(ang, -6, 6) - s.turn) * math.min(1, dt * 10)
		end
		s.lastLook = flat
	end
	local bank = math.clamp(s.turn * 7, -18, 18)
	-- which pose
	local dashAt = Ctx.num("DashAt", 0, p)
	local localDash = me and s.localDashUntil and os.clock() < s.localDashUntil
	local perched = Ctx.str("PerchAt", p) ~= ""
	local flapHeld = false
	if me then
		local Input = Ctx.control("Input")
		if Input and type(Input.flapHeld) == "function" then
			local okH, v = pcall(Input.flapHeld)
			flapHeld = okH and v == true
		end
		local Pilot = Ctx.control("Pilot")
		if flapHeld and Pilot and type(Pilot.stamina) == "function" then
			local okS, st = pcall(Pilot.stamina)
			if okS and type(st) == "table" and st.puffed then
				flapHeld = false -- PUFFED: no climb, the wings droop instead of flapping
			end
		end
	end
	local pose: Map
	local flapping = false
	if localDash or (now - dashAt >= 0 and now - dashAt < DASH_T) then
		pose = P.Dash
	elseif perched or (hs < 3 and math.abs(vel.Y) < 2) then
		pose = if P.Perch then P.Perch(s.t) else P.Idle(s.t)
		bank = 0
	elseif vel.Y > 3 or flapHeld then
		-- Strain: +20 % flap rate per 25 % load
		local rate = 1 + STRAIN * (fill / 0.25)
		s.phase += dt * rate
		pose = table.clone(P.Flap(s.phase))
		pose.headPitch = (pose.headPitch or 0) - fill * 10
		pose.bodyBob = (pose.bodyBob or 0) * (1 + fill)
		flapping = true
	elseif vel.Y < -22 then
		pose = P.Dive
	else
		pose = table.clone(P.Glide)
		-- a heavy bird's glide: wings held a little lower, head down, an occasional tired flutter
		pose.wingRoll = (pose.wingRoll or 0) - fill * 8
		pose.headPitch = (pose.headPitch or 0) - fill * 6
	end
	if not flapping then
		s.phase = 0
	end
	-- the Dive (DiveView): blend to the TUCK while diving, open WIDE in the release swoop
	local dv = DiveView.get(p)
	if dv.tuck > 0.01 or dv.swoop > 0.01 then
		local mix = table.clone(pose)
		for f, v in TUCK do
			mix[f] = (tonumber(mix[f]) or 0) + (v - (tonumber(mix[f]) or 0)) * dv.tuck
		end
		for f, v in SWOOP do
			mix[f] = (tonumber(mix[f]) or 0) + (v - (tonumber(mix[f]) or 0)) * dv.swoop * (1 - dv.tuck)
		end
		pose = mix
		bank *= 1 - 0.6 * dv.tuck
	end
	-- the body tips nose-down on its RootJoint in the tuck and lifts in the swoop
	local rj = lk:FindFirstChild("Body") and (lk :: any).Body:FindFirstChild("RootJoint")
	if rj and rj:IsA("Motor6D") then
		local tip = -24 * dv.tuck + 12 * dv.swoop * (1 - dv.tuck)
		if math.abs(tip) > 0.05 or s.tipped then
			rj.Transform = CFrame.Angles(rad(tip), 0, 0)
			s.tipped = math.abs(tip) > 0.05
		end
	end
	local target = table.clone(pose)
	target.bank = bank
	local k = math.min(1, dt * (if flapping then 22 else 12))
	local cur = s.pose
	for _, f in FIELDS do
		local v = tonumber(target[f]) or 0
		local c = tonumber(cur[f]) or v
		cur[f] = c + (v - c) * k
	end
	applyPose(lk, cur)
end

local started = false
function PigeonView.Start()
	if started then
		return
	end
	started = true
	local ok, Models = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 10) :: any)
	end)
	PigeonModel = if ok and type(Models) == "table" then Models.Pigeon else nil
	Players.PlayerRemoving:Connect(function(p)
		state[p] = nil
	end)
	-- the instant local dash pose
	task.spawn(function()
		for _ = 1, 30 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					local s = state[Players.LocalPlayer]
					if s then
						s.localDashUntil = os.clock() + DASH_T
					end
				end)
				return
			end
			task.wait(2)
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local now = Ctx.now()
		for _, p in Players:GetPlayers() do
			local okS, err = pcall(step, p, dt, now)
			if not okS then
				Ctx.warnOnce("PigeonView." .. p.UserId, err)
			end
		end
	end)
end

return PigeonView
