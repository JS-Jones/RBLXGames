--!strict
--[[
	UI.Reveal: the reveal escalation's screen side (GDD 10.5, style.md "Rarity nameplates" and "Reveal escalation
	visuals"). The world burst and the ghost models are Hunt's; this module adds, for the FULL witness only:
	  - the nameplate by tier: Small (world pop above the ghost), Medium (top ribbon), Slam (centre, then top centre
	    after 0.4 s so it never covers the ball longer);
	  - the Golden/Shadow centre card (a 3D preview, the tier word, the name and Reveal.Card), which leaves the centre
	    after 0.4 s for the upper side away from the ball;
	  - camera punch, shake and slow motion (Config.Reveal[tier]) through TableClient, and the screen layer
	    (Theme tier Screen: EdgeGlow, Flash, InkVignette);
	  - the shriek/honk pop above the ghost.
	Also: catch pops ("+points", "CAUGHT!", the ghost's quip), the fade line for revealers, and the Rex speech pops.

	Reveal.Start()
	Reveal.entryName(species, tier): string        -- "Moon Trike"
	Reveal.entryNameFromId(entryId): string        -- "Raptor_Fog" -> "Fog Raptor"
	Reveal.speciesName(any): string?               -- 1/2 or "Raptor"/"Trike" -> "Raptor"/"Trike"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Reveal = {}

local screen: ScreenGui
local witnessed: { [number]: boolean } = {}
local rexPos: { x: number, y: number }? = nil

---------------------------------------------------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------------------------------------------------
function Reveal.speciesName(s: any): string?
	if type(s) == "number" then
		return Config.SpeciesOrder[s]
	end
	if type(s) == "string" and (Content.Species :: any)[s] then
		return s
	end
	return nil
end

local function tierOf(t: any): number
	return if type(t) == "number" then math.clamp(math.floor(t), 1, 7) else 1
end

function Reveal.entryName(species: any, tier: any): string
	local sp = Reveal.speciesName(species) or "Raptor"
	local t = tierOf(tier)
	return Format.fill(Content.EntryName, Content.Tiers[t].Name, (Content.Species :: any)[sp].Name)
end

function Reveal.entryNameFromId(entryId: string): string
	local sp, tierId = string.match(entryId, "^(%a+)_(%a+)$")
	if not sp or not tierId then
		return entryId
	end
	for i, t in Content.Tiers do
		if t.Id == tierId then
			return Reveal.entryName(sp, i)
		end
	end
	return entryId
end

---------------------------------------------------------------------------------------------------------------------
-- Layers
---------------------------------------------------------------------------------------------------------------------
local function screenSize(): Vector2
	return screen.AbsoluteSize
end

local function fadeOut(gui: GuiObject, seconds: number)
	if gui:IsA("CanvasGroup") then
		local tween = TweenService:Create(gui, TweenInfo.new(seconds), { GroupTransparency = 1 })
		tween:Play()
		tween.Completed:Once(function()
			gui:Destroy()
		end)
	else
		gui:Destroy()
	end
end

local function medium(look: any, word: string, name: string, time: number)
	local size = UI.Sizes.NameplateRibbon
	local g = Instance.new("CanvasGroup")
	g.AnchorPoint = Vector2.new(0.5, 0)
	g.Size = UDim2.fromOffset(math.min(size.X, screenSize().X * 0.7), size.Y)
	g.Position = UDim2.new(0.5, 0, 0, -size.Y - 10)
	g.BackgroundColor3 = look.PlateColor
	g.BackgroundTransparency = 0.05
	g.BorderSizePixel = 0
	g.ZIndex = 20
	Kit.corner(g, UI.Radius.Card)
	Kit.stroke(g, look.Text, 3, 0)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(look.Body, look.PlateColor)
	grad.Transparency = NumberSequence.new(0.35, 0)
	grad.Parent = g
	Kit.text(g, word, { Size = UDim2.new(1, -16, 0.58, 0), Position = UDim2.fromOffset(8, 2), ZIndex = 21 }, {
		size = UI.TextSize.NameplateMedium,
		color = look.Text,
		strokeColor = look.TextStroke,
		stroke = 3,
	})
	Kit.text(g, name, { Size = UDim2.new(1, -16, 0.38, 0), Position = UDim2.new(0, 8, 0.58, 0), ZIndex = 21 }, {
		size = 28,
	})
	g.Parent = screen
	TweenService:Create(g, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, Ctx.hudBottom + 4),
	}):Play()
	task.delay(time, function()
		fadeOut(g, 0.25)
	end)
end

local function slamText(parent: Instance, look: any, word: string, name: string, golden: boolean, shadow: boolean)
	local wordLabel = Kit.text(parent, word, {
		Size = UDim2.new(1, 0, 0.6, 0),
		ZIndex = 22,
	}, {
		size = UI.TextSize.NameplateSlam,
		color = look.Text,
		strokeColor = if shadow then Theme.Colors.White else look.TextStroke,
		stroke = 4,
	})
	if golden then
		wordLabel.TextColor3 = Theme.Colors.White
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		-- the Golden tier look: its pale burst colour fading into its gold text (style.md slam nameplate)
		grad.Color = ColorSequence.new(look.Burst.Secondary, look.Text)
		grad.Parent = wordLabel
	end
	if shadow then
		local st = wordLabel:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = 0.6
			task.spawn(function()
				for _ = 1, 6 do
					if not st.Parent then
						return
					end
					local t = TweenService:Create(st, TweenInfo.new(0.15), { Transparency = 0.1 })
					t:Play()
					t.Completed:Wait()
					local t2 = TweenService:Create(st, TweenInfo.new(0.15), { Transparency = 0.6 })
					t2:Play()
					t2.Completed:Wait()
				end
			end)
		end
	end
	Kit.text(parent, name, { Size = UDim2.new(1, 0, 0.38, 0), Position = UDim2.fromScale(0, 0.62), ZIndex = 22 }, {
		size = UI.TextSize.NameplateName,
	})
end

local function slamIn(g: GuiObject)
	local sc = Instance.new("UIScale")
	sc.Scale = UI.Motion.SlamFrom
	sc.Parent = g
	g.Rotation = UI.Motion.SlamRotation
	local info = TweenInfo.new(UI.Motion.SlamTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(sc, info, { Scale = 1 }):Play()
	TweenService:Create(g, info, { Rotation = 0 }):Play()
	return sc
end

local function slam(look: any, word: string, name: string, time: number, tier: number)
	local g = Instance.new("CanvasGroup")
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.42)
	g.Size = UDim2.fromOffset(math.min(560, screenSize().X * 0.8), 110)
	g.BackgroundTransparency = if tier == 7 then 0.1 else 1
	g.BackgroundColor3 = look.PlateColor
	g.BorderSizePixel = 0
	g.ZIndex = 22
	if tier == 7 then
		Kit.corner(g, UI.Radius.Panel)
	end
	slamText(g, look, word, name, tier == 6, tier == 7)
	g.Parent = screen
	local sc = slamIn(g)
	task.delay(UI.Motion.SlamHold, function()
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(g, info, { Position = UDim2.new(0.5, 0, 0, Ctx.hudBottom + 44) }):Play()
		TweenService:Create(sc, info, { Scale = 0.6 }):Play()
	end)
	task.delay(time, function()
		fadeOut(g, 0.25)
	end)
end

local function centerCard(look: any, word: string, name: string, tier: number, species: string)
	local size = UI.Sizes.CenterCard
	local view = screenSize()
	local w = math.min(size.X, view.X * 0.5)
	local h = math.min(size.Y, view.Y * 0.62)
	local g = Instance.new("CanvasGroup")
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.46)
	g.Size = UDim2.fromOffset(w, h)
	g.BackgroundColor3 = if tier == 7 then C.Ink else C.Panel
	g.BackgroundTransparency = 0.05
	g.BorderSizePixel = 0
	g.ZIndex = 24
	Kit.corner(g, UI.Radius.Panel)
	Kit.stroke(g, look.Text, 3, 0)
	-- 3D preview of the ghost in its tier look; fallback: a big tier-coloured disc
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, -16, 0.5, 0)
	holder.Position = UDim2.fromOffset(8, 8)
	holder.ZIndex = 25
	holder.Parent = g
	local model = Kit.build(if species == "Trike" then "GhostTrike" else "GhostRaptor")
	if model then
		Kit.call("ApplyGhostLook", model, look, false)
	end
	local vf = Kit.viewport(holder, model, { ZIndex = 25 }, 30)
	if not vf then
		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(0.6, 0.9)
		disc.BackgroundColor3 = look.Body
		disc.BorderSizePixel = 0
		disc.ZIndex = 25
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = disc
		Kit.round(disc)
		Kit.stroke(disc, look.Text, 4, 0)
		disc.Parent = holder
	end
	local textBox = Instance.new("Frame")
	textBox.BackgroundTransparency = 1
	textBox.Size = UDim2.new(1, -16, 0.32, 0)
	textBox.Position = UDim2.new(0, 8, 0.52, 0)
	textBox.ZIndex = 25
	textBox.Parent = g
	slamText(textBox, look, word, name, tier == 6, tier == 7)
	local cardLine = (Content.Reveal.Card :: any)[tier]
	if cardLine then
		Kit.text(g, cardLine, { Size = UDim2.new(1, -16, 0.12, 0), Position = UDim2.new(0, 8, 0.86, 0), ZIndex = 25 }, {
			size = 22,
			color = look.Text,
		})
	end
	-- confetti (Golden) or ink drips (Shadow) as small frames inside the card
	for _ = 1, 14 do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.ZIndex = 24
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(math.random(), 0)
		if tier == 7 then
			f.BackgroundColor3 = C.Ink
			f.Size = UDim2.fromOffset(math.random(6, 12), math.random(14, 40))
			Kit.round(f)
		else
			f.BackgroundColor3 = Theme.Fx.Confetti[math.random(1, #Theme.Fx.Confetti)]
			f.Size = UDim2.fromOffset(6, 10)
			f.Rotation = math.random(0, 360)
		end
		f.Parent = g
		TweenService:Create(f, TweenInfo.new(1 + math.random(), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(f.Position.X.Scale, 1),
			Rotation = f.Rotation + math.random(-200, 200),
		}):Play()
	end
	g.Parent = screen
	local sc = slamIn(g)
	-- after 0.4 s leave the centre for the upper side away from the ball
	task.delay(UI.Motion.SlamHold, function()
		local ballX = view.X / 2
		local bw = Ctx.ballWorld()
		if bw then
			local p = Ctx.project(bw)
			ballX = p.X
		end
		local toLeft = ballX > view.X / 2
		local target = if toLeft
			then UDim2.new(0, UI.Padding.Screen + w * 0.3, 0, Ctx.hudBottom + h * 0.3)
			else UDim2.new(1, -(UI.Padding.Screen + w * 0.3), 0, Ctx.hudBottom + h * 0.3)
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(g, info, { Position = target }):Play()
		TweenService:Create(sc, info, { Scale = 0.58 }):Play()
	end)
	local look6 = Theme.TiersByIndex[tier]
	task.delay(math.max(look6.CenterCard, look6.NameplateTime) + 0.2, function()
		fadeOut(g, 0.3)
	end)
end

local function screenLayer(look: any)
	local s = look.Screen
	if not s or s.Kind == "None" then
		return
	end
	if s.Kind == "Flash" then
		Juice.Flash(s.Color, s.Transparency, s.Duration)
	elseif s.Kind == "EdgeGlow" then
		Juice.EdgeGlow(s.Color, s.Transparency, s.Duration)
	elseif s.Kind == "InkVignette" then
		Juice.Vignette(s.Color, s.Transparency, s.Duration)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Handlers
---------------------------------------------------------------------------------------------------------------------
local function onReveal(p: { [string]: any })
	local witness = p.witness
	if p.private then
		witness = "full"
	end
	if witness ~= "full" then
		return
	end
	local tier = tierOf(p.tier)
	local species = Reveal.speciesName(p.species) or "Raptor"
	local look = Theme.TiersByIndex[tier]
	local cfg = Config.Reveal[tier]
	if type(p.id) == "number" then
		witnessed[p.id] = true
	end
	local name = Reveal.entryName(species, tier)
	local word = Format.plateWord(Content.Reveal.Nameplate, Content.Tiers[tier].RarityCaps)

	-- camera and time
	if cfg then
		Juice.Shake(cfg.shake, math.max(0.2, cfg.punchTime + 0.1))
		Juice.Punch(cfg.punch, cfg.punchTime)
		Juice.SlowMo(cfg.slowScale, cfg.slowTime)
	end
	screenLayer(look)

	-- the shriek pop above the ghost
	local ghostTop = Ctx.toWorld(p.x, p.y, 14)
	local shrieks = (Content.Species :: any)[species].Shrieks
	if ghostTop and shrieks and shrieks[tier] then
		task.delay(0.08, function()
			Juice.Float(ghostTop, shrieks[tier], look.Text, { size = 24, time = 1.0, rise = 4 })
		end)
	end

	-- the nameplate
	if look.Nameplate == "Small" then
		Juice.Float(Ctx.toWorld(p.x, p.y, 10), word, look.Text, { size = UI.TextSize.NameplateSmall, time = look.NameplateTime })
		Juice.Float(Ctx.toWorld(p.x, p.y, 7.5), name, look.Text, { size = 18, time = look.NameplateTime })
	elseif look.Nameplate == "Medium" then
		medium(look, word, name, look.NameplateTime)
	elseif look.CenterCard > 0 then
		centerCard(look, word, name, tier, species)
		if tier >= 6 then
			Juice.Confetti(if tier == 6 then 45 else 20, if tier == 7 then { C.Ink, look.Text } else nil)
		end
	else
		slam(look, word, name, look.NameplateTime, tier)
	end
end

local function onCatch(p: { [string]: any })
	local tier = tierOf(p.tier)
	local species = Reveal.speciesName(p.species) or "Raptor"
	local look = Theme.TiersByIndex[tier]
	local orb = Ctx.ballWorld()
	if type(p.points) == "number" and p.points > 0 then
		Juice.Float(
			if orb then orb + Vector3.new(0, 6, 0) else nil,
			Format.fill(Content.Reveal.CatchPoints, Format.commas(p.points)),
			look.Text,
			{ size = 32 + tier * 2, time = 1.1, rise = 5 }
		)
	end
	task.delay(0.1, function()
		Juice.Float(if orb then orb + Vector3.new(0, 11, 0) else nil, Content.Reveal.Caught, C.Text, { size = 28, time = 1.0 })
	end)
	local quips = (Content.Species :: any)[species].Caught
	if quips and #quips > 0 then
		task.delay(0.3, function()
			local at = Ctx.toWorld(p.x, p.y, 10) or (if orb then orb + Vector3.new(0, 15, 0) else nil)
			Juice.Float(at, quips[math.random(1, #quips)], look.Text, { size = 18, time = 1.3, body = true })
		end)
	end
	Juice.Flash(look.Text, 0.82, 0.2)
	Juice.Shake(0.1 + tier * 0.03, 0.15)
	if tier >= 6 then
		Juice.Confetti(30)
	end
end

local function rexPop(pool: { string }?, x: any, y: any)
	if not pool or #pool == 0 then
		return
	end
	local px = if type(x) == "number" then x elseif rexPos then (rexPos :: any).x else nil
	local py = if type(y) == "number" then y elseif rexPos then (rexPos :: any).y else nil
	local at = Ctx.toWorld(px, py, 24)
	Juice.Float(at, pool[math.random(1, #pool)], Theme.Colors.RexBody, { size = 26, time = 1.3, rise = 4 })
end

local function rememberRex(p: { [string]: any })
	if type(p.x) == "number" and type(p.y) == "number" then
		rexPos = { x = p.x, y = p.y }
	end
end

local function rexRibbon()
	local look = {
		PlateColor = C.Panel,
		Text = Theme.Colors.RexBody,
		TextStroke = C.TextStroke,
		Body = Theme.Colors.RexBody,
	}
	medium(look, Content.Reveal.Rex, (Content.Species.Rex :: any).Name, 1.4)
end

local function nearBall(x: any, y: any, range: number): boolean
	local ball = Ctx.tableCall("GetBall")
	if type(ball) ~= "table" or type(x) ~= "number" or type(y) ~= "number" then
		return false
	end
	local dx, dy = ball.x - x, ball.y - y
	return math.sqrt(dx * dx + dy * dy) - (ball.radius or 4) <= range
end

function Reveal.Start()
	screen = Kit.screen("BTP_Reveal", 9, false)

	Ctx.on("GhostReveal", onReveal)
	Ctx.on("GhostCatch", onCatch)
	Ctx.on("GhostFade", function(p)
		if type(p.id) == "number" and witnessed[p.id] then
			witnessed[p.id] = nil
			Feed.toast(Content.Reveal.Fade, C.TextDim)
		end
	end)
	Ctx.on("GhostGone", function(p)
		if type(p.id) == "number" then
			witnessed[p.id] = nil
		end
	end)

	-- the Ghost Rex (not game 1; the server never sends these to game-1 clients, this is a second guard)
	Ctx.on("RexReveal", function(p)
		if Ctx.isGame1() then
			return
		end
		rememberRex(p)
		if nearBall(p.x, p.y, Config.Ghost.TintRange) then
			rexRibbon()
		end
		if nearBall(p.x, p.y, Config.Ghost.RevealRange) then
			Juice.Shake(0.3, 0.3)
		end
		rexPop(Content.Rex.Roar, p.x, p.y)
	end)
	Ctx.on("RexLunge", rememberRex)
	Ctx.on("Gulp", function(p)
		if Ctx.isGame1() then
			return
		end
		rememberRex(p)
		rexPop(Content.Rex.Gulp, p.x, p.y)
	end)
	Ctx.on("GulpSpit", function(p)
		if Ctx.isGame1() then
			return
		end
		rexPop(Content.Rex.Spit, p.x, p.y)
	end)
	Ctx.on("RexBonk", function()
		if Ctx.isGame1() then
			return
		end
		rexPop(Content.Rex.Bonk, nil, nil)
	end)
	Ctx.on("RexRespawn", function(p)
		rememberRex(p)
		if not Ctx.isGame1() and Ctx.gameState("CyclePhase") == "Rampage" then
			rexPop(Content.Rex.Respawn, p.x, p.y)
		end
	end)
	Ctx.on("RampageStart", function()
		if not Ctx.isGame1() then
			rexPop(Content.Rex.Rampage, nil, nil)
		end
	end)

	-- the game-1 Rex Echo (client-only, fired by Hunt/Tutorial)
	Ctx.on("RexEchoAppear", function(p)
		rememberRex(p)
		rexRibbon()
		Juice.Shake(0.3, 0.3)
		rexPop(Content.Rex.Roar, p.x, p.y)
	end)
	Ctx.on("RexEchoBonk", function(p)
		rexPop(Content.Rex.Bonk, p.x, p.y)
	end)
end

return Reveal
