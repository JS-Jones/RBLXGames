--!strict
--[[
	UI/Mail: person-to-person mail on the HUD (U3; contract §5.4, style.md "Letter card", "Markers").
	  Tube       the HUD envelopes get the destination town's stripe; tap one to see its letter card
	  Red target the compass's SealRed diamond points at the nearest tube letter's window (Layout sill), "Granny Pip 640";
	             with the gold buyer it lights ON THE WAY + (Compass)
	  Par        Hud.setLineProvider: "Par" / "ParMissed" + seconds for the HUD's par chip while you carry a letter
	  Board      perched at a Post Board: 3 letter cards (town stripe, the TOWN, To, pay, STORY / PARCEL / NEW STORY! tags,
	             the x2 coin badge when that town buys this town's goods: FULL DELIVERY; the card adds "Bring Crusts too") and
	             Gus's upgrades button; tap a card for the letter card (TAKE / CLOSE)
	  Card       Paper card: seal, "To: Granny Pip, Crumbsby", her window, pay, parcel line, TAKE / RETURN / CLOSE
	  Toasts     delivered (on time / late, parcel, reply), tube full, return lock
	State comes from GameEvent "mail" { tube, board, offers, arcs, locks } and GameSync on start. Intents only:
	TakeLetter(slot), ReturnLetter(tube).
	Stealing (4B) a letter caught from someone else's tube sits CROOKED and crumpled in yours, with a grey seal, and its
	           card says NOT YOURS / postage only; delivering it toasts "Delivered (not yours)". Your own letter
	           knocked out: the red target jumps to it ("CATCH IT!", View/LooseView.myLetter); then one toast says
	           what happened (got it back / NAME grabbed your letter / lost) and, for a story letter, where its
	           Second Copy waits. A Second Copy on the board is a battered card with a crosser SECOND COPY stamp.
	Mail.Start(gui, hud, compass, trade, upgrades)   Mail.state(): table   Mail.open(letter, opts)
]]
local Players = (require(script.Parent.Ctx) :: any).Players
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = (require(script.Parent.Ctx) :: any).RunService

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local MailMath = require(script.Parent.MailMath)
local LooseView = require(script.Parent.Parent.View.LooseView)
local Who = require(script.Parent.Parent.View.Who)
local TargetView = require(script.Parent.Parent.View.TargetView)
local HudMath = require(script.Parent.HudMath)

local Mail = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors

local state: { [string]: any } = { tube = {}, offers = nil, board = nil, arcs = {}, locks = {} }
function Mail.state(): { [string]: any }
	return state
end

local function recipient(id: string?): string
	return if id and Content.Recipients[id] then Content.Recipients[id].Name else (id or "")
end
local function townName(id: string?): string
	if id == "Roost" then
		return Content.Places.RoostRow.Name
	end
	return if id and Content.Towns[id] then Content.Towns[id].Name else (id or "")
end
local function goodName(id: string?): string
	return if id and Content.Goods[id] then Content.Goods[id].Name else (id or "")
end
local function spotName(id: string?): string
	return if id and Content.Recipients[id] then Content.Recipients[id].Spot else ""
end
local NAMES = { recipient = recipient, town = townName, good = goodName, spot = spotName, fmt = Ctx.fmt, Board = Content.Board }

local function townColor(id: string?): Color3
	local T = id and Theme.Towns[id]
	return if T then T.Roof else C.PostBlue
end

function Mail.sill(to: string): Vector3?
	local L = Ctx.layout()
	local r = L and L.Recipients and L.Recipients[to]
	return if r and typeof(r.sill) == "Vector3" then r.sill else nil
end

local function remote(name: string): RemoteEvent?
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	local e = r and r:FindFirstChild(name)
	return if e and e:IsA("RemoteEvent") then e else nil
end

local function toast(text: string, kind: string?)
	local ok, F = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	if ok and F and F.screen then
		pcall(F.toast, text, kind)
	end
end

-- FULL DELIVERY (decision 42): this letter's town buys what the board's town makes (bring both: x2)
local MarketMod: any = false
local function fullGood(letterTown: string?, here: string?): string?
	if not (letterTown and here) or letterTown == here then
		return nil
	end
	if MarketMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Shared:WaitForChild("Market", 5) :: any)
		end)
		MarketMod = if ok and type(m) == "table" then m else nil
	end
	local M = MarketMod
	if not M then
		return nil
	end
	local okG, g = pcall(M.makes, here)
	local okW, w = pcall(M.wanted, letterTown, g)
	return if okG and okW and w == true and type(g) == "string" then g else nil
