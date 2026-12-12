--!strict
--[[
	Hud: the fight HUD (ui-engineer; GDD §12.4, style.md "UI look"). Every always-on element is a HudSlots slot.
	- Kit RoundHud (lives and score off): its "Top" column (phase, fight clock, objective line) -> Clock, its coin
	  chip column -> Cash. The objective is always visible and follows the moment (Content.Objective).
	- BossBar: "K.O. NOZZLE" (Oswald) + HP % (Bangers) + a FightRed bar with a white damage trail; "ONE MORE HIT!"
	  in gold when he is nearly down.
	- NextGoal: the next gun ("Jab Revolver $1,240/$2,000") with a gold fill; tap opens GUNS.
	- DamageBoard: the kit Leaderboard live board (this fight's damage; title Content.Hud.FightBoard).
	- Centre overlays (not slots): the KO'd card ("K.O.'d!" / "BAGGED!" + "Back in 5"), the red target vignette
	  + "HE'S AFTER YOU!", the danger edge pulse while you stand in a red/blue area, and an edge arrow pointing at
	  him when a one-shot covers you while he is off screen (GDD §5.3 rule 6).

	Hud.Start()   Hud.screen: ScreenGui?   Hud.setObjective(text?)   (a Playing objective override; nil = auto)
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)
local Panels = require(script.Parent.Panels)

local Hud = {}
Hud.screen = nil :: ScreenGui?

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors
local Shooter = UI.Shooter

local HudLayout: any = nil
local HudKit: any = nil
local RoundHud: any = nil

local objectiveOverride: string? = nil
local lastObjective = ""

local function bind(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local function autoObjective(): string
	local O = Content.Objective
	if not Ctx.playing() then
		return O.Break
	end
	if Ctx.kod() or Ctx.bagged() then
		return O.KOd
	end
	if Ctx.inCorner() then
		return O.Corner
	end
	if objectiveOverride then
		return objectiveOverride
	end
	if Ctx.bossAttr("BossState") == "GASSED" then
		return O.Gassed
	end
	if tonumber(Ctx.bossAttr("Target")) == Ctx.player.UserId then
		return O.Target
	end
	return O.Fight
end

local function pushObjective()
	local text = autoObjective()
	if text == lastObjective then
		return
	end
	lastObjective = text
	if RoundHud and RoundHud.setObjective then
		pcall(RoundHud.setObjective, text)
	end
end

function Hud.setObjective(text: string?)
	objectiveOverride = text
	pushObjective()
end

-- BossBar ------------------------------------------------------------------------------------------------------------
local function buildBossBar(screen: ScreenGui): () -> ()
	local B = Shooter.BossBar
	local root = Instance.new("Frame")
	root.Name = "BossBar"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = screen
	bind(root, "BossBar")
	local name = Style.text(root, Content.Hud.BossName, {
		Name = "BossName",
		Size = UDim2.fromScale(0.7, 0.4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Cream,
	}, UI.FontLabel)
	local pct = Style.text(root, "", {
		Name = "Percent",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.3, 0.4),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.Cream,
	}, UI.Font)
	local back = Instance.new("Frame")
	back.Name = "Bar"
	back.BackgroundColor3 = B.Back
	back.BorderSizePixel = 0
	back.Position = UDim2.fromScale(0, 0.44)
	back.Size = UDim2.fromScale(1, 0.56)
	Style.corner(back, UI.CardRadius)
	Style.stroke(back, B.Stroke, 2)
	back.Parent = root
	local trail = Instance.new("Frame")
	trail.Name = "Trail"
	trail.BackgroundColor3 = C.Cream
	trail.BorderSizePixel = 0
	trail.Size = UDim2.fromScale(1, 1)
	Style.corner(trail, UI.CardRadius)
	trail.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = B.Fill
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	Style.corner(fill, UI.CardRadius)
	fill.Parent = back
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	grad.Rotation = 90
	grad.Parent = fill

	local shown = 1
	local trailFrac = 1
	local lastHitAt = 0
	local lastFrac = -1
	local oneMore = false
	return function()
		local max = tonumber(workspace:GetAttribute("BossMaxHP")) or 0
		local hp = tonumber(workspace:GetAttribute("BossHP")) or 0
		local show = max > 0 and Ctx.phase() ~= "Lobby"
		root.Visible = show
		if not show then
			return
		end
		local f = HudMath.hpFrac(hp, max)
		if f < lastFrac - 0.0001 then
			lastHitAt = os.clock()
			if lastFrac - f > 0.02 then
				HudKit.pop(back, 1.06)
			end
		end
		lastFrac = f
		shown += (f - shown) * 0.35
		if math.abs(f - shown) < 0.001 then
			shown = f
		end
		if f > trailFrac then
			trailFrac = f
		elseif os.clock() - lastHitAt > 0.45 then
			trailFrac += (f - trailFrac) * 0.12
		end
		fill.Size = UDim2.fromScale(shown, 1)
		trail.Size = UDim2.fromScale(math.max(trailFrac, shown), 1)
		pct.Text = string.format(Content.Hud.BossHp, HudMath.hpPercent(hp, max))
		local g = Ctx.gun(Ctx.gunTier())
		local om = HudMath.oneMoreHit(hp, max, g and g.damage)
		if om ~= oneMore then
			oneMore = om
			name.Text = if om then Content.Hud.OneMoreHit else Content.Hud.BossName
			name.TextColor3 = if om then C.ChampGold else C.Cream
			if om then
				HudKit.pop(name, 1.4)
			end
		end
	end
end

-- NextGoal -------------------------------------------------------------------------------------------------------------
local function buildNextGoal(screen: ScreenGui): () -> ()
	local btn = Instance.new("TextButton")
	btn.Name = "NextGoal"
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BackgroundColor3 = UI.PanelColor
	btn.BackgroundTransparency = 0.15
	btn.BorderSizePixel = 0
	Style.corner(btn)
	local stroke = Style.stroke(btn, UI.StrokeColor, 2)
	btn.Parent = screen
	bind(btn, "NextGoal")
	local fillBack = Instance.new("Frame")
	fillBack.BackgroundColor3 = Shooter.BossBar.Back
	fillBack.BorderSizePixel = 0
	fillBack.Position = UDim2.new(0, 6, 1, -10)
	fillBack.Size = UDim2.new(1, -12, 0, 5)
	fillBack.Parent = btn
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Shooter.CashColor
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = fillBack
	local label = Style.text(btn, "", {
		Position = UDim2.new(0, 8, 0, 3),
		Size = UDim2.new(1, -16, 1, -15),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Text,
	}, UI.FontBody)
	btn.Activated:Connect(function()
		Panels.open("Guns")
	end)
	local stopPulse: (() -> ())? = nil
	return function()
		local n = HudMath.nextGun(Ctx.gunsOwned(), Ctx.guns(), Ctx.coins(), Ctx.maxTier())
		if not n then
			local words = Ctx.kit.content
			label.Text = (words and words.NextGoal and words.NextGoal.Play) or ""
			fill.Size = UDim2.fromScale(1, 1)
			stroke.Color = UI.StrokeColor
			if stopPulse then
				stopPulse()
				stopPulse = nil
			end
			return
		end
		local gname = Ctx.gunName(n.tier)
		if n.canBuy then
			label.Text = string.format(Content.Toasts.CanBuy, gname)
			label.TextColor3 = C.ChampGold
			if not stopPulse then
				stopPulse = HudKit.pulse(btn, C.ChampGold)
			end
		else
			label.Text = gname .. "  " .. string.format(Content.Guns.Price, HudMath.money(n.have)) .. "/" .. string.format(Content.Guns.Price, HudMath.money(n.price))
			label.TextColor3 = C.Text
			if stopPulse then
				stopPulse()
				stopPulse = nil
			end
		end
		fill.Size = UDim2.fromScale(n.frac, 1)
	end
end

-- KO'd card ------------------------------------------------------------------------------------------------------------
local function buildKoCard(screen: ScreenGui): () -> ()
	local card, body = Style.ringCard(screen, Content.Hud.KOd, {
		Name = "KOCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.3, 0.2),
		Visible = false,
	})
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(220, 110)
	cons.MaxSize = Vector2.new(420, 190)
	cons.Parent = card
	local count = Style.text(body, "", {
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1),
		TextColor3 = UI.CardText,
		TextStrokeTransparency = 1,
	}, UI.Font)
	local ribbon = card:FindFirstChild("Ribbon")
	local ribLabel = ribbon and ribbon:FindFirstChild("Label") :: TextLabel?
	local wasUp = true
	local lastN = -1
	return function()
		local now = Ctx.now()
		local n = HudMath.koLeft(Ctx.koUntil(), now)
		local down = n > 0 or Ctx.bagged()
		card.Visible = down
		if not down then
			wasUp = true
			lastN = -1
			return
		end
		if wasUp then
			wasUp = false
			HudKit.pop(card, 1.3)
			if ribLabel then
				ribLabel.Text = if Ctx.bagged() then Content.Hud.Bagged else Content.Hud.KOd
			end
		end
		if n ~= lastN then
			lastN = n
			count.Text = string.format(Content.Hud.BackIn, math.max(n, 1))
			HudKit.pop(count, 1.2)
		end
	end
end

-- target vignette + danger pulse + off-screen arrow --------------------------------------------------------------------
local function buildAlerts(screen: ScreenGui): () -> ()
	local overlay = Style.screen("KOVAlerts", 3, true)
	local function edgeFrame(name: string, color: Color3): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.Visible = false
		f.Parent = overlay
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = 28
		s.Transparency = 0.5
		s.Parent = f
		return f
	end
	local hunted = edgeFrame("Hunted", UI.Vignette.Hunted)
	local huntedStroke = hunted:FindFirstChildOfClass("UIStroke") :: UIStroke
	local danger = edgeFrame("Danger", C.FightRed)
	local dangerStroke = danger:FindFirstChildOfClass("UIStroke") :: UIStroke
	local after = Style.text(screen, Content.Hud.Target, {
		Name = "AfterYou",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.36, 0.06),
		TextColor3 = C.FightRed,
		TextStrokeColor3 = C.Cream,
		TextStrokeTransparency = 0,
		Visible = false,
	}, UI.Font)
	local arrow = Instance.new("TextLabel")
	arrow.Name = "OffscreenArrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(56, 56)
	arrow.BackgroundColor3 = C.FightRed
	arrow.Text = "!"
	arrow.Font = UI.Font
	arrow.TextScaled = true
	arrow.TextColor3 = C.Cream
	arrow.Visible = false
	Style.corner(arrow, 28)
	Style.stroke(arrow, C.Cream, 3)
	arrow.Parent = overlay
	local wasHunted = false
	local R = Ctx.Rules
	return function()
		local t = os.clock()
		local boss = Ctx.boss
		local isTarget = Ctx.playing() and tonumber(Ctx.bossAttr("Target")) == Ctx.player.UserId and not Ctx.kod()
		hunted.Visible = isTarget
		after.Visible = isTarget and (t % 1.2) < 0.85
		if isTarget then
			huntedStroke.Transparency = 0.55 + 0.25 * math.sin(t * 6)
			if not wasHunted then
				HudKit.pop(after, 1.5)
				Ctx.sound("Target", { volume = 0.5 })
				Ctx.emit("Targeted")
			end
		end
		wasHunted = isTarget
		-- inside a live area?
		local inside = false
		local hrp = Ctx.hrp()
		local area = boss and boss.tele
		if area and hrp and not Ctx.inCorner() and not Ctx.kod() then
			if R and R.inArea then
				local ok, v = pcall(R.inArea, area, hrp.Position)
				inside = ok and v == true
			end
		end
		danger.Visible = inside
		if inside then
			local blue = boss and boss.teleAttack == "Suction"
			dangerStroke.Color = if blue then C.SuctionBlue else C.FightRed
			dangerStroke.Transparency = 0.35 + 0.3 * math.sin(t * 14)
		end
		-- off-screen one-shot warning: an edge marker toward him
		local cam = workspace.CurrentCamera
		local show = false
		if inside and cam and boss and boss.pivot then
			local p = (boss.pivot :: CFrame).Position + Vector3.new(0, 8, 0)
			local sp, on = cam:WorldToViewportPoint(p)
			if not on or sp.Z < 0 then
				show = true
				local vp = cam.ViewportSize
				local rel = cam.CFrame:PointToObjectSpace(p)
				local dir = Vector2.new(rel.X, -rel.Y)
				if dir.Magnitude < 0.01 then
					dir = Vector2.new(0, 1)
				end
				dir = dir.Unit
				local half = vp / 2 - Vector2.new(48, 48)
				local k = math.min(half.X / math.max(math.abs(dir.X), 1e-3), half.Y / math.max(math.abs(dir.Y), 1e-3))
				local pos = vp / 2 + dir * k
				arrow.Position = UDim2.fromOffset(pos.X, pos.Y)
				arrow.Rotation = math.deg(math.atan2(dir.Y, dir.X)) + 90
			end
		end
		arrow.Visible = show
	end
end

function Hud.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
	RoundHud = require(KitUI:WaitForChild("RoundHud")) :: any

	local kit = Ctx.kit
	local ok, err = pcall(RoundHud.Start, kit, {
		objective = Content.Objective.Break,
		lives = false,
		score = false,
		coins = true,
		bigCountdown = 3,
		lastSeconds = 10,
	})
	if not ok then
		warn("[KOV] RoundHud: " .. tostring(err))
	end
	local kgui = RoundHud.screen
	if kgui then
		kit.hudScreen = kgui
		local top = kgui:FindFirstChild("Top")
		if top and top:IsA("GuiObject") then
			bind(top, "Clock")
		end
		local right = kgui:FindFirstChild("Right")
		if right and right:IsA("GuiObject") then
			bind(right, "Cash")
		end
	end

	local screen = Style.screen("KOVHud", 6, false)
	Hud.screen = screen
	if not kit.hudScreen then
		kit.hudScreen = screen
	end

	-- the live damage board (kit Leaderboard) in the TR slot
	local okB, errB = pcall(function()
		local Leaderboard = require(KitUI:WaitForChild("Leaderboard")) :: any
		local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
		Leaderboard.Start(kit, {
			rows = if Widgets.small() then 2 else 5,
			phases = { Playing = true, Results = true },
			surface = true,
		})
		if Leaderboard.frame then
			bind(Leaderboard.frame, "DamageBoard")
		end
	end)
	if not okB then
		warn("[KOV] Leaderboard: " .. tostring(errB))
	end

	local steps: { () -> () } = {}
	local function add(name: string, fn: (ScreenGui) -> () -> ())
		local okS, res = pcall(fn, screen)
		if okS then
			table.insert(steps, res)
		else
			warn("[KOV] Hud." .. name .. ": " .. tostring(res))
		end
	end
	add("BossBar", buildBossBar)
	add("NextGoal", buildNextGoal)
	add("KOCard", buildKoCard)
	add("Alerts", buildAlerts)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		for i, fn in steps do
			local okF, e = pcall(fn)
			if not okF then
				Ctx.warnOnce("Hud.step" .. i, e)
			end
		end
		acc += dt
		if acc > 0.2 then
			acc = 0
			pcall(pushObjective)
		end
	end)
	pushObjective()
end

return Hud
