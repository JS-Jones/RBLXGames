--!strict
--[[
	Fx: client world effects (style.md "Feather poof FX", "DASH VFX", "Shield bubble"). Every effect is made of a few
	anchored, non-colliding client parts that clean themselves up. No images, no third-party assets.

	Fx.poof(pos, big?)                 24 feathers (PigeonSlate + white) burst and flutter down, a white puff 0 -> 4,
	                                   a "POOF!" billboard (others' poofs)
	Fx.feathers(pos, n, colors?, speed?)   the feather burst on its own
	Fx.puff(pos, color, size, time?)   a ball that swells and fades (miss / dome / shield puffs)
	Fx.ring(pos, color, radius)        a flat neon ring that grows and fades (crossing, shield pop)
	Fx.dash(character, isLocal)        wing-tip KeyCyan -> white streak trails for the dash + 0.15 s, 6 feathers shed
	                                   backwards; isLocal adds the screen speed lines (the camera FOV kick is Control/Cam's)
	Fx.gate(open)                      drops / restores World.Nests.Start.Gate locally (GateOpen)
	Fx.folder(): Folder                workspace.DSPClientFx
	Fx.Start()                         wires GameEvents poof / pop / crossed, DashAt and Control's Pilot.dashed, GateOpen
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Fx = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local C = Theme.Colors
local F = Theme.Fx

local folder: Folder? = nil
function Fx.folder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "DSPClientFx"
	n.Parent = workspace
	folder = n
	return n
end

local function part(shape: Enum.PartType?, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function tween(inst: Instance, t: number, props: Map, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function randUnit(): Vector3
	local v = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	return if v.Magnitude < 1e-3 then Vector3.yAxis else v.Unit
end

function Fx.feathers(pos: Vector3, n: number, colors: { Color3 }?, speed: number?, bias: Vector3?)
	local cols = colors or F.Poof.Colors
	local life = F.Poof.Lifetime
	local f = Fx.folder()
	for i = 1, n do
		local feather = part(Enum.PartType.Block, Vector3.new(0.12, 0.9, 0.42), cols[(i % #cols) + 1])
		local dir = randUnit() + (bias or Vector3.zero)
		dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
		local burst = (speed or 6) * (0.6 + math.random() * 0.6)
		feather.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, 0)
		feather.Parent = f
		local mid = pos + dir * burst
		local rot = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		local t1 = tween(feather, 0.25, { CFrame = CFrame.new(mid) * rot })
		t1.Completed:Once(function()
			if not feather.Parent then
				return
			end
			local fall = mid + Vector3.new((math.random() - 0.5) * 3, -2.5 - math.random() * 2, (math.random() - 0.5) * 3)
			tween(feather, life, {
				CFrame = CFrame.new(fall) * rot * CFrame.Angles(math.random() * 3, 0, math.random() * 3),
				Transparency = 1,
			}, Enum.EasingStyle.Sine)
		end)
		Debris:AddItem(feather, life + 0.4)
	end
end

function Fx.puff(pos: Vector3, color: Color3, size: number, time: number?)
	local t = time or 0.3
	local b = part(Enum.PartType.Ball, Vector3.one * 0.4, color)
	b.Transparency = 0.15
	b.CFrame = CFrame.new(pos)
	b.Parent = Fx.folder()
	tween(b, t, { Size = Vector3.one * size * 2 })
	tween(b, t + 0.15, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(b, t + 0.3)
end

function Fx.ring(pos: Vector3, color: Color3, radius: number)
	local r = part(Enum.PartType.Cylinder, Vector3.new(0.3, 1, 1), color, Enum.Material.Neon)
	r.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	r.Transparency = 0.2
	r.Parent = Fx.folder()
	tween(r, 0.45, { Size = Vector3.new(0.2, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(r, 0.6)
end

local function billboard(pos: Vector3, text: string, color: Color3, stroke: Color3)
	local a = part(Enum.PartType.Block, Vector3.one * 0.2, C.White)
	a.Transparency = 1
	a.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
	a.Parent = Fx.folder()
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 60)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	bb.Adornee = a
	bb.Parent = a
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeColor3 = stroke
	l.TextStrokeTransparency = 0
	l.Rotation = Theme.UI.Stamp.Rotation
	l.Parent = bb
	tween(a, 0.9, { CFrame = a.CFrame + Vector3.new(0, 4, 0) })
	task.delay(0.6, function()
		tween(l, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	Debris:AddItem(a, 1)
end

function Fx.poof(pos: Vector3, label: boolean?)
	local P = F.Poof
	Fx.feathers(pos, P.Burst, P.Colors, 7)
	Fx.puff(pos, P.PuffColor, P.PuffSize, P.PuffTime)
	if label then
		local St = F.Stamps.Poof
		billboard(pos, Ctx.Content.Pops.Poofed, St.Color, St.Stroke)
	end
	Ctx.sound("Poof", { volume = 0.8 })
end

-- DASH ---------------------------------------------------------------------------------------------------------------------
local function wingTips(root: BasePart, look: Instance?): (Attachment, Attachment)
	local function find(name: string): Attachment?
		local a = if look then look:FindFirstChild(name, true) else nil
		return if a and a:IsA("Attachment") then a else nil
	end
	local l = find("TipL0") or find("WingTipL")
	local r = find("TipR0") or find("WingTipR")
	local half = (Theme.Pigeon.Wingspan or 7.2) / 2
	if not l then
		local a = root:FindFirstChild("DSPTipL") :: Attachment?
		if not a then
			local n = Instance.new("Attachment")
			n.Name = "DSPTipL"
			n.Position = Vector3.new(-half, 0, 0.6)
			n.Parent = root
			a = n
		end
		l = a
	end
	if not r then
		local a = root:FindFirstChild("DSPTipR") :: Attachment?
		if not a then
			local n = Instance.new("Attachment")
			n.Name = "DSPTipR"
			n.Position = Vector3.new(half, 0, 0.6)
			n.Parent = root
			a = n
		end
		r = a
	end
	return l :: Attachment, r :: Attachment
end

local function streak(tip: Attachment, secs: number)
	local D = F.Dash
	local parent = tip.Parent
	if not parent then
		return
	end
	local a1 = Instance.new("Attachment")
	a1.Name = "DSPStreakTop"
	a1.CFrame = tip.CFrame * CFrame.new(0, 0.55, 0)
	a1.Parent = parent
	local tr = Instance.new("Trail")
	tr.Name = "DSPDashStreak"
	tr.Attachment0 = tip
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(D.TrailStart, D.TrailEnd)
	tr.Lifetime = D.TrailLifetime
	tr.LightEmission = D.TrailLightEmission
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.WidthScale = NumberSequence.new(1, 0)
	tr.FaceCamera = true
	tr.Parent = parent
	task.delay(secs, function()
		tr.Enabled = false
		task.delay(D.TrailLifetime + 0.05, function()
			tr:Destroy()
			a1:Destroy()
		end)
	end)
end

local speedGui: ScreenGui? = nil
local function speedLines()
	local L = F.Dash.SpeedLines
	local gui = speedGui
	if not gui or not gui.Parent then
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "DSPSpeedLines"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 2
		g.Parent = pg
		speedGui = g
		gui = g
	end
	local g = gui :: ScreenGui
	for i = 1, L.Count do
		local ang = (i / L.Count) * math.pi * 2 + (math.random() - 0.5) * 0.3
		local dir = Vector2.new(math.cos(ang), math.sin(ang))
		local len = L.LengthMin + math.random() * (L.LengthMax - L.LengthMin)
		local l = Instance.new("Frame")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.BackgroundColor3 = L.Color
		l.BackgroundTransparency = L.Transparency
		l.BorderSizePixel = 0
		l.Size = UDim2.fromOffset(len, L.Thickness)
		l.Rotation = math.deg(ang)
		-- start at the edge, sweep inward
		local edge = UDim2.fromScale(0.5 + dir.X * 0.62, 0.5 + dir.Y * 0.62)
		l.Position = edge
		l.Parent = g
		tween(l, L.Time, {
			Position = UDim2.fromScale(0.5 + dir.X * 0.38, 0.5 + dir.Y * 0.38),
			BackgroundTransparency = 1,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		Debris:AddItem(l, L.Time + 0.05)
	end
end

-- Models.Cosmetics (world-builder): equipped Dash trails and poof debris; nil when missing
local cosMod: any = nil
local function cosmetics(): any
	if cosMod == nil then
		cosMod = false
		local ok, M = pcall(function()
			return require(Ctx.Shared:WaitForChild("Models", 2) :: any)
		end)
		if ok and type(M) == "table" and type(M.Cosmetics) == "table" then
			cosMod = M.Cosmetics
		end
	end
	return if cosMod then cosMod else nil
end

function Fx.dash(character: Model?, isLocal: boolean)
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local D = F.Dash
	local secs = (Ctx.cfg("Dash.Time", 0.3) :: number) + D.TrailExtra
	if math.random(1, 3) == 1 then
		Ctx.sound("Coo", { volume = if isLocal then 0.4 else 0.35, pitch = 0.9 + math.random() * 0.25, parent = if isLocal then nil else root })
	end
	local look = character:FindFirstChild("Look")
	-- the model's own glide trails (Models.Pigeon "GlideL" / "GlideR") turn into the KeyCyan -> white streak
	local glides: { Trail } = {}
	if look then
		for _, n in { "GlideL", "GlideR" } do
			local t = look:FindFirstChild(n, true)
			if t and t:IsA("Trail") then
				table.insert(glides, t)
			end
		end
	end
	-- an equipped Dash trail (player attr Trail, Models.Cosmetics) replaces the default KeyCyan streak
	local owner = Players:GetPlayerFromCharacter(character)
	local trailKey = owner and owner:GetAttribute("Trail")
	local Cos = cosmetics()
	if look and Cos and type(trailKey) == "string" and trailKey ~= "" and trailKey ~= "FeatherStreak" then
		local ok, trails = pcall(Cos.trail, look, trailKey, true)
		if ok and type(trails) == "table" and #trails > 0 then
			local sparkle = look:FindFirstChild("DashSparkle", true)
			task.delay(secs, function()
				for _, t in trails do
					if t.Parent then
						t.Enabled = false
					end
				end
				if sparkle and sparkle:IsA("ParticleEmitter") then
					sparkle.Enabled = false
				end
			end)
			local back = -root.CFrame.LookVector
			Fx.feathers(root.Position + back * 1.5, D.FeatherBurst, D.FeatherColors, 4, back * 1.2)
			if isLocal then
				speedLines()
				Ctx.sound("Dash", { volume = 0.7 })
			else
				Ctx.sound("Dash", { volume = 0.5, parent = root })
			end
			return
		end
	end
	if #glides > 0 then
		for _, t in glides do
			local old = { color = t.Color, life = t.Lifetime, light = t.LightEmission, tr = t.Transparency, ws = t.WidthScale }
			local tok = (tonumber(t:GetAttribute("DSPDashTok")) or 0) + 1
			t:SetAttribute("DSPDashTok", tok)
			if t:GetAttribute("DSPHome") == nil then
				t:SetAttribute("DSPHome", true)
				t:SetAttribute("DSPLife", old.life)
				t:SetAttribute("DSPLight", old.light)
			end
			t.Color = ColorSequence.new(D.TrailStart, D.TrailEnd)
			t.Lifetime = D.TrailLifetime
			t.LightEmission = D.TrailLightEmission
			t.Transparency = NumberSequence.new(0.05, 1)
			t.WidthScale = NumberSequence.new(1, 0)
			task.delay(secs, function()
				if t:GetAttribute("DSPDashTok") ~= tok then
					return
				end
				local G = Theme.Pigeon.GlideTrail
				t.Color = ColorSequence.new(G.Color)
				t.Lifetime = tonumber(t:GetAttribute("DSPLife")) or G.Lifetime
				t.LightEmission = tonumber(t:GetAttribute("DSPLight")) or 0
				t.Transparency = NumberSequence.new(G.Transparency, 1)
				t.WidthScale = old.ws
			end)
		end
	else
		local l, r = wingTips(root, look)
		streak(l, secs)
		streak(r, secs)
	end
	local back = -root.CFrame.LookVector
	Fx.feathers(root.Position + back * 1.5, D.FeatherBurst, D.FeatherColors, 4, back * 1.2)
	if isLocal then
		speedLines()
		Ctx.sound("Dash", { volume = 0.7 })
	else
		Ctx.sound("Dash", { volume = 0.5, parent = root })
	end
end

-- the Start gate ------------------------------------------------------------------------------------------------------------
local gateHome: { [BasePart]: { cf: CFrame, collide: boolean } } = {}
function Fx.gate(open: boolean)
	local world = workspace:FindFirstChild("World")
	local nests = world and world:FindFirstChild("Nests")
	local start = nests and nests:FindFirstChild("Start")
	local gate = start and start:FindFirstChild("Gate")
	if not gate then
		return
	end
	local parts: { BasePart } = {}
	if gate:IsA("BasePart") then
		table.insert(parts, gate)
	end
	for _, d in gate:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local drop = Theme.Nest.Gate.DropTime or 0.4
	for _, p in parts do
		local home = gateHome[p]
		if not home then
			home = { cf = p.CFrame, collide = p.CanCollide }
			gateHome[p] = home
		end
		if open then
			local h = p.Size.Y
			if gate:IsA("Model") then
				local _, size = (gate :: Model):GetBoundingBox()
				h = size.Y
			end
			p.CanCollide = false
			tween(p, drop, { CFrame = home.cf - Vector3.new(0, h + 1, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		else
			p.CanCollide = home.collide
			tween(p, 0.3, { CFrame = home.cf })
		end
	end
	if open then
		Ctx.sound("GateDrop", { volume = 0.7 })
		local pos = if gate:IsA("Model") then (gate :: Model):GetPivot().Position else (gate :: BasePart).Position
		Fx.puff(pos, Theme.Nest.Gate.Color, 8, 0.35)
	end
end

-- wiring -----------------------------------------------------------------------------------------------------------------------
local function playerById(id: any): Player?
	if tonumber(id) then
		return Players:GetPlayerByUserId(tonumber(id) :: number)
	elseif type(id) == "string" then
		local p = Players:FindFirstChild(id)
		return if p and p:IsA("Player") then p else nil
	end
	return nil
end

local function rootOf(p: Player?): BasePart?
	local ch = p and p.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local lastLocalDash = 0
local function watchDash(p: Player)
	p:GetAttributeChangedSignal("DashAt"):Connect(function()
		if p == Players.LocalPlayer and os.clock() - lastLocalDash < 0.6 then
			return -- already played instantly from Pilot.dashed
		end
		pcall(Fx.dash, p.Character, p == Players.LocalPlayer)
	end)
end

function Fx.Start()
	Fx.folder()
	Ctx.on("GE:poof", function(d: Map)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			local r = rootOf(playerById(d.id))
			pos = r and r.Position
		end
		if typeof(pos) == "Vector3" then
			local who = playerById(d.id)
			local me = who == Players.LocalPlayer
			Fx.poof(pos, not me)
			-- the poofed pigeon's equipped poof (player attr Poof) adds its debris burst
			local key = who and who:GetAttribute("Poof")
			local Cos = cosmetics()
			if Cos and type(key) == "string" and key ~= "" and key ~= "FeatherPoof" then
				pcall(Cos.poof, Fx.folder(), key, pos)
			end
		end
	end)
	Ctx.on("GE:pop", function(d: Map)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			local r = rootOf(playerById(d.id))
			pos = r and r.Position
		end
		if typeof(pos) == "Vector3" then
			Fx.feathers(pos, F.Shield.PopFeathers, { C.White }, 6)
			Fx.ring(pos, F.Shield.Color, (F.Shield.Diameter or 6) * 0.9)
			Ctx.sound("ShieldPop", { volume = 0.6 })
		end
	end)
	Ctx.on("GE:crossed", function(d: Map)
		local who = playerById(d.id)
		local r = rootOf(who)
		if r then
			Ctx.sound("Coo", { volume = 0.5, pitch = 0.9 + math.random() * 0.25, parent = if who == Players.LocalPlayer then nil else r })
			Fx.ring(r.Position, Theme.Nest.FinishRing, 10)
			Fx.feathers(r.Position, 10, { C.LoafGold, C.White }, 5)
		end
	end)
	for _, p in Players:GetPlayers() do
		watchDash(p)
	end
	Players.PlayerAdded:Connect(watchDash)
	-- the instant local dash from Control/Pilot (BindableEvent), when Control has it
	task.spawn(function()
		for _ = 1, 20 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					lastLocalDash = os.clock()
					pcall(Fx.dash, Players.LocalPlayer.Character, true)
				end)
				return
			end
			task.wait(6)
		end
	end)
	-- the Start gate
	local function gateSync()
		pcall(Fx.gate, workspace:GetAttribute("GateOpen") == true)
	end
	workspace:GetAttributeChangedSignal("GateOpen"):Connect(gateSync)
	if workspace:GetAttribute("GateOpen") == true then
		task.delay(2, gateSync)
	end
end

return Fx
