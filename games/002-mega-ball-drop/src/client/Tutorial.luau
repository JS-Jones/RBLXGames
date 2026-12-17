--!strict
--[[
	Tutorial: the intro card, the always-visible objective line, floating world arrows and the DROP button's
	"WAIT..." / "NOW!" label for the trip 1-2 gate (rev 4, contract §8). The gate is predicted locally with the server's
	rule: NOW when your line is within Tutorial.GateLane of Golden's arrival x (and, on trip 2, the cup isn't dashing),
	or GateCap s after you first press DROP; it ends when your first ball appears. A GameEvent Tutorial { step, gate?,
	wait? } overrides it if the server sends those fields. Trip 3+: one-time hints by stats.drops (3: pour on a ring,
	5: train while you rest) and "Abilities are in the SHOP!" the first time you can afford Ring Slow.
	tutorial 0 = trip 1 next, 1 = trip 2 next, 2 = done. Patch 4: GameState.guide continues the chain (train Strength
	to 5 -> the Pile again -> open UPGRADES -> Supersize while affordable -> done) with the same overhead signs (Train
	over the Lift row, Supersize over the pad) and objective text; Guide draws the ground chevrons and the UPGRADES
	arrow. After it the objective becomes the next goal (an affordable upgrade, the next floor's Speed, then the
	cheapest upgrade); patch 5: the next floor reads "15M Tickets unlocks CLOUD NINE: 42%", and once the chain is
	"done" the objective line is hidden for good. The "Spend your jackpot! Try BUY MAX!" prompt is gone (owner patch 4).

	Tutorial.Start()
	Gate semantics used: wait == true -> "WAIT..."; wait == false and gate == true -> "NOW!"; otherwise the normal
	label. Both reset when your stack empties or you leave the deck.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Rail = require(script.Parent.Rail)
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
local G = Content.Guide or {} -- patch 4: the guide chain's words
local GUIDE_STEPS = { "pile", "train", "taste", "upgrades", "shape", "goals", "supersize" }
local GUIDE_ORDER: { [string]: number } = {}
for i, k in GUIDE_STEPS do
	GUIDE_ORDER[k] = i
end
GUIDE_ORDER.pile2 = GUIDE_ORDER.taste -- the same slot (an older save that already used the taste)

local Tutorial = {}

local gate = { step = -1, gate = false, wait = false, server = false, left = nil :: number?, leftAt = 0 }
local pressAt: number? = nil -- first DROP press this trip (the GateCap clock)
local firstBall = false -- your first ball of this trip appeared: the gate is over
local arrows: { [string]: { part: BasePart, gui: BillboardGui, label: TextLabel } } = {}
local tipsShown: { [string]: boolean } = {}
local introOpen = false
local sawGuide = false -- this session saw a guide step before "done" (the one-time "You're a pro now!")

local NAMES = { ballValue = "BallValue", pegBonus = "PegBonus", binPower = "BinPower", ringReach = "RingReach" }
local DONE = 2
local KitClient = require(Kit:WaitForChild("UI"):WaitForChild("Client")) :: any

-- The cheapest ability's price from the shop catalog (the server's prices, patch 4: raised); fallback 50K.
local function abilityFirst(): number
	local best = math.huge
	local ok, cat = pcall(KitClient.catalog)
	local list = if ok and type(cat) == "table" then (cat.items or cat) else nil
	if type(list) == "table" then
		for _, it in list do
			if type(it) == "table" and type(it.id) == "string" and string.sub(it.id, 1, 8) == "ability_" then
				local p = tonumber(it.price)
				if p and p < best then
					best = p
				end
			end
		end
	end
	return if best < math.huge then best else 50e3
