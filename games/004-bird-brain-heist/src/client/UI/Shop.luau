--!strict
--[[
	Shop: the lobby booth shop (ui-engineer; GDD §14). A game screen over the kit Shop protocol (KitAction Buy / Equip,
	State.shop, Catalog.shop), because the kit panel only draws colour swatches: this one adds 3D turntable previews
	(UI/Preview: bird + hat + trail together), rarity frames (Theme.Rarity, the card colours), booth tabs and
	Robux-only items (item.pass = a Config.Robux pass key: the button prompts that pass via KitAction RobuxBuy).
	  Booths: BirdCoop (bird) · HatRack (hat) · TrailStand (trail, poof) · Armory (turret, shell) · nil = every kind.
	  Tiles: rarity stroke + ribbon (Legendary gradient), a small preview, the name, the price / OWNED / EQUIPPED / R$ lock.
	  The big preview + one action button: BUY n · EQUIP · EQUIPPED · R$ pass · BUY n (dimmed) when short. A short
	  BUY still goes to the server (the kit Offers guardrails decide the can't-afford pack); a KitEvent Offer then shows
	  "<pack> covers it" with a GET button here (the player's own click prompts it; never automatic).
	  Equipping mid-match: "Equipped! You'll wear it next match." (the bird is locked at match start).
	Every word is Content (Buttons, Items, Rarity, Lobby, Store, Kit). The server decides every outcome.

	Shop.Start()   Shop.open(booth?: string, kind?: string)   Shop.close()   Shop.isOpen(): boolean
	Shop.allowed(): boolean   (lobby, results, spectating / out, or safe in the Goal nest; never in Draft or Crossing)
	Shop.onOpenStore: (() -> ())?   set by UI/Lobby: the header "STORE" button
]]

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)
local Preview = require(script.Parent.Preview)

local Shop = {}
Shop.onOpenStore = nil :: (() -> ())?

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local Widgets: any = nil
local Format: any = nil
local modal: Map? = nil
local kinds: { string } = HudMath.KINDS
local kind = "bird"
local selected: { [string]: string } = {} -- kind -> item id
local grid: ScrollingFrame? = nil
local tabsHolder: Frame? = nil
local big: Map? = nil
local nameLabel: TextLabel? = nil
local rarityLabel: TextLabel? = nil
local noteLabel: TextLabel? = nil
local actionBtn: TextButton? = nil
local balanceLabel: TextLabel? = nil
local offerBar: Frame? = nil
local offerText: TextLabel? = nil
local offerPack: string? = nil
local tileViews: { Map } = {}

local function client(): any
	return Ctx.kit.client
end

local function state(): Map?
	local cl = client()
	return if cl then cl.state() else nil
end

local function coins(): number
	local cl = client()
	if not cl then
		return 0
	end
	local a = tonumber(cl.attr(cl.Protocol.Attr.Coins))
	local st = cl.state()
	return a or (if st then tonumber(st.coins) or 0 else 0)
end

local function passes(): { string }
	local st = state()
	return (st and st.robux and st.robux.passes) or {}
end

local function itemName(item: Map): string
	local n = Content.Items[item.id]
	if type(n) == "string" then
		return n
	end
	return if type(item.name) == "string" then item.name else tostring(item.id)
end

local function catalogItems(): { Map }
	local cl = client()
	return HudMath.shopItems(cl and cl.catalog(), kinds)
end

local function itemById(id: string?): Map?
	if not id then
		return nil
	end
	local cl = client()
	local cat = cl and cl.catalog()
	for _, it in (cat and cat.shop) or {} do
		if it.id == id then
			return it
		end
	end
	return nil
end

local function equipped(k: string): Map?
	local st = state()
	local eq = st and st.shop and st.shop.equipped
	return itemById(if type(eq) == "table" then eq[k] else nil)
end

local function stateOf(item: Map): string
	local st = state()
	return HudMath.itemState(item, st and st.shop, coins(), passes())
end

function Shop.allowed(): boolean
	local kp = Ctx.kitPhase()
	if kp ~= "Playing" then
		return true
	end
	if Ctx.isTurret() or Ctx.phase() == "Draft" then
		return false
	end
	local st = Ctx.state()
	return st == "out" or st == "spectate" or st == "crossed"
end

-- kit {name} templates (Content.Kit merged with the kit words)
local function fill(template: string, params: Map): string
	local words = Ctx.kit.content
	if words and type(words.format) == "function" then
		local ok, res = pcall(words.format, template, params)
		if ok and type(res) == "string" then
			return res
		end
	end
	return (string.gsub(template, "{(%w+)}", function(k)
		return tostring(params[k] or "")
	end))
end

local function toast(text: string, kindName: string)
	local fx = Ctx.kit.fx
	if fx then
		pcall(fx.toast, text, kindName)
	end
end

local function previewSpec(item: Map): Map
	local bird = equipped("bird")
	local hat = equipped("hat")
	return {
		kind = item.kind,
		id = item.id,
		look = item.look,
		bird = bird and bird.id or "CityPigeon",
		birdLook = bird and bird.look,
		hat = hat and hat.id,
		hatLook = hat and hat.look,
	}
end

local repaint: () -> ()

local function priceText(item: Map, st: string): (string, string)
	local B = Content.Buttons
	if st == "equipped" then
		return B.Equipped, "Good"
	elseif st == "owned" then
		return B.Equip, "Accent2"
	elseif st == "pass" then
		local cl = client()
		local cat = cl and cl.catalog()
		for _, def in (cat and cat.robux and cat.robux.passes) or {} do
			if def.key == item.pass and (tonumber(def.id) or 0) > 0 then
				return "R$ " .. tostring(def.robux), "Good"
			end
		end
		return Content.Store.Soon, "Dark"
	end
	return B.Buy .. " " .. Format.short(tonumber(item.price) or 0), if st == "buy" then "Accent" else "Dark"
end

local function doAction(item: Map)
	local cl = client()
	if not cl then
		return
	end
	local A = cl.Protocol.Actions
	local st = stateOf(item)
	if st == "equipped" then
		return
	elseif st == "owned" then
		local r = cl.act(A.Equip, item.id)
		if r.ok then
			Ctx.sound("Equip", { volume = 0.6 })
			local words = Ctx.kit.content
			local okWord = words and words.Ok and words.Ok.Equip
			toast(if Ctx.kitPhase() == "Playing" then Content.Lobby.EquipNextMatch elseif type(okWord) == "string" then fill(okWord, { name = itemName(item) }) else itemName(item), "good")
		end
	elseif st == "pass" then
		cl.actAsync(A.RobuxBuy or "RobuxBuy", item.pass, nil, function(r: Map)
			if not r.ok and r.reason == "soon" then
				toast(Content.Store.Soon, "info")
			end
		end)
	else
		local r = cl.act(A.Buy, item.id, nil, { quiet = true })
		if r.ok then
			Ctx.sound("Buy", { volume = 0.7 })
			local fx = Ctx.kit.fx
			if fx then
				pcall(fx.confetti, 40)
				pcall(fx.banner, string.upper(itemName(item)), Theme.Rarity[HudMath.itemRarity(item)] or C.LoafGold, 1.6, Content.Store.Thanks)
			end
			local r2 = cl.act(A.Equip, item.id, nil, { quiet = true })
			if r2.ok and Ctx.kitPhase() == "Playing" then
				toast(Content.Lobby.EquipNextMatch, "good")
			end
			local b = actionBtn
			if b then
				Style.pop(b, 1.25)
			end
		elseif r.reason == "funds" then
			local left = math.max(0, (tonumber(item.price) or 0) - coins())
			toast(fill(Content.Kit.NextGoal.Save, { left = Format.commas(left), name = itemName(item) }), "bad")
			Ctx.sound("Error", { volume = 0.5 })
		elseif r.reason and r.reason ~= "busy" and r.reason ~= "limited" then
			local words = Ctx.kit.content
			toast((words and words.Reasons[r.reason]) or Content.Kit.Reasons.blocked, "bad")
		end
	end
	repaint()
end

local function selectItem(item: Map)
	selected[item.kind] = item.id
	kind = item.kind
	repaint()
end

local function tile(parent: Instance, item: Map, order: number)
	local rarity = HudMath.itemRarity(item)
	local rc = Theme.Rarity[rarity] or C.Frost
	local fx = Theme.RarityFx[rarity] or {}
	local st = stateOf(item)
	local isSel = selected[item.kind] == item.id
	local b = Style.button(parent, { Name = "Tile_" .. tostring(item.id), LayoutOrder = order })
	b.BackgroundColor3 = UI.PanelColor
	Style.corner(b, 10)
	local stroke = Style.stroke(b, rc, if isSel then 5 else 3)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	if fx.Gradient then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(fx.Gradient[1], fx.Gradient[2])
		g.Rotation = 45
		g.Parent = stroke
	end
	-- rarity ribbon
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.BackgroundColor3 = rc
	ribbon.BorderSizePixel = 0
	ribbon.Size = UDim2.fromScale(1, 0.13)
	ribbon.Parent = b
	Style.corner(ribbon, 8)
	Style.text(ribbon, Content.Rarity[rarity] or rarity, {
		Position = UDim2.fromScale(0.05, 0.1),
		Size = UDim2.fromScale(0.9, 0.8),
		TextColor3 = C.Ink,
		TextStrokeTransparency = 1,
	}, UI.FontBody, 14)
	-- preview (3D for models, swatch / streak / burst for the rest)
	local pv = Preview.new(b, {
		Position = UDim2.fromScale(0.05, 0.14),
		Size = UDim2.fromScale(0.9, 0.48),
	})
	pcall(pv.show, previewSpec(item))
	table.insert(tileViews, pv)
	Style.text(b, itemName(item), {
		Name = "ItemName",
		Position = UDim2.fromScale(0.05, 0.62),
		Size = UDim2.fromScale(0.9, 0.15),
	}, UI.Font, 20)
	local label, style = priceText(item, st)
	local chip = Instance.new("Frame")
	chip.Name = "State"
	chip.AnchorPoint = Vector2.new(0.5, 1)
	chip.Position = UDim2.new(0.5, 0, 1, -6)
	chip.Size = UDim2.fromScale(0.86, 0.17)
	chip.BorderSizePixel = 0
	chip.BackgroundColor3 = if style == "Good" then C.Good
		elseif style == "Accent2" then C.KeyCyan
		elseif style == "Accent" then C.LoafGold
		else C.PanelNavyDark
	chip.Parent = b
	Style.corner(chip, 8)
	local txt = if st == "buy" or st == "funds" then Format.short(tonumber(item.price) or 0) else label
	local t = Style.text(chip, txt, {
		Position = UDim2.fromScale(0.05, 0.08),
		Size = UDim2.fromScale(0.9, 0.84),
		TextColor3 = if style == "Dark" then (if st == "funds" then C.TextDim else C.White) else C.Ink,
		TextStrokeTransparency = 1,
	}, UI.Font, 18)
	if st == "buy" or st == "funds" then
		t.TextColor3 = if st == "funds" then C.TextDim else C.Ink
	end
	b.Activated:Connect(function()
		Style.press(b)
		Ctx.sound("Click", { volume = 0.4 })
		selectItem(item)
	end)
end

local function paintBig()
	local items = catalogItems()
	local item = itemById(selected[kind])
	if not item or item.kind ~= kind then
		item = equipped(kind)
		if not item then
			for _, it in items do
				if it.kind == kind then
					item = it
					break
				end
			end
		end
	end
	local nl, rl, ab, nt = nameLabel, rarityLabel, actionBtn, noteLabel
	if not (nl and rl and ab and nt) then
		return
	end
	if not item then
		nl.Text = ""
		rl.Text = ""
		ab.Visible = false
		return
	end
	local it = item :: Map
	selected[kind] = it.id
	local rarity = HudMath.itemRarity(it)
	nl.Text = itemName(it)
	rl.Text = Content.Rarity[rarity] or rarity
	rl.TextColor3 = Theme.Rarity[rarity] or C.Frost
	local st = stateOf(it)
	local label, style = priceText(it, st)
	ab.Visible = true
	ab.Text = label
	ab.BackgroundColor3 = if style == "Good" then C.Good
		elseif style == "Accent2" then C.KeyCyan
		elseif style == "Accent" then C.LoafGold
		else C.PanelNavyDark
	ab.TextColor3 = if style == "Dark" then (if st == "funds" then C.TextDim else C.White) else C.Ink
	if st == "pass" then
		local s = Content.Store[it.pass]
		nt.Text = if type(s) == "table" then s.Name .. ": " .. s.Desc else ""
	elseif st == "funds" then
		local left = math.max(0, (tonumber(it.price) or 0) - coins())
		nt.Text = fill(Content.Kit.NextGoal.Save, { left = Format.commas(left), name = itemName(it) })
	elseif st == "owned" or st == "equipped" then
		nt.Text = if Ctx.kitPhase() == "Playing" and st == "owned" then Content.Lobby.EquipNextMatch else ""
	else
		nt.Text = Content.Store.CosmeticNote
	end
	local bv = big
	if bv then
		pcall(bv.show, previewSpec(it))
	end
end

repaint = function()
	local bl = balanceLabel
	if bl then
		bl.Text = Format.commas(coins())
	end
	local g = grid
	if not g or not modal or not modal.isOpen() then
		return
	end
	for _, v in tileViews do
		pcall(v.destroy)
	end
	table.clear(tileViews)
	for _, ch in g:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local items = catalogItems()
	local n = 0
	for _, item in items do
		if item.kind == kind then
			n += 1
			tile(g, item, n)
		end
	end
	if n == 0 then
		Style.text(g, (Ctx.kit.content and Ctx.kit.content.Shop and Ctx.kit.content.Shop.Empty) or "", { Size = UDim2.new(1, 0, 0, 40) }, UI.FontBody, 22)
	end
	paintBig()
end

local function buildTabs()
	local holder = tabsHolder
	if not holder then
		return
	end
	for _, ch in holder:GetChildren() do
		ch:Destroy()
	end
	local items = {}
	for _, k in kinds do
		table.insert(items, { key = k, label = Content.Kit.Kinds[k] or k })
	end
	local choose = Widgets.tabs(holder, items, function(k: string)
		kind = k
		Ctx.sound("Click", { volume = 0.4 })
		repaint()
	end)
	choose(kind)
end

local function build()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	Format = require(KitUI:WaitForChild("Format")) :: any
	local m = Widgets.modal("DSPShop", Content.Signs.Shop)
	modal = m
	local small = Widgets.small()

	-- header: Crumbs balance + STORE (Robux)
	local header: Frame = m.header
	local chip = Instance.new("Frame")
	chip.Name = "Balance"
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -60, 0.5, 0)
	chip.Size = UDim2.new(0.24, 0, 0, 40)
	chip.BackgroundColor3 = UI.PanelColor
	chip.Parent = header
	Style.corner(chip, 10)
	Widgets.coinIcon(chip, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(28, 28) })
	balanceLabel = Style.text(chip, "0", {
		Position = UDim2.fromOffset(40, 4),
		Size = UDim2.new(1, -46, 1, -8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.LoafGold,
	}, UI.Font, 26)
	Widgets.button(header, "R$ " .. Content.Buttons.Store, function()
		local fn = Shop.onOpenStore
		if fn then
			fn()
		end
	end, "Good", {
		Name = "StoreBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0.76, -70, 0.5, 0),
		Size = UDim2.new(0.18, 0, 0, 44),
	})

	local body: Frame = m.body
	-- left: big preview + name + rarity + action
	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundColor3 = UI.PanelColor
	left.Size = UDim2.new(0.36, -6, 1, 0)
	left.Parent = body
	Style.corner(left, 12)
	big = Preview.new(left, {
		Position = UDim2.fromScale(0.04, 0.02),
		Size = UDim2.fromScale(0.92, if small then 0.44 else 0.56),
	})
	rarityLabel = Style.text(left, "", {
		Position = UDim2.fromScale(0.05, if small then 0.46 else 0.58),
		Size = UDim2.fromScale(0.9, 0.07),
		TextStrokeTransparency = 1,
	}, UI.FontBody, 18)
	nameLabel = Style.text(left, "", {
		Position = UDim2.fromScale(0.05, if small then 0.53 else 0.65),
		Size = UDim2.fromScale(0.9, 0.11),
	}, UI.Font, 30)
	noteLabel = Style.text(left, "", {
		Position = UDim2.fromScale(0.05, if small then 0.64 else 0.76),
		Size = UDim2.fromScale(0.9, if small then 0.1 else 0.07),
		TextColor3 = C.TextDim,
		TextStrokeTransparency = 1,
		TextWrapped = true,
	}, UI.FontBody, 16)
	local ab = Style.button(left, {
		Name = "Action",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(0.9, 0, 0, if small then 44 else 54),
		BackgroundColor3 = C.LoafGold,
		Font = UI.Font,
		TextScaled = true,
		TextColor3 = C.Ink,
	})
	Style.corner(ab, 12)
	Style.stroke(ab, C.Ink, 3)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = ab
	ab.Activated:Connect(function()
		Style.press(ab)
		local it = itemById(selected[kind])
		if it then
			doAction(it)
		end
	end)
	actionBtn = ab

	-- right: kind tabs + tile grid
	local right = Instance.new("Frame")
	right.Name = "Right"
	right.BackgroundTransparency = 1
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	right.Size = UDim2.new(0.64, -6, 1, 0)
	right.Parent = body
	local th = Instance.new("Frame")
	th.Name = "TabsHolder"
	th.BackgroundTransparency = 1
	th.Size = UDim2.new(1, 0, 0, 46)
	th.Parent = right
	tabsHolder = th
	local gh = Instance.new("Frame")
	gh.Name = "GridHolder"
	gh.BackgroundTransparency = 1
	gh.Position = UDim2.fromOffset(0, 52)
	gh.Size = UDim2.new(1, 0, 1, -52)
	gh.Parent = right
	grid = Widgets.grid(gh, UDim2.new(1 / 3, -10, 0, if small then 132 else 176))

	-- the can't-afford offer bar (only after the player's own BUY; the server picks the pack)
	local ob = Instance.new("Frame")
	ob.Name = "OfferBar"
	ob.AnchorPoint = Vector2.new(0.5, 1)
	ob.Position = UDim2.new(0.5, 0, 1, -4)
	ob.Size = UDim2.new(0.96, 0, 0, 50)
	ob.BackgroundColor3 = C.PanelNavyDark
	ob.Visible = false
	ob.ZIndex = 5
	ob.Parent = right
	Style.corner(ob, 10)
	Style.stroke(ob, C.LoafGold, 3)
	offerText = Style.text(ob, "", {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(0.66, -10, 1, -12),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.LoafGold,
		ZIndex = 6,
	}, UI.FontBody, 20)
	local get = Widgets.button(ob, "R$", function()
		local pack = offerPack
		local cl = client()
		ob.Visible = false
		if pack and cl then
			cl.actAsync("RobuxBuy", pack)
		end
	end, "Good", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.new(0.32, 0, 0, 40),
		ZIndex = 6,
	})
	get.ZIndex = 6
	offerBar = ob

	m.onClose(function()
		for _, v in tileViews do
			pcall(v.destroy)
		end
		table.clear(tileViews)
		local bv = big
		if bv then
			bv.spin(false)
		end
		ob.Visible = false
	end)
