--!strict
--[[
	View/TelegraphView: how danger reads (style.md "Hawks and the hawk telegraph", "The Snatch"; decisions 13, 17, 18).
	Danger is ALWAYS white with an Ink outline, never red (red = letters, gold = money).

	Hawk dive (GameEvent dive { key, target, impactAt }, to all; diveEnd { key, result }):
	  every client flies the hawk on a curve that ends at the target's LIVE rendered position at impactAt
	  (ActorView.setPath), then a short swoop away before the stream takes it back.
	  When YOU are the target (1.5 s): "HAWK!", the white "!" edge arrow while the hawk is off screen, the Ink shadow
	  sliding onto your bird, the white ring with an Ink outline shrinking Ø14 -> Ø5 round your bird and blinking
	  faster, and in the last 0.6 s the DASH cue: "DASH!" over your bird and a pulsing white ring round the DASH button.
	  Result: DODGE! (DashCyan stamp, +coins toast, feather puff from the hawk) or BONKED! (white flash, camera shake,
	  feather poof, "Lost 3 Fish" from LooseView). A Postbird that is hit squawks a line (decision 8: the first-minute
	  dive reads without text through the poof and the crates flying).
	Snatch (glint { from, t0 } to the target; snatchEnd { a, b, result }; attr LungeAt):
	  the target sees a white 4-point glint on the snatcher, the edge arrow at it and the DASH cue for the counter
	  window; others see the snatcher's cyan dash streak. Results: SNATCH! / Missed / DIZZY for the snatcher,
	  "X snatched your crate!" / DODGED! for the target.
	TelegraphView.Start()
	TelegraphView.diving(): boolean       a dive on you is in the air (tests / the HUD)
	TelegraphView.threat(): boolean       a dive or a snatch glint on you right now (SnatchView keeps DASH)
	TelegraphView.result(r): string       "hit" | "dodge" | "miss" | "counter" | "refused" | "" (server wording)
]]
local GuiService = game:GetService("GuiService")
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local DangerMath = require(script.Parent.DangerMath)
local ActorView = require(script.Parent.ActorView)
local Who = require(script.Parent.Who)
local Fx = require(script.Parent.Fx)
local LooseView = require(script.Parent.LooseView)
local AudioView = require(script.Parent.AudioView)

local TelegraphView = {}

type Dive = { key: string, target: string, impactAt: number, t0: number, p0: Vector3, mine: boolean, hitPos: Vector3?, result: string? }
type Arrow = { holder: Frame, tip: Frame, untilAt: number, src: () -> Vector3? }

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local C = Theme.Colors
local TG = Theme.Hawk.Telegraph
local HK = Config.Hawks or {}
local SN = Config.Snatch or {}
local TELE = HK.Telegraph or 1.5
local SWOOP = 0.8

local dives: { [string]: Dive } = {}
local glint: { from: string, untilAt: number, gui: BillboardGui? }? = nil
local gui: ScreenGui? = nil
local arrows: { [string]: Arrow } = {}
local cueRing: Frame? = nil
local cueText: TextLabel? = nil
local ring: BillboardGui? = nil
local ringOuter: UIStroke? = nil
local ringInner: UIStroke? = nil
local shadow: Part? = nil

local FeedbackMod: any = false
local function fb(): any
	if FeedbackMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		FeedbackMod = if ok then m else nil
	end
	return FeedbackMod
end
local function toast(text: string, kind: string?)
	local f = fb()
	if f and f.screen then
		pcall(f.toast, text, kind or "info")
	end
end
local function shake(a: number, s: number)
	local f = fb()
	if f then
		pcall(f.shake, a, s)
	end
end
local function flash(color: Color3, s: number)
	local f = fb()
	if f then
		pcall(f.flash, color, s)
	end
end

local function sfx(name: string, at: Vector3?, rollMax: number?)
	AudioView.play(name, { at = at, rollMax = rollMax })
end

function TelegraphView.result(r: any): string
	local s = string.lower(tostring(r or ""))
	if s == "hit" or s == "snatched" or s == "bonk" or s == "bonked" then
		return "hit"
	elseif s == "dodge" or s == "dodged" then
		return "dodge"
	elseif s == "miss" or s == "missed" then
		return "miss"
	elseif s == "counter" or s == "countered" then
		return "counter"
	elseif s == "refused" then
		return "refused"
	end
	return ""
