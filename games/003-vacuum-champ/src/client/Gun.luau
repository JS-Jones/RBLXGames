--!strict
--[[
	Gun: firing on this client (ui-engineer; contract §5.4, §7; GDD §7, §12). The client owns cadence, aim, tracers,
	muzzle flash, crosshair and the predicted "$" numbers; the server validates every Shot and pays.
	- Hold to fire: LMB, the mobile FIRE button (Controls calls Gun.setHeld("touch", on)), gamepad RT.
	  FireState(on) is sent on change (<= 6/s).
	- Each shot: the camera ray through the crosshair (+ cosmetic spread) finds the aim point among the local BossHit
	  parts and DenSolid; on touch / gamepad a soft aim assist (no camera yank) takes weak spots within 1.5 deg first,
	  then any box within 5 deg, at the nearest point on it. Then the Head -> aim point re-cast (Include BossHit +
	  DenSolid) decides the hit; only hits are sent: Shot(tier, t = V, origin = Head, dir, box, pos, 0).
	- Juice: tracer (Theme.Guns[tier] colour / width), muzzle flash + light, crosshair kick, hit flash (gold on weak
	  spots), floating numbers (white "$", gold "CRIT", orange "x3", grey "BLOCKED"; merged every 0.15 s; max 12),
	  boss flinch, light shake for tiers 7-10. Other players' tracers are drawn from their `Firing` attribute.

	Gun.Start()   Gun.setHeld(source, on)   Gun.held(): boolean   Gun.crosshair: Frame?
	Emits: "Fired", "Hit"(box, kind, dmg), "FireBlocked"
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local HudMath = require(script.Parent.HudMath)
local Style = require(script.Parent.Style)
local BossView = require(script.Parent.BossView)

local Gun = {}
Gun.crosshair = nil :: Frame?

type Map = { [string]: any }

local Theme = Ctx.Theme
local C = Theme.Colors
local Shooter = Theme.UI.Shooter
local DmgFx = Theme.Fx.Damage
local Content = Ctx.Content

local WEAK: { [string]: boolean } = { Tooth = true, Vent = true, FloorHead = true }
local RANGE = tonumber(Ctx.cfg("Shots.Range", 160)) or 160
local ASSIST = tonumber(Ctx.cfg("Shots.Assist", 5)) or 5
local ASSIST_WEAK = tonumber(Ctx.cfg("Shots.AssistWeak", 1.5)) or 1.5
local rng = Random.new()

local heldBy: { [string]: boolean } = {}
local sentState = false
local lastStateSent = 0
local nextShot = 0
local lastBlockedToast = 0
local firedOnce = false

-- pools ----------------------------------------------------------------------------------------------------------------
local fxFolder: Folder? = nil
local tracerPool: { Part } = {}
local function tracer(from: Vector3, to: Vector3, tier: number, alpha: number?)
	local f = fxFolder
	if not f then
		return
	end
	local look = Theme.Guns[tier] or Theme.Guns[1]
	local p = table.remove(tracerPool)
	if not p then
		local np = Instance.new("Part")
		np.Anchored = true
		np.CanCollide = false
		np.CanQuery = false
		np.CanTouch = false
		np.CastShadow = false
		np.Material = Enum.Material.Neon
		np.Name = "Tracer"
		p = np
	end
	local part = p :: Part
	local len = (to - from).Magnitude
	if len < 0.5 then
		table.insert(tracerPool, part)
		return
	end
	local w = look.TracerWidth or 0.1
	part.Color = look.Tracer
	part.Size = Vector3.new(w, w, len)
	part.CFrame = CFrame.lookAt((from + to) / 2, to)
	part.Transparency = alpha or 0.05
	part.Parent = f
	local tw = TweenService:Create(part, TweenInfo.new(0.08, Enum.EasingStyle.Linear), { Transparency = 1, Size = Vector3.new(w * 0.3, w * 0.3, len) })
	tw.Completed:Once(function()
		part.Parent = nil
		if #tracerPool < 40 then
			table.insert(tracerPool, part)
		else
			part:Destroy()
		end
	end)
	tw:Play()
end

local flashPart: Part? = nil
local flashLight: PointLight? = nil
local function muzzleFlash(at: Vector3, tier: number)
	local f = fxFolder
	if not f then
		return
	end
	local look = Theme.Guns[tier] or Theme.Guns[1]
	local p = flashPart
	if not p then
		local np = Instance.new("Part")
		np.Name = "MuzzleFlash"
		np.Shape = Enum.PartType.Ball
		np.Anchored = true
		np.CanCollide = false
		np.CanQuery = false
		np.CanTouch = false
		np.CastShadow = false
		np.Material = Enum.Material.Neon
		local l = Instance.new("PointLight")
		l.Range = 10
		l.Parent = np
		flashLight = l
		flashPart = np
		p = np
	end
	local part = p :: Part
	local s = 0.6 + 0.12 * tier
	part.Size = Vector3.new(s, s, s)
	part.Color = look.Muzzle
	part.CFrame = CFrame.new(at)
	part.Transparency = 0
	part.Parent = f
	if flashLight then
		flashLight.Color = look.Muzzle
		flashLight.Brightness = look.MuzzleLight or 1
		flashLight.Enabled = true
	end
	task.delay(0.045, function()
		part.Transparency = 1
		if flashLight then
			flashLight.Enabled = false
		end
	end)
end

-- floating numbers ------------------------------------------------------------------------------------------------------
local pops: { [string]: HudMath.Pop } = {}
local popGuis: { [string]: Map } = {}
local liveCount = 0

local function styleFor(kind: string): Map
	if kind == "x3" then
		return DmgFx.Crit
	elseif kind == "crit" then
		return DmgFx.WeakSpot
	elseif kind == "blocked" then
		return { Color = C.TextDim, Stroke = C.Ink, Size = 26 }
	end
	return DmgFx.Normal
end

local function popText(kind: string, amount: number): string
	local tpl = Content.Pops[HudMath.popKey(kind)] or Content.Pops.Hit
	return string.format(tpl, HudMath.money(amount))
end

local function showNumber(pos: Vector3, kind: string, amount: number)
	local e, isNew = HudMath.merge(pops, os.clock(), kind, amount, 0.15)
	local st = styleFor(kind)
	local size = math.min((st.Size or 30) + 5 * math.log10(math.max(1, e.amount)), 80)
	local g = popGuis[kind]
	if not isNew and g and g.label.Parent then
		g.label.Text = popText(kind, e.amount)
		g.cap.MaxTextSize = math.floor(size)
		g.scale.Scale = 1.35
		TweenService:Create(g.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		return
	end
	if liveCount >= (DmgFx.MaxPerPlayer or 12) then
		return
	end
	liveCount += 1
	local att = Instance.new("Attachment")
	att.WorldPosition = pos + Vector3.new(rng:NextNumber(-1, 1) * (DmgFx.Jitter or 1.5), 0.5, rng:NextNumber(-1, 1) * 0.5)
	att.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(220, 80)
	bb.Adornee = att
	bb.MaxDistance = 300
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = DmgFx.Font
	label.TextScaled = true
	label.TextColor3 = st.Color
	label.TextStrokeColor3 = st.Stroke or C.Ink
	label.TextStrokeTransparency = 0
	label.Text = popText(kind, e.amount)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = math.floor(size)
	cap.Parent = label
	local sc = Instance.new("UIScale")
	sc.Scale = 1.4
	sc.Parent = label
	label.Parent = bb
	bb.Parent = Ctx.player:FindFirstChildOfClass("PlayerGui")
	popGuis[kind] = { label = label, cap = cap, scale = sc }
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local life = DmgFx.Life or 0.85
	TweenService:Create(bb, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, DmgFx.Rise or 3.5, 0),
	}):Play()
	task.delay(life * 0.6, function()
		TweenService:Create(label, TweenInfo.new(life * 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(life + 0.05, function()
		liveCount -= 1
		bb:Destroy()
		att:Destroy()
	end)
end

-- crosshair -------------------------------------------------------------------------------------------------------------
local cross: Frame? = nil
local crossScale: UIScale? = nil
local crossBars: { Frame } = {}
local ring: Frame? = nil
local hitFlashUntil = 0

local function buildCrosshair()
	local g = Style.screen("KOVAim", 4, true)
	local size = Shooter.CrosshairSize or 28
	local f = Instance.new("Frame")
	f.Name = "Crosshair"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = g
	local sc = Instance.new("UIScale")
	sc.Parent = f
	crossScale = sc
	local function bar(pos: UDim2, sz: UDim2)
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = pos
		b.Size = sz
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Shooter.Crosshair
		local s = Instance.new("UIStroke")
		s.Color = Shooter.CrosshairStroke
		s.Thickness = 1.5
		s.Parent = b
		b.Parent = f
		table.insert(crossBars, b)
	end
	bar(UDim2.fromScale(0.5, 0.12), UDim2.new(0, 3, 0.26, 0))
	bar(UDim2.fromScale(0.5, 0.88), UDim2.new(0, 3, 0.26, 0))
	bar(UDim2.fromScale(0.12, 0.5), UDim2.new(0.26, 0, 0, 3))
	bar(UDim2.fromScale(0.88, 0.5), UDim2.new(0.26, 0, 0, 3))
	bar(UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(4, 4))
	local r = Instance.new("Frame")
	r.Name = "AssistRing"
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Size = UDim2.fromOffset(34, 34)
	r.BackgroundTransparency = 1
	r.Visible = false
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = r
	local rs = Instance.new("UIStroke")
	rs.Color = Shooter.AimAssistRing
	rs.Thickness = 3
	rs.Parent = r
	r.Parent = g
	ring = r
	cross = f
	Gun.crosshair = f
end

local function setCrossColor(col: Color3)
	for _, b in crossBars do
		if b.BackgroundColor3 ~= col then
			b.BackgroundColor3 = col
		end
	end
end

local function showRing(world: Vector3)
	local r = ring
	local cam = workspace.CurrentCamera
	if not (r and cam) then
		return
	end
	local sp, on = cam:WorldToViewportPoint(world)
	if not on then
		return
	end
	r.Position = UDim2.fromOffset(sp.X, sp.Y)
	r.Visible = true
	local my = os.clock()
	r:SetAttribute("At", my)
	task.delay(0.25, function()
		if r:GetAttribute("At") == my then
			r.Visible = false
		end
	end)
end

-- aim + shot ------------------------------------------------------------------------------------------------------------
local function solidFolder(): Instance?
	local den = Ctx.den()
	return den and den:FindFirstChild("Solid")
end

local function params(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	local list: { Instance } = {}
	local hf = BossView.hitFolder()
	if hf then
		table.insert(list, hf)
	end
	local s = solidFolder()
	if s then
		table.insert(list, s)
	end
	p.FilterDescendantsInstances = list
	return p
end

local function assistOn(): boolean
	local t = UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return true
	end
	local n = t.Name
	return string.sub(n, 1, 7) == "Gamepad"
end

local function muzzlePos(): Vector3?
	local ch = Ctx.player.Character
	if not ch then
		return nil
	end
	local tool = ch:FindFirstChildOfClass("Tool")
	local m = tool and tool:FindFirstChild("Muzzle", true)
	if m then
		if m:IsA("Attachment") then
			return m.WorldPosition
		elseif m:IsA("BasePart") then
			return m.Position
		end
	end
	local head = ch:FindFirstChild("Head")
	local cam = workspace.CurrentCamera
	if head and head:IsA("BasePart") and cam then
		return head.Position + cam.CFrame.LookVector * 2 + cam.CFrame.RightVector * 1 - Vector3.new(0, 0.6, 0)
	end
	return nil
end

local function predict(box: string, gun: Map): (number, string)
	local boss = Ctx.boss
	local gassed = boss ~= nil and boss.gassed == true
	local suction = boss ~= nil and boss.suction == true
	local guard = boss ~= nil and boss.guard == true
	local front = false
	local hrp = Ctx.hrp()
	if boss and hrp then
		local pv: CFrame = boss.pivot
		front = (hrp.Position - pv.Position):Dot(pv.LookVector) > 0
	end
	local R = Ctx.Rules
	local mult, kind = 1, "hit"
	local boxKind: string? = nil
	if boss and boss.boxes then
		for _, b in boss.boxes do
			if b.name == box then
				boxKind = b.kind
				break
			end
		end
	end
	if R and R.mult and boxKind then
		local ok, m, k = pcall(R.mult, boxKind, { gassed = gassed, suction = suction, guard = guard, front = front, crit = gun.crit })
		if ok and type(m) == "number" then
			mult, kind = m, if type(k) == "string" then k else "hit"
		else
			mult, kind = HudMath.fallbackMult(box, gassed, suction)
		end
	else
		mult, kind = HudMath.fallbackMult(box, gassed, suction)
	end
	return (tonumber(gun.damage) or 0) * mult, kind
end

local function boxAt(name: string, pos: Vector3): string
	local R = Ctx.BossRig
	local boss = Ctx.boss
	if R and R.hitTest and boss and boss.boxes then
		local ok, b = pcall(R.hitTest, boss.boxes, pos, 0.05, 0.05)
		if ok and type(b) == "table" and type(b.name) == "string" then
			return b.name
		elseif ok and type(b) == "string" then
			return b
		end
	end
	return name
end

local function fireOnce(tier: number, gun: Map)
	local cam = workspace.CurrentCamera
	local ch = Ctx.player.Character
	local head = ch and ch:FindFirstChild("Head")
	if not (cam and head and head:IsA("BasePart")) then
		return
	end
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	local o, d0 = ray.Origin, ray.Direction.Unit
	-- cosmetic spread (the server never trusts it)
	local spread = math.rad(tonumber(gun.spread) or 1)
	local d = (CFrame.lookAt(Vector3.zero, d0) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi * 2)) * CFrame.Angles(rng:NextNumber(0, spread), 0, 0)).LookVector
	local p = params()
	local hf = BossView.hitFolder()
	local aim: Vector3
	local res = workspace:Raycast(o, d * 400, p)
	local onBoss = res ~= nil and hf ~= nil and res.Instance:IsDescendantOf(hf)
	if res then
		aim = res.Position
	else
		aim = o + d * 400
	end
	local assisted = false
	if not onBoss and assistOn() and Ctx.boss and Ctx.boss.boxes then
		local weak = table.clone(WEAK)
		if not (Ctx.boss.suction == true) then
			weak.FloorHead = nil
		end
		local name, pt, isWeak = HudMath.assist(o, d0, Ctx.boss.boxes, ASSIST, ASSIST_WEAK, weak)
		if name and pt then
			-- a surface point: nudge it 0.2 into the box so the re-cast lands on it
			local b: Map? = nil
			for _, bx in Ctx.boss.boxes do
				if bx.name == name then
					b = bx
					break
				end
			end
			aim = if b then pt + ((b.cf.Position - pt).Unit * 0.2) else pt
			assisted = true
			if isWeak then
				showRing(aim)
			end
		end
	end
	-- the Head -> aim point re-cast decides the hit (advisor #2 item 3)
	local origin = head.Position
	local toAim = aim - origin
	local endPos = aim
	local hitBox: string? = nil
	if toAim.Magnitude > 0.1 then
		local r2 = workspace:Raycast(origin, toAim.Unit * math.min(toAim.Magnitude + 3, RANGE + 3), p)
		if r2 then
			endPos = r2.Position
			if hf and r2.Instance:IsDescendantOf(hf) then
				hitBox = boxAt(r2.Instance.Name, r2.Position)
			end
		elseif toAim.Magnitude > RANGE then
			endPos = origin + toAim.Unit * RANGE
		end
	end
	local muzzle = muzzlePos() or origin
	tracer(muzzle, endPos, tier)
	muzzleFlash(muzzle, tier)
	Ctx.sound("Shot" .. tier, { volume = 0.35, pitch = 1 + rng:NextNumber(-0.05, 0.05) })
	if crossScale then
		crossScale.Scale = 1.25
		TweenService:Create(crossScale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end
	local look = Theme.Guns[tier]
	if look and (look.Shake or 0) > 0 then
		Ctx.shake(look.Shake * 0.3, 0.08)
	end
	if not firedOnce then
		firedOnce = true
		Ctx.emit("Fired")
	end
	if hitBox and (endPos - origin).Magnitude <= RANGE then
		local dir = (endPos - origin).Unit
		Ctx.fire("Shot", tier, Ctx.viewTime(), origin, dir, hitBox, endPos, 0)
		local dmg, kind = predict(hitBox, gun)
		showNumber(endPos, kind, dmg)
		hitFlashUntil = os.clock() + 0.08
		BossView.flinch(tier)
		Ctx.sound(if kind == "hit" then "Hit" else "Crit", { volume = if kind == "hit" then 0.3 else 0.5 })
		Ctx.emit("Hit", hitBox, kind, dmg, assisted)
	end
end

function Gun.setHeld(source: string, on: boolean)
	heldBy[source] = on or nil
	if on and Ctx.playing() and Ctx.inCorner() then
		if os.clock() - lastBlockedToast > 3 then
			lastBlockedToast = os.clock()
			Ctx.toast(Content.Toasts.NoBlasting, "bad")
			Ctx.emit("FireBlocked")
		end
	end
end

function Gun.held(): boolean
	return next(heldBy) ~= nil
end

local function stepFire()
	local now = os.clock()
	local want = Gun.held() and Ctx.canFire()
	if want ~= sentState and now - lastStateSent >= 0.17 then
		sentState = want
		lastStateSent = now
		Ctx.fire("FireState", want)
	end
	if not want then
		return
	end
	local tier = Ctx.gunTier()
	local gun = Ctx.gun(tier)
	if not gun then
		return
	end
	local rate = math.max(0.2, tonumber(gun.rate) or 2)
	local interval = 1 / rate
	if nextShot < now - interval then
		nextShot = now
	end
	if now >= nextShot then
		nextShot += interval
		fireOnce(tier, gun)
	end
end

-- crosshair colour: red over the boss, gold over a weak spot; visible while you can fight
local function stepCrosshair()
	local f = cross
	if not f then
		return
	end
	local show = Ctx.playing() and not Ctx.inCorner() and not Ctx.kod() and not Ctx.bagged()
	f.Visible = show
	if not show then
		return
	end
	local cam = workspace.CurrentCamera
	local hf = BossView.hitFolder()
	if not (cam and hf) then
		return
	end
	local col = Shooter.Crosshair
	if os.clock() < hitFlashUntil then
		col = Shooter.CrosshairHit
	else
		local vp = cam.ViewportSize
		local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
		local res = workspace:Raycast(ray.Origin, ray.Direction * 300, params())
		if res and res.Instance:IsDescendantOf(hf) then
			col = if WEAK[res.Instance.Name] then C.ChampGold else C.FightRed
		end
	end
	setCrossColor(col)
end

-- other players' cosmetic tracers (their `Firing` attribute; the server sends no per-shot data)
local others: { [Player]: number } = {}
local function stepOthers()
	local boss = Ctx.boss
	if not (boss and boss.boxes and #boss.boxes > 0) or not Ctx.playing() then
		return
	end
	local now = os.clock()
	local cam = workspace.CurrentCamera
	for _, p in Players:GetPlayers() do
		if p ~= Ctx.player and p:GetAttribute("Firing") == true then
			local ch = p.Character
			local tool = ch and ch:FindFirstChildOfClass("Tool")
			local m = tool and tool:FindFirstChild("Muzzle", true)
			local from: Vector3? = nil
			if m and m:IsA("Attachment") then
				from = m.WorldPosition
			elseif m and m:IsA("BasePart") then
				from = m.Position
			elseif ch then
				local h = ch:FindFirstChild("Head")
				from = if h and h:IsA("BasePart") then h.Position else nil
			end
			local tier = math.clamp(tonumber(p:GetAttribute("GunTier")) or 1, 1, #Theme.Guns)
			local g = Ctx.gun(tier)
			local interval = math.max(0.12, 1 / math.max(0.2, tonumber(g and g.rate) or 2))
			if from and (others[p] or 0) <= now and (not cam or (from - cam.CFrame.Position).Magnitude < 260) then
				others[p] = now + interval
				local b = boss.boxes[rng:NextInteger(1, #boss.boxes)]
				local h = b.size / 2
				local to = b.cf:PointToWorldSpace(Vector3.new(rng:NextNumber(-h.X, h.X), rng:NextNumber(-h.Y, h.Y), rng:NextNumber(-h.Z, h.Z)) * 0.6)
				tracer(from, to, tier, 0.35)
			end
		end
	end
	for p in others do
		if p.Parent == nil then
			others[p] = nil
		end
	end
end

function Gun.Start()
	local f = Instance.new("Folder")
	f.Name = "KOVShots"
	f.Parent = workspace
	fxFolder = f
	buildCrosshair()
	task.spawn(Ctx.remote, "Shot")
	task.spawn(Ctx.remote, "FireState")

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Gun.setHeld("mouse", true)
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			Gun.setHeld("pad", true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Gun.setHeld("mouse", false)
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			Gun.setHeld("pad", false)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(heldBy)
	end)

	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(stepFire)
		if not ok then
			Ctx.warnOnce("Gun.fire", err)
		end
		local ok2, err2 = pcall(stepOthers)
		if not ok2 then
			Ctx.warnOnce("Gun.others", err2)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(stepCrosshair)
		if not ok then
			Ctx.warnOnce("Gun.crosshair", err)
		end
	end)
end

return Gun
