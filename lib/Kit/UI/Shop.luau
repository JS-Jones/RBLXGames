--!strict
--[[
	Lib.Kit.UI.Shop: the shop panel (client only): tabs per kind (skins, trails, abilities, then any game kinds), a
	card per item with its colour swatch, name, price and state. Buttons: "Buy N" (or the dimmed price when you can't
	afford it; the server still decides), "Equip", "Equipped" (tap to unequip). A successful buy equips the item.
	Everything is sent as a KitAction (Buy / Equip / Unequip); the cards repaint from every State.

	Shop.Start(ctx, settings?)
		settings = { autoEquip = true (equip right after buying), confetti = true }
	Shop.open(kind?)   Shop.close()   Shop.isOpen(): boolean   Shop.modal: Modal?
	Sounds (ctx.sound): Buy, Equip
]]

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)

local Shop = {}
Shop.modal = nil :: { [string]: any }?

type Map = { [string]: any }

local DEFAULTS = { autoEquip = true, confetti = true }

local ctx: Map = {}
local settings: Map = {}
local currentKind: string? = nil
local grid: ScrollingFrame? = nil
local balanceLabel: TextLabel? = nil
local selectTab: ((string) -> ())? = nil
local built = false

local function coins(): number
	local st = ctx.client.state()
	local a = tonumber(ctx.client.attr(ctx.client.Protocol.Attr.Coins))
	return a or (if st then tonumber(st.coins) or 0 else 0)
end

local function shopState(): Map?
	local st = ctx.client.state()
	return if st then st.shop else nil
end

local function act(action: string, a: any): Map
	return ctx.client.act(action, a)
end

local repaint: () -> ()

local function card(parent: Instance, item: Map, order: number)
	local C = ctx.theme.Colors
	local words = ctx.content
	local A = ctx.client.Protocol.Actions
	local stateName = Format.itemState(item, shopState(), coins())
	local f = Widgets.panel(parent, { Name = tostring(item.id), LayoutOrder = order }, true)
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if stateName == "equipped" then C.Good elseif stateName == "owned" then C.Accent2 else C.Panel
		stroke.Thickness = if stateName == "equipped" then 3 else 2
		stroke.Transparency = 0
	end
	local shape = if item.kind == "trail" then "stripe" elseif item.kind == "ability" then "round" else "box"
	local swatchHolder = Instance.new("Frame")
	swatchHolder.BackgroundTransparency = 1
	swatchHolder.Position = UDim2.fromScale(0.15, 0.05)
	swatchHolder.Size = UDim2.fromScale(0.7, if shape == "stripe" then 0.2 else 0.36)
	if shape == "stripe" then
		swatchHolder.Position = UDim2.fromScale(0.08, 0.15)
		swatchHolder.Size = UDim2.fromScale(0.84, 0.16)
	end
	swatchHolder.Parent = f
	local sw = Widgets.swatch(swatchHolder, item.look, nil, shape)
	if shape == "round" then
		sw.AnchorPoint = Vector2.new(0.5, 0)
		sw.Position = UDim2.fromScale(0.5, 0)
		Widgets.text(sw, string.upper(string.sub(Format.itemName(item), 1, 1)), {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = Widgets.textOn((item.look and item.look.color) or C.Accent2),
		}, { max = 40, stroke = 0 })
	end
	Widgets.text(f, Format.itemName(item), {
		Name = "ItemName",
		Position = UDim2.fromScale(0.05, 0.43),
		Size = UDim2.fromScale(0.9, 0.17),
	}, { max = 22 })
	local subText = ""
	if item.kind == "ability" and tonumber(item.cooldown) then
		subText = words.format(words.Shop.Cooldown, { s = item.cooldown })
	end
	if subText ~= "" then
		Widgets.text(f, subText, {
			Position = UDim2.fromScale(0.05, 0.6),
			Size = UDim2.fromScale(0.9, 0.11),
			TextColor3 = C.TextDim,
		}, { body = true, max = 16 })
	end
	local label: string
	local style: string
	if stateName == "equipped" then
		label = words.Shop.Equipped
		style = "Good"
	elseif stateName == "owned" then
		label = words.Shop.Equip
		style = "Accent2"
	elseif stateName == "buy" then
		label = words.Shop.Buy .. " " .. Format.short(item.price)
		style = "Accent"
	else
		label = Format.short(item.price) .. " " .. tostring(words.Currency)
		style = "Dark"
	end
	local b = Widgets.button(f, label, function()
		if stateName == "equipped" then
			local r = act(A.Unequip, item.kind)
			if r.ok then
				ctx.sound("Equip")
			end
		elseif stateName == "owned" then
			local r = act(A.Equip, item.id)
			if r.ok then
				ctx.sound("Equip")
				ctx.fx.toast(words.format(words.Ok.Equip, { name = Format.itemName(item) }), "good")
			end
		else
			local r = act(A.Buy, item.id)
			if r.ok then
				ctx.sound("Buy")
				ctx.fx.toast(words.format(words.Shop.Bought, { name = Format.itemName(item) }), "gold")
				if settings.confetti then
					ctx.fx.confetti(30)
				end
				if settings.autoEquip then
					act(A.Equip, item.id)
				end
			end
		end
		repaint()
	end, style, {
		Name = "Action",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(0.88, 0, 0, 46),
	})
	if stateName == "funds" then
		b.TextColor3 = C.TextDim
	end
