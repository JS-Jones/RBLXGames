--!strict
--[[
	Fall/Fx (Rock Tycoon, forked from 002): the screen and world effects of YOUR fall (style.md "Fall visual effects", Theme.Fall).

	Fx.Start()
	Fx.setBloomBase(v)           the resting bloom intensity (Zones: area light and event grades)
	Fx.setStage(name)            "Off" | "Pour" | "Fall" | "Hot" | "Blazing" (vignette colour, bloom, saturation)
	Fx.plunge(on)                the Plunge stage (a long free fall): speed streaks stream from the screen edges, a cool
	                             vignette and a little bloom, until off
	Fx.lastRows(on)              vignette tightens, contrast up
	Fx.pulse()                   vignette pulse (a combo rung)
	Fx.edgeFlash(color, t?, seconds?)   a quick coloured flash on the screen edges (bin reveal)
	Fx.flash(color, t, seconds, to?)    full-screen flash (slam: white -> gold; jackpot: white)
	Fx.sparks(pos, n, color?)    pooled spark burst (one emitter, moved then :Emit)
	Fx.shake(amp, seconds?)      camera shake (off with Reduced Motion)
	Fx.jackpotFreeze(part?)      grey world + gold highlight for Theme.Fall.Jackpot.Freeze s, then a white flash
	Fx.speedLines(n?)            a speed-lines puff from the screen edges
	Fx.screen: ScreenGui
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local F = Theme.Fall

local Fx = {}
Fx.screen = nil :: ScreenGui?

type Edges = { frames: { Frame }, grads: { UIGradient }, set: (Color3, number) -> () }

local vignette: Edges? = nil
local edgeFlashE: Edges? = nil
local flashFrame: Frame? = nil
local cc: ColorCorrectionEffect? = nil
local bloom: BloomEffect? = nil
local bloomBase = 0.5
local sparkPart: Part? = nil
local emitter: ParticleEmitter? = nil
local sparkBudget = 0

local stage = "Off"
local lastRowsOn = false
local vigColor = Theme.Colors.Gold
local vigT = 1
local vigTargetColor = Theme.Colors.Gold
local vigTargetT = 1
local pulseAmt = 0
local satTarget = 0
local contrastTarget = 0
local bloomTarget = 0.5
local freezeSat: number? = nil

local function makeEdges(gui: ScreenGui, name: string, depth: number, z: number): Edges
	local frames: { Frame } = {}
	local grads: { UIGradient } = {}
	-- top, bottom, left, right: the gradient runs from the screen edge (opaque) inward (clear)
	local specs = {
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, depth), rot = 90 },
		{ pos = UDim2.fromScale(0, 1 - depth), size = UDim2.fromScale(1, depth), rot = -90 },
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(depth * 0.7, 1), rot = 0 },
		{ pos = UDim2.fromScale(1 - depth * 0.7, 0), size = UDim2.fromScale(depth * 0.7, 1), rot = 180 },
	}
	for i, s in specs do
		local f = Instance.new("Frame")
		f.Name = name .. i
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 0
		f.Position = s.pos
		f.Size = s.size
		f.ZIndex = z
		f.Visible = false
		local g = Instance.new("UIGradient")
		g.Rotation = s.rot
		g.Transparency = NumberSequence.new(1)
		g.Parent = f
		f.Parent = gui
		frames[i] = f
		grads[i] = g
	end
	local function set(color: Color3, t: number)
		local visible = t < 0.995
		local seq = NumberSequence.new({
			NumberSequenceKeypoint.new(0, math.clamp(t, 0, 1)),
			NumberSequenceKeypoint.new(1, 1),
		})
		for i, f in frames do
			f.Visible = visible
			f.BackgroundColor3 = color
			grads[i].Transparency = seq
		end
	end
	return { frames = frames, grads = grads, set = set }
end

local function stageSpec(name: string): any
	return (F :: any)[name]
end

function Fx.setStage(name: string)
	stage = name
	local s = stageSpec(name)
	if name == "Off" or not s then
		vigTargetT = 1
		satTarget = 0
		bloomTarget = bloomBase
		return
	end
	vigTargetColor = s.Vignette or vigTargetColor
	vigTargetT = s.VignetteT or 0.85
	satTarget = s.Saturation or 0
	bloomTarget = s.Bloom or bloomBase
end

-- Zones / events set the resting bloom (area light, Gold Hour, FEVER); Fx eases to it between falls.
function Fx.setBloomBase(v: number)
	local wasBase = bloomTarget == bloomBase
	bloomBase = v
	if stage == "Off" or wasBase then
		bloomTarget = v
	end
end

