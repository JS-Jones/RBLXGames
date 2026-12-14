--!strict
--[[
	Draft: the card-draft screen (style.md "Card-draft screen", GDD §8; both sides at once, 10 s).
	Opens on the own GameEvent `draft { round, endsAt, offer { ids }, stacks }`; closes when MatchPhase leaves Draft.
	- Title "ROUND 3 DRAFT" + "PICK A CARD" / "PICK AN UPGRADE", a 10-s bar (white, LaserRed at <= 3 s).
	- 3 (or 4) cards centred (220 x 300 desktop, 150 x 210 phone): deal face-down 0.08 s apart, flip at 0.3 s
	  (Legendary: a 0.3 s pause + rays), rarity frame / glow / shine, "x1 → x2" / NEW / MAXED badge.
	- Hover / tap lifts the card; a pick sends the intent `DraftPick(id)` (server validates), the card stamps to the
	  centre and the others fall away; "Waiting for the others...". Keys 1-4 pick too; a gamepad selects the cards.
	- `picked { id, auto }`: an auto pick shows "Too slow! Random pick: Name" + the AUTO-PICKED card.
	- Owned cards as 36 px chips along the bottom.
	Draft.Start()   Draft.isOpen(): boolean
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)
local CardArt = require(script.Parent.CardArt)

local Draft = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local D = UI.Draft
local C = Theme.Colors

local screen: ScreenGui? = nil
local open: Map? = nil -- the current draft session
local seenHint = false

local function small(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500
end

function Draft.isOpen(): boolean
	return open ~= nil
end

local function close(instant: boolean?)
	local s = open
	if not s then
		return
	end
	open = nil
	for _, c in s.conns do
		c:Disconnect()
	end
	local root: Frame = s.root
	if instant then
		root:Destroy()
		return
	end
	Style.tween(root, 0.25, { Position = UDim2.fromScale(0, -0.06) })
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			Style.tween(d, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			Style.tween(d, 0.25, { BackgroundTransparency = 1 })
		end
	end
	local dim = s.dim :: Frame
	Style.tween(dim, 0.25, { BackgroundTransparency = 1 })
	task.delay(0.3, function()
		root:Destroy()
	end)
end

local function rays(parent: GuiObject, color: Color3)
	local holder = Instance.new("Frame")
	holder.Name = "Rays"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(2.2, 2.2)
	holder.ZIndex = 0
	holder.Parent = parent
	for i = 1, 10 do
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.new(0.06, 0, 1, 0)
		r.BackgroundColor3 = color
		r.BackgroundTransparency = 0.35
		r.BorderSizePixel = 0
		r.Rotation = i * 18
		r.ZIndex = 0
		r.Parent = holder
		Style.tween(r, 2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Style.tween(holder, 2, { Rotation = 60 }, Enum.EasingStyle.Linear)
	-- 8 sparkles
	for _ = 1, 8 do
		local sp = Instance.new("Frame")
		sp.AnchorPoint = Vector2.new(0.5, 0.5)
		sp.Position = UDim2.fromScale(math.random(), math.random())
		sp.Size = UDim2.fromOffset(8, 8)
		sp.BackgroundColor3 = C.EmberLight or C.White
		sp.BorderSizePixel = 0
		sp.Rotation = 45
		sp.ZIndex = 8
		sp.Parent = parent
		Style.tween(sp, 1.2 + math.random() * 0.6, {
			Position = UDim2.fromScale(math.random(), -0.1),
			BackgroundTransparency = 1,
		})
		task.delay(2, function()
			sp:Destroy()
		end)
	end
	task.delay(2.1, function()
		holder:Destroy()
	end)
end

local function shineLoop(shine: Frame?)
	if not shine then
		return
	end
	task.spawn(function()
		while shine.Parent do
			shine.Position = UDim2.fromScale(-0.4, -0.3)
			Style.tween(shine, 0.9, { Position = UDim2.fromScale(1.3, -0.3) }, Enum.EasingStyle.Sine)
			task.wait(2.2)
		end
	end)
end

local function openDraft(data: Map)
	local gui = screen
	if not gui then
		return
	end
	local offer = data.offer
	if type(offer) ~= "table" or #offer == 0 then
		return
	end
	close(true)
	local stacks: { [string]: number } = if type(data.stacks) == "table" then data.stacks else {}
	local turret = Ctx.isTurret()
	local round = tonumber(data.round) or Ctx.round()
	local endsAt = tonumber(data.endsAt) or (Ctx.now() + 10)
	local total = math.max(1, endsAt - Ctx.now())
	local phone = small()
	local size = if phone then D.CardSizeMobile else D.CardSize
	local gap = if phone then 12 else D.Gap

	local root = Instance.new("Frame")
	root.Name = "Draft"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BackgroundColor3 = C.Ink
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = root
	Style.tween(dim, 0.3, { BackgroundTransparency = 0.45 })

	local session: Map = { root = root, dim = dim, conns = {}, picked = nil, cards = {}, turret = turret }
	open = session

	-- title + timer bar
	local titleY = if phone then 0.04 else 0.1
	local title = Style.text(root, string.format(Content.Draft.Round, math.max(round, 1)), {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, titleY),
		Size = UDim2.new(0.8, 0, 0, if phone then 30 else 48),
		TextColor3 = if turret then UI.TurretSide else UI.Primary,
	}, UI.Font, if phone then 30 else 44)
	Style.pop(title)
	local sub = Style.text(root, if turret then Content.Draft.TitleTurret else Content.Draft.TitlePigeon, {
		Name = "Sub",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, titleY, if phone then 30 else 50),
		Size = UDim2.new(0.8, 0, 0, if phone then 22 else 34),
	}, UI.Font, if phone then 22 else 32)
	local hint = Style.text(root, if seenHint then Content.Draft.Sub else Content.Hints.Draft, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, titleY, if phone then 52 else 86),
		Size = UDim2.new(0.8, 0, 0, if phone then 16 else 24),
		TextColor3 = C.LoafGold,
	}, UI.FontBody, if phone then 16 else 22)
	seenHint = true
	local barBack = Instance.new("Frame")
	barBack.Name = "TimerBar"
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.new(0.5, 0, titleY, if phone then 72 else 116)
	barBack.Size = UDim2.new(0, math.min(520, #offer * (size.X + gap)), 0, if phone then 6 else 10)
	barBack.BackgroundColor3 = C.Ink
	barBack.BorderSizePixel = 0
	Style.round(barBack)
	barBack.Parent = root
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = D.TimerBar
	fill.BorderSizePixel = 0
	Style.round(fill)
	fill.Parent = barBack
	local timeLabel = Style.text(barBack, "", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 8, 0.5, 0),
		Size = UDim2.fromOffset(40, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, UI.Font, 26)

	-- cards
	local n = #offer
	local cardsY = if phone then 0.58 else 0.54
	local rowW = n * size.X + (n - 1) * gap
	local pickedLabel: TextLabel? = nil

	local function pick(i: number, fromServer: boolean?)
		if session.picked or open ~= session then
			return
		end
		local entry = session.cards[i]
		if not entry then
			return
		end
		session.picked = entry.id
		if not fromServer then
			Ctx.fire("DraftPick", entry.id)
		end
		Ctx.sound("CardPick", { volume = 0.6 })
		Ctx.emit("DraftPicked", entry.id)
		for j, e in session.cards do
			local r: Frame = e.root
			if j == i then
				r.ZIndex = 10
				Style.tween(r, 0.3, { Position = UDim2.fromScale(0.5, cardsY) }, Enum.EasingStyle.Back)
				Style.tween(e.parts.scale, 0.3, { Scale = 1.12 }, Enum.EasingStyle.Back)
				local stamp = Style.stamp(r, Content.Buttons.Picked, C.White, if turret then UI.TurretSide else UI.Primary, {
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1.1, 0.2),
				})
				stamp.ZIndex = 30
			else
				Style.tween(r, 0.45, { Position = r.Position + UDim2.fromScale(0, 0.7), Rotation = (j - i) * 12 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end
		local w = Style.text(root, Content.Draft.WaitingOthers, {
			Name = "Waiting",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, cardsY, size.Y * 0.62 + 10),
			Size = UDim2.new(0.6, 0, 0, if phone then 20 else 28),
			TextColor3 = UI.TextDim,
		}, UI.FontBody, 24)
		pickedLabel = w
	end

	for i, id in offer do
		if type(id) ~= "string" then
			continue
		end
		local card = HudMath.card(Content, id, Ctx.Cards)
		local have = tonumber(stacks[id]) or tonumber(stacks[HudMath.canon(id)]) or 0
		local x = -rowW / 2 + (i - 1) * (size.X + gap) + size.X / 2
		local home = UDim2.new(0.5, x, cardsY, 0)
		local cardRoot, parts = CardArt.card(root, card, {
			Position = UDim2.new(0.5, x, 1.4, 0),
			Size = UDim2.fromOffset(size.X, size.Y),
			Rotation = -8,
		})
		local badgeText, kind = HudMath.stackBadge(Content, have, card.max)
		parts.badgeText.Text = badgeText
		parts.badge.BackgroundColor3 = if kind == "new" then C.LoafGold elseif kind == "max" then C.PanelNavyDark or C.Ink else C.Ink
		parts.badgeText.TextColor3 = if kind == "new" then C.Ink else C.White
		parts.badgeText.TextStrokeTransparency = if kind == "new" then 1 else 0
		if have > 0 then
			parts.effect.Text = card.stackText
		end
		-- key hint (desktop)
		if not Ctx.touch() then
			local kh = Style.text(cardRoot, tostring(i), {
				Name = "Key",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 1.06),
				Size = UDim2.fromOffset(28, 22),
				TextColor3 = UI.TextDim,
			}, UI.FontBody, 20)
			kh.ZIndex = 2
		end
		local btn = Style.button(cardRoot, {
			Name = "Pick",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 12,
			Selectable = true,
		})
		local entry = { id = id, root = cardRoot, parts = parts, home = home, card = card }
		session.cards[i] = entry
		btn.MouseEnter:Connect(function()
			if not session.picked then
				Style.tween(cardRoot, 0.12, { Position = home - UDim2.fromOffset(0, D.HoverLift) })
				Style.tween(parts.scale, 0.12, { Scale = D.HoverScale })
				Ctx.sound("Hover", { volume = 0.25 })
			end
		end)
		btn.MouseLeave:Connect(function()
			if not session.picked then
				Style.tween(cardRoot, 0.12, { Position = home })
				Style.tween(parts.scale, 0.12, { Scale = 1 })
			end
		end)
		btn.Activated:Connect(function()
			pick(i)
		end)
		-- deal: fly in face-down, staggered, then flip
		local legendary = card.rarity == "Legendary"
		task.delay((i - 1) * D.DealStagger, function()
			if open ~= session then
				return
			end
			Style.tween(cardRoot, 0.28, { Position = home, Rotation = 0 }, Enum.EasingStyle.Back)
			Ctx.sound("CardDeal", { volume = 0.35, pitch = 1 + i * 0.05 })
			task.delay(D.FlipTime + (if legendary then D.LegendaryPause else 0), function()
				if open ~= session or not cardRoot.Parent then
					return
				end
				-- flip: squash X, swap faces, expand
				local sc = parts.scale :: UIScale
				local t = Style.tween(cardRoot, 0.09, { Size = UDim2.fromOffset(4, size.Y) })
				t.Completed:Wait()
				parts.back.Visible = false
				Style.tween(cardRoot, 0.12, { Size = UDim2.fromOffset(size.X, size.Y) }, Enum.EasingStyle.Back)
				if legendary then
					rays(cardRoot, parts.rarityColor)
					Ctx.sound("Legendary", { volume = 0.7 })
					sc.Scale = 1.15
					Style.tween(sc, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
				elseif card.rarity == "Epic" then
					Ctx.sound("CardFlipEpic", { volume = 0.5 })
				else
					Ctx.sound("CardFlip", { volume = 0.4 })
				end
				shineLoop(parts.shine)
			end)
		end)
	end

	-- owned chips along the bottom
	local chips = HudMath.chips(Content, stacks, Ctx.Cards)
	if #chips > 0 then
		local row = Instance.new("Frame")
		row.Name = "Owned"
		row.BackgroundTransparency = 1
		row.AnchorPoint = Vector2.new(0.5, 1)
		row.Position = UDim2.new(0.5, 0, 1, if phone then -6 else -24)
		row.Size = UDim2.new(0.9, 0, 0, D.OwnedChip)
		row.Parent = root
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.HorizontalAlignment = Enum.HorizontalAlignment.Center
		l.Padding = UDim.new(0, 8)
		l.Parent = row
		for i, c in chips do
			CardArt.chip(row, c, c.n, { LayoutOrder = i })
		end
	end

	-- keys 1-4 + gamepad selection
	table.insert(session.conns, UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp then
			return
		end
		local map = {
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
		}
		local k = map[input.KeyCode]
		if k then
			pick(k)
		end
	end))
	if UserInputService.GamepadEnabled then
		task.delay(0.5, function()
			local first = session.cards[1]
			local b = first and first.root:FindFirstChild("Pick")
			if open == session and b and b:IsA("GuiObject") then
				GuiService.SelectedObject = b
			end
		end)
	end

	-- timer
	local lastWhole = -1
	table.insert(session.conns, RunService.RenderStepped:Connect(function()
		local left = endsAt - Ctx.now()
		fill.Size = UDim2.fromScale(math.clamp(left / total, 0, 1), 1)
		local warn = left <= D.TimerWarnAt
		fill.BackgroundColor3 = if warn then D.TimerWarn else D.TimerBar
		local whole = math.max(0, math.ceil(left))
		if whole ~= lastWhole then
			lastWhole = whole
			timeLabel.Text = string.format(Content.Draft.Timer, whole)
			timeLabel.TextColor3 = if warn then D.TimerWarn else C.White
			if warn and whole > 0 and not session.picked then
				Ctx.sound("Tick", { volume = 0.35 })
				Style.pop(timeLabel)
			end
		end
		if left < -2 then
			close()
		end
	end))
	session.title = title
	session.sub = sub
	session.hint = hint
	session.pickedLabel = function()
		return pickedLabel
	end
	session.pick = pick
end

local function onPicked(data: Map)
	local s = open
	local id = data.id
	if type(id) ~= "string" then
		return
	end
	local name = HudMath.card(Content, id, Ctx.Cards).name
	if data.auto == true then
		local fx = Ctx.kit.fx
		if fx then
			fx.toast(string.format(Content.Draft.AutoPicked, name), "info", 2.6)
		end
		if s and not s.picked then
			for i, e in s.cards do
				if e.id == id then
					s.pick(i, true)
					break
				end
			end
		end
	elseif s and not s.picked then
		-- the server confirmed a pick we did not see locally (e.g. another device): show it
		for i, e in s.cards do
			if e.id == id then
				s.pick(i, true)
				break
			end
		end
	end
end

function Draft.Start()
	screen = Style.screen("DSPDraft", 12, true)
	Ctx.on("GE:draft", openDraft)
	Ctx.on("GE:picked", onPicked)
	workspace:GetAttributeChangedSignal("MatchPhase"):Connect(function()
		if open and workspace:GetAttribute("MatchPhase") ~= "Draft" then
			close()
		end
	end)
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(function()
		if open and workspace:GetAttribute("KitPhase") ~= "Playing" then
			close()
		end
	end)
end

return Draft
