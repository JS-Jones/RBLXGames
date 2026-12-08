--!strict
--[[
	UI.Shop: the Fossil Shop panel (GDD 16.2, style.md "Fossil Shop panel"). ORBS and TRAILS tabs; each card has a 3D
	orb preview (or a trail swatch strip), the name, the flavour line, the price with the Fossil glyph, and
	BUY (Accent) / EQUIP (Secondary) / EQUIPPED / LOCKED (the Index reward skins) / "Need N more".
	Intents only: Hub("Buy", id) and Hub("Equip", id); the server validates and auto-equips a purchase.

	Shop.open(), Shop.close(), Shop.isOpen()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Audio = require(script.Parent.Audio)
local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Shop = {}

local screen: ScreenGui? = nil
local root: Frame? = nil
local tab = "orb"
local busy = false

type Item = { id: string, kind: string, price: number?, prestige: boolean?, indexNeed: number? }

local function items(kind: string): { Item }
	local list: { Item } = {}
	if kind == "ability" then
		-- rev 4 (GDD 26.4): bought once, one equipped, locked for the round
		for _, it in (Config.Shop :: any).Abilities or {} do
			table.insert(list, { id = it.id, kind = "ability", price = it.price })
		end
		return list
	end
	table.insert(list, if kind == "orb" then { id = Config.Shop.DefaultOrb, kind = "orb" } else { id = Config.Shop.DefaultTrail, kind = "trail" })
	for _, it in Config.Shop.Items do
		if it.kind == kind then
			table.insert(list, { id = it.id, kind = it.kind, price = it.price, prestige = (it :: any).prestige })
		end
	end
	if kind == "orb" then
		for need, id in Config.Index.UnlockSkins do
			table.insert(list, { id = id, kind = "orb", indexNeed = need })
		end
		table.sort(list, function(a, b)
			local function key(x: Item): number
				if x.id == Config.Shop.DefaultOrb then
					return -1
				end
				if x.indexNeed then
					return 1e9 + x.indexNeed
				end
				return x.price or 0
			end
			return key(a) < key(b)
		end)
	end
	return list
end

local function getScreen(): ScreenGui
	if not screen then
		screen = Kit.screen("BTP_Shop", 12, false)
	end
	return screen :: ScreenGui
end

local function act(action: string, id: string)
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local res = Ctx.hub(action, id)
		busy = false
		local item = (Content.Shop.Items :: any)[id]
		local name = if item then item.Name else id
		if res.ok then
			if action == "Buy" then
				Audio.Ui("Buy")
				Juice.Confetti(30)
				Feed.toast(Format.fill(Content.Toasts.Bought, name), C.Accent, { force = true })
			else
				Audio.Ui("Equip")
				Feed.toast(Format.fill(Content.Toasts.Equipped, name), C.Accent, { force = true })
			end
		else
			Audio.Ui("Error")
			local msg = if res.reason == "TooPoor" then Content.Errors.NotEnough
				elseif res.reason == "InRound" then Content.Shop.AbilityLocked
				elseif action == "Buy" then Content.Errors.BuyFailed
				else Content.Errors.Generic
			Feed.toast(msg, C.Danger, { force = true })
		end
		if root then
			Shop.render()
		end
	end)
end

local function preview(parent: Instance, it: Item)
	if it.kind == "ability" then
		-- a plain glowing badge with the ability's initial (no 3D model for abilities)
		local info = (Content.Shop.Items :: any)[it.id]
		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(0.5, 0.8)
		disc.BackgroundColor3 = C.Lantern
		disc.BorderSizePixel = 0
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.Parent = disc
		Kit.round(disc)
		Kit.stroke(disc, C.TextStroke, 3, 0)
		Kit.text(disc, string.sub(if info then info.Name else it.id, 1, 1), {
			Size = UDim2.fromScale(0.7, 0.7),
			Position = UDim2.fromScale(0.15, 0.15),
		}, { size = 48, color = C.SecondaryText, stroke = 0 })
		disc.Parent = parent
		return
	end
	if it.kind == "trail" then
		local look = (Theme.Trails :: any)[it.id]
		local strip = Instance.new("Frame")
		strip.AnchorPoint = Vector2.new(0.5, 0.5)
		strip.Position = UDim2.fromScale(0.5, 0.5)
		strip.Size = UDim2.fromScale(0.85, 0.28)
		strip.BorderSizePixel = 0
		strip.BackgroundColor3 = Theme.Colors.White
		Kit.round(strip)
		strip.Parent = parent
		local colors = if look then look.Colors else {}
		if #colors == 0 then
			strip.BackgroundColor3 = C.Panel
			Kit.stroke(strip, C.TextDim, 2, 0.3)
		else
			local keys = {}
			for i, col in colors do
				table.insert(keys, ColorSequenceKeypoint.new(if #colors == 1 then (i - 1) else (i - 1) / (#colors - 1), col))
			end
			if #keys == 1 then
				table.insert(keys, ColorSequenceKeypoint.new(1, colors[1]))
			end
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new(keys)
			g.Transparency = NumberSequence.new(look.Transparency0, math.min(0.9, look.Transparency1))
			g.Parent = strip
		end
		-- the orb at the head of the trail
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.1, 0.5)
		dot.Size = UDim2.fromScale(0.22, 0.6)
		dot.BackgroundColor3 = (Theme.OrbSkins :: any).orb_classic.Shell
		dot.BorderSizePixel = 0
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.Parent = dot
		Kit.round(dot)
		dot.Parent = parent
		return
	end
	local model = Kit.build("Orb", 4)
	if model then
		Kit.call("ApplyOrbSkin", model, it.id)
	end
	if not Kit.viewport(parent, model, nil, 0) then
		local skin = (Theme.OrbSkins :: any)[it.id]
		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(0.7, 0.85)
		disc.BackgroundColor3 = if skin then skin.Shell else C.Text
		disc.BackgroundTransparency = if skin then math.min(0.4, skin.ShellTransparency * 0.5) else 0
		disc.BorderSizePixel = 0
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.Parent = disc
		Kit.round(disc)
		if skin then
			Kit.stroke(disc, skin.Sheen, 3, 0.2)
			local glow = Instance.new("Frame")
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.Position = UDim2.fromScale(0.5, 0.55)
			glow.Size = UDim2.fromScale(0.4, 0.4)
			glow.BackgroundColor3 = skin.Light
			glow.BorderSizePixel = 0
			Kit.round(glow)
			glow.Parent = disc
		end
		disc.Parent = parent
	end
end

local function card(parent: Instance, it: Item, p: any, order: number)
	local info = (Content.Shop.Items :: any)[it.id] or { Name = it.id, Flavor = "" }
	local owned = type(p.owned) == "table" and p.owned[it.id] == true
	if it.id == Config.Shop.DefaultOrb or it.id == Config.Shop.DefaultTrail then
		owned = true
	end
	local ability = if type(p.equippedAbility) == "string" then p.equippedAbility else Ctx.attr("Ability")
	local equipped = (it.kind == "orb" and p.equippedOrb == it.id)
		or (it.kind == "trail" and p.equippedTrail == it.id)
		or (it.kind == "ability" and ability == it.id)
	if p.equippedOrb == nil and it.id == Config.Shop.DefaultOrb then
		equipped = true
	end
	if p.equippedTrail == nil and it.id == Config.Shop.DefaultTrail then
		equipped = true
	end
	local fossils = if type(p.fossils) == "number" then p.fossils else (Ctx.attr("Fossils") or 0)

	local f = Instance.new("Frame")
	f.Name = it.id
	f.LayoutOrder = order
	f.BackgroundColor3 = C.PanelLight
	f.BorderSizePixel = 0
	Kit.corner(f, UI.Radius.Card)
	Kit.stroke(f, if equipped then C.Accent elseif it.prestige then C.Gold else C.Panel, if equipped then 3 else 2, 0)

	local view = Instance.new("Frame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 0.4)
	view.Parent = f
	preview(view, it)
	if it.prestige then
		local tag = Instance.new("Frame")
		tag.BackgroundColor3 = C.Gold
		tag.BorderSizePixel = 0
		tag.Position = UDim2.fromOffset(6, 6)
		tag.Size = UDim2.fromOffset(84, 20)
		Kit.round(tag)
		Kit.text(tag, Content.Shop.Prestige, { Size = UDim2.fromScale(0.9, 0.9), Position = UDim2.fromScale(0.05, 0.05) }, {
			size = 13,
			color = C.AccentText,
			stroke = 0,
		})
		tag.Parent = f
	end
	Kit.text(f, info.Name, { Position = UDim2.new(0, 6, 0.4, 0), Size = UDim2.new(1, -12, 0.12, 0) }, { size = 18 })
	Kit.text(f, info.Flavor, { Position = UDim2.new(0, 6, 0.52, 0), Size = UDim2.new(1, -12, 0.13, 0) }, {
		size = 13,
		body = true,
		color = C.TextDim,
	})
	-- price row
	if it.price and not owned then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.new(0, 6, 0.66, 0)
		row.Size = UDim2.new(1, -12, 0.1, 0)
		row.Parent = f
		Kit.fossil(row, 18, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, -46, 0.5, 0) })
		Kit.text(row, Format.fill(Content.Shop.Price, Format.commas(it.price)), {
			Position = UDim2.new(0.5, -24, 0, 0),
			Size = UDim2.new(0.5, 24, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { size = 18, color = C.Fossil })
	end
	-- action
	local btnProps = {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -12, 0, UI.Sizes.MinTouch),
	}
	if equipped and it.kind == "ability" then
		-- Equip toggles an ability (server-side), so the equipped card offers UNEQUIP
		Kit.button(f, Content.Buttons.Unequip, function()
			act("Equip", it.id)
		end, "Dark", btnProps)
	elseif equipped then
		Kit.text(f, Content.Buttons.Equipped, btnProps, { size = 20, color = C.Accent })
	elseif owned then
		Kit.button(f, Content.Buttons.Equip, function()
			act("Equip", it.id)
		end, "Secondary", btnProps)
	elseif it.indexNeed then
		Kit.text(f, Format.fill(Content.Shop.IndexUnlock, it.indexNeed, 14), btnProps, { size = 16, color = C.TextDim })
	elseif it.price and fossils >= it.price then
		local b = Kit.button(f, Content.Buttons.Buy, function()
			act("Buy", it.id)
		end, "Accent", btnProps)
		Kit.glow(b)
	elseif it.price then
		Kit.button(f, Format.fill(Content.Shop.NeedMore, Format.commas(it.price - fossils)), function()
			Audio.Ui("Error")
			Feed.toast(Content.Errors.NotEnough, C.Danger, { force = true })
		end, "Dark", btnProps)
	end
	f.Parent = parent
end

function Shop.render()
	local r = root
	if not r then
		return
	end
	for _, ch in r:GetChildren() do
		if ch.Name ~= "Close" and not ch:IsA("UICorner") and not ch:IsA("UIStroke") then
			ch:Destroy()
		end
	end
	local p: any = Ctx.profile or {}
	local fossils = if type(p.fossils) == "number" then p.fossils else (Ctx.attr("Fossils") or 0)
	Kit.text(r, Content.Shop.Title, {
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(0.34, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = UI.TextSize.Title, color = C.Accent })
	local bal = Instance.new("Frame")
	bal.BackgroundTransparency = 1
	bal.Position = UDim2.new(0.34, 0, 0, 10)
	bal.Size = UDim2.new(0.3, 0, 0, 36)
	bal.Parent = r
	Kit.fossil(bal, 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	Kit.text(bal, Format.fill(Content.Shop.Balance, Format.commas(fossils)), {
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -34, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = 24, color = C.Fossil })

	-- tabs
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(16, 56)
	tabs.Size = UDim2.new(1, -32, 0, UI.Sizes.MinTouch)
	tabs.Parent = r
	local tabList = { { "orb", Content.Buttons.Orbs }, { "trail", Content.Buttons.Trails }, { "ability", Content.Buttons.Abilities } }
	local n = #tabList
	for i, t in tabList do
		Kit.button(tabs, t[2], function()
			tab = t[1]
			Shop.render()
		end, if tab == t[1] then "Accent" else "Dark", {
			Position = UDim2.new((i - 1) / n, if i > 1 then 6 else 0, 0, 0),
			Size = UDim2.new(1 / n, -6, 1, 0),
		})
	end

	local top = 56 + UI.Sizes.MinTouch + 10
	if tab == "ability" then
		Kit.text(r, Content.Shop.AbilityHelp, {
			Position = UDim2.fromOffset(16, top),
			Size = UDim2.new(1, -32, 0, 24),
		}, { size = 18, body = true, color = C.TextDim })
		top += 30
	end
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, top)
	scroll.Size = UDim2.new(1, -24, 1, -(top + 12))
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = C.TextDim
	scroll.Parent = r
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(10, 10)
	local w = math.max(150, math.floor((scroll.AbsoluteSize.X - 30) / 4))
	grid.CellSize = UDim2.fromOffset(w, math.floor(w * 1.35))
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = scroll
	for i, it in items(tab) do
		card(scroll, it, p, i)
	end
end

function Shop.open()
	local s = getScreen()
	Shop.close()
	Ctx.panelOpen = true
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Selectable = false
	backdrop.Parent = s
	local r = Kit.panel(backdrop, {
		Name = "ShopPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.88, 0.86),
		BackgroundTransparency = 0.04,
		Active = true,
	})
	root = r
	local close = Kit.button(r, Content.Buttons.Close, Shop.close, "Dark", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(110, UI.Sizes.MinTouch),
	})
	-- the grid sizes its cells from the panel width, so render after layout
	task.defer(function()
		if root == r then
			Shop.render()
		end
	end)
	if Ctx.device == "Gamepad" then
		GuiService.SelectedObject = close
	end
	Juice.Pop(r, 0.88)
end

function Shop.close()
	local s = screen
	if s then
		local had = s:FindFirstChild("Backdrop") ~= nil
		s:ClearAllChildren()
		root = nil
		if had then
			Ctx.panelOpen = false
			GuiService.SelectedObject = nil
			Ctx.emit("PanelClosed")
		end
	end
end

function Shop.isOpen(): boolean
	return root ~= nil
end

Ctx.onProfile(function()
	if root then
		Shop.render()
	end
end)

return Shop
