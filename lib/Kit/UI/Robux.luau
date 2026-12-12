--!strict
--[[
	Lib.Kit.UI.Robux (Kit v2): the Robux store panel for Kit.Server.Robux / Offers (client only). Separate from the
	currency Shop. Tabs: Offers (the starter bundle while its server window is open, the Daily Deal), Passes and
	Packs. Every price, amount and timer is the server's (Catalog.robux, State.robux / State.offers, attributes);
	BUY sends KitAction RobuxBuy(key) and the server prompts. Generalised from game 002's Store.

	Robux.Start(ctx, settings?)   ctx = { client, content, theme, fx, sound? }
		settings = { names = { [key]: string }?, descs = { [key]: string }?, icons = { [key]: "rbxassetid://..." }? }
	Robux.open(tab?: "offers" | "passes" | "products")    Robux.modal
	Also: a prompt with KitAction = "Passes" (Lib.Kit.World.Booth.stand's counter) opens the panel; KitEvent
	Purchase -> a banner + confetti; KitEvent Offer (can't afford) -> "<pack> covers it: +N" toast.
]]
local ProximityPromptService = game:GetService("ProximityPromptService")

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)

type Map = { [string]: any }

local Robux = {}
Robux.modal = nil :: Map?

local ctx: Map = {}
local S: Map = {}
local tab = "offers"

local function nameOf(key: string, def: Map?): string
	return (S.names and S.names[key]) or (def and def.name) or Format.itemName({ id = key })
end

local function card(parent: Instance, key: string, title: string, sub: string, price: string, owned: boolean, order: number): TextLabel
	local C = ctx.theme.Colors
	local words = ctx.content.Robux
	local f = Widgets.panel(parent, { Size = UDim2.new(1, -8, 0, 64), LayoutOrder = order }, true)
	if S.icons and S.icons[key] then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = S.icons[key]
		img.Size = UDim2.fromOffset(52, 52)
		img.Position = UDim2.fromOffset(6, 6)
		img.Parent = f
	end
	Widgets.text(f, title, { Position = UDim2.fromOffset(64, 4), Size = UDim2.new(1, -200, 0, 30), TextXAlignment = Enum.TextXAlignment.Left }, { max = 24 })
	local subLabel = Widgets.text(f, sub, {
		Position = UDim2.fromOffset(64, 34),
		Size = UDim2.new(1, -200, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
	}, { body = true, max = 18 })
	local b = Widgets.button(f, if owned then words.Owned else price, function()
		if owned then
			return
		end
		ctx.client.actAsync("RobuxBuy", key, nil, function(r: Map)
			if not r.ok and r.reason == "soon" then
				ctx.fx.toast(ctx.content.Reasons.soon, "info")
			end
		end)
	end, if owned then "Dark" else "Good", { Size = UDim2.fromOffset(120, 48), Position = UDim2.new(1, -128, 0, 8) })
	b.Active = not owned
	return subLabel
end

local function paint()
	local m = Robux.modal
	local cat = ctx.client.catalog()
	local st = ctx.client.state()
	if not m or not cat or not cat.robux then
		return
	end
	local words = ctx.content.Robux
	local body: Frame = m.list
	for _, ch in body:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local ownedSet: { [string]: boolean } = {}
	for _, k in (st and st.robux and st.robux.passes) or {} do
		ownedSet[k] = true
	end
	local function price(def: Map): string
		if (def.id or 0) <= 0 then
			return words.Soon
		end
		return ctx.content.format(words.Price, { robux = def.robux or "?" })
	end
	local o = 0
	local starterKey = S.starterKey or "StarterBundle"
	if tab == "offers" then
		local of = st and st.offers
		for _, def in cat.robux.products do
			local left = if of and of.starter then (of.starter.endsAt or 0) - ctx.client.now() else 0
			if def.key == starterKey and of and of.starter.available and left > 0 then
				o += 1
				local sub = ctx.content.format(words.StarterEnds, { time = Format.clock(left) })
					.. "  "
					.. ctx.content.format(words.Amount, { amount = Format.short(of.starter.amount) })
				card(body, def.key, words.Starter, sub, price(def), false, o)
			end
		end
		if of and of.deal and of.deal.key ~= "" then
			for _, def in cat.robux.products do
				if def.key == of.deal.key then
					o += 1
					local title = ctx.content.format(words.Deal, { pct = math.floor((of.deal.bonus or 0) * 100) })
					local sub = nameOf(def.key, def) .. "  " .. ctx.content.format(words.Amount, { amount = Format.short(of.deal.amount) })
					card(body, def.key, title, sub, price(def), false, o)
				end
			end
		end
	elseif tab == "passes" then
		for _, def in cat.robux.passes do
			o += 1
			card(body, def.key, nameOf(def.key, def), (S.descs and S.descs[def.key]) or "", price(def), ownedSet[def.key] == true, o)
		end
	else
		for _, def in cat.robux.products do
			if def.key ~= starterKey then
				o += 1
				local desc = (S.descs and S.descs[def.key]) or ""
				local subLabel = card(body, def.key, nameOf(def.key, def), desc, price(def), false, o)
				ctx.client.actAsync("Quote", def.key, nil, function(r: Map)
					local amount = r.ok and r.data and tonumber(r.data.amount) or 0
					if amount and amount > 0 and subLabel.Parent then
						subLabel.Text = ctx.content.format(words.Amount, { amount = Format.short(amount) }) .. "  " .. desc
					end
				end)
			end
		end
	end
end

function Robux.open(which: string?)
	local m = Robux.modal
	if not m then
		return
	end
	if which then
		tab = which
		if m.select then
			m.select(which)
		end
	end
	m.open()
	paint()
end

function Robux.Start(c: Map, settings: Map?)
	ctx = c
	S = settings or {}
	local words = ctx.content.Robux
	local m = Widgets.modal("KitRobux", words.Title)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.new(0, 0, 0, 56)
	list.Size = UDim2.new(1, 0, 1, -56)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.Parent = m.body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	m.list = list
	m.select = Widgets.tabs(m.body, {
		{ key = "offers", label = words.Offers },
		{ key = "passes", label = words.Passes },
		{ key = "products", label = words.Products },
	}, function(k: string)
		tab = k
		paint()
	end)
	Robux.modal = m
	ctx.client.on("State", function()
		if m.isOpen() then
			paint()
		end
	end)
	ctx.client.on("Purchase", function(p: Map)
		ctx.fx.banner(words.Thanks, ctx.theme.Colors.Gold, 2.5, nameOf(tostring(p.key), nil))
		ctx.fx.confetti(40)
		if ctx.sound then
			ctx.sound("Buy")
		end
	end)
	ctx.client.on("Offer", function(p: Map)
		ctx.fx.toast(ctx.content.format(words.NotEnough, { currency = ctx.content.Currency }), "bad")
		ctx.fx.toast(ctx.content.format(words.Covers, { pack = nameOf(tostring(p.pack), nil), amount = Format.short(p.amount) }), "gold")
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Passes" then
			Robux.open("passes")
		end
	end)
end

return Robux
