--!strict
--[[
	PigeonView: how every pigeon looks on this client (contract §2 View, style.md "Poses").
	- Poses: Models.Pigeon.pose(look, pose) (Motor6D Transforms inside the Look's nodes), eased per field:
	  Dash (DashAt within the dash time) > Flap (rising) > Dive (falling fast) > Idle (still / in the nest) > Glide.
	- Scale: Look:ScaleTo(Scale attr) (Smaller Bird).
	- Invisibility (InvisUntil > now): others are fully hidden but for a faint KeyCyan shimmer puff every 1 s; your
	  own pigeon goes Theme.Pigeon.InvisibleTransparency with a KeyCyan Highlight only you see.
	- Feather Shield: a KeyCyan ForceField bubble (Theme.Fx.Shield) around every pigeon with Shields > 0.
	PigeonView.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local Fx = require(script.Parent.Fx)

local PigeonView = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local SH = Theme.Fx.Shield

local PigeonModel: any = nil
local state: { [Player]: Map } = {}

local FIELDS = { "wingRoll", "wingYaw", "headPitch", "tailPitch", "bodyBob" }

local function bubble(): BasePart
	local b = Instance.new("Part")
	b.Name = "ShieldBubble"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * SH.Diameter
	b.Color = SH.Color
	b.Material = SH.Material
	b.Transparency = SH.Transparency
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Parent = Fx.folder()
	return b
end

local function setInvisible(look: Model, s: Map, mode: string)
	if s.invisMode == mode then
		return
	end
	s.invisMode = mode
	-- "pinged": an invisible pigeon the turret's Radar Ping reveals (red outline through cover, cards.md RadarPing)
	local t = if mode == "self" or mode == "pinged" then Theme.Pigeon.InvisibleTransparency elseif mode == "other" then 1 else 0
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = t
		elseif d:IsA("Trail") then
			d.Enabled = mode == "none"
		end
	end
	local hl = s.highlight :: Highlight?
	if mode == "self" or mode == "pinged" then
		if not hl then
			local h = Instance.new("Highlight")
			h.FillTransparency = 1
			h.OutlineColor = Theme.Colors.KeyCyan
			h.OutlineTransparency = 0.3
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			s.highlight = h
			hl = h
		end
		local h = hl :: Highlight
		h.OutlineColor = if mode == "pinged" then Theme.Colors.LaserRed else Theme.Colors.KeyCyan
		h.OutlineTransparency = if mode == "pinged" then 0 else 0.3
		h.FillColor = Theme.Colors.LaserRed
		h.FillTransparency = if mode == "pinged" then 0.6 else 1
		h.DepthMode = if mode == "pinged" then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
		h.Adornee = look;
		(hl :: Highlight).Parent = look
	elseif hl then
		hl.Parent = nil
	end
end

local function step(p: Player, dt: number, now: number)
	local s = state[p]
	if not s then
		s = { pose = {}, t = 0, lastShimmer = 0 }
		state[p] = s
	end
	local ch = p.Character
	local look = ch and ch:FindFirstChild("Look")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local st = p:GetAttribute("PigeonState")
	local active = look and look:IsA("Model") and root and root:IsA("BasePart")
		and st ~= "turret" and st ~= "out" and st ~= "spectate"
	-- shield bubble
	local shields = tonumber(p:GetAttribute("Shields")) or 0
	local wantBubble = active and shields > 0 and (st == "fly" or st == "nest" or st == "crossed")
	if wantBubble then
		local b = s.bubble
		if not b or not b.Parent then
			b = bubble()
			s.bubble = b
		end
		local scale = tonumber(p:GetAttribute("Scale")) or 1
		b.Size = Vector3.one * SH.Diameter * scale
		b.CFrame = (root :: BasePart).CFrame
		local hidden = (tonumber(p:GetAttribute("InvisUntil")) or 0) > now and p ~= Players.LocalPlayer
			and s.invisMode ~= "pinged"
		b.LocalTransparencyModifier = if hidden then 1 else 0
	elseif s.bubble then
		s.bubble:Destroy()
		s.bubble = nil
	end
	if not active then
		return
	end
	local lk = look :: Model
	local rt = root :: BasePart
	-- scale
	local want = math.clamp(tonumber(p:GetAttribute("Scale")) or 1, 0.3, 2)
	if s.lookRef ~= lk then
		s.lookRef = lk
		s.invisMode = nil
		s.base = lk:GetScale()
	end
	local target = (s.base or 1) * want
	if math.abs(lk:GetScale() - target) > 0.01 then
		pcall(lk.ScaleTo, lk, target)
	end
	-- invisibility
	local invis = (tonumber(p:GetAttribute("InvisUntil")) or 0) > now
	local mode = if not invis then "none" elseif p == Players.LocalPlayer then "self" else "other"
	if mode == "other" and Ctx.isTurret() then
		-- Radar Ping: the turret sees hidden pigeons for the flash window after each ping
		local at = tonumber(workspace:GetAttribute("RadarPingAt")) or 0
		local flash = tonumber(Ctx.cfg("Turret.RadarFlash", 1.5)) or 1.5
		if at > 0 and now >= at and now - at <= flash then
			mode = "pinged"
		end
	end
	setInvisible(lk, s, mode)
	if invis and p ~= Players.LocalPlayer and os.clock() - s.lastShimmer > 1 then
		s.lastShimmer = os.clock()
		Fx.puff(rt.Position, Theme.Colors.KeyCyan, 1.6, 0.25)
	end
	-- pose
	if not PigeonModel then
		return
	end
	local P = PigeonModel.Poses
	local vel = rt.AssemblyLinearVelocity
	local dashAt = tonumber(p:GetAttribute("DashAt")) or 0
	local dashT = tonumber(Ctx.cfg("Dash.Time", 0.3)) or 0.3
	local localDash = p == Players.LocalPlayer and s.localDashUntil and os.clock() < s.localDashUntil
	s.t += dt
	local pose: Map
	if localDash or (now - dashAt >= 0 and now - dashAt < dashT) then
		pose = P.Dash
	elseif vel.Y > 3 then
		pose = P.Flap(s.t)
	elseif vel.Y < -22 then
		pose = P.Dive
	elseif st == "nest" and Vector3.new(vel.X, 0, vel.Z).Magnitude < 3 and math.abs(vel.Y) < 2 then
		pose = P.Idle(s.t)
	else
		pose = P.Glide
	end
	-- cosmetic features (Models/Birds): "Blink" parts blink at their Hz; Peacock "Fan" parts fold away during a Dash
	if s.featRef ~= lk then
		s.featRef = lk
		s.blinks, s.fans = {}, {}
		for _, d in lk:GetDescendants() do
			if d:IsA("BasePart") then
				if tonumber(d:GetAttribute("Blink")) then
					table.insert(s.blinks, d)
				end
				if d:GetAttribute("Fan") == true then
					table.insert(s.fans, d)
				end
			end
		end
	end
	if s.invisMode == "none" then
		for _, b in s.blinks do
			local hz = tonumber(b:GetAttribute("Blink")) or 1
			b.LocalTransparencyModifier = if (os.clock() * hz) % 1 < 0.5 then 0 else 0.85
		end
		local folded = pose == P.Dash
		for _, f in s.fans do
			f.LocalTransparencyModifier = if folded then 1 else 0
		end
	end
	local k = math.min(1, dt * 14)
	local cur = s.pose
	for _, f in FIELDS do
		local v = tonumber(pose[f]) or 0
		cur[f] = (cur[f] or v) + (v - (cur[f] or v)) * k
	end
	pcall(PigeonModel.pose, lk, cur)
end

function PigeonView.Start()
	local ok, Models = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 10) :: any)
	end)
	PigeonModel = if ok and type(Models) == "table" then Models.Pigeon else nil
	Players.PlayerRemoving:Connect(function(p)
		local s = state[p]
		if s and s.bubble then
			s.bubble:Destroy()
		end
		state[p] = nil
	end)
	-- the instant local dash pose
	task.spawn(function()
		for _ = 1, 20 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					local s = state[Players.LocalPlayer]
					if s then
						s.localDashUntil = os.clock() + (tonumber(Ctx.cfg("Dash.Time", 0.3)) or 0.3)
					end
				end)
				return
			end
			task.wait(6)
		end
	end)
	-- FLAP: a soft wing thump on each climb press (rate-limit 0.25 s); Control/Input owns the press itself
	local wasHeld, lastFlap = false, 0
	RunService.RenderStepped:Connect(function()
		local Input = Ctx.control("Input")
		local held = false
		if Input and type(Input.flapHeld) == "function" then
			local okH, v = pcall(Input.flapHeld)
			held = okH and v == true
		end
		if held and not wasHeld and not Ctx.isTurret() and os.clock() - lastFlap > 0.25 then
			local st = Ctx.state()
			if st == "fly" or st == "free" or st == "crossed" then
				lastFlap = os.clock()
				Ctx.sound("Flap", { volume = 0.25, pitch = 0.95 + math.random() * 0.1 })
			end
		end
		wasHeld = held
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