function Fx.lastRows(on: boolean)
	lastRowsOn = on
	contrastTarget = if on then F.LastRows.Contrast else 0
end

function Fx.pulse()
	pulseAmt = 1
end

function Fx.edgeFlash(color: Color3, t: number?, seconds: number?)
	local e = edgeFlashE
	if not e then
		return
	end
	local startT = t or F.BinReveal.FlashT
	local dur = seconds or F.BinReveal.FlashTime
	e.set(color, startT)
	local t0 = os.clock()
	task.spawn(function()
		while true do
			RunService.RenderStepped:Wait()
			local a = math.clamp((os.clock() - t0) / (dur + 0.15), 0, 1)
			e.set(color, FallMath.lerp(startT, 1, a))
			if a >= 1 then
				break
			end
		end
	end)
end

function Fx.flash(color: Color3, t: number, seconds: number, to: Color3?)
	local f = flashFrame
	if not f then
		return
	end
	f.BackgroundColor3 = color
	f.BackgroundTransparency = t
	f.Visible = true
	local tw = TweenService:Create(f, TweenInfo.new(seconds + 0.25, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 1,
		BackgroundColor3 = to or color,
	})
	tw.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			f.Visible = false
		end
	end)
	tw:Play()
end

function Fx.shake(amp: number, seconds: number?)
	if Ctx.reducedMotion() or amp <= 0 then
		return
	end
	HudKit.shake(amp, seconds or 0.25)
end

function Fx.sparks(pos: Vector3, n: number, color: Color3?)
	local p = sparkPart
	local e = emitter
	if not p or not e then
		return
	end
	if sparkBudget < n then
		return
	end
	sparkBudget -= n
	p.Position = pos
	local c = color or Theme.Colors.Gold
	e.Color = ColorSequence.new(c, Theme.Colors.Flash)
	e:Emit(n)
end

function Fx.jackpotFreeze(part: BasePart?)
	local J = F.Jackpot
	freezeSat = J.Saturation
	local h: Highlight? = nil
	if part then
		local hl = Instance.new("Highlight")
		hl.FillColor = J.Highlight
		hl.FillTransparency = 0.3
		hl.OutlineColor = Theme.Colors.Flash
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Adornee = part
		hl.Parent = part
		h = hl
	end
	vigTargetColor = J.Vignette
	vigTargetT = J.VignetteT
	task.delay(J.Freeze, function()
		freezeSat = nil
		Fx.flash(J.Flash, 0, J.FlashFade)
		if h then
			Debris:AddItem(h, 1.2)
		end
	end)
end

function Fx.speedLines(n: number?)
	local gui = Fx.screen
	if not gui then
		return
	end
	local rng = Random.new()
	for _ = 1, n or 16 do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Theme.Colors.Flash
		f.BackgroundTransparency = 0.2
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local ang = rng:NextNumber(0, math.pi * 2)
		local r0 = 0.32
		f.Position = UDim2.fromScale(0.5 + math.cos(ang) * r0, 0.5 + math.sin(ang) * r0 * 1.4)
		f.Size = UDim2.new(0, rng:NextInteger(60, 140), 0, 4)
		f.Rotation = math.deg(ang)
		f.ZIndex = 3
		f.Parent = gui
		TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Quad), {
			Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.75, 0.5 + math.sin(ang) * 0.75 * 1.4),
			BackgroundTransparency = 1,
		}):Play()
		Debris:AddItem(f, 0.5)
	end
end

-- Plunge streaks: thin white lines that rush UP the sides of the screen (the cliff flying past a falling ball).
function Fx.streaks(n: number)
	local gui = Fx.screen
	if not gui then
		return
	end
	local rng = Random.new()
	for _ = 1, n do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Theme.Colors.Flash
		f.BackgroundTransparency = rng:NextNumber(0.25, 0.55)
		f.AnchorPoint = Vector2.new(0.5, 0)
		local side = rng:NextNumber()
		local x = if side < 0.5 then rng:NextNumber(0.02, 0.26) else rng:NextNumber(0.74, 0.98)
		local len = rng:NextNumber(0.12, 0.3)
		f.Position = UDim2.fromScale(x, 1.05)
		f.Size = UDim2.new(0, rng:NextInteger(2, 4), len, 0)
		f.ZIndex = 3
		f.Parent = gui
		TweenService:Create(f, TweenInfo.new(rng:NextNumber(0.22, 0.34), Enum.EasingStyle.Linear), {
			Position = UDim2.fromScale(x, -len - 0.05),
			BackgroundTransparency = 1,
		}):Play()
		Debris:AddItem(f, 0.4)
	end
end