end

function TelegraphView.threat(): boolean
	local g = glint
	return TelegraphView.diving() or (g ~= nil and os.clock() < g.untilAt)
end

function TelegraphView.diving(): boolean
	for _, d in dives do
		if d.mine and Ctx.now() < d.impactAt + 0.2 then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- the screen layer (arrows, the DASH cue)
local function screen(): ScreenGui?
	local g = gui
	if g and g.Parent then
		return g
	end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local n = Instance.new("ScreenGui")
	n.Name = "CooDanger"
	n.IgnoreGuiInset = true
	n.ResetOnSpawn = false
	n.DisplayOrder = 7
	n.Parent = pg
	gui = n
	-- the DASH cue: "DASH!" over your bird and a pulsing ring round the DASH button (touch)
	local t = Instance.new("TextLabel")
	t.Name = "DashCue"
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.4)
	t.Size = UDim2.fromScale(0.34, 0.11)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.TextColor3 = TG.Ring
	t.Text = Content.Snatch.Glint
	t.Visible = false
	local ts = Instance.new("UIStroke")
	ts.Color = TG.RingStroke
	ts.Thickness = 4
	ts.Parent = t
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 72
	cap.MinTextSize = 30
	cap.Parent = t
	t.Parent = n
	cueText = t
	local r = Instance.new("Frame")
	r.Name = "DashRing"
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Visible = false
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = r
	local rs1 = Instance.new("UIStroke")
	rs1.Color = TG.RingStroke
	rs1.Thickness = 9
	rs1.Parent = r
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.fromScale(1, 1)
	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(0.5, 0)
	ic.Parent = inner
	local rs2 = Instance.new("UIStroke")
	rs2.Color = TG.Ring
	rs2.Thickness = 5
	rs2.Parent = inner
	inner.Parent = r
	r.Parent = n
	cueRing = r
	return n
end

local ARROW = (Theme.Snatch.EdgeArrow and Theme.Snatch.EdgeArrow.Size) or 56
local function newArrow(parent: ScreenGui): (Frame, Frame)
	-- the tip (a white diamond with an Ink edge) sits behind a white "!" disc, so half of it pokes out as a pointer
	local tip = Instance.new("Frame")
	tip.Name = "ArrowTip"
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Size = UDim2.fromOffset(ARROW * 0.62, ARROW * 0.62)
	tip.BackgroundColor3 = TG.EdgeArrow
	tip.Rotation = 45
	tip.ZIndex = 1
	local ts = Instance.new("UIStroke")
	ts.Color = TG.RingStroke
	ts.Thickness = 3
	ts.Parent = tip
	tip.Parent = parent
	local h = Instance.new("Frame")
	h.Name = "Arrow"
	h.AnchorPoint = Vector2.new(0.5, 0.5)
	h.Size = UDim2.fromOffset(ARROW, ARROW)
	h.BackgroundColor3 = TG.EdgeArrow
	h.ZIndex = 2
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.5, 0)
	hc.Parent = h
	local hs = Instance.new("UIStroke")
	hs.Color = TG.RingStroke
	hs.Thickness = 3
	hs.Parent = h
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Theme.UI.Font
	l.Text = "!"
	l.TextScaled = true
	l.TextColor3 = TG.RingStroke
	l.ZIndex = 3
	l.Parent = h
	h.Parent = parent
	return h, tip
end

local function arrowFor(id: string, seconds: number, src: () -> Vector3?)
	local g = screen()
	if not g then
		return
	end
	local a = arrows[id]
	if not a then
		local h, tip = newArrow(g)
		a = { holder = h, tip = tip, untilAt = 0, src = src }
		arrows[id] = a
		Ctx.emit("dangerArrow", { id = id, on = true })
	end
	local ar = a :: Arrow
	ar.untilAt = os.clock() + seconds
	ar.src = src
end

local function dropArrow(id: string)
	local a = arrows[id]
	if a then
		a.holder:Destroy()
		a.tip:Destroy()
		arrows[id] = nil
	end
end