end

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
-- The server's NextGoal (GameState.goal = { kind, id?, progress, target }; GDD §10 order). Sets goalAction for taps.
local goalAction: string? = nil
local function serverGoal(s: any): string?
	local g = s.goal
	if type(g) ~= "table" or type(g.kind) ~= "string" then
		return nil
	end
	local progress = tonumber(g.progress) or 0
	local target = math.max(1, tonumber(g.target) or 1)
	local pct = math.clamp(math.floor(100 * progress / target), 0, 99)
	local kind = g.kind
	if kind == "Upgrade" and type(g.id) == "string" and NAMES[g.id] then
		goalAction = "upgrades"
		local level = (s.upgrades and tonumber(s.upgrades[g.id]) or 1) + 1
		return FallMath.fill(Content.NextGoal.BuyUpgrade, { Content.Upgrades[NAMES[g.id]].Name, level })
	elseif kind == "Floor" then
		goalAction = nil
		-- rev 8: floors are bought with Tickets (target = the floor's Ticket cost; patch 5 fixed the stale Speed words)
		local f = tonumber(g.id) or ((tonumber(s.floorsOwned) or tonumber(s.topFloor) or 1) + 1)
		return FallMath.fill(Content.NextGoal.Floor, { Format.short(target), string.upper(Ctx.floorName(f)), pct })
	elseif kind == "Ability" and type(g.id) == "string" then
		goalAction = "shop"
		local name = Content.ShopItems[g.id] or Content.ShopItems["ability_" .. (string.match(g.id, "^ab_(.+)$") or g.id)] or g.id
		return FallMath.fill(Content.NextGoal.Ability, { name, pct })
	elseif kind == "Supersize" then
		goalAction = "supersize"
		return FallMath.fill(Content.NextGoal.Supersize, { Format.short(math.min(progress, target)), Format.short(target) })
	elseif kind == "Best" then
		goalAction = nil
		return FallMath.fill(Content.NextGoal.Best, Format.short(target))
	end
	return nil
end

-- unused since owner 2026-12-13 (tutorial text only); kept for the GOALS panel if it ever needs it
local function _nextGoal(s: any): string?
	local fromServer = serverGoal(s)
	if fromServer then
		return fromServer
	end
	goalAction = nil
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
	local top = tonumber(s.floorsOwned) or tonumber(s.topFloor) or 1
	local floors = Ctx.Config.Floors
	local nextF = type(floors) == "table" and floors[top + 1]
	local fcost = if type(nextF) == "table" then tonumber(s.nextFloorCost) or tonumber(nextF.Cost) else nil
	if fcost and fcost > coins then
		local pct = math.clamp(math.floor(100 * coins / math.max(1, fcost)), 0, 99)
		return FallMath.fill(Content.NextGoal.Floor, { Format.short(fcost), string.upper(Ctx.floorName(top + 1)), pct })
	end
	if best then
		local level = (s.upgrades and s.upgrades[best]) or 1
		local name = Content.Upgrades[NAMES[best]].Name .. " " .. FallMath.fill(Content.Upgrades.Level, level + 1)
		return FallMath.fill(Content.NextGoal.Upgrade, { Format.short(bestCost - coins), name })
	end
	return KitContent.NextGoal.Play
end

-- The server's gate rule, predicted: the rail within GateLane of Golden's x when a ball poured now arrives there;
-- trip 2 also waits for a free cup; GateCap s after the first press it opens anyway.
local function gateOpen(tut: number): boolean
	local cap = Ctx.cfg("Tutorial.GateCap", 10)
	if pressAt and os.clock() - pressAt >= cap then
		return true
	end
	local Motion = Ctx.Motion
	local x = Rail.x()
	if not Motion or not x then
		return true
	end
	local a = workspace:GetAttributes()
	local now = Ctx.now()
	local deck = num("Deck")
	local ok, res = pcall(function()
		local ringX = Motion.ringX(1, Motion.tau(a, now + Motion.arrive(deck, 1)))
		local laneOk = math.abs(x - ringX) <= Ctx.cfg("Tutorial.GateLane", 6)
		local cupFree = tut == 0 or not Motion.cupBusy(a, now)
		return laneOk and cupFree
	end)
	return ok and res == true
end

local function hint(key: string, text: string, kind: string?)
	if tipsShown[key] then
		return
	end
	tipsShown[key] = true
	Feedback.toast(text, kind or "gold", 3.5)
end

local function update()
	local s = Ctx.state
	if type(s) ~= "table" then
		return
	end
	local tut = tonumber(s.tutorial) or 0
	local carry = num("Carry")
	local deck = num("Deck")
	-- DROP label (trips 1-2 only)
	if deck > 0 and carry > 0 and tut < DONE and not firstBall then
		local open: boolean
		if gate.server then
			open = not gate.wait
		else
			open = gateOpen(tut)
		end
		gate.wait = not open
		-- Seconds left on the gate's cap: the server's `left` (counted down locally), else our own GateCap clock.
		local left: number? = nil
		if gate.left then
			left = math.max(0, gate.left - (os.clock() - gate.leftAt))
		elseif pressAt then
			left = math.max(0, Ctx.cfg("Tutorial.GateCap", 10) - (os.clock() - pressAt))
		end
		Hud.setDropMode(if open then "now" else "wait", left)
	else
		Hud.setDropMode(nil)
		gate.wait = false
		if carry == 0 then
			gate.gate = false
			gate.server = false
			gate.left = nil
			pressAt = nil
			firstBall = false
		end
	end
	if introOpen then
		Hud.setObjective(nil)
		showArrow(nil)
		return
	end
	-- Objective + arrows. Patch 4: the saved guide chain (GameState.guide) leads after the first drop:
	-- train Strength -> the Pile again -> open UPGRADES -> Supersize (only while affordable) -> done.
	local text: string? = nil
	local color = Theme.Colors.Flash
	local arrow: string? = nil
	local g = if type(s.guide) == "string" then s.guide else nil
	local guided = g ~= nil and g ~= "done" and g ~= "pile" and not (g == "supersize" and s.supersizeReady ~= true)
	if g ~= nil and g ~= "done" then
		sawGuide = true
	elseif g == "done" and sawGuide and not tipsShown.guideDone then
		tipsShown.guideDone = true
		Feedback.toast(G.Done or "", "gold", 3)
	end
	if tut < DONE or guided then
		if deck > 0 and carry > 0 then
			text = if gate.wait then O.PourOnRing else O.HoldDrop
			color = Theme.Colors.Gold
		elseif carry > 0 then
			text = O.ClimbLow
			arrow = if tut < DONE or g == "pile2" then "Deck" else nil
		elseif g == "train" then
			local lv = if type(s.strength) == "table" then tonumber(s.strength.level) or 1 else 1
			local need = Ctx.cfg("Tutorial.GuideStrength", 5)
			local prog = if G.TrainProgress then string.format(G.TrainProgress, math.min(lv, need)) else ""
			text = (G.Train or "") .. "  " .. prog
			color = (Theme.Stats and Theme.Stats.Strength) or Theme.Colors.Pink
			local st = LocalPlayer:GetAttribute("Station")
			arrow = if type(st) == "string" and st ~= "" then nil else "Train" -- "" = not training
			local tr = arrows.Train
			if tr then
				tr.label.Text = (G.Train or "") .. "\n" .. prog
			end
		elseif g == "upgrades" then
			text = G.Upgrades -- Guide draws the on-screen arrow at UPGRADES
			color = Theme.Colors.Gold
		elseif g == "shape" then
			text = G.Shape -- owner 2026-12-13: Guide points at SHOP; done once any shape beyond the ball is owned
			color = Theme.Colors.Gold
		elseif g == "goals" then
			text = G.Goals -- owner 2026-12-14: Guide points at GOALS -> MILESTONES -> CLAIM
			color = Theme.Colors.Gold
		elseif g == "supersize" then
			text = G.Supersize
			color = Theme.Colors.Gold
			arrow = "Supersize"
		elseif g == nil and tut >= 1 and s.upgrades and s.upgrades.ballValue == 1 and type(s.costs) == "table" and type(s.costs.ballValue) == "number" and num("KitCoins") >= s.costs.ballValue then
			text = O.BuyFirst
			color = Theme.Colors.Gold
			arrow = "Booth"
		elseif g == "taste" and carry == 0 and deck == 0 then
			text = G.Taste -- owner 2026-12-17: Guide points at the FREE RIDE button
			color = Theme.Colors.Gold
		elseif g == "pile2" then
			text = G.Pile2
			arrow = "Pile"
		else
			text = O.GrabBall
			arrow = "Pile"
		end
		local pa = arrows.Pile
		if pa then
			pa.label.Text = if g == "pile2" then (G.Pile2 or O.GrabBall) else O.GrabBall
		end
	else
		-- owner 2026-12-13: the line under the HYPE meter shows ONLY tutorial text (no "Buy Ball Value 9" style next
		-- goals). While the last step waits for the Supersize money it shows that progress; otherwise it is empty.
		if g == "supersize" then
			local cost = tonumber(s.supersizeCost)
			text = if cost and cost > 0
				then FallMath.fill(Content.NextGoal.Supersize, { Format.short(math.min(num("KitCoins"), cost)), Format.short(cost) })
				else G.Supersize
			color = Theme.Colors.Gold
		elseif g == nil and deck > 0 and not tipsShown.pourOnRing then
			text = O.PourOnRing
		else
			text = nil
		end
		local drops = s.stats and tonumber(s.stats.drops) or 0
		if drops >= 3 and drops < 5 and deck > 0 then
			hint("drops3", O.PourOnRing)
		elseif drops >= 5 and deck == 0 and carry == 0 then
			hint("drops5", O.TrainYard, "info")
		end
		if num("KitCoins") >= abilityFirst() and deck == 0 then
			hint("ability", O.AbilityShop)
		end
		if carry == 0 and deck == 0 and (s.stats and tonumber(s.stats.drops) or 0) < 1 then
			arrow = "Pile"
		end
	end
	-- owner 2026-12-14: the tutorial shows where you are ("3/6  Grab more Mega Balls!")
	local n = if g then GUIDE_ORDER[g] else nil
	if text and text ~= "" and n and G.Progress then
		text = string.format(G.Progress, n, #GUIDE_STEPS, text)
	end
	Hud.setObjective(text, color)
	showArrow(arrow)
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
	-- owner 2026-12-14: each finished tutorial step gets a short "done!" beat
	Ctx.on("GuideStepDone", function(_from: any, to: any)
		if to == "done" or to == nil then
			return
		end
		Feedback.toast("✓ " .. (G.StepDone or "Step done!"), "good", 2)
		Audio.play("Chime", 1.2, 0.6)
	end)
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
	-- Patch 4 guide chain signs: over the Strength stations (the Lift row's centre) and the Supersize pad
	local train = makeArrow("Train", G.Train or "", (Theme.Stats and Theme.Stats.Strength) or Theme.Colors.Pink)
	local lifts = Vector3.zero
	local nLift = 0
	for _, st in (Ctx.Layout.Stations or {}) :: { any } do
		if type(st) == "table" and st.kind == "Lift" and typeof(st.pos) == "Vector3" then
			lifts += st.pos
			nLift += 1
		end
	end
	train.part.Position = if nLift > 0 then lifts / nLift + Vector3.new(0, 14, 0) else Vector3.new(0, -500, 0)
	local ss = makeArrow("Supersize", G.Supersize or "", Theme.Colors.Gold)
	ss.part.Position = Vector3.new(0, -500, 0)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local pad = world and world:WaitForChild("SupersizePad", 60)
		if pad and pad:IsA("BasePart") then
			ss.part.Position = pad.Position + Vector3.new(0, 24, 0)
		end
	end)

	Ctx.on("GE:Tutorial", function(p: any)
		if type(p) ~= "table" then
			return
		end
		gate.step = tonumber(p.step) or gate.step
		if p.wait ~= nil or p.gate ~= nil then
			gate.server = true
			gate.gate = p.gate == true
			gate.wait = p.wait == true
			gate.left = tonumber(p.left)
			gate.leftAt = os.clock()
		end
		update()
	end)
	Ctx.on("State", function()
		update()
	end)
	Balls.on("Gold", function(_b: any, _ev: any, own: boolean)
		local s = Ctx.state
		if own and not tipsShown.gold and type(s) == "table" and (tonumber(s.tutorial) or 0) < DONE then
			tipsShown.gold = true
			task.delay(1.2, function()
				Feedback.toast(O.GoldTip, "gold", 3)
			end)
		end
	end)
	Ctx.on("DropHeld", function(on: boolean)
		if on and not pressAt then
			pressAt = os.clock()
		end
	end)
	Balls.on("Spawn", function(_b: any, own: boolean)
		if own then
			firstBall = true
		end
	end)
	Ctx.on("ObjectiveTap", function()
		local s = Ctx.state
		local g = type(s) == "table" and s.guide or nil
		if g == "upgrades" then
			Ctx.emit("OpenUpgrades") -- patch 4: tapping "Open UPGRADES!" does it
			return
		elseif g == "supersize" and s.supersizeReady == true then
			Ctx.emit("OpenSupersize")
			return
		end
		local tut = type(s) == "table" and tonumber(s.tutorial) or 0
		if tut < DONE then
			return
		end
		if goalAction == "upgrades" then
			Ctx.emit("OpenUpgrades")
		elseif goalAction == "shop" then
			Ctx.emit("OpenShop", "ability")
		elseif goalAction == "supersize" then
			Ctx.emit("OpenSupersize")
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("Deck"):Connect(function()
		if num("Deck") == 0 then
			local s = Ctx.state
			if type(s) == "table" and (tonumber(s.tutorial) or 0) >= DONE then
				tipsShown.pourOnRing = true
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