end

-- the letter card -------------------------------------------------------------------------------------------------------
local card: Frame? = nil
local cardLabels: { [string]: TextLabel } = {}
local cardStripe: Frame? = nil
local cardButtons: { [string]: TextButton } = {}
local cardAction: { kind: string, n: number }? = nil

function Mail.close()
	if card then
		(card :: Frame).Visible = false
	end
	cardAction = nil
end

-- opts = { take = slot? , tube = index? }
function Mail.open(l: any, opts: { [string]: any })
	local c = card
	if not c or type(l) ~= "table" then
		return
	end
	local v = MailMath.card(l, NAMES)
	cardLabels.Tag.Text = (v.tag or "") .. (if l.second and Content.SecondCopy and Content.SecondCopy.Sub then " " .. Content.SecondCopy.Sub else "")
	cardLabels.Tag.Visible = v.tag ~= nil
	cardLabels.To.Text = v.to
	cardLabels.Place.Text = v.place
	cardLabels.From.Text = v.from
	local here = string.match(Ctx.str("PerchAt"), "^(%w+)%.")
	local fg = fullGood(l.town, here)
	cardLabels.Pay.Text = v.pay .. (if v.parcel then "\n" .. v.parcel elseif fg then "\n" .. Ctx.fmt(Content.Board.FullLine, { good = goodName(fg) }) else "")
	if cardStripe then
		cardStripe.BackgroundColor3 = townColor(l.town)
	end
	local take = opts.take
	local tube = opts.tube
	local perchBoard = string.match(Ctx.str("PerchAt"), "%.Board$") ~= nil
	cardButtons.Take.Visible = take ~= nil
	cardButtons.Return.Visible = tube ~= nil and perchBoard and l.kind ~= "intro"
	cardAction = if take then { kind = "take", n = take } elseif tube then { kind = "return", n = tube } else nil
	c.Visible = true
	Ctx.emit("cardOpen", {})
	Style.pop(c, 1.08)
end

local function buildCard(gui: ScreenGui)
	local LC = UI.LetterCard
	local c = Style.panel(gui, "LetterCard", { color = LC.Paper })
	c.Visible = false
	c.ZIndex = 30
	c.AnchorPoint = Vector2.new(0, 0.5)
	c.Position = UDim2.new(0, 12, 0.5, 0)
	c.Size = UDim2.new(0.55, 0, 0.9, 0)
	local cons = Instance.new("UISizeConstraint")
	cons.MaxSize = Vector2.new(LC.Size.X * 1.4, LC.Size.Y * 1.6)
	cons.Parent = c
	local stripe = Instance.new("Frame")
	stripe.Name = "Stripe"
	stripe.BorderSizePixel = 0
	stripe.Size = UDim2.new(1, 0, 0, LC.StripeHeight)
	stripe.ZIndex = 31
	Style.round(stripe)
	stripe.Parent = c
	cardStripe = stripe
	local seal = Instance.new("Frame")
	seal.Name = "Seal"
	seal.BackgroundColor3 = LC.Seal
	seal.AnchorPoint = Vector2.new(1, 0)
	seal.Position = UDim2.new(1, -10, 0, LC.StripeHeight + 6)
	seal.Size = UDim2.fromOffset(34, 34)
	seal.ZIndex = 32
	Style.round(seal, 0.5)
	Style.stroke(seal, C.Ink, 2)
	seal.Parent = c
	local function line(name: string, y: number, h: number, letterFont: boolean, max: number): TextLabel
		local l = Style.text(c, name, "", { z = 32, max = max, size = UDim2.new(0.8, 0, h, 0), pos = UDim2.new(0.05, 0, y, 0), align = Enum.TextXAlignment.Left })
		if letterFont then
			l.Font = UI.FontLetter
		end
		l.TextColor3 = LC.Text
		cardLabels[name] = l
		return l
	end
	line("Tag", 0.08, 0.1, false, 20).TextColor3 = LC.Seal
	line("To", 0.18, 0.16, true, UI.TextSizes.Letter)
	line("Place", 0.34, 0.1, true, 24)
	line("From", 0.45, 0.1, true, 24)
	local pay = line("Pay", 0.56, 0.18, false, 22)
	pay.TextWrapped = true
	local function btn(name: string, text: string, color: Color3, textColor: Color3, x: number): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.BackgroundColor3 = color
		b.Position = UDim2.new(x, 0, 0.78, 0)
		b.Size = UDim2.new(0.28, 0, 0.18, 0)
		b.Font = UI.Font
		b.Text = text
		b.TextScaled = true
		b.TextColor3 = textColor
		b.ZIndex = 33
		Style.round(b, 0.25)
		Style.stroke(b, C.Ink, 2)
		local mc = Instance.new("UISizeConstraint")
		mc.MinSize = Vector2.new(UI.MinTouch * 1.5, UI.MinTouch)
		mc.Parent = b
		b.Parent = c
		cardButtons[name] = b
		return b
	end
	btn("Take", Content.Buttons.Take, UI.Buy, UI.BuyText, 0.04).Activated:Connect(function()
		local a = cardAction
		local r = remote("TakeLetter")
		if a and a.kind == "take" and r then
			r:FireServer(a.n)
		end
		Mail.close()
	end)
	btn("Return", Content.Buttons.Return, C.Cream, C.Ink, 0.36).Activated:Connect(function()
		local a = cardAction
		local r = remote("ReturnLetter")
		if a and a.kind == "return" and r then
			r:FireServer(a.n)
		end
		Mail.close()
	end)
	btn("Close", Content.Buttons.Close, C.White, C.Ink, 0.68).Activated:Connect(Mail.close)
	card = c