local function stepArrows()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local inset = ARROW * 0.5 + 18
	local t = os.clock()
	for id, a in arrows do
		local ok, p = pcall(a.src)
		if t > a.untilAt or not ok or typeof(p) ~= "Vector3" then
			dropArrow(id)
			continue
		end
		local sp, front = cam:WorldToViewportPoint(p :: Vector3)
		local on, ex, ey, ang = DangerMath.edge(sp.X, sp.Y, front and sp.Z > 0, vp.X, vp.Y, inset)
		a.holder.Visible = not on
		a.tip.Visible = not on
		if not on then
			local pulse = 1 + 0.12 * math.sin(t * 18)
			a.holder.Position = UDim2.fromOffset(ex, ey)
			a.holder.Size = UDim2.fromOffset(ARROW * pulse, ARROW * pulse)
			local r = math.rad(ang)
			a.tip.Position = UDim2.fromOffset(ex + math.cos(r) * ARROW * 0.42, ey + math.sin(r) * ARROW * 0.42)
			a.tip.Rotation = ang + 45
		end
	end
end

local function dashButton(): GuiObject?
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local cb = pg and pg:FindFirstChild("ControlButtons")
	if not (cb and cb:IsA("ScreenGui") and cb.Enabled) then
		return nil
	end
	for _, n in { "SnatchBtn", "DashBtn" } do
		local b = cb:FindFirstChild(n)
		if b and b:IsA("GuiObject") and b.Visible then
			return b
		end
	end
	return nil
end

-- the DASH cue names the real control: SHIFT! on a keyboard, X! on a gamepad, DASH! (the button) on touch
local function dashWord(): string
	local dev = Ctx.ctl("Input", "lastDevice")
	if dev == "Keyboard" then
		return Content.Snatch.GlintKeyboard or Content.Snatch.Glint
	elseif dev == "Gamepad" then
		return Content.Snatch.GlintPad or Content.Snatch.Glint
	end
	return Content.Snatch.Glint
end

local function stepCue(on: boolean, text: string, ringOn: boolean)
	local t = cueText
	local r = cueRing
	if not (t and r) then
		return
	end
	t.Visible = on
	if on then
		t.Text = text
		local s = 1 + 0.1 * math.sin(os.clock() * 22)
		t.Size = UDim2.fromScale(0.34 * s, 0.11 * s)
	end
	local b = if on and ringOn then dashButton() else nil
	r.Visible = b ~= nil
	if b then
		-- the buttons' ScreenGui sits under the top bar; this one ignores the inset
		local ins = GuiService:GetGuiInset()
		local bp = b.AbsolutePosition + b.AbsoluteSize / 2 + ins
		local k = (os.clock() * 3) % 1
		local sz = b.AbsoluteSize.X * (1.15 + 0.35 * k)
		r.Position = UDim2.fromOffset(bp.X, bp.Y)
		r.Size = UDim2.fromOffset(sz, sz)
		for _, d in r:GetDescendants() do
			if d:IsA("UIStroke") then
				d.Transparency = k * 0.7
			end
		end
	end
end

---------------------------------------------------------------- the ring and shadow round your bird
local function ensureRing(root: BasePart)
	local r = ring
	if r and r.Parent and r.Adornee == root then
		return
	end
	if r then
		r:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooHawkRing"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(TG.RingFrom, TG.RingFrom)
	bb.Adornee = root
	bb.Enabled = false
	local outer = Instance.new("Frame")
	outer.BackgroundTransparency = 1
	outer.Size = UDim2.fromScale(1, 1)
	local oc = Instance.new("UICorner")
	oc.CornerRadius = UDim.new(0.5, 0)
	oc.Parent = outer
	local os1 = Instance.new("UIStroke")
	os1.Color = TG.RingStroke
	os1.Thickness = 10
	os1.Parent = outer
	outer.Parent = bb
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.fromScale(1, 1)
	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(0.5, 0)
	ic.Parent = inner
	local is = Instance.new("UIStroke")
	is.Color = TG.Ring
	is.Thickness = 6
	is.Parent = inner
	inner.Parent = bb
	bb.Parent = Fx.folder()
	ring = bb
	ringOuter = os1
	ringInner = is
end