end

repaint = function()
	local g = grid
	local kind = currentKind
	local bl = balanceLabel
	if bl then
		bl.Text = Format.commas(coins())
	end
	if not g or not kind then
		return
	end
	for _, ch in g:GetChildren() do
		if ch:IsA("Frame") or ch:IsA("TextLabel") then
			ch:Destroy()
		end
	end
	local items = Format.shopItems(ctx.client.catalog(), kind)
	if #items == 0 then
		Widgets.text(g, ctx.content.Shop.Empty, { Size = UDim2.new(1, 0, 0, 40) }, { body = true, max = 22 })
	end
	for i, item in items do
		card(g, item, i)
	end
end

local function build()
	local m = Shop.modal
	local cat = ctx.client.catalog()
	if built or not m or not cat then
		return
	end
	built = true
	local C = ctx.theme.Colors
	local words = ctx.content
	local header: Frame = m.header
	local chip = Widgets.panel(header, {
		Name = "Balance",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -60, 0.5, 0),
		Size = UDim2.new(0.3, 0, 0, 40),
	})
	Widgets.coinIcon(chip, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(28, 28) })
	balanceLabel = Widgets.text(chip, "0", {
		Position = UDim2.fromOffset(40, 4),
		Size = UDim2.new(1, -46, 1, -8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Coin,
	}, { max = 24 })

	local kinds = Format.kinds(cat)
	local tabItems = {}
	for _, k in kinds do
		table.insert(tabItems, { key = k, label = words.Kinds[k] or Format.itemName({ id = k }) })
	end
	local body: Frame = m.body
	selectTab = Widgets.tabs(body, tabItems, function(k: string)
		currentKind = k
		repaint()
	end)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(0, 54)
	holder.Size = UDim2.new(1, 0, 1, -54)
	holder.Parent = body
	local g = Widgets.grid(holder, UDim2.new(1 / 3, -10, 0, 196))
	grid = g
	currentKind = kinds[1]
	if currentKind and selectTab then
		selectTab(currentKind)
	end
end

function Shop.open(kind: string?)
	local m = Shop.modal
	if not m then
		return
	end
	build()
	if kind and selectTab then
		currentKind = kind
		selectTab(kind)
	end
	repaint()
	m.open()
end

function Shop.close()
	local m = Shop.modal
	if m then
		m.close()
	end
end

function Shop.isOpen(): boolean
	local m = Shop.modal
	return m ~= nil and m.isOpen()
end

function Shop.Start(c: Map, s: Map?)
	ctx = c
	settings = Format.merge(DEFAULTS, s)
	Shop.modal = Widgets.modal("Shop", ctx.content.Shop.Title)
	ctx.client.on(ctx.client.Protocol.Events.State, function()
		if Shop.isOpen() then
			repaint()
		end
	end)
end

return Shop
