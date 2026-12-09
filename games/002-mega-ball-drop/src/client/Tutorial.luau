--!strict
--[[
	Tutorial: the intro card, the always-visible objective line, floating world arrows, the DROP button's
	"WAIT..." / "NOW!" label (GameEvent Tutorial { step, gate, wait }) and, on the guaranteed trip, the cup's
	distance from the ring lane. After the tutorial the objective becomes the next goal (cheapest upgrade, the
	next deck unlock).

	Tutorial.Start()
	Gate semantics used: wait == true -> "WAIT..."; wait == false and gate == true -> "NOW!"; otherwise the normal
	label. Both reset when your stack empties or you leave the deck.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Machine = require(script.Parent.Machine)
local Balls = require(script.Parent.Fall.Balls)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local KitContent = Format.content(Content.Kit)
local LocalPlayer = Players.LocalPlayer
local O = Content.Onboarding

local Tutorial = {}

local gate = { step = -1, gate = false, wait = false }
local arrows: { [string]: { part: BasePart, gui: BillboardGui, label: TextLabel } } = {}
local cupGui: TextLabel? = nil
local tipsShown: { [string]: boolean } = {}
local introOpen = false

local NAMES = { ballValue = "BallValue", pegBonus = "PegBonus", binPower = "BinPower", goldRing = "GoldRing" }

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

-- World arrows ----------------------------------------------------------------------------------------------------
local function makeArrow(key: string, text: string, color: Color3): any
	local p = Instance.new("Part")
	p.Name = "TutorialArrow_" .. key
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Parent = workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 120)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = p
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 0.45)
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = Theme.UI.TextStroke
	l.Parent = bb
	local a = Instance.new("TextLabel")
	a.Name = "Arrow"
	a.BackgroundTransparency = 1
	a.Position = UDim2.fromScale(0.3, 0.45)
	a.Size = UDim2.fromScale(0.4, 0.55)
	a.Font = Theme.UI.Font
	a.TextScaled = true
	a.Text = "▼"
	a.TextColor3 = color
	a.TextStrokeTransparency = 0
	a.TextStrokeColor3 = Theme.UI.TextStroke
	a.Parent = bb
	bb.Parent = p
	local rec = { part = p, gui = bb, label = l }
	arrows[key] = rec
	return rec
end

local function boothPos(): Vector3
	local world = workspace:FindFirstChild("World")
	local booth = world and world:FindFirstChild("UpgradeBooth")
	if booth and booth:IsA("Model") then
		return booth:GetPivot().Position
	end
	local v = Ctx.lay("UpgradeBooth", nil)
	return if typeof(v) == "Vector3" then v else Vector3.new(-18, 0, -22)
end

local function pilePos(): Vector3
	local c = Ctx.lay("Pile.Center", nil)
	if typeof(c) == "Vector3" then
		return c
	end
	return Vector3.new(-40, 0, -35)
end

local function showArrow(which: string?)
	for key, a in arrows do
		a.gui.Enabled = key == which
	end
end

-- Next goal (after the tutorial) ----------------------------------------------------------------------------------
local function nextGoal(s: any): string?
	local coins = num("KitCoins")
	local best: string? = nil
	local bestCost = math.huge
	if type(s.costs) == "table" then
		for id in NAMES do
			local cost = s.costs[id]
			if type(cost) == "number" and cost < bestCost then
				bestCost = cost
				best = id
			end
		end
	end
	if best and bestCost <= coins then
		local name = Content.Upgrades[NAMES[best]].Name
		return KitContent.format(KitContent.NextGoal.BuyNow, { name = name })
	end
	local speed = s.speed and tonumber(s.speed.level) or 1
	if speed < 5 then
		return FallMath.fill(Content.NextGoal.Deck, { 5, Content.Decks.Mid })
	elseif speed < 12 then
		return FallMath.fill(Content.NextGoal.Deck, { 12, Content.Decks.Top })
	end
	if best then
		local level = (s.upgrades and s.upgrades[best]) or 1
		local name = Content.Upgrades[NAMES[best]].Name .. " " .. FallMath.fill(Content.Upgrades.Level, level + 1)
		return FallMath.fill(Content.NextGoal.Upgrade, { Format.short(bestCost - coins), name })
	end
	return KitContent.NextGoal.Play
end