local function ensureShadow(): Part
	local s = shadow
	if s and s.Parent then
		return s
	end
	local p = Instance.new("Part")
	p.Name = "CooHawkShadow"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.2, 9, 9)
	p.Color = TG.Shadow
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = Fx.folder()
	shadow = p
	return p
end

---------------------------------------------------------------- dives
local function behindAbove(target: string): Vector3?
	local tp = Who.pos(target)
	if not tp then
		return nil
	end
	local back = (HK.ReentryBack :: Vector3?) or Vector3.new(0, 60, 140)
	local look = Who.look(target)
	return tp - look * back.Z + Vector3.new(0, back.Y, 0) + look:Cross(Vector3.yAxis) * back.X
end

local function startDive(d: any)
	local key = if type(d.key) == "string" then d.key elseif type(d.key) == "number" then "h" .. d.key else nil
	local target = d.target
	if type(target) == "number" then
		target = "p" .. tostring(target)
	end
	local impactAt = tonumber(d.impactAt)
	if not (key and type(target) == "string" and impactAt) then
		return
	end
	local now = Ctx.now()
	-- an impossible impact time (bad data, a clock jump) would leave the ring up and SNATCH off forever: clamp it
	if impactAt > now + TELE + 1 or impactAt < now - 1 then
		impactAt = now + TELE
	end
	-- the server's re-entry point (behind and above the target), else the hawk where we draw it, else our own guess
	local start: Vector3? = if typeof(d.from) == "Vector3" then d.from else ActorView.pos(key)
	local tp = Who.pos(target)
	if not start or (tp and (start - tp).Magnitude > 400) then
		start = behindAbove(target)
	end
	if not start then
		return
	end
	local dv: Dive = { key = key, target = target, impactAt = impactAt, t0 = now, p0 = start, mine = Who.isMe(target) }
	dives[key] = dv
	local lastTarget: Vector3 = tp or start
	ActorView.setPath(key, function(t: number): (CFrame?, any)
		local cur = dives[key]
		if cur ~= dv then
			return nil
		end
		local live = Who.pos(target)
		if live then
			lastTarget = live
		end
		if t < impactAt then
			local p, dir = DangerMath.dive(dv.p0, lastTarget, dv.t0, impactAt, t)
			-- the last 0.3 s: wings half open, talons first (Models.Hawk.Poses.Swoop)
			return CFrame.lookAt(p, p + dir), if impactAt - t < 0.3 then "Swoop" else "Dive"
		end
		-- the swoop: on past the strike point and up (a dodge veers wide and slower)
		local hp = dv.hitPos or lastTarget
		dv.hitPos = hp
		local u = t - impactAt
		if u > SWOOP then
			dives[key] = nil
			return nil
		end
		local flat = Vector3.new(hp.X - dv.p0.X, 0, hp.Z - dv.p0.Z)
		local fwd = if flat.Magnitude > 1 then flat.Unit else Vector3.new(0, 0, -1)
		local side = if dv.result == "dodge" then fwd:Cross(Vector3.yAxis) * 10 * u else Vector3.zero
		local p = hp + fwd * 70 * u + Vector3.new(0, 30 * u * u + 6 * u, 0) + side
		return CFrame.lookAt(p, p + fwd + Vector3.new(0, 0.6, 0)), "Flap"
	end)
	if dv.mine then
		local root = Who.root()
		if root then
			ensureRing(root)
		end
		arrowFor("dive:" .. key, math.max(0.2, impactAt - now + 0.15), function(): Vector3?
			return ActorView.pos(key)
		end)
		sfx("HawkScreech")
	else
		-- someone else's dive: 3D at the hawk, heard from far (rollMax 400)
		sfx("HawkScreech", ActorView.pos(key) or start, 400)
	end
	-- the whistling stoop builds for the last second before the strike
	local mine = dv.mine
	task.delay(math.max(0, impactAt - 1 - now), function()
		if dives[key] == dv and not dv.result then
			sfx("HawkDive", if mine then nil else ActorView.pos(key), 250)
		end
	end)
end

local function hawkPuff(key: string)
	local p = ActorView.pos(key)
	if p then
		Fx.feathers(p, 10, { Theme.Hawk.Back, Theme.Hawk.Chest }, 10)
	end
end

