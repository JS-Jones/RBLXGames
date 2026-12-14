--!strict
--[[
	Banners: the match's moments (style.md "Reveal banner", "Stamps"; GDD §7, §9). Centre overlays, never HUD slots.
	- Countdown: "ROUND 4" (or "FINAL ROUND!") + siren 3-2-1, then "FLY!" + flash at the Crossing.
	- Reveal (`reveal { turret, flock }`): pigeons get a full-width LaserRed ribbon "TURRET GOT: SPLASH SHOT" with the
	  upgrade's icon in its rarity frame and a counter tip; the turret gets "FLOCK GOT:" + "2x Invisibility, ...".
	- Sweep: "PIGEON SWEEP IN 10!" at SweepAt (alarm), "SWEEP! Late birds poofed!" on `sweep`.
	- Recap (`recap { round, crossed, poofed }`, 4 s): "6 crossed, 2 poofed", your line ("YOU CROSSED! +15" / "You're
	  out"), Crumbs earned this round in LoafGold, pigeons left.
	- Points (`points { n, key, pos? }`): "POOF! +10" pops (world point or screen), counted for the recap.
	- Own poof / shield pop / crossing / close call: stamps, flashes, shake. `matchEnd`: the winner banner.
	- Feed: "Turret poofed Ann!", "Bob was first across!" (small toasts).
	Banners.Start()   Banners.screen: ScreenGui?
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)
local CardArt = require(script.Parent.CardArt)

local Banners = {}
Banners.screen = nil :: ScreenGui?

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local screen: ScreenGui
local fx: any = nil
local HudKit: any = nil

local roundCrumbs = 0
local myCrossedThisRound: number? = nil

local function isMe(id: any): boolean
	if id == nil then
		return false
	end
	return tonumber(id) == Ctx.player.UserId or id == Ctx.player.Name
end

local function nameOf(id: any): string
	local p: Player? = nil
	if tonumber(id) then
		p = Players:GetPlayerByUserId(tonumber(id) :: number)
	elseif type(id) == "string" then
		p = Players:FindFirstChild(id) :: Player?
	end
	if p and p:IsA("Player") then
		return Ctx.Format.name(p.DisplayName, 12)
	end
	return if type(id) == "string" then Ctx.Format.name(id, 12) else "?"
end

local function turretName(): string
	local id = tonumber(Ctx.wattr("TurretPlayer")) or 0
	if id ~= 0 then
		return nameOf(id)
	end
	return Content.TurretName
end

local function toast(text: string, kind: string?, secs: number?)
	if fx then
		pcall(fx.toast, text, kind, secs)
	end
end

-- big centre text that pops and fades (countdown numbers, ROUND 4, FLY!)
local function bigText(text: string, color: Color3, secs: number, font: Enum.Font?, sizeScale: number?)
	local l = Style.text(screen, text, {
		Name = "Big",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.8, sizeScale or 0.16),
		TextColor3 = color,
		ZIndex = 15,
	}, font or UI.Font, UI.TextSizes.Stamp)
	local s = Instance.new("UIStroke")
	s.Color = C.Ink
	s.Thickness = 3
	s.Parent = l
	Style.pop(l, 1.25)
	task.delay(secs, function()
		Style.tween(l, 0.2, { TextTransparency = 1, TextStrokeTransparency = 1 })
		Style.tween(s, 0.2, { Transparency = 1 })
		task.delay(0.22, function()
			l:Destroy()
		end)
	end)
end

-- Reveal -------------------------------------------------------------------------------------------------------------------
local function ribbon(color: Color3): (Frame, () -> ())
	local R = UI.Reveal
	local f = Instance.new("Frame")
	f.Name = "Reveal"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(-0.6, 0.3)
	f.Size = UDim2.new(1.1, 0, R.HeightScale, 0)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = -2
	f.ZIndex = 10
	f.Parent = screen
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(0, 96)
	cons.MaxSize = Vector2.new(math.huge, 200)
	cons.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = R.Stroke
	st.Thickness = 4
	st.Parent = f
	Style.tween(f, R.SlideTime, { Position = UDim2.fromScale(0.5, 0.3) }, Enum.EasingStyle.Back)
	local function out()
		if f.Parent then
			Style.tween(f, R.SlideTime, { Position = UDim2.fromScale(1.6, 0.3) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(R.SlideTime + 0.05, function()
				f:Destroy()
			end)
		end
	end
	return f, out
end

local function onReveal(data: Map)
	local R = UI.Reveal
	if Ctx.isTurret() then
		local f, out = ribbon(C.BrainMagenta)
		Style.text(f, Content.Reveal.FlockGot, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.08),
			Size = UDim2.fromScale(0.7, 0.42),
			TextColor3 = R.Text,
			ZIndex = 11,
		}, UI.FontCallout, R.TextSize)
		Style.text(f, HudMath.flockLine(Content, data.flock, Ctx.Cards), {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromScale(0.7, 0.34),
			TextColor3 = R.Text,
			ZIndex = 11,
		}, UI.FontBody, R.TipSize + 4)
		Ctx.sound("Reveal", { volume = 0.6 })
		task.delay(R.SlideTime + R.Hold, out)
		return
	end
	local id = data.turret
	if type(id) ~= "string" or id == "" then
		return
	end
	local card = HudMath.card(Content, id, Ctx.Cards)
	local f, out = ribbon(R.Back)
	-- the upgrade's icon inside its rarity frame
	local frame = Instance.new("Frame")
	frame.Name = "IconFrame"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.fromScale(0.08, 0.5)
	frame.Size = UDim2.fromScale(0.8, 0.8)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.BackgroundColor3 = Theme.Rarity[card.rarity] or Theme.Rarity.Common
	frame.BorderSizePixel = 0
	frame.ZIndex = 11
	Style.round(frame)
	Style.stroke(frame, C.Ink, 3)
	frame.Parent = f
	local icon = CardArt.icon(frame, id, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.82),
		ZIndex = 12,
	})
	icon.ZIndex = 12
	Style.text(f, string.format(Content.Reveal.TurretGot, string.upper(card.name)), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.55, 0.06),
		Size = UDim2.fromScale(0.62, 0.56),
		TextColor3 = R.Text,
		ZIndex = 11,
	}, UI.FontCallout, R.TextSize)
	local tip = HudMath.revealTip(Content, id)
	Style.text(f, tip or card.desc, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.55, 0.62),
		Size = UDim2.fromScale(0.62, 0.3),
		TextColor3 = R.Text,
		ZIndex = 11,
	}, UI.FontBody, R.TipSize)
	Ctx.sound("Reveal", { volume = 0.6 })
	if card.rarity == "Legendary" or card.rarity == "Epic" then
		if fx then
			pcall(fx.shake, 0.4, 0.3)
		end
	end
	task.delay(R.SlideTime + R.Hold, out)