local function upgradable(s: any): boolean
	if type(s.costs) ~= "table" then
		return false
	end
	local coins = num("KitCoins")
	for _, c in s.costs do
		if type(c) == "number" and c <= coins then
			return true
		end
	end
	return false
end

local function waiting(): boolean
	return gate.wait == true
end

local function update()
	local s = Ctx.state
	if type(s) ~= "table" then
		return
	end
	local tut = tonumber(s.tutorial) or 0
	local carry = num("Carry")
	local deck = num("Deck")
	local sliding = num("SlideDeck") > 0
	-- DROP label
	if deck > 0 and carry > 0 then
		if gate.wait then
			Hud.setDropMode("wait")
		elseif gate.gate then
			Hud.setDropMode("now")
		else
			Hud.setDropMode(nil)
		end
	else
		Hud.setDropMode(nil)
		if carry == 0 then
			gate.gate = false
			gate.wait = false
		end
	end
	if introOpen then
		Hud.setObjective(nil)
		showArrow(nil)
		return
	end
	-- Objective + arrows
	local text: string? = nil
	local color = Theme.Colors.Flash
	local arrow: string? = nil
	if sliding then
		text = if tut < 4 then O.Slide else nil
	elseif tut < 4 then
		if deck > 0 then
			if waiting() then
				text = if tut >= 1 then O.WaitLinedUp else O.Wait
				color = Theme.Colors.Gold
			else
				text = O.HoldDrop
				color = Theme.Colors.Gold
			end
		elseif carry > 0 then
			text = O.Climb
			arrow = "Deck"
		elseif tut >= 1 and s.upgrades and s.upgrades.ballValue == 1 and type(s.costs) == "table" and type(s.costs.ballValue) == "number" and num("KitCoins") >= s.costs.ballValue then
			text = O.BuyFirst
			color = Theme.Colors.Gold
			arrow = "Booth"
		else
			text = O.GrabBall
			arrow = "Pile"
		end
	else
		local jackpots = s.stats and tonumber(s.stats.jackpots) or 0
		if jackpots >= 1 and not tipsShown.spent and upgradable(s) then
			text = O.SpendJackpot
			color = Theme.Colors.Gold
		elseif deck > 0 and not tipsShown.waitLined then
			text = O.WaitLinedUp
		else
			text = nextGoal(s)
		end
		if carry == 0 and deck == 0 and (s.stats and tonumber(s.stats.drops) or 0) < 1 then
			arrow = "Pile"
		end
	end
	Hud.setObjective(text, color)
	showArrow(arrow)
	-- The guaranteed trip: the cup's distance from the ring lane.
	local cg = cupGui
	if cg then
		local laneX = Machine.ringLaneX()
		if tut == 3 and deck > 0 and waiting() and laneX then
			local cx = Machine.cupX()
			local d = laneX - cx
			cg.Visible = true
			cg.Text = (if d < 0 then "◀ " else "") .. Format.short(math.floor(math.abs(d) + 0.5)) .. (if d >= 0 then " ▶" else "")
			cg.TextColor3 = if math.abs(d) < 6 then Theme.Colors.Gold else Theme.Colors.Flash
		else
			cg.Visible = false
		end
	end
end

