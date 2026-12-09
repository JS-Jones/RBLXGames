--!strict
--[[
	Lib.Kit.UI.Collection: the collection panel (client only).
	  header  found/total with a progress bar
	  slots   the N equip slots (tap one to select it; X clears it: CollectEquip(slot, ""))
	  grid    every item by tier: found ones in their colours with a rarity-coloured border, tier name and count;
	          unfound ones as dark "?" silhouettes (their rarity colour still shows, so players know what to chase).
	          Tap a found item to put it in the selected slot (CollectEquip(slot, id)).
	Also toasts every KitEvent "Found" ("NEW! name" with confetti, or "name again").

	Collection.Start(ctx, settings?)
		settings = { foundToasts = true, confetti = true }
	Collection.open()   Collection.close()   Collection.isOpen(): boolean   Collection.modal: Modal?
	Sounds (ctx.sound): Found, Equip
]]

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

local Collection = {}
Collection.modal = nil :: { [string]: any }?

type Map = { [string]: any }

local DEFAULTS = { foundToasts = true, confetti = true }

local ctx: Map = {}
local settings: Map = {}
local built = false
local selectedSlot = 1
local grid: ScrollingFrame? = nil
local slotRow: Frame? = nil
local countLabel: TextLabel? = nil
local setBar: ((number) -> ())? = nil

local function tierColor(tier: any): Color3
	local r = ctx.theme.Rarity or {}
	return r[tostring(tier)] or ctx.theme.Colors.Accent2
end

local function coll(): Map?
	local st = ctx.client.state()
	return if st then st.coll else nil
end

local function itemById(id: string): Map?
	local cat = ctx.client.catalog()
	local c = cat and cat.collection
	if c and type(c.items) == "table" then
		for _, it in c.items do
			if it.id == id then
				return it
			end
		end
	end
	return nil
end

local repaint: () -> ()

local function equip(slot: number, id: string)
	local r = ctx.client.act(ctx.client.Protocol.Actions.CollectEquip, slot, id)
	if r.ok then
		ctx.sound("Equip")
	end
	repaint()
end

local function paintSlots()
	local row = slotRow
	if not row then
		return
	end
	local C = ctx.theme.Colors
	local words = ctx.content
	for _, ch in row:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local cs = coll()
	local slots = if cs then tonumber(cs.slots) or 0 else 0
	if selectedSlot > slots then
		selectedSlot = 1
	end
	for i = 1, slots do
		local id = cs and cs.equipped and cs.equipped[i] or ""
		local item = if id ~= "" then itemById(id) else nil
		local f = Widgets.panel(row, { Name = "Slot" .. i, Size = UDim2.new(0, 150, 1, 0), LayoutOrder = i }, true)
		local stroke = f:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if i == selectedSlot then C.Accent else C.Panel
			stroke.Thickness = if i == selectedSlot then 3 else 2
			stroke.Transparency = 0
		end
		local pick = Instance.new("TextButton")
		pick.Name = "Select"
		pick.Text = ""
		pick.BackgroundTransparency = 1
		pick.Size = UDim2.fromScale(1, 1)
		pick.Parent = f
		pick.Activated:Connect(function()
			selectedSlot = i
			ctx.sound("Click")
			paintSlots()
		end)
		local swHolder = Instance.new("Frame")
		swHolder.BackgroundTransparency = 1
		swHolder.Position = UDim2.fromOffset(6, 6)
		swHolder.Size = UDim2.new(0, 40, 1, -12)
		swHolder.Parent = f
		if item then
			Widgets.swatch(swHolder, item.look, nil, "round")
		end
		Widgets.text(f, if item then Format.itemName(item) else words.format(words.Collection.Slot, { slot = i }), {
			Position = UDim2.fromOffset(50, 4),
			Size = UDim2.new(1, if item then -100 else -56, 1, -8),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if item then tierColor(item.tier) else C.TextDim,
		}, { body = true, max = 18 })
		if item then
			Widgets.button(f, "X", function()
				equip(i, "")
			end, "Bad", {
				Name = "Clear",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -3, 0.5, 0),
				Size = UDim2.fromOffset(44, 44),
			})
		end
	end
end

