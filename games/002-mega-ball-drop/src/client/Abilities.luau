--!strict
--[[
	Abilities (client): the Kit UI Shop (skins, trails and the Abilities tab; contract §1.9, §2) plus the HUD ability
	button and the server-wide buff banners.
	- SHOP button (HUD, under UPGRADES) and the world stands (prompt KitAction = "Shop"; the ability stand's Tab
	  attribute "abilities" opens that tab).
	- The ability button: a 56 px circle stacked above the DROP spot, showing the equipped ability's name, a cooldown
	  ring that drains (KitAbilityReadyAt), READY / "12s". Tap it, or Q / gamepad Y: KitAction UseAbility (intent only).
	- GameEvent Ability { id, state, reason? }: "used" -> your banner + AbilityActivate; "refused" -> the reason toast.
	- Fx RingSlow / HypeSpark (everyone): "<name> slowed all the rings!" banner + AbilityActivate.

	Abilities.Start()     Abilities.openShop(kind?)
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Tooltip = require(script.Parent.Tooltip)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local KitClient = require(KitUI:WaitForChild("Client")) :: any
local KitShop = require(KitUI:WaitForChild("Shop")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)
local Hud = require(script.Parent.Hud)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Abilities = {}

local button: TextButton? = nil
local nameLabel: TextLabel? = nil
local cdLabel: TextLabel? = nil
local ring: UIStroke? = nil
local wasReady = true
local shopStarted = false

-- Content keys use "ability_<x>"; the contract's item ids are "ab_<x>". Accept both.
local function key(id: string): string
	local short = string.match(id, "^ab_(.+)$")
	return if short then "ability_" .. short else id
end

local function abilityName(id: string?): string
	if not id then
		return Content.Buttons.Ability
	end
	local n = Content.ShopItems[key(id)]
	return if type(n) == "string" then n else Content.Buttons.Ability
end

local function abilityDesc(id: string?): string?
	local d = id and (Content.AbilityDesc or {})[key(id)]
	return if type(d) == "string" then d else nil
end

local function equipped(): string?
	local ok, st = pcall(KitClient.state)
	local shop = ok and type(st) == "table" and st.shop
	local eq = type(shop) == "table" and shop.equipped
	local id = type(eq) == "table" and eq.ability
	return if type(id) == "string" then id else nil
end

function Abilities.openShop(kind: string?)
	if not shopStarted then
		return
	end
	pcall(KitShop.open, kind)
end

local function use()
	if not equipped() then
		Abilities.openShop("ability")
		return
	end
	local b = button
	if b then
		Feedback.pop(b, 0.9)
	end
	KitClient.actAsync("UseAbility")
end

local function refreshButton()
	local b = button
	if not b then
		return
	end
	local id = equipped()
	b.Visible = id ~= nil
	local nl = nameLabel
	if nl then
		nl.Text = abilityName(id)
	end
	local readyAt = tonumber(LocalPlayer:GetAttribute("KitAbilityReadyAt")) or 0
	local left = math.max(0, math.ceil(readyAt - Ctx.now()))
	local cl = cdLabel
	if cl then
		cl.Text = if left > 0 then FallMath.fill(Content.Hud.AbilityCooldown, left) else Content.Hud.AbilityReady
		cl.TextColor3 = if left > 0 then Theme.Colors.TextDim else Theme.Colors.Gold
	end
	local r = ring
	if r then
		-- The ring drains while cooling down and glows when ready.
		r.Transparency = if left > 0 then 0.75 else 0
		r.Color = if left > 0 then Theme.Colors.TextDim else Theme.Colors.Gold
	end
	local ready = left <= 0
	if ready and not wasReady and id then
		Feedback.pop(b, 1.25)
	end
	wasReady = ready
end

local BANNER_SECONDS = 5 -- owner playtest #2: server-wide banners stay long enough to read

local function buffBanner(fmt: string, p: any, abilityId: string)
	if type(p) ~= "table" then
		return
	end
	local you = p.userId == LocalPlayer.UserId
	if you then
		return -- your own use already got its banner from GameEvent Ability
	end
	Feedback.banner(
		FallMath.fill(fmt, Format.name(tostring(p.name or ""), 12)),
		Theme.Abilities and Theme.Abilities.Header or Theme.Colors.Violet,
		BANNER_SECONDS,
		abilityDesc(abilityId)
	)
	Audio.play("AbilityActivate", 1, 0.6)
end

-- QA-27: the Kit Shop's ability cards (lib/Kit/UI/Shop names each card Frame after its item id) get the description on
-- the card itself, plus an (i) button with the full hover / tap tooltip (description, cooldown, price), BEFORE purchase.
local function longDesc(id: string): string?
	local T = Content.Tooltip and Content.Tooltip.Abilities
	local d = type(T) == "table" and T[key(id)]
	return if type(d) == "string" then d else abilityDesc(id)
end

local function itemOf(id: string): any
	local ok, cat = pcall(KitClient.catalog)
	if ok and type(cat) == "table" then
		local list = cat.items or cat
		if type(list) == "table" then
			for _, it in list do
				if type(it) == "table" and it.id == id then
					return it
				end
			end
		end
	end
	return nil
end

-- rev 10: `exclusive` items (skin_sunburst, the Starter Bundle's) are never sold for Tickets: their card stays hidden
-- in the Ticket SHOP until you own one (then it's a normal equip card).
local function ownsItem(id: string): boolean
	local st = KitClient.state()
	local owned = type(st) == "table" and type(st.shop) == "table" and st.shop.owned
	return type(owned) == "table" and table.find(owned, id) ~= nil
end

local function hideExclusive(card: Frame)
	local it = itemOf(card.Name)
	if type(it) == "table" and it.exclusive == true then
		card.Visible = ownsItem(card.Name)
	end
end

-- owner 2026-12-13: every skin / trail / shape card shows its Ticket multiplier ("x1.5 TICKETS"), gold, under the name
local function multLabel(card: Frame)
	local id = card.Name
	if card:FindFirstChild("MBDMult") or not (string.match(id, "^skin_") or string.match(id, "^trail_") or string.match(id, "^shape_")) then
		return
	end
	local M = Ctx.Config.CosmeticMult
	local m = type(M) == "table" and tonumber(M[id]) or 1
	local l = Instance.new("TextLabel")
	l.Name = "MBDMult"
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.05, 0.6)
	l.Size = UDim2.fromScale(0.9, 0.12)
	l.Font = UI.Font
	l.TextScaled = true
	l.Text = string.format(Content.ShopMult or "x%s TICKETS", (string.gsub(string.format("%.2f", m), "%.?0+$", "")))
	l.TextColor3 = if m > 1 then Theme.Colors.Gold else (Theme.Colors.TextDim or Theme.Colors.Flash)
	l.TextStrokeTransparency = 0.4
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 18
	c.MinTextSize = 10
	c.Parent = l
	l.Parent = card
end

local function decorateCard(card: Frame)
	local id = card.Name
	hideExclusive(card)
	multLabel(card)
	if not (string.match(id, "^ability_") or string.match(id, "^ab_")) or card:FindFirstChild("MBDDesc") then
		return
	end
	local desc = abilityDesc(id)
	if not desc then
		return
	end
	-- the kit's cooldown line sits at y 0.6; the description takes its place and the cooldown moves to the tooltip
	for _, ch in card:GetChildren() do
		if ch:IsA("TextLabel") and ch.Name ~= "ItemName" and math.abs(ch.Position.Y.Scale - 0.6) < 0.01 then
			ch.Visible = false
		end
	end
	local l = Instance.new("TextLabel")
	l.Name = "MBDDesc"
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.05, 0.58)
	l.Size = UDim2.new(0.9, 0, 0.42, -58)
	l.Font = UI.FontBody
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = desc
	l.TextColor3 = Theme.Colors.TextDim or Theme.Colors.Flash
	l.TextYAlignment = Enum.TextYAlignment.Top
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 16
	c.MinTextSize = 10
	c.Parent = l
	l.Parent = card
	local info = Instance.new("TextButton")
	info.Name = "MBDInfo"
	info.AnchorPoint = Vector2.new(1, 0)
	info.Position = UDim2.new(1, -2, 0, 2)
	info.Size = UDim2.fromOffset(UI.MinTouch, UI.MinTouch)
	info.BackgroundTransparency = 1
	info.Text = ""
	info.ZIndex = 5
	local dot = Instance.new("TextLabel")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(26, 26)
	dot.BackgroundColor3 = (Theme.Abilities and Theme.Abilities.Header) or Theme.Colors.Violet
	dot.Font = UI.Font
	dot.TextSize = 18
	dot.Text = Content.Tooltip.Info
	dot.TextColor3 = Theme.Colors.Flash
	dot.ZIndex = 5
	HudKit.corner(dot, 13)
	dot.Parent = info
	info.Parent = card
	Tooltip.attach(info, function()
		local lines = { longDesc(id) or desc }
		local it = itemOf(id)
		local cd = it and tonumber(it.cooldown)
		if cd then
			table.insert(lines, string.format(Content.Tooltip.Cooldown, cd))
		end
		local price = it and tonumber(it.price)
		if price and price < math.huge then
			table.insert(lines, string.format(Content.Tooltip.Price, Format.short(price)))
		end
		return abilityName(id), table.concat(lines, "\n")
	end)
end

local function watchShopCards()
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	pg.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("Frame") and d.Parent and d.Parent:IsA("ScrollingFrame") then
			task.defer(decorateCard, d)
		end
	end)
	-- the kit re-shows cards on repaint: keep exclusive ones hidden until owned
	KitClient.on(KitClient.Protocol.Events.State, function()
		task.defer(function()
			for _, d in pg:GetDescendants() do
				if d:IsA("Frame") and d.Name == "skin_sunburst" and d.Parent and d.Parent:IsA("ScrollingFrame") then
					hideExclusive(d)
				end
			end
		end)
	end)
end

function Abilities.Start()
	watchShopCards()
	-- Kit Shop panel
	task.spawn(function()
		local ok, err = pcall(function()
			KitShop.Start(Ctx.kit or {
				client = KitClient,
				theme = Ctx.KitTheme,
				content = Format.content(Content.Kit),
				fx = Feedback,
				sound = function(name: string)
					Audio.play(name, 1, 0.6)
				end,
			})
		end)
		shopStarted = ok
		if not ok then
			warn("[MBD] Kit Shop failed to start: " .. tostring(err))
		end
	end)

	local gui = Widgets.screen("MBDAbilities", 7, false)
	local shopBtn = Widgets.button(gui, Content.Buttons.Shop, function()
		Abilities.openShop(nil)
	end, "Accent", {
		BackgroundColor3 = Theme.Colors.Shop,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8 + UI.ButtonHeight + 8),
		Size = UDim2.fromOffset(160, UI.ButtonHeight),
	})
	HudLayout.bind(shopBtn, "shop")
	Hud.shopButton = shopBtn

	local size = 72
	local b = Instance.new("TextButton")
	b.Name = "Ability"
	b.AutoButtonColor = false
	b.Text = ""
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(size, size)
	-- Stacked above the DROP / SUPER JUMP spot on the right edge, clear of the mobile jump button.
	b.Position = if UserInputService.TouchEnabled then UDim2.new(1, -54, 1, -170 - 132 - 16) else UDim2.new(1, -70, 1, -60 - 132 - 16)
	b.BackgroundColor3 = (Theme.Abilities and Theme.Abilities.Card) or UI.PanelColor
	b.Visible = false
	HudKit.corner(b, size)
	HudLayout.bind(b, "ability")
	local st = HudKit.stroke(b, Theme.Colors.Gold, 4, 0)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring = st
	local nl = Widgets.text(b, Content.Buttons.Ability, {
		Position = UDim2.fromScale(0.08, 0.18),
		Size = UDim2.fromScale(0.84, 0.36),
		TextColor3 = Theme.Colors.Flash,
	}, { max = UI.TextSizes.Small })
	nl.Font = UI.Font
	nameLabel = nl
	local cl = Widgets.text(b, Content.Hud.AbilityReady, {
		Position = UDim2.fromScale(0.15, 0.56),
		Size = UDim2.fromScale(0.7, 0.26),
		TextColor3 = Theme.Colors.Gold,
	}, { max = UI.TextSizes.Small })
	cdLabel = cl
	b.Activated:Connect(use)
	b.Parent = gui
	button = b
	-- Hover (PC) / tap (mobile): the equipped ability's full description, until the pointer leaves or a tap elsewhere.
	Tooltip.attach(b, function()
		local id = equipped()
		if not id then
			return nil, nil
		end
		return abilityName(id), abilityDesc(id)
	end)

	ContextActionService:BindAction("MBDAbility", function(_name, state, _input)
		if state == Enum.UserInputState.Begin and equipped() then
			use()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Shop" then
			local tab = prompt:GetAttribute("Tab")
			if tab == nil and prompt.Parent then
				tab = prompt.Parent:GetAttribute("Tab")
			end
			Abilities.openShop(if tab == "abilities" then "ability" else nil)
		end
	end)

	Ctx.on("OpenShop", function(kind: any)
		Abilities.openShop(if type(kind) == "string" then kind else nil)
	end)
	Ctx.on("GE:Ability", function(p: any)
		if type(p) ~= "table" or type(p.id) ~= "string" then
			return
		end
		if p.state == "used" then
			local words = Content.AbilityUsed[key(p.id)]
			Feedback.banner(if type(words) == "string" then words else abilityName(p.id), Theme.Colors.Violet, 3.5, abilityDesc(p.id))
			Audio.play("AbilityActivate", 1, 0.7)
			local btn = button
			if btn then
				Feedback.pop(btn, 1.3)
			end
		elseif p.state == "refused" then
			-- One message per server reason (QA-20): active, fever, charged, pending, cooldown, none, else Default.
			local R = Content.AbilityRefused or {}
			local txt = R[tostring(p.reason)] or R.Default or Content.AbilityUsed.Refused
			Feedback.toast(txt, "bad")
			Audio.play("Deny", 1, 0.5)
		end
	end)
	Ctx.on("Fx:RingSlow", function(p: any)
		buffBanner(Content.Announce.RingSlow, p, "ab_ringslow")
	end)
	Ctx.on("Fx:HypeSpark", function(p: any)
		buffBanner(Content.Announce.HypeSpark, p, "ab_hypespark")
	end)
	Ctx.on("RingSlow", function(on: boolean)
		if not on then
			Feedback.toast(Content.Announce.RingSlowEnd, "info", 2)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			refreshButton()
		end
	end)
end

return Abilities
