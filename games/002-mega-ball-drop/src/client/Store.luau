--!strict
--[[
	Store (client): the ROBUX store (contract-monetization §6, GDD §17). Separate from the Ticket SHOP.
	- STORE button (HUD, left, under the stats panel: green with the R$ glyph) and the Pass Stand (any prompt with
	  KitAction = "Passes", or inside the World.PassStand model; a prompt under a `Pass_<Key>` display opens that pass).
	- Two tabs from Config.Monetization + Content.Robux:
	  Passes: icon (ImageIds, else a coloured tile with the name), name, desc, "399 R$" (green) / OWNED (Mint, from the
	  Pass_<Key> attribute) / SOON (id 0: never prompts).
	  Tickets: the exact amount right now ("+12.5K Tickets") from the StoreQuote remote (asked on open and again just
	  before the prompt, which also refreshes the server's 5-min snapshot), then PromptProductPurchase.
	- GameEvent Purchase { key, amount? }: banner + confetti + Buy sound; Fx ServerFever { name }: everyone's banner.
	- Upsells (one per session at most, never in the first 10 min, a fall or the tutorial; always "No thanks"):
	  the 3rd floor unlock -> Flying Carpet; 5 min of AFK training -> x2 Balls. Only for passes that exist (id ~= 0).
	- An INVITE button in the store footer (the Pass Stand's invite, GDD §18) via Ctx.emit("Invite").
	- rev 10 (GDD §18): an Offers tab (Starter Bundle while the server says its early-bird window is open;
	  the Daily Deal with today's pack, +50% badge in the Tickets tab). Every timer is the server's (GameState.offers:
	  starter { available, endsAt, bought, amount? }, deal { key, endsAt, amount }; attributes StarterEnds, BoostLeft).
	  The HUD "starter" slot shows the open offer with "Ends in h:mm:ss", or the boost's "2x TICKETS m:ss".
	- Plaza signs (KitAction = "Passes"): Pass / PassKey -> PromptGamePassPurchase; ProductKey -> that product
	  (StarterBundle only while open); Tab = "tickets" / "Deal" -> that tab. A click only, never by walking past.
	- Can't afford (§18.4): Store.cantAfford(item) / bus "CantAfford" (item "upgrade:<id>" | "floor:<k>" |
	  "shop:<id>" | "supersize"): "Not enough Tickets!", then the CantAfford remote on every click; the SERVER prompts
	  the smallest covering pack after 0.5 s; the client adds "<pack> covers it: +N Tickets".
	- Positions come from HudLayout (STORE, the starter slot).

	Store.Start()     Store.open(tab?: "passes" | "tickets", key?: string)
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local KitClient = require(Kit:WaitForChild("UI"):WaitForChild("Client")) :: any
local HudLayout = require(script.Parent.HudLayout)
local UI = Theme.UI
local W = Content.Robux
local LocalPlayer = Players.LocalPlayer

local Store = {}

local PASS_ORDER = { "DoubleTickets", "DoubleBalls", "Vip", "FlyingCarpet", "AllFloors", "SpeedCoil", "JumpCoil" }
local PACK_ORDER = { "TicketHandful", "TicketBucket", "TicketCrate", "TicketVault", "ServerFever" }
local PACKS = { TicketHandful = true, TicketBucket = true, TicketCrate = true, TicketVault = true }
local ICONS = {
	DoubleTickets = "pass_x2tickets",
	DoubleBalls = "pass_x2balls",
	SpeedCoil = "pass_speedcoil",
	JumpCoil = "pass_jumpcoil",
	FlyingCarpet = "pass_carpet",
	AllFloors = "pass_allfloors",
	StarterBundle = "dp_starterbundle",
	Vip = "pass_vip",
	TicketHandful = "dp_handful",
	TicketBucket = "dp_bucket",
	TicketCrate = "dp_crate",
	TicketVault = "dp_vault",
	ServerFever = "dp_serverfever",
}
local C = Theme.Colors
local TILE = {
	DoubleTickets = C.Gold,
	DoubleBalls = C.Peg,
	SpeedCoil = C.Stairs,
	JumpCoil = C.Mint,
	FlyingCarpet = C.Pink,
	AllFloors = C.Violet,
	StarterBundle = C.Stairs,
	Vip = C.Gold,
	TicketHandful = C.Gold,
	TicketBucket = C.Gold,
	TicketCrate = C.Stairs,
	TicketVault = C.Pink,
	ServerFever = C.Pink,
}
local P = Theme.Products or { PriceTag = C.Mint, Owned = C.Mint, Header = C.Gold }
local SOON = W.Soon -- any product whose id is still 0

local modal: any = nil
local selectTab: ((string) -> ())? = nil
local tab = "passes"
local lists: { [string]: ScrollingFrame } = {}
local cards: { [string]: { frame: Frame, price: TextButton, grants: TextLabel?, ribbon: TextLabel? } } = {}
local quotes: { [string]: number } = {}
local imageIds: { [string]: any } = {}
local bonusLabel: TextLabel? = nil
local sessionStart = os.clock()
local upsellShown = false
local fallActive = false
local offerCards: { [string]: { frame: Frame, price: TextButton, line: TextLabel, timer: TextLabel, badge: TextLabel? } } = {}
local starterHud: TextButton? = nil
local starterHudTitle: TextLabel? = nil
local starterHudTimer: TextLabel? = nil

local function mon(): any
	return Ctx.Config.Monetization or { Products = {}, Passes = {} }
end

local function def(key: string): any
	local M = mon()
	return M.Passes[key] or M.Products[key]
end

local function isPass(key: string): boolean
	return mon().Passes[key] ~= nil
end

local function words(key: string): any
	return (W.Passes and W.Passes[key]) or (W.Products and W.Products[key]) or { Name = key, Desc = "" }
end

-- The pass / product icon (ImageIds; nil until uploaded) and its tile colour (the fallback behind it).
function Store.icon(key: string): (number?, Color3)
	local id = imageIds[ICONS[key] or ""]
	return (if type(id) == "number" and id > 0 then id else nil), TILE[key] or C.Gold
end

function Store.owns(key: string): boolean
	if LocalPlayer:GetAttribute("Pass_" .. key) == true then
		return true
	end
	local s = Ctx.state
	return type(s) == "table" and type(s.passes) == "table" and s.passes[key] == true
end

local function idOf(key: string): number
	local d = def(key)
	return if d and type(d.id) == "number" then d.id else 0
end

local function remoteFn(name: string): RemoteFunction?
	local r = Ctx.remote(name)
	return if r and r:IsA("RemoteFunction") then r else nil
end

-- Quotes ----------------------------------------------------------------------------------------------------------
local function quote(key: string): number?
	local r = remoteFn("StoreQuote")
	if not r then
		return nil
	end
	local ok, res = pcall(function()
		return (r :: RemoteFunction):InvokeServer(key)
	end)
	if ok and type(res) == "table" and type(res.amount) == "number" then
		quotes[key] = res.amount
		return res.amount
	end
	return nil
end

local function paintCard(key: string)
	local c = cards[key]
	if not c then
		return
	end
	local id = idOf(key)
	local d = def(key) or {}
	if isPass(key) and Store.owns(key) then
		c.price.Text = W.Owned .. " ✓"
		c.price.BackgroundColor3 = P.Owned
		c.price.TextColor3 = UI.TextStroke
		c.price.AutoButtonColor = false
		if c.ribbon then
			c.ribbon.Visible = true
		end
	elseif id == 0 then
		c.price.Text = SOON
		c.price.BackgroundColor3 = C.Backboard
		c.price.TextColor3 = C.Metal
		c.price.AutoButtonColor = false
	else
		c.price.Text = string.format(W.Buy, tonumber(d.robux) or 0)
		c.price.BackgroundColor3 = P.PriceTag
		c.price.TextColor3 = UI.TextStroke
		c.price.AutoButtonColor = true
	end
	local g = c.grants
	if g then
		local amt = quotes[key]
		g.Text = if amt then string.format(W.Grants, Format.short(amt)) else "..."
	end
end

local paintOffersRef: () -> () = function() end
local function refreshQuotes()
	for key in PACKS do
		task.spawn(function()
			quote(key)
			paintCard(key)
			paintOffersRef()
		end)
	end
end

local function paintAll()
	for key in cards do
		paintCard(key)
	end
	paintOffersRef()
	local bl = bonusLabel
	if bl then
		local pct = tonumber(LocalPlayer:GetAttribute("InviteBonus")) or 0
		bl.Text = if pct > 0 then string.format(Content.Invite.Bonus, pct) else Content.Invite.Tip
	end
end

-- Buying ----------------------------------------------------------------------------------------------------------
local prompting = false
local function buy(key: string)
	local id = idOf(key)
	if id == 0 or prompting or (isPass(key) and Store.owns(key)) then
		if id == 0 then
			Audio.play("Deny", 1, 0.5)
		end
		return
	end
	prompting = true
	task.delay(1.5, function()
		prompting = false
	end)
	if PACKS[key] then
		-- re-quote: the server snapshots what we show, so the grant matches it
		task.spawn(function()
			quote(key)
			paintCard(key)
			pcall(function()
				MarketplaceService:PromptProductPurchase(LocalPlayer, id)
			end)
		end)
	elseif isPass(key) then
		pcall(function()
			MarketplaceService:PromptGamePassPurchase(LocalPlayer, id)
		end)
	else
		pcall(function()
			MarketplaceService:PromptProductPurchase(LocalPlayer, id)
		end)
	end
end
Store.buy = buy

-- Cards -----------------------------------------------------------------------------------------------------------
local function icon(parent: Instance, key: string, props: { [string]: any }): Frame
	local color = TILE[key] or C.Gold
	local tile = Instance.new("Frame")
	tile.Name = "Icon"
	tile.BackgroundColor3 = C.Backboard
	tile.BorderSizePixel = 0
	for k, v in props do
		(tile :: any)[k] = v
	end
	HudKit.corner(tile, 12)
	HudKit.stroke(tile, color, 3, 0)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(C.Backboard, color:Lerp(C.Backboard, 0.45))
	grad.Rotation = 90
	grad.Parent = tile
	local fallback = Widgets.text(tile, string.upper(words(key).Name), {
		Position = UDim2.fromScale(0.08, 0.2),
		Size = UDim2.fromScale(0.84, 0.6),
		TextColor3 = color,
		TextWrapped = true,
	}, { max = 22 })
	fallback.Font = UI.Font
	local id = imageIds[ICONS[key] or ""]
	if type(id) == "number" and id > 0 then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxassetid://" .. id
		img.ZIndex = 3
		img.Parent = tile
		-- the text stays underneath until the image has loaded (moderation)
	end
	tile.Parent = parent
	return tile
end

local function card(list: ScrollingFrame, key: string, order: number)
	local w = words(key)
	local f = Widgets.panel(list, { Name = key, LayoutOrder = order }, true)
	HudKit.stroke(f, TILE[key] or C.Gold, 2, 0.3)
	local tile = icon(f, key, {
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(0, 84, 0, 84),
	})
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.Parent = tile
	local name = Widgets.text(f, w.Name, {
		Position = UDim2.new(0, 100, 0, 8),
		Size = UDim2.new(1, -108, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TILE[key] or C.Gold,
	}, { max = 24 })
	name.Font = UI.Font
	Widgets.text(f, w.Desc or "", {
		Position = UDim2.new(0, 100, 0, 36),
		Size = UDim2.new(1, -108, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	}, { body = true, max = 16, color = C.Metal })
	local grants: TextLabel? = nil
	if PACKS[key] then
		local g = Widgets.text(f, "...", {
			Position = UDim2.new(0, 100, 0, 72),
			Size = UDim2.new(1, -108, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Gold,
		}, { max = 22 })
		g.Font = UI.Font
		grants = g
	end
	local price = Widgets.button(f, "", function()
		buy(key)
	end, "Good", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		Size = UDim2.new(0.5, 0, 0, 46),
	})
	local ribbon: TextLabel? = nil
	if isPass(key) then
		local r = Widgets.text(f, W.Owned, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 50, 0, 86),
			Size = UDim2.fromOffset(84, 22),
			BackgroundTransparency = 0,
			BackgroundColor3 = P.Owned,
			TextColor3 = UI.TextStroke,
			Visible = false,
			ZIndex = 5,
		}, { max = 16, stroke = 0 })
		HudKit.corner(r, 8)
		ribbon = r
	end
	cards[key] = { frame = f, price = price, grants = grants, ribbon = ribbon }
	paintCard(key)
end


-- Offers (rev 10 §18.2-18.3): every timer is the server's (GameState.offers, server time) -------------------------
local function offersView(): any
	local s = Ctx.state
	return if type(s) == "table" and type(s.offers) == "table" then s.offers else nil
end

local function hms(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d:%02d", sec // 3600, (sec // 60) % 60, sec % 60)
end

local function ms(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- The Starter Bundle is open for this player: the server's offers.starter.available (not bought, inside the window)
local function starterState(): (string, any)
	local o = offersView()
	local st = o and o.starter
	if type(st) ~= "table" or st.bought == true then
		return "gone", st
	end
	local ends = tonumber(st.endsAt) or tonumber(LocalPlayer:GetAttribute("StarterEnds")) or 0
	if ends <= Ctx.now() then
		return "gone", st
	end
	return if st.available == true then "open" else "gone", st
end

-- Promo asks this before offering the Starter Bundle card (owner 2026-12-13)
function Store.starterOpen(): boolean
	return (starterState()) == "open"
end

local function starterAmount(st: any): number?
	local a = (type(st) == "table" and tonumber(st.amount)) or quotes.StarterBundle
	return if a and a > 0 then a else nil
end

local function starterLines(st: any): string
	local S = W.Starter
	local lines = {}
	local amt = starterAmount(st)
	if amt then
		table.insert(lines, string.format(S.Line1, Format.short(amt)))
	end
	table.insert(lines, S.Line2)
	table.insert(lines, S.Line3)
	return table.concat(lines, "\n")
end

local function offerCard(list: ScrollingFrame, kind: string, order: number)
	local isStarter = kind == "StarterBundle"
	local color = if isStarter then TILE.StarterBundle else C.Gold
	local f = Widgets.panel(list, { Name = kind, LayoutOrder = order }, true)
	HudKit.stroke(f, color, 3, 0)
	local badge: TextLabel? = nil
	if isStarter then
		icon(f, "StarterBundle", { Position = UDim2.new(0, 8, 0, 8), Size = UDim2.fromOffset(84, 84) })
	else
		local b = Widgets.text(f, W.Deal.Badge, {
			Position = UDim2.new(0, 8, 0, 8),
			Size = UDim2.fromOffset(84, 84),
			BackgroundTransparency = 0,
			BackgroundColor3 = C.Backboard,
			TextColor3 = C.Gold,
		}, { max = 34 })
		b.Font = UI.Font
		HudKit.corner(b, 12)
		HudKit.stroke(b, C.Gold, 3, 0).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		badge = b
	end
	local title = Widgets.text(f, if isStarter then W.Starter.Title else W.Deal.Title, {
		Position = UDim2.new(0, 100, 0, 8),
		Size = UDim2.new(1, -108, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
	}, { max = 24 })
	title.Font = UI.Font
	local line = Widgets.text(f, "", {
		Position = UDim2.new(0, 100, 0, 38),
		Size = UDim2.new(1, -108, 0, 66),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	}, { body = true, max = 16 })
	local timer = Widgets.text(f, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -12),
		Size = UDim2.new(0.5, -16, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
	}, { max = 20 })
	timer.Font = UI.Font
	local price = Widgets.button(f, "", function()
		if isStarter then
			if starterState() == "open" then
				buy("StarterBundle")
			else
				Audio.play("Deny", 1, 0.5)
			end
		else
			local o = offersView()
			local key = o and o.deal and o.deal.key
			if type(key) == "string" then
				buy(key)
			end
		end
	end, "Good", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		Size = UDim2.new(0.5, 0, 0, 46),
	})
	offerCards[kind] = { frame = f, price = price, line = line, timer = timer, badge = badge }
end

local function setPrice(b: TextButton, key: string?, soon: boolean)
	local d = key and def(key)
	if soon or not d or idOf(key :: string) == 0 then
		b.Text = SOON
		b.BackgroundColor3 = C.Backboard
		b.TextColor3 = C.Metal
		b.AutoButtonColor = false
	else
		b.Text = string.format(W.Buy, tonumber(d.robux) or 0)
		b.BackgroundColor3 = P.PriceTag
		b.TextColor3 = UI.TextStroke
		b.AutoButtonColor = true
	end
end

local function paintOffers()
	local now = Ctx.now()
	local o = offersView()
	-- Starter Bundle card
	local sc = offerCards.StarterBundle
	if sc then
		local state, st = starterState()
		sc.frame.Visible = state ~= "gone"
		if state ~= "gone" then
			sc.line.Text = starterLines(st) .. "\n" .. W.Starter.Once
			sc.timer.Text = string.format(W.Starter.EndsIn, hms((tonumber(st.endsAt) or now) - now))
			setPrice(sc.price, "StarterBundle", false)
		end
	end
	-- Daily Deal card + the +50% badge on today's pack in the Tickets tab
	local dl = o and o.deal
	local dealKey = if type(dl) == "table" and type(dl.key) == "string" then dl.key else nil
	local dc = offerCards.Deal
	if dc then
		dc.frame.Visible = dealKey ~= nil
		if dealKey and dl then
			local amt = tonumber(dl.amount) or quotes[dealKey]
			dc.line.Text = string.format(W.Deal.Line, words(dealKey).Name)
				.. (if amt then "\n" .. string.format(W.Grants, Format.short(amt)) else "")
			dc.timer.Text = string.format(W.Deal.EndsIn, hms((tonumber(dl.endsAt) or now) - now))
			setPrice(dc.price, dealKey, false)
		end
	end
	for key in PACKS do
		local c = cards[key]
		if c then
			local b = c.frame:FindFirstChild("DealBadge") :: TextLabel?
			if not b then
				local nb = Widgets.text(c.frame, W.Deal.Badge, {
					Name = "DealBadge",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, 50, 0, 86),
					Size = UDim2.fromOffset(84, 22),
					BackgroundTransparency = 0,
					BackgroundColor3 = C.Gold,
					TextColor3 = UI.TextStroke,
					ZIndex = 5,
				}, { max = 16, stroke = 0 })
				HudKit.corner(nb, 8)
				b = nb
			end
			if b then
				b.Visible = key == dealKey
			end
		end
	end
	-- HUD slot: the Starter offer while it's open, else the Starter boost countdown, else nothing
	local hud = starterHud
	if hud and starterHudTitle and starterHudTimer then
		local state, st = starterState()
		local boost = tonumber(LocalPlayer:GetAttribute("BoostLeft")) or (o and tonumber(o.boostLeft)) or 0
		if state == "open" and not Widgets.small() then -- owner patch 5: no STARTER button on small screens
			hud.Visible = true
			starterHudTitle.Text = W.Starter.Title
			starterHudTimer.Text = string.format(W.Starter.EndsIn, hms((tonumber(st.endsAt) or now) - now))
		elseif boost > 0 and not Widgets.small() then -- (the offer and the boost stay in the STORE)
			hud.Visible = true
			starterHudTitle.Text = string.format(W.Boost.Hud, ms(boost))
			starterHudTimer.Text = ""
		else
			hud.Visible = false
		end
	end
end

-- The can't-afford flow (rev 10 §18.4; owner patch 4: on EVERY click). The SERVER keeps only "never mid-drop" and its
-- remote rate limit, picks the smallest covering pack and prompts it after 0.5 s.
function Store.cantAfford(item: string)
	Feedback.toast(W.NotEnough, "bad", 2.5)
	Audio.play("Deny", 1, 0.6)
	-- Owner patch 4: no client dedupe or cooldown; every click asks the server (which rate-limits the remote)
	local r = remoteFn("CantAfford")
	if not r then
		return
	end
	task.spawn(function()
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer(item)
		end)
		if ok and type(res) == "table" and res.ok == true and type(res.pack) == "string" then
			local amt = tonumber(res.amount)
			if amt then
				quotes[res.pack] = amt
			end
			task.wait(tonumber(res.delay) or ((Ctx.Config.Offers and Ctx.Config.Offers.Afford and Ctx.Config.Offers.Afford.Delay) or 0.5))
			Feedback.toast(string.format(W.Covers, words(res.pack).Name, Format.short(amt or 0)), "gold", 3)
		end
	end)
end
paintOffersRef = paintOffers

local function build()
	modal = Widgets.modal("RobuxStore", W.Title)
	local body: Frame = modal.body
	local header: Frame = modal.header
	local hdrTitle: TextLabel = modal.title
	hdrTitle.TextColor3 = P.Header
	local glyph = Widgets.text(header, "R$", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -70, 0.5, 0),
		Size = UDim2.fromOffset(60, 40),
		TextColor3 = P.PriceTag,
	}, { max = 30 })
	glyph.Font = UI.Font
	local close = Widgets.button(header, "X", function()
		modal.close()
	end, "Bad", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(48, 46),
	})
	close.Name = "Close"
	selectTab = Widgets.tabs(body, {
		{ key = "passes", label = W.TabPasses },
		{ key = "tickets", label = W.TabTickets },
		{ key = "offers", label = W.TabOffers },
	}, function(k: string)
		tab = k
		for name, l in lists do
			l.Visible = name == k
		end
		if k ~= "passes" then
			refreshQuotes()
		end
	end)
	local area = Instance.new("Frame")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Position = UDim2.fromOffset(0, 54)
	area.Size = UDim2.new(1, 0, 1, -54 - 56)
	area.Parent = body
	local small = Widgets.small()
	local cell = if small then UDim2.new(1, -16, 0, 130) else UDim2.new(0.5, -14, 0, 130)
	local passes = Widgets.grid(area, cell)
	passes.Name = "Passes"
	lists.passes = passes
	local tickets = Widgets.grid(area, cell)
	tickets.Name = "Tickets"
	tickets.Visible = false
	lists.tickets = tickets
	for i, key in PASS_ORDER do
		if mon().Passes[key] then
			card(passes, key, i)
		end
	end
	local offers = Widgets.grid(area, if small then UDim2.new(1, -16, 0, 170) else UDim2.new(0.5, -14, 0, 190))
	offers.Name = "Offers"
	offers.Visible = false
	lists.offers = offers
	offerCard(offers, "StarterBundle", 1)
	offerCard(offers, "Deal", 2)
	for i, key in PACK_ORDER do
		if mon().Products[key] then
			card(tickets, key, i)
		end
	end
	-- Footer: invite bonus line + INVITE (the Pass Stand's invite button)
	local foot = Instance.new("Frame")
	foot.Name = "Footer"
	foot.BackgroundTransparency = 1
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.Position = UDim2.fromScale(0, 1)
	foot.Size = UDim2.new(1, 0, 0, 50)
	foot.Parent = body
	bonusLabel = Widgets.text(foot, Content.Invite.Tip, {
		Size = UDim2.new(0.62, 0, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Mint,
	}, { body = true, max = 18 })
	local inv = Widgets.button(foot, Content.Invite.Button, function()
		Ctx.emit("Invite")
	end, "Accent2", {
		Name = "Invite",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0.34, 0, 0, 46),
	})
	inv.Visible = Ctx.canInvite ~= false
	Ctx.on("CanInvite", function(on: boolean)
		inv.Visible = on
	end)
	modal.onOpen(function()
		paintAll()
		refreshQuotes()
	end)
end

function Store.open(t: string?, key: string?)
	if not modal then
		return
	end
	local k = t
		or (if key == "StarterBundle" or key == "Deal" then "offers" elseif key and not isPass(key) then "tickets" else tab)
	tab = k
	if selectTab then
		selectTab(k)
	end
	for name, l in lists do
		l.Visible = name == k
	end
	modal.open()
	Audio.play("Click", 1, 0.5)
	local c: any = key and (cards[key] or offerCards[key])
	if c then
		task.defer(function()
			local list = lists[k]
			if list then
				list.CanvasPosition = Vector2.new(0, math.max(0, c.frame.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y - 8))
			end
			HudKit.pop(c.frame, 1.06)
			local st = c.frame:FindFirstChildOfClass("UIStroke")
			if st then
				st.Thickness = 5
				TweenService:Create(st, TweenInfo.new(1.2), { Thickness = 2 }):Play()
			end
		end)
	end
end

-- Upsell card (gentle, once per session) ------------------------------------------------------------------------
local upsellGui: ScreenGui? = nil
local function upsell(key: string, text: string?)
	if upsellShown or not text or idOf(key) == 0 or Store.owns(key) then
		return
	end
	local s = Ctx.state
	if os.clock() - sessionStart < 600 or fallActive or Widgets.anyOpen() then
		return
	end
	if type(s) ~= "table" or (tonumber(s.tutorial) or 0) < 2 then
		return
	end
	local deck = LocalPlayer:GetAttribute("Deck")
	if type(deck) == "number" and deck > 0 then
		return -- on a deck about to drop: not now
	end
	upsellShown = true
	local gui = upsellGui or Widgets.screen("MBDUpsell", 9, false)
	upsellGui = gui
	local f = Widgets.panel(gui, {
		Name = "Upsell",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 200),
		Size = UDim2.fromOffset(380, 112),
	})
	f.BackgroundColor3 = UI.PanelColor
	HudKit.stroke(f, TILE[key] or C.Gold, 3, 0)
	local tile = icon(f, key, { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(60, 60) })
	tile.ZIndex = 2
	Widgets.text(f, text, {
		Position = UDim2.fromOffset(80, 8),
		Size = UDim2.new(1, -90, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TILE[key] or C.Gold,
	}, { max = 22 })
	Widgets.text(f, words(key).Desc or "", {
		Position = UDim2.fromOffset(80, 38),
		Size = UDim2.new(1, -90, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { body = true, max = 15, color = C.Metal })
	local function dismiss()
		TweenService:Create(f, TweenInfo.new(0.2), { Position = UDim2.new(0.5, 0, 1, 200) }):Play()
		task.delay(0.25, function()
			f:Destroy()
		end)
	end
	Widgets.button(f, W.NoThanks, dismiss, "Dark", {
		Position = UDim2.new(0, 10, 1, -50),
		Size = UDim2.new(0.42, 0, 0, 44),
	})
	Widgets.button(f, string.format(W.Buy, tonumber((def(key) or {}).robux) or 0), function()
		dismiss()
		buy(key)
	end, "Good", {
		BackgroundColor3 = P.PriceTag,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 1, -50),
		Size = UDim2.new(0.42, 0, 0, 44),
	})
	TweenService:Create(f, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -24) }):Play()
	Audio.play("Click", 1.2, 0.5)
	task.delay(14, function()
		if f.Parent then
			dismiss()
		end
	end)
