--!strict
--[[
	TurretHud: the turret player's overlay (style.md "UI look", GDD §6). Centre overlays, not HUD slots.
	- Crosshair at the screen centre (the camera aims) with a LaserRed cooldown ring of 24 pips that fills over the
	  reload (TurretReadyAt / TurretCooldown); READY flash + click when it fills; "LOADING..." outside the Crossing.
	- Hit markers on `pop` (white) / `poof` (gold), with a rising pitch for poofs within 4 s.
	- BARRAGE! label while StormUntil > now.
	- Window splat (TurretSplatUntil > now): 3-5 SplatWhite blobs + "MY EYES!" for the splat time, then they slide off.
	TurretHud.Start()
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local TurretHud = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local X = UI.Crosshair
local C = Theme.Colors

local PIPS = 24
local RING = 34 -- px radius

function TurretHud.Start()
	local screen = Style.screen("DSPTurret", 4, true)
	local root = Instance.new("Frame")
	root.Name = "Crosshair"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(RING * 2 + 20, RING * 2 + 20)
	root.Visible = false
	root.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- the cross: 4 ticks + a centre dot
	local ticks: { Frame } = {}
	for i = 0, 3 do
		local a = i * math.pi / 2
		local t = Instance.new("Frame")
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.new(0.5, math.cos(a) * X.Size * 0.5, 0.5, math.sin(a) * X.Size * 0.5)
		t.Size = if i % 2 == 0 then UDim2.fromOffset(X.Size * 0.42, 4) else UDim2.fromOffset(4, X.Size * 0.42)
		t.BackgroundColor3 = X.Color
		t.BorderSizePixel = 0
		Style.stroke(t, X.Stroke, 1.5)
		t.Parent = root
		table.insert(ticks, t)
	end
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BackgroundColor3 = X.CooldownRing
	dot.BorderSizePixel = 0
	Style.round(dot)
	Style.stroke(dot, X.Stroke, 1.5)
	dot.Parent = root

	-- cooldown ring
	local pips: { Frame } = {}
	for i = 1, PIPS do
		local a = -math.pi / 2 + (i - 1) / PIPS * math.pi * 2
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.new(0.5, math.cos(a) * RING, 0.5, math.sin(a) * RING)
		p.Size = UDim2.fromOffset(7, 7)
		p.BorderSizePixel = 0
		p.BackgroundColor3 = X.CooldownRing
		Style.round(p)
		p.Parent = root
		table.insert(pips, p)
	end

	local status = Style.text(root, "", {
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 4),
		Size = UDim2.fromOffset(220, 26),
		TextColor3 = X.CooldownRing,
	}, UI.Font, 24)
	local storm = Style.text(root, Content.Pops.Storm, {
		Name = "Storm",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -6),
		Size = UDim2.fromOffset(260, 40),
		TextColor3 = X.CooldownRing,
		TextStrokeColor3 = C.White,
		Visible = false,
	}, UI.FontCallout, 40)

	-- hit marker
	local marker = Instance.new("Frame")
	marker.Name = "HitMarker"
	marker.BackgroundTransparency = 1
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(44, 44)
	marker.Rotation = 45
	marker.Visible = false
	marker.Parent = screen
	local markBars: { Frame } = {}
	for i = 0, 3 do
		local a = i * math.pi / 2
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(0.5, math.cos(a) * 15, 0.5, math.sin(a) * 15)
		b.Size = if i % 2 == 0 then UDim2.fromOffset(14, 4) else UDim2.fromOffset(4, 14)
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Theme.Fx.HitMarker
		Style.stroke(b, C.Ink, 1)
		b.Parent = marker
		table.insert(markBars, b)
	end
	local markToken = 0
	local lastPoofAt = 0
	local poofChain = 0
	local function hit(poof: boolean)
		if not Ctx.isTurret() then
			return
		end
		markToken += 1
		local tok = markToken
		local color = if poof then Theme.Fx.HitMarkerPoof else Theme.Fx.HitMarker
		for _, b in markBars do
			b.BackgroundColor3 = color
		end
		marker.Visible = true
		marker.Size = UDim2.fromOffset(60, 60)
		Style.tween(marker, 0.15, { Size = UDim2.fromOffset(44, 44) })
		if poof then
			local t = os.clock()
			poofChain = if t - lastPoofAt < 4 then poofChain + 1 else 0
			lastPoofAt = t
			Ctx.sound("HitPoof", { volume = 0.8, pitch = 1 + math.min(poofChain, 6) * 0.08 })
		else
			Ctx.sound("HitPop", { volume = 0.6 })
		end
		task.delay(0.35, function()
			if tok == markToken then
				marker.Visible = false
			end
		end)
	end
	Ctx.on("GE:poof", function(d: Map)
		if d.cause ~= "sweep" and d.cause ~= "reset" then
			hit(true)
		end
	end)
	Ctx.on("GE:pop", function()
		hit(false)
	end)

	-- window splat
	local splat = Instance.new("Frame")
	splat.Name = "Splat"
	splat.BackgroundTransparency = 1
	splat.Size = UDim2.fromScale(1, 1)
	splat.Visible = false
	splat.Parent = screen
	local splatUntilShown = 0
	local function showSplat(untilAt: number)
		if untilAt <= splatUntilShown + 0.05 then
			return
		end
		splatUntilShown = untilAt
		for _, ch in splat:GetChildren() do
			ch:Destroy()
		end
		local W = Theme.Fx.WindowSplat
		local n = math.max(3, W.Blobs + math.random(-1, 1))
		for _ = 1, n do
			local b = Instance.new("Frame")
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Position = UDim2.fromScale(0.2 + math.random() * 0.6, 0.2 + math.random() * 0.6)
			local s = 0.22 + math.random() * 0.2
			b.Size = UDim2.fromScale(s * 1.3, s)
			b.Rotation = math.random(-30, 30)
			b.BackgroundColor3 = W.Color
			b.BackgroundTransparency = 0.05
			b.BorderSizePixel = 0
			Style.round(b)
			b.Parent = splat
			-- drips
			for k = 1, 2 do
				local d = Instance.new("Frame")
				d.AnchorPoint = Vector2.new(0.5, 0)
				d.Position = UDim2.fromScale(0.3 + k * 0.2, 0.8)
				d.Size = UDim2.fromScale(0.12, 0.5)
				d.BackgroundColor3 = W.Color
				d.BorderSizePixel = 0
				Style.round(d)
				d.Parent = b
			end
			local sc = Instance.new("UIScale")
			sc.Scale = 0.3
			sc.Parent = b
			Style.tween(sc, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		local txt = Style.stamp(splat, Content.Pops.Blinded, Theme.Fx.Stamps.Splat.Color, Theme.Fx.Stamps.Splat.Stroke)
		txt.ZIndex = 5
		splat.Visible = true
		Ctx.sound("Splat", { volume = 0.8 })
		local fx = Ctx.kit.fx
		if fx then
			pcall(fx.shake, 0.6, 0.3)
		end
		Ctx.emit("Hint", "TurretSplat")
	end

	local wasReady = false
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local turret = Ctx.isTurret() and Ctx.inMatch()
			root.Visible = turret
			local now = Ctx.now()
			-- splat
			local su = tonumber(Ctx.wattr("TurretSplatUntil")) or 0
			if turret and su > now then
				showSplat(su)
			end
			if splat.Visible and (su <= now or not turret) then
				splat.Visible = false
				splatUntilShown = 0
			end
			if not turret then
				wasReady = false
				return
			end
			local crossing = Ctx.phase() == "Crossing"
			local readyAt = tonumber(Ctx.wattr("TurretReadyAt")) or 0
			local cd = tonumber(Ctx.wattr("TurretCooldown")) or Ctx.cfg("Turret.Cooldown", 2)
			local frac = if crossing then HudMath.cooldownFrac(readyAt, cd, now) else 0
			local lit = math.floor(frac * PIPS + 0.0001)
			local ready = crossing and frac >= 1
			for i, p in pips do
				local on = i <= lit
				p.BackgroundColor3 = if on then X.CooldownRing else C.Ink
				p.BackgroundTransparency = if on then 0 else 0.55
			end
			dot.BackgroundColor3 = if ready then X.CooldownRing else X.Color
			local stormOn = (tonumber(Ctx.wattr("StormUntil")) or 0) > now
			storm.Visible = stormOn
			if not crossing then
				status.Text = Content.Pops.Loading
				status.TextColor3 = UI.TextDim
			elseif stormOn then
				status.Text = ""
			elseif ready then
				status.Text = Content.Hud.Ready
				status.TextColor3 = X.CooldownRing
			else
				status.Text = Content.Pops.Reloading
				status.TextColor3 = UI.TextDim
			end
			if ready and not wasReady then
				scale.Scale = 1.25
				Style.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
				Ctx.sound("Ready", { volume = 0.35 })
			end
			wasReady = ready
		end)
		if not ok then
			Ctx.warnOnce("TurretHud.step", err)
		end
	end)
end

return TurretHud
