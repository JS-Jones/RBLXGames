--!strict
--[[
	NozzleView: the client side of K.O. Nozzle (contract §5, §7, adv. 3 + 7). The server moves ONE invisible part,
	World.Den.NozzleRoot; every client draws Models.Nozzle following it, smoothed, posed and lit by its attributes.
	- Pose = HudMath.pose(State, Attack) through Models.NozzleRig.SetPose(model, pose, t), t = seconds into the pose.
	  WINDUP time comes from TellEndsAt - GetServerTimeNow() (never from when the attribute arrived).
	- Tells: SetTell (white / red / orange / blue) + a floor fan in the tell colour showing the hit area (punch cones
	  from GDD §5.2; the suction cone at YOUR size's range from the floor head).
	- Gauge, hatch (open when KNOCKED_DOWN), Bell3 highlight, wheel spin, SetLatchLit (the "EJECT!" latch) while
	  anyone is binned.
	- Binned avatars: every RenderStepped each binned character is pivoted into its BinSlot (Rules.binSlot) inside
	  the LIVE bin of THIS smoothed model (NozzleRig.BinCFrame), tumbling slowly, with its seconds over its head.
	- A local-only collider on the smoothed body so nobody runs through him (zero server cost; adv. nice-to-have).
	- Publishes Ctx.nozzle = { cf, latch, floorHead } and emits Ctx "NozzleState"(state, prev, attack).
	Missing Models (world-builder) -> a small fallback model from Parts so the threat is still drawn.
	NozzleView.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local HudMath = require(script.Parent.HudMath)

local NozzleView = {}

local Theme = Ctx.Theme
local C = Theme.Colors
local Content = Ctx.Content

type Geo = { floorHead: CFrame, latch: CFrame, bin: { center: CFrame, radius: number, length: number } }

local folder: Folder? = nil
local model: Model? = nil
local rig: any = nil
local geo: Geo? = nil
local scale = 0.5
local collider: BasePart? = nil
local latchMark: BasePart? = nil
local latchGui: BillboardGui? = nil
local fanParts: { BasePart } = {}
local smoothed: CFrame? = nil
local lastState = ""
local stateStart = 0
local lastTell: string? = "none"
local lastGauge = -1
local lastHatch: boolean? = nil
local lastBell3: boolean? = nil
local tags: { [Player]: BillboardGui } = {}
local lastPos: Vector3? = nil
local wheelDeg = 0
local lastLit: boolean? = nil

local function fallbackGeo(s: number): Geo
	local k = s / 0.5
	return {
		floorHead = CFrame.new(0, 0.4 * k, -9.4 * k),
		latch = CFrame.new(0, 2.8 * k, 4.2 * k),
		bin = { center = CFrame.new(0, 2.8 * k, 0.5 * k), radius = 2.1 * k, length = 6 * k },
	}
end

-- a stand-in drawn only if Shared.Models is missing or fails (keeps the threat visible)
local function fallbackModel(s: number): Model
	local k = s / 0.5
	local m = Instance.new("Model")
	m.Name = "KONozzle"
	local function part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, t: number?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size * k
		p.CFrame = CFrame.new(cf.Position * k) * cf.Rotation
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = t or 0
		p.Parent = m
		return p
	end
	local root = part("Root", Enum.PartType.Block, Vector3.new(1, 1, 1), CFrame.new(0, 0.5, 0), C.Ink, nil, 1)
	m.PrimaryPart = root
	part("Body", Enum.PartType.Cylinder, Vector3.new(14, 8, 8), CFrame.new(0, 6, 1) * CFrame.Angles(0, math.rad(90), 0), C.Brass, Enum.Material.Metal)
	part("DustBin", Enum.PartType.Cylinder, Vector3.new(6, 4.2, 4.2), CFrame.new(0, 2.8, 1) * CFrame.Angles(0, math.rad(90), 0), C.BinClear, nil, 0.55)
	part("Head", Enum.PartType.Ball, Vector3.new(5, 5, 5), CFrame.new(0, 7, -7.5), C.ChampSkin)
	part("Glove", Enum.PartType.Ball, Vector3.new(3, 3, 3), CFrame.new(-3, 2, -7), C.FightRed)
	part("GloveR", Enum.PartType.Ball, Vector3.new(3, 3, 3), CFrame.new(3, 2, -7), C.FightRed)
	part("Belt", Enum.PartType.Cylinder, Vector3.new(1.2, 8.4, 8.4), CFrame.new(0, 6, -2) * CFrame.Angles(0, math.rad(90), 0), C.ChampGold, Enum.Material.Metal)
	part("Wand", Enum.PartType.Block, Vector3.new(0.8, 0.8, 6), CFrame.new(0, 1.5, -7), C.Chrome, Enum.Material.Metal)
	part("FloorHead", Enum.PartType.Block, Vector3.new(6, 1, 2), CFrame.new(0, 0.5, -9.4), C.Charcoal)
	part("LedStrip", Enum.PartType.Block, Vector3.new(5.6, 0.3, 0.3), CFrame.new(0, 0.6, -10.5), C.LedIdle, Enum.Material.Neon)
	return m
end

local function prepModel(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = d.Transparency < 0.5
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
end

local function clearFans()
	for _, p in fanParts do
		p:Destroy()
	end
	table.clear(fanParts)
end

-- a flat floor fan (two wedges = an isosceles triangle), apex at origin, opening toward origin's LookVector
local function fan(origin: CFrame, length: number, degrees: number, color: Color3, transparency: number)
	clearFans()
	local f = folder
	if not f then
		return
	end
	local w = length * math.tan(math.rad(math.clamp(degrees, 10, 170) / 2))
	for _, s in { 1, -1 } do
		local p = Instance.new("WedgePart")
		p.Name = "TellFan"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = transparency
		p.Size = Vector3.new(0.15, w, length)
		local vx = Vector3.new(0, s, 0)
		local vy = Vector3.new(s, 0, 0)
		local vz = Vector3.new(0, 0, -1)
		p.CFrame = origin * CFrame.fromMatrix(Vector3.new(s * w / 2, 0.12, -length / 2), vx, vy, vz)
		p:SetAttribute("Origin", origin.Position)
		p.Parent = f
		table.insert(fanParts, p)
	end
end

local function buildFor(root: BasePart)
	if model then
		model:Destroy()
		model = nil
	end
	scale = tonumber(root:GetAttribute("Scale")) or Theme.Nozzle.BuildScale or 0.5
	local Models = Ctx.models()
	rig = Models and Models.NozzleRig
	local m: Model? = nil
	if Models and type(Models.Nozzle) == "function" then
		local ok, res = pcall(Models.Nozzle, { scale = scale, anchored = true })
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			m = res
		else
			Ctx.warnOnce("Models.Nozzle", res)
		end
	end
	if not m then
		m = fallbackModel(scale)
		rig = nil
	end
	local built = m :: Model
	built.Name = "KONozzleView"
	prepModel(built)
	built.Parent = folder
	model = built
	geo = nil
	if rig and type(rig.Geometry) == "function" then
		local ok, g = pcall(rig.Geometry, scale)
		if ok and type(g) == "table" and g.bin then
			geo = g
		end
	end
	if not geo then
		geo = fallbackGeo(scale)
	end
	-- local-only collider (only this client's character feels it)
	if collider then
		collider:Destroy()
	end
	local k = scale / 0.5
	local col = Instance.new("Part")
	col.Name = "NozzleCollider"
	col.Size = Vector3.new(8, 7, 13) * k
	col.Transparency = 1
	col.Anchored = true
	col.CanCollide = true
	col.CanQuery = false
	col.CanTouch = false
	col.Parent = folder
	collider = col
	-- the latch marker + "EJECT!" billboard
	if latchMark then
		latchMark:Destroy()
	end
	local lm = Instance.new("Part")
	lm.Name = "LatchMark"
	lm.Size = Vector3.new(0.2, 0.2, 0.2)
	lm.Transparency = 1
	lm.Anchored = true
	lm.CanCollide = false
	lm.CanQuery = false
	lm.CanTouch = false
	lm.Parent = folder
	latchMark = lm
	local bb = Instance.new("BillboardGui")
	bb.Name = "LatchTag"
	bb.Size = UDim2.fromOffset(120, 44)
	bb.StudsOffset = Vector3.new(0, 3.2 * k, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Enabled = false
	bb.Adornee = lm
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = C.ChampGold
	label.TextColor3 = C.Ink
	label.Font = Theme.UI.Font
	label.TextScaled = true
	label.Text = Content.Hud.LatchBillboard
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 6)
	cr.Parent = label
	local st = Instance.new("UIStroke")
	st.Color = C.Ink
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = label
	label.Parent = bb
	bb.Parent = lm
	latchGui = bb
	smoothed = nil
	lastPos = nil
	lastLit = nil
	lastTell, lastGauge, lastHatch, lastBell3 = "none", -1, nil, nil
end

local function rigCall(name: string, ...: any)
	local r = rig
	local m = model
	if r and m and type(r[name]) == "function" then
		local ok, err = pcall(r[name], m, ...)
		if not ok then
			Ctx.warnOnce("NozzleRig." .. name, err)
		end
	end
end

local function binTag(p: Player, hrp: BasePart, secs: number)
	local tag = tags[p]
	if not tag or tag.Parent == nil then
		local bb = Instance.new("BillboardGui")
		bb.Name = "VCBinTimer"
		bb.Size = UDim2.fromOffset(44, 30)
		bb.StudsOffset = Vector3.new(0, 1.6, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 120
		local l = Instance.new("TextLabel")
		l.Name = "Secs"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = C.SuctionBlue
		l.TextColor3 = C.Cream
		l.Font = Theme.UI.Font
		l.TextScaled = true
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 6)
		cr.Parent = l
		l.Parent = bb
		bb.Parent = folder
		tag = bb
		tags[p] = bb
	end
	local t = tag :: BillboardGui
	t.Adornee = hrp
	t.Enabled = true
	local l = t:FindFirstChild("Secs") :: TextLabel?
	if l then
		l.Text = string.format(Content.Hud.BinTimer, secs)
		l.BackgroundColor3 = if secs <= 3 then C.FightRed else C.SuctionBlue
	end
end

-- the hit-area origin on the floor: the floor head for suction, the gloves for punches (server Attacks)
local function fanOrigin(cf: CFrame, g: any, suction: boolean): CFrame
	local rel = if suction then g.floorHead else (g.gloves or CFrame.new(0, 0, -5.6 * (scale / 0.5)))
	local p = (cf * rel).Position
	local floor = Vector3.new(p.X, cf.Y, p.Z)
	return CFrame.lookAt(floor, floor + cf.LookVector)
end

-- the player-count suction multiplier (GDD 5.4), from the shared Rules when present
local function suctionScaling(): number
	local Rules = Ctx.Rules
	if not (Rules and type(Rules.scaling) == "function") then
		return 1
	end
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("KitInRound") == true then
			n += 1
		end
	end
	local ok, row = pcall(Rules.scaling, math.max(1, n))
	return if ok and type(row) == "table" then tonumber(row.suction) or 1 else 1
end

local function step(dt: number)
	local root = Ctx.root()
	if not root then
		if model then
			model:Destroy()
			model = nil
			clearFans()
		end
		Ctx.nozzle = nil
		return
	end
	if not model or model.Parent == nil then
		buildFor(root)
	end
	local m = model :: Model
	local g = geo :: Geo
	local now = Ctx.now()

	-- smoothed floor CFrame (yaw only), snapped on big jumps
	local rcf = root.CFrame
	local look = Vector3.new(rcf.LookVector.X, 0, rcf.LookVector.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	-- the server writes the pivot at floor height (it arcs up only during HOP)
	local target = CFrame.lookAt(rcf.Position, rcf.Position + look.Unit)
	local cur = smoothed
	if not cur or (cur.Position - target.Position).Magnitude > 25 then
		cur = target
	else
		cur = cur:Lerp(target, HudMath.smooth(dt, 14))
	end
	smoothed = cur
	local cf = cur :: CFrame

	local state = tostring(root:GetAttribute("State") or "PATROL")
	local attack = root:GetAttribute("Attack")
	if state ~= lastState then
		local prev = lastState
		lastState = state
		stateStart = os.clock()
		Ctx.emit("NozzleState", state, prev, attack)
	end
	local t = os.clock() - stateStart
	if state == "WINDUP" then
		local tellLeft = (tonumber(root:GetAttribute("TellEndsAt")) or now) - now
		t = math.max(0, HudMath.tellTime(attack, Theme, Ctx.Config) - tellLeft)
	end
	m:PivotTo(cf)
	local pose = HudMath.pose(state, attack)
	if state == "WINDUP" then
		rigCall("SetPose", pose, t, HudMath.tellTime(attack, Theme, Ctx.Config))
	else
		rigCall("SetPose", pose, t)
	end
	-- wheels roll with the distance he covers
	local moved = if lastPos then (Vector3.new(cf.X, 0, cf.Z) - lastPos).Magnitude else 0
	lastPos = Vector3.new(cf.X, 0, cf.Z)
	if moved > 0.001 and moved < 20 then
		wheelDeg = (wheelDeg + math.deg(moved / (2.8 * scale))) % 360
		rigCall("SetWheelSpin", wheelDeg)
	end

	-- tells
	local tell = if state == "WINDUP" or (state == "ATTACK" and (attack == "Suction" or attack == "Sweep"))
		then HudMath.tellKind(attack)
		elseif state == "SNIFF" then "blue"
		else nil
	local suctionTell = attack == "Suction" or attack == "Sweep" or state == "SNIFF"
	if tell ~= lastTell then
		lastTell = tell
		rigCall("SetTell", tell)
		clearFans()
		if tell then
			local tellCfg = Theme.Nozzle.Tell[tostring(attack)]
			if suctionTell then
				local range = HudMath.suctionRange(Ctx.size(), suctionScaling())
				local deg = if attack == "Sweep" then 170 else Ctx.cfg("Attacks.Suction.cone", 50)
				fan(fanOrigin(cf, g, true), range, deg, C.SuctionBlue, (tellCfg and tellCfg.ConeTransparency) or 0.7)
			else
				local len, deg = HudMath.punchArea(attack)
				local spec = Ctx.cfg("Attacks", {})[tostring(attack)]
				if spec then
					len, deg = tonumber(spec.reach) or len, tonumber(spec.cone) or deg
				end
				if len and deg then
					local color = if tell == "white" then C.JabFlash elseif tell == "orange" then C.UppercutOrange else C.FightRed
					fan(fanOrigin(cf, g, false), len, deg, color, 0.72)
				end
			end
			if state == "WINDUP" then
				Ctx.sound("Tell" .. tostring(attack), { volume = 0.6, parent = m.PrimaryPart })
			end
		end
	end
	-- fans follow him (his WINDUP turns at 90 deg/s)
	if #fanParts > 0 and tell then
		local origin = fanOrigin(cf, g, suctionTell)
		local w = fanParts[1].Size.Y
		local len = fanParts[1].Size.Z
		for i, p in fanParts do
			local s = if i == 1 then 1 else -1
			p.CFrame = origin
				* CFrame.fromMatrix(Vector3.new(s * w / 2, 0.12, -len / 2), Vector3.new(0, s, 0), Vector3.new(s, 0, 0), Vector3.new(0, 0, -1))
		end
	end

	local gauge = tonumber(root:GetAttribute("Gauge")) or 0
	local gmax = tonumber(root:GetAttribute("GaugeMax")) or 3
	if gauge * 10 + gmax ~= lastGauge then
		lastGauge = gauge * 10 + gmax
		rigCall("SetGauge", gauge, gmax)
	end
	local hatch = state == "KNOCKED_DOWN"
	if hatch ~= lastHatch then
		lastHatch = hatch
		rigCall("SetHatch", hatch)
	end
	local b3 = root:GetAttribute("Bell3") == true
	if b3 ~= lastBell3 then
		lastBell3 = b3
		rigCall("SetBell3", b3)
	end

	-- collider + latch
	local k = scale / 0.5
	local col = collider
	if col then
		col.CFrame = cf * CFrame.new(0, 3.5 * k, 0)
		col.CanCollide = state ~= "KNOCKED_DOWN" and not Ctx.binned()
	end
	local latchPos = (cf * g.latch).Position
	if latchMark then
		latchMark.CFrame = CFrame.new(latchPos)
	end
	local binCount = tonumber(root:GetAttribute("BinCount")) or 0
	local lit = binCount > 0 and not Ctx.binned()
	if lit ~= lastLit then
		lastLit = lit
		if rig and type(rig.SetLatchLit) == "function" then
			rigCall("SetLatchLit", lit)
		elseif latchGui then
			latchGui.Enabled = lit
		end
	end
	Ctx.nozzle = { cf = cf, latch = latchPos, floorHead = (cf * g.floorHead).Position }

	-- binned avatars ride in THIS model's bin
	-- the LIVE bin (follows rear-ups) and the server's own slot layout (Rules.binSlot), so all clients agree
	local binCf = cf * g.bin.center
	if rig and type(rig.BinCFrame) == "function" then
		local okB, live = pcall(rig.BinCFrame, m)
		if okB and typeof(live) == "CFrame" then
			binCf = live
		end
	end
	local Rules = Ctx.Rules
	local seen: { [Player]: boolean } = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Binned") == true then
			local slot = tonumber(p:GetAttribute("BinSlot")) or 1
			local ch = p.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
			if ch and hrp and hrp:IsA("BasePart") then
				local spin = os.clock() * 0.9 + slot * 1.7
				local tumble = CFrame.Angles(math.sin(spin) * 0.6, spin, math.cos(spin * 0.7) * 0.5)
				local offset = HudMath.binSlot(slot, g.bin)
				if Rules and type(Rules.binSlot) == "function" then
					local okS, rel = pcall(Rules.binSlot, slot, scale)
					if okS and typeof(rel) == "CFrame" then
						offset = g.bin.center:Inverse() * rel
					end
				end
				ch:PivotTo(binCf * offset * tumble)
				binTag(p, hrp, HudMath.secs(p:GetAttribute("BinEndsAt"), now))
				seen[p] = true
			end
		end
	end
	for p, tag in tags do
		if not seen[p] then
			if p.Parent == nil then
				tag:Destroy()
				tags[p] = nil
			else
				tag.Enabled = false
			end
		end
	end
end

function NozzleView.Start()
	local f = Instance.new("Folder")
	f.Name = "VCClientView"
	f.Parent = workspace
	folder = f
	RunService:BindToRenderStep("VCNozzleView", Enum.RenderPriority.Camera.Value - 5, function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			Ctx.warnOnce("NozzleView", err)
		end
	end)
end

return NozzleView