end

function Shop.open(b: string?, k: string?)
	if not modal then
		return
	end
	local m = modal :: Map

	kinds = HudMath.boothKinds(b)
	kind = if k and table.find(kinds, k) then k else kinds[1]
	local title = Content.Signs.Shop
	local promptsKey = b and Content.Prompts[b .. "Object"]
	if type(promptsKey) == "string" then
		title = string.upper(promptsKey)
	end
	m.title.Text = title
	local ob = offerBar
	if ob then
		ob.Visible = false
	end
	m.open()
	buildTabs()
	local bv = big
	if bv then
		bv.spin(true)
	end
	repaint()
end

function Shop.close()
	if modal then
		modal.close()
	end
end

function Shop.isOpen(): boolean
	return modal ~= nil and modal.isOpen()
end

function Shop.Start()
	build()
	local function hook()
		local cl = client()
		if not cl then
			return false
		end
		cl.on("State", function()
			if Shop.isOpen() then
				repaint()
			end
		end)
		cl.on("Offer", function(p: Map)
			local ob, ot = offerBar, offerText
			if not (Shop.isOpen() and ob and ot and type(p) == "table" and type(p.pack) == "string") then
				return
			end
			offerPack = p.pack
			local s = Content.Store[p.pack]
			local packName = if type(s) == "table" then s.Name else p.pack
			ot.Text = packName .. ": +" .. Format.commas(tonumber(p.amount) or 0) .. " " .. Content.Kit.Currency
			ob.Visible = true
			Style.pop(ob, 1.08)
		end)
		return true
	end
	task.spawn(function()
		for _ = 1, 60 do
			if hook() then
				return
			end
			task.wait(0.5)
		end
	end)
	-- shops close when the Draft or the Crossing needs the screen
	local function check()
		if Shop.isOpen() and not Shop.allowed() then
			Shop.close()
		end
	end
	workspace:GetAttributeChangedSignal("MatchPhase"):Connect(check)
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(check)
	Ctx.player:GetAttributeChangedSignal("PigeonState"):Connect(check)
end

return Shop