end

-- Recap ----------------------------------------------------------------------------------------------------------------------
local function onRecap(data: Map)
	local crossed = HudMath.count(data.crossed)
	local poofed = HudMath.count(data.poofed)
	local card = Style.panel(screen, {
		Name = "Recap",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromScale(0.42, 0.26),
		ZIndex = 10,
	})
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(260, 130)
	cons.MaxSize = Vector2.new(560, 240)
	cons.Parent = card
	Style.pop(card, 1.08)
	Style.text(card, string.upper(HudMath.recapLine(Content, crossed, poofed)), {
		Position = UDim2.fromScale(0.05, 0.05),
		Size = UDim2.fromScale(0.9, 0.3),
		TextColor3 = C.White,
		ZIndex = 11,
	}, UI.Font, 44)
	local mine: string
	local mineColor = C.White
	local turret = Ctx.isTurret()
	if turret then
		mine = string.format(Content.Recap.TurretPoofs, poofed)
		mineColor = UI.TurretSide
	elseif myCrossedThisRound then
		mine = string.format(Content.Recap.You.Crossed, myCrossedThisRound)
		mineColor = C.LoafGold
	elseif Ctx.state() == "out" then
		mine = Content.Recap.You.Out
		mineColor = UI.TextDim
	else
		mine = Content.Recap.Next
	end
	Style.text(card, mine, {
		Position = UDim2.fromScale(0.05, 0.38),
		Size = UDim2.fromScale(0.9, 0.22),
		TextColor3 = mineColor,
		ZIndex = 11,
	}, UI.Font, 30)
	local bottom = Instance.new("Frame")
	bottom.BackgroundTransparency = 1
	bottom.Position = UDim2.fromScale(0.05, 0.66)
	bottom.Size = UDim2.fromScale(0.9, 0.26)
	bottom.Parent = card
	local crumbs = Instance.new("Frame")
	crumbs.BackgroundTransparency = 1
	crumbs.Size = UDim2.fromScale(0.5, 1)
	crumbs.Parent = bottom
	local coin = Instance.new("Frame")
	coin.BackgroundColor3 = C.LoafGold
	coin.BorderSizePixel = 0
	coin.Size = UDim2.fromScale(0.8, 0.8)
	coin.Position = UDim2.fromScale(0, 0.1)
	coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coin.ZIndex = 11
	Style.round(coin)
	Style.stroke(coin, C.Ink, 2)
	coin.Parent = crumbs
	local cl = Style.text(crumbs, "+0", {
		Position = UDim2.new(0.22, 0, 0, 0),
		Size = UDim2.fromScale(0.78, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UI.Hud.Crumbs,
		ZIndex = 11,
	}, UI.Font, 30)
	if HudKit and roundCrumbs > 0 then
		pcall(HudKit.countUp, cl, 0, roundCrumbs, 0.6, function(n: number)
			return "+" .. tostring(math.floor(n))
		end)
	else
		cl.Text = "+" .. tostring(roundCrumbs)
	end
	local alive = tonumber(Ctx.wattr("FlockAlive")) or 0
	Style.text(bottom, HudMath.leftLine(Content, alive), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.BrainMagenta,
		ZIndex = 11,
	}, UI.Font, 26)
	Ctx.sound("Recap", { volume = 0.5 })
	task.delay(3.4, function()
		Style.tween(card, 0.25, { Position = UDim2.fromScale(0.5, -0.3) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.3, function()
			card:Destroy()
		end)
	end)
end

-- phases ---------------------------------------------------------------------------------------------------------------------
local countdownToken = 0
local sweepShownFor = -1

local function onPhase()
	local phase = Ctx.phase()
	if phase == "Draft" then
		roundCrumbs = 0
		myCrossedThisRound = nil
	elseif phase == "Countdown" then
		countdownToken += 1
		local token = countdownToken
		local round = Ctx.round()
		if round >= (Ctx.cfg("Match.Rounds", 10) :: number) then
			bigText(Content.Announce.FinalRound, C.LoafGold, 0.9, UI.FontCallout)
		else
			bigText(string.format(Content.Announce.Round, round), C.White, 0.9)
		end
		Ctx.sound("Siren", { volume = 0.5 })
		task.spawn(function()
			local endsAt = tonumber(Ctx.wattr("PhaseEndsAt")) or (Ctx.now() + 3)
			local last = -1
			while token == countdownToken and Ctx.phase() == "Countdown" do
				local left = math.ceil(endsAt - Ctx.now())
				if left ~= last and left >= 1 and left <= 3 and endsAt - Ctx.now() < 2.95 then
					last = left
					bigText(string.format(Content.Announce.Count, left), C.LoafGold, 0.7, UI.Font, 0.26)
					Ctx.sound("Tick", { volume = 0.5 })
				end
				task.wait(0.05)
			end
		end)
	elseif phase == "Crossing" then
		countdownToken += 1
		if not Ctx.isTurret() and Ctx.state() ~= "out" and Ctx.state() ~= "spectate" then
			bigText(Content.Announce.Go, C.BrainMagenta, 0.8, UI.Font, 0.24)
			if fx then
				pcall(fx.flash, C.White, 0.25)
			end
			Ctx.sound("Go", { volume = 0.7 })
			Ctx.emit("GateDrop")
		end
	end
end

local function sweepWatch()
	-- the alarm at SweepAt (10 s left)
	if Ctx.phase() ~= "Crossing" then
		return
	end
	local at = tonumber(Ctx.wattr("SweepAt")) or 0
	local round = Ctx.round()
	if at > 0 and Ctx.now() >= at and sweepShownFor ~= round and Ctx.now() < at + 2 then
		sweepShownFor = round
		local St = Theme.Fx.Stamps.Sweep
		bigText(Content.Announce.Sweep, St.Color, 1.4, UI.FontCallout)
		Ctx.sound("Alarm", { volume = 0.7 })
		Ctx.emit("Sweep")
		if Ctx.state() == "fly" then
			Ctx.emit("Hint", "Sweep")
		end
	end
end

-- events -----------------------------------------------------------------------------------------------------------------------
local function onPoints(data: Map)
	local n = tonumber(data.n) or 0
	if n == 0 then
		return
	end
	roundCrumbs += n
	local text = HudMath.pointsText(Content, data.key, n)
	local color = UI.Hud.Crumbs
	if data.key == "cross" then
		myCrossedThisRound = (myCrossedThisRound or 0) + n
	end
	if not fx then
		return
	end
	if typeof(data.pos) == "Vector3" then
		pcall(fx.float, data.pos, text, color)
	else
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		pcall(fx.floatScreen, Vector2.new(vp.X * 0.5, vp.Y * 0.56), text, color, 40)
	end
	Ctx.sound("Crumb", { volume = 0.5, pitch = 1 + math.min(n, 50) / 100 })
end

local function onPoof(data: Map)
	if isMe(data.id) then
		Style.stamp(screen, Content.Pops.Poofed, Theme.Fx.Stamps.Poof.Color, Theme.Fx.Stamps.Poof.Stroke)
		if fx then
			pcall(fx.flash, C.White, 0.5)
			pcall(fx.shake, 1.2, 0.45)
		end
		Ctx.sound("PoofYou", { volume = 0.8 })
		if data.cause == "sweep" then
			toast(Content.Pops.Swept, "bad", 2)
		end
		return
	end
	if data.cause == "sweep" then
		toast(string.format(Content.Feed.Swept, nameOf(data.id)), "info", 2)
	elseif data.cause ~= "reset" then
		toast(string.format(Content.Feed.Poofed, turretName(), nameOf(data.id)), "info", 2)
	end
end

local function onPop(data: Map)
	if not isMe(data.id) then
		return
	end
	toast(Content.Pops.ShieldPop, "info", 1.6)
	if fx then
		pcall(fx.flash, Theme.Fx.Shield.Color, 0.3)
		pcall(fx.shake, 0.7, 0.3)
	end
	Ctx.sound("ShieldPop", { volume = 0.7 })
end

local function onCrossed(data: Map)
	if isMe(data.id) then
		local St = Theme.Fx.Stamps.Crossed
		Style.stamp(screen, Content.Hud.Safe, St.Color, St.Stroke, { Position = UDim2.fromScale(0.5, 0.3) })
		if fx then
			pcall(fx.flash, C.LoafGold, 0.35)
			pcall(fx.confetti, 40)
		end
		Ctx.sound("Crossed", { volume = 0.8 })
	elseif data.first == true then
		toast(string.format(Content.Feed.FirstAcross, nameOf(data.id)), "gold", 2)
	end
end

local function onMatchEnd(data: Map)
	local r = data.reason
	local text, color
	if r == "survived" then
		text, color = Content.Announce.PigeonsWin, C.LoafGold
	elseif r == "wipe" then
		text, color = Content.Announce.FlockWiped, C.LaserRed
	elseif r == "turretLeft" then
		text, color = Content.Announce.TurretFled, C.LoafGold
	elseif r == "flockLeft" then
		text, color = Content.Announce.FlockFled, C.White
	else
		return
	end
	bigText(text, color, 2.2, UI.FontCallout, 0.18)
	local pigeonsWon = r == "survived" or r == "turretLeft"
	local won = (pigeonsWon and not Ctx.isTurret() and Ctx.state() ~= "spectate") or (r == "wipe" and Ctx.isTurret())
	if fx then
		pcall(fx.flash, color, 0.5)
		if won then
			pcall(fx.confetti, 80)
		end
	end
	Ctx.sound(if won then "Win" else "Lose", { volume = 0.8 })
end

function Banners.Start()
	screen = Style.screen("DSPBanners", 11, true)
	Banners.screen = screen
	fx = Ctx.kit.fx
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

	Ctx.on("GE:reveal", onReveal)
	Ctx.on("GE:recap", onRecap)
	Ctx.on("GE:points", onPoints)
	Ctx.on("GE:poof", onPoof)
	Ctx.on("GE:pop", onPop)
	Ctx.on("GE:crossed", onCrossed)
	Ctx.on("GE:matchEnd", onMatchEnd)
	Ctx.on("GE:finalRound", function()
		toast(Content.Announce.FinalRound, "gold", 2)
	end)
	Ctx.on("GE:sweep", function()
		bigText(Content.Announce.Swept, Theme.Fx.Stamps.Sweep.Color, 1.4, UI.FontCallout)
		Ctx.sound("Sweep", { volume = 0.7 })
	end)
	Ctx.on("GE:closeCall", function()
		Ctx.sound("Whoosh", { volume = 0.6 })
		if fx then
			pcall(fx.shake, 0.25, 0.15)
		end
	end)
	Ctx.on("GE:knock", function()
		if fx then
			pcall(fx.shake, 0.8, 0.3)
		end
	end)
	workspace:GetAttributeChangedSignal("MatchPhase"):Connect(function()
		pcall(onPhase)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(sweepWatch)
			if not ok then
				Ctx.warnOnce("Banners.sweep", err)
			end
		end
	end)
end

return Banners