end

-- the Post Board view (inside the Perch panel) -----------------------------------------------------------------------------
local boardCards: { { b: TextButton, stripe: Frame, to: TextLabel, town: TextLabel, pay: TextLabel, tag: TextLabel, x2: Frame, second: TextLabel } } = {}
local boardTown: string? = nil


local function buildBoard(body: Frame, upgrades: any): Frame
	local f = Instance.new("Frame")
	f.Name = "Board"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = body
	for i = 1, 3 do
		local b = Instance.new("TextButton")
		b.Name = "Card" .. i
		b.Text = ""
		b.BackgroundColor3 = C.Cream
		b.Position = UDim2.fromScale((i - 1) * 0.265, 0)
		b.Size = UDim2.fromScale(0.25, 1)
		b.ZIndex = 3
		Style.round(b, 0.12)
		Style.stroke(b, C.Ink, 2)
		b.Parent = f
		local stripe = Instance.new("Frame")
		stripe.BorderSizePixel = 0
		stripe.Size = UDim2.fromScale(1, 0.14)
		stripe.ZIndex = 4
		stripe.Parent = b
		-- the town is what you decide by (where you fly), so it gets the biggest line; then who, then the pay
		local tag = Style.text(b, "Tag", "", { z = 5, max = 14, color = UI.LetterCard.Seal, size = UDim2.fromScale(0.7, 0.18), pos = UDim2.fromScale(0.03, 0.15) })
		local town = Style.text(b, "Town", "", { z = 5, max = 20, size = UDim2.fromScale(0.94, 0.26), pos = UDim2.fromScale(0.03, 0.32) })
		local to = Style.text(b, "To", "", { z = 5, max = 16, size = UDim2.fromScale(0.94, 0.18), pos = UDim2.fromScale(0.03, 0.57) })
		to.Font = UI.FontLetter
		local pay = Style.text(b, "Pay", "", { z = 5, max = 18, color = UI.Hud.Coins, size = UDim2.fromScale(0.94, 0.24), pos = UDim2.fromScale(0.03, 0.75) })
		Style.stroke(pay, C.Ink, 1.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		-- the x2 coin badge (top right): fill up here and this letter pays double there
		local x2 = Instance.new("Frame")
		x2.Name = "X2"
		x2.BackgroundColor3 = UI.Hud.Coins
		x2.AnchorPoint = Vector2.new(1, 0)
		x2.Position = UDim2.new(1, 4, 0, -6)
		x2.Size = UDim2.fromScale(0.42, 0.42)
		x2.SizeConstraint = Enum.SizeConstraint.RelativeXX
		x2.ZIndex = 7
		x2.Visible = false
		Style.round(x2, 0.5)
		Style.stroke(x2, C.Ink, 2)
		Style.text(x2, "Text", Content.Board.Full, { z = 8, max = 18, size = UDim2.fromScale(0.8, 0.7), pos = UDim2.fromScale(0.1, 0.15) })
		x2.Parent = b
		-- a Second Copy: the crosser stamp across the card
		local sc = Instance.new("TextLabel")
		sc.Name = "SecondStamp"
		sc.BackgroundTransparency = 1
		sc.AnchorPoint = Vector2.new(0.5, 0.5)
		sc.Position = UDim2.fromScale(0.5, 0.55)
		sc.Size = UDim2.fromScale(1.05, 0.3)
		sc.Rotation = -18
		sc.Font = UI.Font
		sc.Text = (Content.SecondCopy and Content.SecondCopy.Stamp) or Content.Board.SecondCopy
		sc.TextScaled = true
		sc.TextColor3 = UI.LetterCard.Seal
		sc.TextTransparency = 0.15
		sc.ZIndex = 9
		sc.Visible = false
		local scs = Instance.new("UIStroke")
		scs.Color = C.White
		scs.Thickness = 2
		scs.Parent = sc
		sc.Parent = b
		boardCards[i] = { b = b, stripe = stripe, to = to, town = town, pay = pay, tag = tag, x2 = x2, second = sc }
		b.Activated:Connect(function()
			local l = state.offers and state.offers[i]
			if type(l) == "table" then
				Mail.open(l, { take = i })
			end
		end)
	end
	-- Gus's upgrades (every town's Post Board is a Post Office counter)
	local up = Instance.new("TextButton")
	up.Name = "Upgrades"
	up.Text = ""
	up.BackgroundColor3 = UI.Sell
	up.AnchorPoint = Vector2.new(1, 0)
	up.Position = UDim2.fromScale(1, 0)
	up.Size = UDim2.fromScale(0.19, 1)
	up.ZIndex = 3
	Style.round(up, 0.15)
	Style.stroke(up, C.Ink, 2)
	up.Parent = f
	Style.coin(up, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.25, 0.32))
	Style.text(up, "Label", Content.Upgrades.Satchel.Name, { body = true, z = 5, max = 16, size = UDim2.fromScale(0.94, 0.3), pos = UDim2.fromScale(0.03, 0.66) })
	up.Activated:Connect(function()
		if upgrades and type(upgrades.open) == "function" then
			upgrades.open()
		end
	end)
	return f