end

-- Pass Stand prompts ------------------------------------------------------------------------------------------------
-- What a plaza prompt asks for: walks up from the prompt. KitAction = "Passes" marks every stand and sign; then
-- Pass / PassKey (a pass), ProductKey (a product, e.g. StarterBundle), Tab ("tickets" | "Deal" | "offers"), or a
-- `Pass_<Key>` display on the Pass Stand.
local function standInfo(prompt: Instance): (boolean, string?, string?, string?)
	local isStand = prompt:GetAttribute("KitAction") == "Passes"
	local pass: string?, product: string?, tabName: string? = nil, nil, nil
	local cur: Instance? = prompt
	while cur and cur ~= workspace do
		for _, attrName in { "PassKey", "Pass" } do
			local a = cur:GetAttribute(attrName)
			if pass == nil and type(a) == "string" and mon().Passes[a] then
				pass = a
			end
		end
		local pk = cur:GetAttribute("ProductKey")
		if product == nil and type(pk) == "string" and mon().Products[pk] then
			product = pk
		end
		local tb = cur:GetAttribute("Tab")
		if tabName == nil and type(tb) == "string" then
			tabName = tb
		end
		local m = string.match(cur.Name, "^Pass_(%w+)$")
		if pass == nil and m and mon().Passes[m] then
			pass = m
		end
		if cur.Name == "PassStand" or cur:GetAttribute("KitAction") == "Passes" then
			isStand = true
		end
		cur = cur.Parent
	end
	return isStand, pass, product, tabName