-- Intro card ------------------------------------------------------------------------------------------------------
local function intro()
	local I = Content.Intro
	local gui = Widgets.screen("MBDIntro", 30, true)
	introOpen = true
	local dim = Instance.new("TextButton")
	dim.Name = "Skip"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Theme.UI.PanelColor
	dim.BackgroundTransparency = 0.35
	dim.Parent = gui
	local card = Widgets.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.86, 0.6),
	})
	card.BackgroundColor3 = Theme.UI.PanelColor
	card.BackgroundTransparency = Theme.UI.PanelTransparency
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(720, 420)
	sc.Parent = card
	local title = Widgets.text(card, I.Title, {
		Position = UDim2.fromScale(0.05, 0.04),
		Size = UDim2.fromScale(0.9, 0.26),
		TextColor3 = Theme.Colors.Gold,
	}, { max = 72 })
	title.Font = Theme.UI.Font
	local lines: { TextLabel } = {}
	for i, line in I.Lines do
		local l = Widgets.text(card, line, {
			Position = UDim2.fromScale(0.05, 0.32 + (i - 1) * 0.17),
			Size = UDim2.fromScale(0.9, 0.15),
			TextColor3 = if i == 3 then Theme.Colors.Gold else Theme.Colors.Flash,
			Visible = false,
		}, { max = Theme.UI.TextSizes.Big - 8 })
		l.Font = Theme.UI.Font
		lines[i] = l
	end
	Widgets.text(card, I.Skip, {
		Position = UDim2.fromScale(0.05, 0.86),
		Size = UDim2.fromScale(0.9, 0.1),
	}, { body = true, max = Theme.UI.TextSizes.Small, color = Theme.Colors.TextDim })
	HudKit.pop(card, 1.15)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		introOpen = false
		gui:Destroy()
		Audio.play("Click", 1, 0.5)
		update()
	end
	dim.Activated:Connect(close)
	task.spawn(function()
		for i, l in lines do
			task.wait(0.6)
			if closed then
				return
			end
			l.Visible = true
			HudKit.pop(l, 1.2)
			Audio.play("Plink", FallMath.plinkPitch(i * 3), 0.5)
		end
		task.wait(6 - 0.6 * #lines)
		close()
	end)
end

function Tutorial.Start()
	local cg = Widgets.text(Hud.dropButton and Hud.dropButton.Parent or LocalPlayer:WaitForChild("PlayerGui"), "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(220, 40),
		Visible = false,
	}, { max = Theme.UI.TextSizes.Big - 4 })
	cg.Font = Theme.UI.Font
	cupGui = cg

	local pile = makeArrow("Pile", O.GrabBall, Theme.Colors.Stairs)
	pile.part.Position = pilePos() + Vector3.new(0, 16, 0)
	local deckArrow = makeArrow("Deck", O.Climb, Theme.Colors.Stairs)
	deckArrow.part.Position = Vector3.new(-58, Ctx.deckTop(1) + 9, Ctx.deckZ(1))
	local booth = makeArrow("Booth", O.BuyFirst, Theme.Colors.Gold)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if world then
			world:WaitForChild("UpgradeBooth", 30)
		end
		booth.part.Position = boothPos() + Vector3.new(0, 14, 0)
	end)
	booth.part.Position = boothPos() + Vector3.new(0, 14, 0)

	Ctx.on("GE:Tutorial", function(p: any)
		if type(p) ~= "table" then
			return
		end
		gate.step = tonumber(p.step) or gate.step
		gate.gate = p.gate == true
		gate.wait = p.wait == true
		update()
	end)
	Ctx.on("State", function()
		update()
	end)
	Ctx.on("Sliding", function(on: boolean)
		local s = Ctx.state
		if on and type(s) == "table" and (tonumber(s.tutorial) or 0) < 2 then
			Feedback.toast(O.Slide, "info")
		end
	end)
	Balls.on("Gold", function(_b: any, _ev: any, own: boolean)
		local s = Ctx.state
		if own and not tipsShown.gold and type(s) == "table" and (tonumber(s.tutorial) or 0) < 4 then
			tipsShown.gold = true
			task.delay(1.2, function()
				Feedback.toast(O.GoldTip, "gold", 3)
			end)
		end
	end)
	Ctx.on("OpenUpgrades", function()
		tipsShown.spent = true
	end)
	LocalPlayer:GetAttributeChangedSignal("Deck"):Connect(function()
		if num("Deck") == 0 then
			local s = Ctx.state
			if type(s) == "table" and (tonumber(s.tutorial) or 0) >= 4 and gate.step >= 0 then
				tipsShown.waitLined = true
			end
		end
	end)

	-- Intro on first join, else a welcome back.
	task.spawn(function()
		local t0 = os.clock()
		while type(Ctx.state) ~= "table" and os.clock() - t0 < 20 do
			task.wait(0.25)
		end
		local s = Ctx.state
		if type(s) == "table" and (tonumber(s.tutorial) or 0) == 0 and (s.stats and tonumber(s.stats.drops) or 0) == 0 then
			intro()
		elseif type(s) == "table" then
			Feedback.toast(FallMath.fill(Content.Intro.WelcomeBack, Format.name(LocalPlayer.DisplayName, 12)), "good", 3)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			update()
		end
		-- Bounce the visible arrow.
		for _, a in arrows do
			if a.gui.Enabled then
				a.gui.StudsOffsetWorldSpace = Vector3.new(0, math.abs(math.sin(os.clock() * 4)) * 1.5, 0)
			end
		end
	end)
end

return Tutorial