end

local function updateBoard()
	local offers = state.offers or {}
	for i, bc in boardCards do
		local l = offers[i]
		if type(l) == "table" then
			local v = MailMath.card(l, NAMES)
			bc.b.Visible = true
			bc.b.AutoButtonColor = true
			bc.stripe.BackgroundColor3 = townColor(l.town)
			bc.to.Text = recipient(l.to)
			bc.town.Text = townName(l.town)
			bc.pay.Text = "+" .. HudMath.coins(l.postage or 0)
			local fg = fullGood(l.town, boardTown)
			if (fg ~= nil) ~= bc.x2.Visible then
				bc.x2.Visible = fg ~= nil
				if fg then
					Style.pop(bc.x2, 1.3)
				end
			end
			bc.tag.Text = if v.tag then v.tag elseif v.parcel then Content.Board.Parcel:match("^(%u+)") or "" else ""
			-- a Second Copy looks handled: a darker, tilted card with the crosser stamp
			bc.b.BackgroundColor3 = if l.second then C.Cream:Lerp(C.Ink, 0.12) else C.Cream
			bc.b.Rotation = if l.second then -3 else 0
			bc.second.Visible = l.second == true
		else
			bc.b.Rotation = 0
			bc.second.Visible = false
			bc.stripe.BackgroundColor3 = C.Cream
			bc.to.Text = ""
			bc.town.Text = Content.Board.Empty
			bc.x2.Visible = false
			bc.pay.Text = ""
			bc.tag.Text = ""
			bc.b.BackgroundColor3 = C.White
		end
	end
end

-- wiring ----------------------------------------------------------------------------------------------------------------
local known: { [any]: any } = {} -- every letter seen in your tube this session, by uid (stealing outcomes)
local chosen: any = nil -- the uid you tapped on the HUD tube: it beats "nearest" as the strong target
function Mail.chosen(): any
	return chosen
end
function Mail.choose(uid: any)
	chosen = uid
end

-- where a lost / stolen story letter's Second Copy will wait: its sender's town
local function senderTown(l: any): string?
	local r = type(l) == "table" and Content.Recipients[l.from]
	return if r then r.Town else nil
end
local function apply(d: any)
	if type(d) ~= "table" then
		return
	end
	local before = {}
	for i, l in state.tube or {} do
		before[i] = if type(l) == "table" then l.uid else nil
	end
	state.tube = if type(d.tube) == "table" then d.tube else {}
	state.offers = if type(d.offers) == "table" then d.offers else nil
	state.board = d.board
	state.arcs = d.arcs or {}
	state.locks = d.locks or {}
	for i, l in state.tube do
		if type(l) == "table" then
			if l.uid ~= nil then
				known[l.uid] = l
			end
			if before[i] ~= l.uid then
				Ctx.emit("tubeIn", { i = i, letter = l })
			end
		end
	end