local plungeOn = false
local plungeAcc = 0
local PLUNGE = (F :: any).Plunge or { Vignette = Theme.Colors.Gate, VignetteT = 0.72, Bloom = 0.5, Streaks = 7, Every = 0.12 }

function Fx.plunge(on: boolean)
	if on == plungeOn then
		return
	end
	plungeOn = on
	if on then
		vigTargetColor = PLUNGE.Vignette or vigTargetColor
		vigTargetT = math.min(vigTargetT, PLUNGE.VignetteT or 0.72)
		bloomTarget = math.max(bloomTarget, PLUNGE.Bloom or bloomBase)
		Fx.speedLines(14)
	else
		Fx.setStage(stage)
	end
end

function Fx.plunging(): boolean
	return plungeOn
end

function Fx.stage(): string
	return stage
end

local function step(dt: number)
	if plungeOn and not Ctx.reducedMotion() then
		plungeAcc += dt
		if plungeAcc >= (PLUNGE.Every or 0.12) then
			plungeAcc = 0
			Fx.streaks(PLUNGE.Streaks or 7)
		end
	end
	sparkBudget = math.min(F.ParticleCap, sparkBudget + dt * F.ParticleCap * 3)
	-- Vignette: ease colour and strength, plus a pulse on combo rungs (Hot/Blazing pulse continuously).
	pulseAmt = math.max(0, pulseAmt - dt * 3)
	local targetT = vigTargetT
	if lastRowsOn and stage ~= "Off" then
		targetT = math.min(targetT, F.LastRows.VignetteT)
	end
	local a = 1 - math.exp(-dt * 6)
	vigT = FallMath.lerp(vigT, targetT, a)
	vigColor = vigColor:Lerp(vigTargetColor, a)
	local beat = 0
	if stage == "Hot" or stage == "Blazing" then
		beat = 0.05 * (0.5 + 0.5 * math.sin(os.clock() * (if stage == "Blazing" then 12 else 8)))
	end
	local v = vignette
	if v then
		v.set(vigColor, math.clamp(vigT - pulseAmt * 0.2 - beat, 0, 1))
	end
	-- Colour correction and bloom
	local c = cc
	if c then
		local sat = freezeSat or satTarget
		c.Saturation = FallMath.lerp(c.Saturation, sat, if freezeSat then 1 else a)
		c.Contrast = FallMath.lerp(c.Contrast, contrastTarget, a)
	end
	local b = bloom
	if b and b.Parent then
		b.Intensity = FallMath.lerp(b.Intensity, bloomTarget, a)
	end
end

function Fx.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RTFallFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Fx.screen = gui
	vignette = makeEdges(gui, "Vignette", 0.2, 1)
	edgeFlashE = makeEdges(gui, "EdgeFlash", 0.14, 2)
	local ff = Instance.new("Frame")
	ff.Name = "Flash"
	ff.BorderSizePixel = 0
	ff.Size = UDim2.fromScale(1, 1)
	ff.BackgroundTransparency = 1
	ff.Visible = false
	ff.ZIndex = 5
	ff.Parent = gui
	flashFrame = ff

	local c = Instance.new("ColorCorrectionEffect")
	c.Name = "RTFallCC"
	c.Saturation = 0
	c.Contrast = 0
	c.Brightness = 0
	c.Parent = Lighting
	cc = c
	local existing = Lighting:FindFirstChildOfClass("BloomEffect")
	if existing then
		bloom = existing
		bloomBase = existing.Intensity
	else
		local nb = Instance.new("BloomEffect")
		nb.Name = "RTFallBloom"
		nb.Intensity = Theme.Lighting.Base.Bloom.Intensity
		nb.Size = Theme.Lighting.Base.Bloom.Size
		nb.Threshold = Theme.Lighting.Base.Bloom.Threshold
		nb.Parent = Lighting
		bloom = nb
		bloomBase = nb.Intensity
	end
	bloomTarget = bloomBase

	local sp = Instance.new("Part")
	sp.Name = "RTSparks"
	sp.Anchored = true
	sp.CanCollide = false
	sp.CanQuery = false
	sp.CanTouch = false
	sp.Transparency = 1
	sp.Size = Vector3.new(0.2, 0.2, 0.2)
	sp.Position = Vector3.new(0, -100, 0)
	sp.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.2, 0.3)
	e.Speed = NumberRange.new(14, 26)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.9, 0)
	e.LightEmission = 1
	e.Drag = 4
	e.Parent = sp
	sparkPart = sp
	emitter = e

	RunService:BindToRenderStep("RTFallFx", Enum.RenderPriority.Last.Value, step)
end

return Fx