end

-- A sign's prompt opens the purchase itself (GDD §18.5) when it can; otherwise the store on that item.
local function onPrompt(prompt: ProximityPrompt)
	local isStand, pass, product, tabName = standInfo(prompt)
	if not (isStand or pass or product) then
		return
	end
	if product then
		local ok = idOf(product) ~= 0
			and (product ~= "StarterBundle" or starterState() == "open")
		if ok then
			buy(product)
		else
			Store.open(if product == "StarterBundle" then "offers" else "tickets", product)
		end
		return
	end
	if pass then
		if idOf(pass) ~= 0 and not Store.owns(pass) then
			buy(pass)
		else
			Store.open("passes", pass)
		end
		return
	end
	local t = if type(tabName) == "string" then string.lower(tabName) else nil
	if t == "deal" then
		Store.open("offers", "Deal")
	elseif t == "tickets" or t == "offers" or t == "passes" then
		Store.open(t, nil)
	else
		Store.open(nil, nil)
	end
end

-- The Pass Stand's display tiles: World.PassStand.Board.Pass_<Key>.PassGui...Icon (ImageLabel). ImageIds is keyed by
-- the icon file name (pass_x2tickets), so the client fills each Icon from ICONS (the coloured tile stays behind it).
local function dressStand(stand: Instance)
	for _, d in stand:GetDescendants() do
		if d:IsA("ImageLabel") and d.Name == "Icon" then
			local cur: Instance? = d
			local key: string? = nil
			while cur and cur ~= stand do
				local m = string.match(cur.Name, "^Pass_(%w+)$")
				if m then
					key = m
					break
				end
				cur = cur.Parent
			end
			local id = key and imageIds[ICONS[key] or ""]
			if type(id) == "number" and id > 0 and d.Image == "" then
				d.Image = "rbxassetid://" .. id
			end
		end
	end