local function endDive(d: any)
	local key = if type(d.key) == "string" then d.key elseif type(d.key) == "number" then "h" .. d.key else nil
	local dv = key and dives[key]
	if not (key and dv) then
		return
	end
	local res = TelegraphView.result(d.result)
	dv.result = res
	local tp = Who.pos(dv.target)
	if dv.mine then
		if res == "dodge" then
			local S = Theme.Fx.Stamps.Dodge
			Fx.screenStamp(S.Text, S.Color, S.Stroke)
			toast(Ctx.fmt(Content.Toasts.Dodge, { coins = HK.DodgeCoins or 5 }), "good")
			hawkPuff(key)
			shake(0.15, 0.15)
			sfx("Dodge")
		elseif res == "hit" then
			flash(C.White, 0.25)
			shake(0.6, 0.35)
			if tp then
				Fx.feathers(tp, 18, nil, 14)
			end
			sfx("Bonk")
			task.delay(0.35, function()
				local lost = LooseView.recentLost(1.2)
				if lost then
					toast(Ctx.fmt(Content.Toasts.HawkHit, { qty = lost.n, good = lost.name }), "info")
				else
					toast(string.match(Content.Toasts.HawkHit, "^(%S+)") or Content.Hawk.Warn, "info")
				end
			end)
		end
	else
		-- someone else's dive: the poof and (for a Postbird) a squawk
		if res == "hit" and tp then
			Fx.feathers(tp, 14, nil, 12)
			local cam = workspace.CurrentCamera
			if string.sub(dv.target, 1, 1) == "n" and cam and (cam.CFrame.Position - tp).Magnitude < 400 then
				local lines = Content.Npc.Hit
				Fx.stamp(tp + Vector3.new(0, 3, 0), lines[math.random(1, #lines)], C.White, C.Ink)
			end
		elseif res == "dodge" then
			hawkPuff(key)
		end
	end
	if res == "hit" and tp then
		dv.hitPos = tp
	end
end

local function stepMine(now: number)
	local mine: Dive? = nil
	for _, d in dives do
		if d.mine and now < d.impactAt + 0.15 and not d.result then
			if not mine or d.impactAt < mine.impactAt then
				mine = d
			end
		end
	end
	local root = Who.root()
	local r = ring
	local sh = shadow
	if mine and root then
		ensureRing(root)
		r = ring
		local diam, on, k = DangerMath.ring(now, mine.impactAt, TELE, TG)
		if r then
			r.Enabled = true
			r.Size = UDim2.fromScale(diam, diam)
			if ringOuter and ringInner then
				ringOuter.Transparency = if on then 0 else 0.55
				ringInner.Transparency = if on then 0 else 0.55
			end
		end
		local s = ensureShadow()
		local hp = ActorView.pos(mine.key) or root.Position
		local my = root.Position
		local flat = Vector3.new(hp.X, my.Y, hp.Z):Lerp(my, math.clamp(0.25 + k * 0.75, 0, 1))
		s.CFrame = CFrame.new(flat - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		s.Size = Vector3.new(0.2, 6 + k * 5, 6 + k * 5)
		s.Transparency = 1 - (1 - (TG.ShadowTransparency or 0.5)) * math.clamp(k * 2, 0, 1)
		local cueOn = DangerMath.cue(now, mine.impactAt)
		screen()
		stepCue(cueOn or now < mine.t0 + 0.6, if cueOn then dashWord() else Content.Hawk.Warn, cueOn)
		return
	end
	if r then
		r.Enabled = false
	end
	if sh then
		sh.Transparency = 1
	end
	local g = glint
	if g and os.clock() < g.untilAt then
		stepCue(true, dashWord(), true)
	else
		stepCue(false, "", false)
	end
end

---------------------------------------------------------------- the Snatch glint (you are the target)
local function star(part: BasePart): BillboardGui
	local S = Theme.Snatch.Glint
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooGlint"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(S.Size, S.Size)
	bb.StudsOffset = Vector3.new(0, 0.4, -0.8)
	bb.Adornee = part
	local function bar(rot: number, len: number, thick: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(thick, len)
		f.Rotation = rot
		f.BackgroundColor3 = S.Color
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local s = Instance.new("UIStroke")
		s.Color = S.Stroke
		s.Thickness = 2
		s.Parent = f
		f.Parent = bb
	end
	bar(0, 1, 0.16)
	bar(90, 1, 0.16)
	bar(45, 0.55, 0.1)
	bar(-45, 0.55, 0.1)
	bb.Parent = Fx.folder()
	-- scale-pop the whole star by growing the billboard
	bb.Size = UDim2.fromScale(S.Size * 0.3, S.Size * 0.3)
	TweenService:Create(bb, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(S.Size, S.Size) }):Play()
	return bb
end

local function onGlint(d: any)
	local from = d.from
	if type(from) == "number" then
		from = "p" .. tostring(from)
	end
	if type(from) ~= "string" then
		return
	end
	local win = (SN.CounterWindow or 0.5) + 0.1
	local old = glint
	if old and old.gui then
		old.gui:Destroy()
	end
	local part = Who.part(from)
	glint = { from = from, untilAt = os.clock() + win, gui = if part then star(part) else nil }
	local g = glint
	task.delay(win, function()
		if glint == g and g and g.gui then
			g.gui:Destroy()
			g.gui = nil
		end
	end)
	arrowFor("glint", win, function(): Vector3?
		return Who.pos(from)
	end)
	sfx("Ting")
end

local function onSnatchEnd(d: any)
	local res = TelegraphView.result(d.result)
	local a, b = d.a, d.b
	if Who.isMe(a) then
		if res == "hit" then
			local S = Theme.Fx.Stamps.Snatch
			Fx.screenStamp(S.Text, S.Color, S.Stroke)
			toast(Content.Toasts.Snatch, "gold")
			sfx("Snatch")
		elseif res == "miss" then
			toast(Content.Toasts.SnatchMissed, "info")
		elseif res == "counter" or res == "dodge" then
			toast(Content.Toasts.YouDizzy, "info")
			sfx("Dizzy")
			shake(0.35, 0.3)
		end
	elseif Who.isMe(b) then
		local g = glint
		if g and g.gui then
			g.gui:Destroy()
		end
		glint = nil
		dropArrow("glint")
		if res == "hit" then
			flash(C.White, 0.2)
			shake(0.45, 0.3)
			sfx("Bonk")
			toast(Ctx.fmt(Content.Toasts.Snatched, { name = Who.name(a) }), "info")
		elseif res == "counter" or res == "dodge" then
			local S = Theme.Fx.Stamps.Dodge
			Fx.screenStamp(Content.Toasts.Dodged:match("^(%S+)") or S.Text, S.Color, S.Stroke)
			toast(Ctx.fmt(Content.Toasts.Dodged, { name = Who.name(a) }), "good")
			sfx("Dodge")
			sfx("Dizzy", Who.pos(a), 150)
		end
	elseif res == "hit" and type(b) == "string" and string.sub(b, 1, 1) == "n" then
		local p = Who.pos(b)
		local cam = workspace.CurrentCamera
		if p and cam and (cam.CFrame.Position - p).Magnitude < 300 then
			local lines = Content.Npc.Snatched
			Fx.stamp(p + Vector3.new(0, 3, 0), lines[math.random(1, #lines)], C.White, C.Ink)
		end
	end
end

-- everyone else sees the snatcher's cyan dash streak (attr LungeAt)
local function watchLunge(p: Player)
	if p == Players.LocalPlayer then
		return
	end
	p:GetAttributeChangedSignal("LungeAt"):Connect(function()
		local v = p:GetAttribute("LungeAt")
		if type(v) == "number" and math.abs(Ctx.now() - v) < 1 then
			pcall(Fx.dash, p.Character, false)
		end
	end)
end

local started = false
function TelegraphView.Start()
	if started then
		return
	end
	started = true
	Ctx.on("dive", startDive)
	Ctx.on("diveEnd", endDive)
	Ctx.on("glint", onGlint)
	Ctx.on("snatchEnd", onSnatchEnd)
	Players.PlayerAdded:Connect(watchLunge)
	for _, p in Players:GetPlayers() do
		watchLunge(p)
	end
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local now = Ctx.now()
			stepMine(now)
			stepArrows()
			-- forget dives the server never closed
			for k, d in dives do
				if now > d.impactAt + 3 then
					dives[k] = nil
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("TelegraphView", err)
		end
	end)
end

return TelegraphView