local function itemCard(parent: Instance, e: Map, order: number)
	local C = ctx.theme.Colors
	local words = ctx.content
	local item = e.item
	local tc = tierColor(e.tier)
	local f = Widgets.panel(parent, { Name = tostring(item.id), LayoutOrder = order }, true)
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = tc
		stroke.Thickness = if e.equipped then 4 else 2
		stroke.Transparency = if e.owned then 0 else 0.5
	end
	local swHolder = Instance.new("Frame")
	swHolder.BackgroundTransparency = 1
	swHolder.Position = UDim2.fromScale(0.2, 0.06)
	swHolder.Size = UDim2.fromScale(0.6, 0.46)
	swHolder.Parent = f
	if e.owned then
		local sw = Widgets.swatch(swHolder, item.look, nil, "round")
		sw.AnchorPoint = Vector2.new(0.5, 0)
		sw.Position = UDim2.fromScale(0.5, 0)
	else
		local sil = Widgets.swatch(swHolder, { color = C.PanelDark, color2 = Color3.new(0, 0, 0) }, nil, "round")
		sil.AnchorPoint = Vector2.new(0.5, 0)
		sil.Position = UDim2.fromScale(0.5, 0)
		Widgets.text(sil, "?", { TextColor3 = tc, TextTransparency = 0.2 }, { max = 44, stroke = 0 })
	end
	Widgets.text(f, if e.owned then Format.itemName(item) else words.CollectionUI.Locked, {
		Position = UDim2.fromScale(0.04, 0.54),
		Size = UDim2.fromScale(0.92, 0.18),
		TextColor3 = if e.owned then C.Text else C.TextDim,
	}, { max = 20 })
	Widgets.text(f, tostring(e.tier) .. (if e.count > 1 then "  " .. words.format(words.CollectionUI.Count, { count = e.count }) else ""), {
		Position = UDim2.fromScale(0.04, 0.72),
		Size = UDim2.fromScale(0.92, 0.12),
		TextColor3 = tc,
	}, { body = true, max = 16 })
	if e.owned then
		local tap = Instance.new("TextButton")
		tap.Name = "Equip"
		tap.Text = ""
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.Parent = f
		tap.Activated:Connect(function()
			HudKit.pop(f, 0.92)
			equip(selectedSlot, item.id)
		end)
		if e.equipped then
			local tag = Widgets.text(f, words.Shop.Equipped, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -2),
				Size = UDim2.fromScale(0.9, 0.13),
				TextColor3 = C.Good,
			}, { body = true, max = 14 })
			tag.ZIndex = 2
		end
	end
end

repaint = function()
	local g = grid
	if not g then
		return
	end
	local view, found, total = Format.collectionView(ctx.client.catalog(), coll())
	local cl = countLabel
	if cl then
		cl.Text = ctx.content.format(ctx.content.Collection.Found, { found = found, total = total })
	end
	local sb = setBar
	if sb then
		sb(if total > 0 then found / total else 0)
	end
	paintSlots()
	for _, ch in g:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	for i, e in view do
		itemCard(g, e, i)
	end
end

local function build()
	local m = Collection.modal
	if built or not m or not ctx.client.catalog() then
		return
	end
	built = true
	local C = ctx.theme.Colors
	local words = ctx.content
	local body: Frame = m.body
	local header: Frame = m.header
	countLabel = Widgets.text(header, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 6),
		Size = UDim2.new(0.3, 0, 0, 26),
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, { body = true, max = 20 })
	local _, set = HudKit.bar(header, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 36),
		Size = UDim2.new(0.3, 0, 0, 10),
	}, C.Good)
	setBar = set
	local row = Instance.new("Frame")
	row.Name = "Slots"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 54)
	row.Parent = body
	local rl = HudKit.list(row, 8, true)
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Left
	slotRow = row
	Widgets.text(body, words.CollectionUI.Hint, {
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = C.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { body = true, max = 16 })
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(0, 82)
	holder.Size = UDim2.new(1, 0, 1, -82)
	holder.Parent = body
	grid = Widgets.grid(holder, UDim2.new(0.25, -10, 0, 160))
end

function Collection.open()
	local m = Collection.modal
	if not m then
		return
	end
	build()
	repaint()
	m.open()
end

function Collection.close()
	local m = Collection.modal
	if m then
		m.close()
	end
end

function Collection.isOpen(): boolean
	local m = Collection.modal
	return m ~= nil and m.isOpen()
end

function Collection.Start(c: Map, s: Map?)
	ctx = c
	settings = Format.merge(DEFAULTS, s)
	local words = ctx.content
	Collection.modal = Widgets.modal("Collection", words.Collection.Title)
	local client = ctx.client
	local P = client.Protocol
	client.on(P.Events.State, function()
		if Collection.isOpen() then
			repaint()
		end
	end)
	if settings.foundToasts then
		client.on(P.Events.Found, function(p: Map)
			local item = itemById(tostring(p.id))
			local name = if item then Format.itemName(item) else tostring(p.id)
			if p.isNew then
				ctx.fx.toast(words.format(words.Found.New, { name = name }), "gold", 3)
				ctx.fx.banner(words.Collection.New, tierColor(p.tier), 1.2, name)
				if settings.confetti then
					ctx.fx.confetti(40)
				end
			else
				ctx.fx.toast(words.format(words.Found.Again, { name = name }), "info")
			end
			ctx.sound("Found")
		end)
	end
end

return Collection