end

local function watchStand()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		local function try(c: Instance)
			if c.Name == "PassStand" then
				task.wait(1)
				dressStand(c)
			end
		end
		world.ChildAdded:Connect(try)
		local s = world:FindFirstChild("PassStand", true)
		if s then
			dressStand(s)
		end
	end)
end

function Store.Start()
	local mod = Ctx.Shared:FindFirstChild("ImageIds")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			imageIds = res
		end
	end
	build()
	watchStand()

	-- HUD button: left, under the stats panel
	local gui = Widgets.screen("MBDStoreHud", 7, false)
	local small = Widgets.small()
	local h = if small then 48 else 56
	local b = Widgets.button(gui, W.Button, function()
		Store.open(nil, nil)
	end, "Good", {
		Name = "Store",
		BackgroundColor3 = P.PriceTag,
		Position = UDim2.fromOffset(12, 180),
		Size = UDim2.fromOffset(if small then 64 else 70, h),
	})
	HudLayout.bind(b, "store")
	local tag = Widgets.text(b, "R$", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -8),
		Size = UDim2.fromOffset(30, 20),
		BackgroundTransparency = 0,
		BackgroundColor3 = C.Backboard,
		TextColor3 = P.PriceTag,
		ZIndex = 4,
	}, { max = 14, stroke = 0 })
	HudKit.corner(tag, 8)

	-- The Starter slot (HudLayout "starter"): the early-bird offer with its real countdown while the server says it's
	-- open; after buying, the boost's "2x TICKETS 24:10" (counts only while playing). Hidden otherwise.
	local sh = Instance.new("TextButton")
	sh.Name = "Starter"
	sh.Text = ""
	sh.AutoButtonColor = true
	sh.BackgroundColor3 = TILE.StarterBundle
	sh.Visible = false
	HudKit.corner(sh, 12)
	HudKit.stroke(sh, C.Gold, 3, 0).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local stt = Widgets.text(sh, W.Starter.Title, {
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.5),
		TextColor3 = C.Flash,
	}, { max = 20 })
	stt.Font = UI.Font
	local stm = Widgets.text(sh, "", {
		Position = UDim2.fromScale(0.05, 0.56),
		Size = UDim2.fromScale(0.9, 0.38),
		TextColor3 = C.Gold,
	}, { max = 16 })
	stm.Font = UI.Font
	sh.Activated:Connect(function()
		if starterState() == "open" then
			Store.open("offers", "StarterBundle")
		else
			Feedback.toast(W.Boost.Tip, "info", 3)
		end
	end)
	sh.Parent = gui
	starterHud, starterHudTitle, starterHudTimer = sh, stt, stm
	HudLayout.bind(sh, "starter")

	-- The can't-afford flow: Upgrades / FloorBuy emit it; the kit shop's Buy is wrapped here (it reports "funds")
	Ctx.on("CantAfford", function(item: any)
		if type(item) == "string" then
			Store.cantAfford(item)
		end
	end)
	local act = KitClient.act
	KitClient.act = function(action: any, a: any, b2: any, opts: any): any
		local r = act(action, a, b2, opts)
		if action == KitClient.Protocol.Actions.Buy and type(r) == "table" and not r.ok and r.reason == "funds" and type(a) == "string" then
			Store.cantAfford("shop:" .. a)
		end
		return r
	end
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 1 then
			acc = 0
			if (modal and modal.isOpen()) or sh.Visible or LocalPlayer:GetAttribute("BoostLeft") then
				paintOffers()
			end
		end
	end)

	Ctx.on("OpenStore", function(t: any, key: any)
		Store.open(if type(t) == "string" then t else nil, if type(key) == "string" then key else nil)
	end)
	LocalPlayer.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 5) == "Pass_" or name == "InviteBonus" or name == "StarterEnds" or name == "BoostLeft" then
			paintAll()
		end
	end)
	Ctx.on("State", function()
		if modal and modal.isOpen() then
			paintAll()
		else
			paintOffers()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(onPrompt)

	-- Results
	Ctx.on("GE:Purchase", function(p: any)
		if type(p) ~= "table" or type(p.key) ~= "string" then
			return
		end
		local key = p.key
		local amount = tonumber(p.amount)
		if amount and amount > 0 then
			Feedback.banner(string.format(W.Granted, Format.commas(amount)), C.Gold, 2.6, W.Thanks)
			Ctx.emit("TicketsArrive", nil)
		else
			Feedback.banner(string.upper(words(key).Name), TILE[key] or C.Gold, 2.6, W.Thanks)
		end
		Feedback.confetti(60)
		Feedback.flash(C.Gold, 0.25)
		Audio.play("Buy", 1, 0.8)
		Audio.play("Fanfare", 1, 0.5)
		paintAll()
		if key == "StarterBundle" then
			Feedback.toast(W.Starter.Bought, "gold", 4)
		end
		if PACKS[key] then
			refreshQuotes()
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, _productId: number, purchased: boolean)
		prompting = false
		if userId == LocalPlayer.UserId and not purchased then
			paintAll()
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(plr: Player, _passId: number, purchased: boolean)
		prompting = false
		if plr == LocalPlayer and purchased then
			Feedback.toast(W.Thanks, "gold", 3)
		end
	end)
	Ctx.on("Fx:ServerFever", function(p: any)
		local who = if type(p) == "table" then Format.name(tostring(p.name or ""), 14) else ""
		Feedback.banner(string.format(W.ServerFeverAnnounce, who), C.Pink, 3)
		Feedback.confetti(50)
	end)

	-- Upsell triggers
	Ctx.on("FallActive", function(on: boolean)
		fallActive = on
	end)
	Ctx.on("GE:FloorUnlocked", function(p: any)
		if type(p) == "table" and tonumber(p.floor) == 3 then
			task.delay(4, function()
				upsell("FlyingCarpet", W.Upsell and W.Upsell.Carpet)
			end)
		end
	end)
	Ctx.on("State", function(s: any)
		if not upsellShown and type(s) == "table" and (tonumber(s.afk) or 0) >= 300 then
			upsell("DoubleBalls", W.Upsell and W.Upsell.DoubleBalls)
		end
	end)
end

return Store