end

function Mail.Start(gui: ScreenGui, hud: any, compass: any, trade: any, upgrades: any)
	buildCard(gui)
	Ctx.on("mail", apply)
	task.spawn(function()
		if not Ctx.RunService:IsClient() then
			return -- headless smoke test: no InvokeServer from the server
		end
		local r = ReplicatedStorage:WaitForChild("Remotes", 30)
		local f = r and r:WaitForChild("GameSync", 30)
		if f and f:IsA("RemoteFunction") then
			for _ = 1, 5 do
				local ok, res = pcall(f.InvokeServer, f)
				if ok and type(res) == "table" then
					apply(res)
					if type(res.cargo) == "table" then
						Ctx.emit("cargo", { cargo = res.cargo })
					end
					if type(res.crumbs) == "table" then
						Ctx.emit("crumbs", res.crumbs) -- View/SkyView: the crumbs you already took
					end
					return
				end
				task.wait(2)
			end
		end
	end)
	if trade and type(trade.registerView) == "function" then
		trade.registerView("Board", function(body: Frame): Frame
			return buildBoard(body, upgrades)
		end, function(town: string?): string
			return Content.Board.Title .. " - " .. townName(town)
		end, function(town: string?)
			boardTown = town
			updateBoard()
		end)
	end
	-- tube envelopes: stripes + tap for the card
	local envs = (hud and hud.envelopes) or {}
	local stripes: { Frame } = {}
	for i, e in envs do
		local s = Instance.new("Frame")
		s.Name = "Stripe"
		s.BorderSizePixel = 0
		s.AnchorPoint = Vector2.new(0, 1)
		s.Position = UDim2.fromScale(0, 1)
		s.Size = UDim2.fromScale(1, 0.22)
		s.ZIndex = 4
		s.Visible = false
		s.Parent = e
		stripes[i] = s
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 6
		hit.Parent = e
		hit.Activated:Connect(function()
			local l = state.tube and state.tube[i]
			if type(l) == "table" then
				chosen = l.uid -- the tapped letter becomes THE target (world beam, compass)
				Mail.open(l, { tube = i })
			end
		end)
	end
	Ctx.on("tubeIn", function(d: any)
		local e = envs[d.i]
		if e then
			Style.pop(e, 1.5)
		end
		if MailMath.stolen(d.letter) then
			toast(Content.Board.Stolen .. ": " .. Ctx.fmt(Content.Board.StolenPay, { coins = d.letter.postage or 0 }), "gold")
		end
	end)
	-- your letter knocked out of your tube: ONE line says how it ended, and where a story letter comes back
	Ctx.on("letterGone", function(d: any)
		if not d.mine then
			return
		end
		local item = if type(d.item) == "table" then d.item else {}
		local l = (d.uid ~= nil and known[d.uid]) or item.letter or item
		local by = d.by
		if (d.how == "caught" or d.how == "catch") and type(by) == "string" and Who.isMe(by) then
			toast(Content.Toasts.LetterBack, "good")
			return
		end
		if (d.how == "caught" or d.how == "catch") and type(by) == "string" and by ~= "" then
			local nm = Who.name(by)
			toast(Ctx.fmt(Content.Toasts.LetterStolen, { name = if nm ~= "" then nm else Content.Misc.Someone }), "bad")
		else
			toast(Content.Toasts.LetterLost, "bad")
		end
		local story = l.kind == "arc" or l.kind == "second" or l.kind == "intro" or l.story == true
		local town = senderTown(l)
		if story and town then
			task.delay(1.6, function()
				toast(Ctx.fmt(Content.Toasts.SecondCopy, { town = townName(town) }), "info")
			end)
		end
	end)
	-- delivered: the toasts (DeliveryView does the window, the bubble, the coins)
	Ctx.on("delivered", function(d: any)
		Mail.close()
		local tip, parcelPay = 0, 0
		for _, ln in (d.lines or {}) do
			if type(ln) == "table" then
				if ln.key == "Tip" then
					tip += tonumber(ln.amount) or 0
				elseif ln.key == "Parcel" or ln.key == "ParcelNpc" then
					parcelPay += tonumber(ln.amount) or 0
				end
			end
		end
		if type(d.parcel) == "table" then
			toast(if parcelPay > 0 then Ctx.fmt(Content.Toasts.ParcelPaid, { coins = parcelPay }) else Content.Toasts.NoParcel, if parcelPay > 0 then "gold" else "info")
		end
		local wasStolen = d.stolen == true or (d.uid ~= nil and MailMath.stolen(known[d.uid]))
		if wasStolen then
			toast(Ctx.fmt(Content.Toasts.StolenDelivered, { coins = d.coins or 0 }), "gold")
		elseif not d.second then
			toast(if tip > 0 then Ctx.fmt(Content.Toasts.OnTime, { tip = tip }) else Content.Toasts.Late, if tip > 0 then "good" else "info")
		end
		local r = d.reply
		if type(r) == "table" then
			task.delay(2.5, function()
				toast(Ctx.fmt(Content.Toasts.Reply, { to = recipient(r.to), town = townName(r.town) }), "info")
			end)
		end
	end)
	-- the red target + the par line (4 Hz)
	if hud and type(hud.setLineProvider) == "function" then
		hud.setLineProvider(function(): (string?, number?)
			local ch = Players.LocalPlayer.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return nil
			end
			local _, l = MailMath.target(state.tube or {}, root.Position, Mail.sill)
			local key, secs = MailMath.par(l, Ctx.now())
			if key == "Par" or key == "ParMissed" then
				return key, secs
			end
			return nil
		end)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			local tube = state.tube or {}
			local st = MailMath.stripes(tube)
			for i, s in stripes do
				s.Visible = st[i] ~= nil
				if st[i] then
					s.BackgroundColor3 = townColor(st[i])
				end
				-- a letter that isn't yours: crooked, crumpled, a grey seal
				local e = envs[i]
				if e then
					local bad = MailMath.stolen(tube[i])
					e.Rotation = if bad then 11 else 0
					local seal = e:FindFirstChild("Seal") :: Frame?
					if seal then
						seal.BackgroundColor3 = if bad then C.Ink:Lerp(C.White, 0.45) else Theme.Mail.Seal
					end
					local cr = e:FindFirstChild("Crumple")
					if bad and not cr then
						local f = Instance.new("Folder")
						f.Name = "Crumple"
						for k, spec in { { 0.3, 0.62, 35 }, { 0.68, 0.7, -28 }, { 0.5, 0.82, 8 } } do
							local line = Instance.new("Frame")
							line.Name = "Crease" .. k
							line.BackgroundColor3 = C.Ink
							line.BackgroundTransparency = 0.35
							line.BorderSizePixel = 0
							line.AnchorPoint = Vector2.new(0.5, 0.5)
							line.Position = UDim2.fromScale(spec[1], spec[2])
							line.Size = UDim2.new(0.42, 0, 0, 1.5)
							line.Rotation = spec[3]
							line.ZIndex = 6
							line.Parent = e
							line:SetAttribute("Crumple", true)
						end
						f.Parent = e
					elseif not bad and cr then
						cr:Destroy()
						for _, ch in e:GetChildren() do
							if ch:GetAttribute("Crumple") then
								ch:Destroy()
							end
						end
					end
				end
			end
			local ch = Players.LocalPlayer.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) or not compass then
				return
			end
			local _, l = MailMath.target(tube, root.Position, Mail.sill)
			local pick: any = nil
			for _, x in tube do
				if type(x) == "table" and chosen ~= nil and x.uid == chosen then
					pick = x
				end
			end
			if pick and Mail.sill(pick.to) then
				l = pick
			end
			-- the world beacons: every tube letter, the strong one = l
			local marks = {}
			for _, x in tube do
				local sp = type(x) == "table" and Mail.sill(x.to)
				if sp then
					table.insert(marks, { to = x.to, pos = sp, name = recipient(x.to), strong = x == l })
				end
			end
			pcall(TargetView.setLetters, marks)
			local sill = l and Mail.sill(l.to)
			local falling = LooseView.myLetter()
			if falling then
				-- your letter is falling: the red target is IT, until it's caught or lost
				compass.set("letter", { pos = falling, label = Content.Hud.CatchIt })
			elseif l and sill then
				compass.set("letter", { pos = sill, label = Ctx.fmt(Content.Hud.TargetLetter, { to = recipient(l.to) }) })
			else
				compass.set("letter", nil)
			end
		end)
		if not ok then
			Ctx.warnOnce("Mail", err)
		end
	end)
end

return Mail
