--!strict
--[[
	Lobby: the between-match lobby HUD (ui-engineer; GDD §14). The lobby timer is the kit RoundHud Clock and NEXT TURRET
	is the Status line (UI/Hud); this module adds, each a HudSlots slot:
	  Ready     (BC, lobby only) READY / READY! toggle + "2/4 READY". Intent: remote `Ready(on: boolean)` (falls back
	            to `LobbyReady`). Reads player attr `Ready`, workspace `ReadyCount` / `QueuedCount`.
	  ShopBtn   (TR) SHOP: opens UI/Shop (every kind); a gold "!" when an unowned Crumb item is affordable, "NEW BIRDS!"
	            for a first-time player. Hidden while the shop isn't allowed (Shop.allowed).
	  StoreBtn  (TR) R$ STORE: opens the kit Robux panel (Offers / Passes / Crumbs); "!" while the Rookie Flock
	            starter offer or a Daily Deal is live.
	World: a ProximityPrompt (or an ancestor) with attribute `ShopBooth` = BirdCoop | HatRack | TrailStand | Armory |
	SupplyDrop, or `ShopTab` = a shop kind (World/Deck), or KitAction = "Shop", opens that booth; a BasePart with `ShopTouch` = booth id opens it on touch
	(once per visit, 6 s cooldown). SupplyDrop opens the Robux store.

	Lobby.Start(Shop, Robux)   Lobby.openBooth(booth?)
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)

local Lobby = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local ShopMod: any = nil
local RobuxMod: any = nil

local function openStore(tab: string?)
	if RobuxMod then
		local ok, err = pcall(RobuxMod.open, tab or "offers")
		if not ok then
			Ctx.warnOnce("Robux.open", err)
		end
	end
end

function Lobby.openBooth(booth: string?)
	if booth == "SupplyDrop" then
		openStore("offers")
		return
	end
	if ShopMod and ShopMod.allowed() then
		ShopMod.open(booth)
	end
end

local function boothOf(inst: Instance?): string?
	local cur = inst
	for _ = 1, 6 do
		if not cur then
			return nil
		end
		local b = cur:GetAttribute("ShopBooth")
		if type(b) == "string" and b ~= "" then
			return b
		end
		-- World/Deck booths carry ShopTab (+ ShopTab2) = shop kinds: map them to the booth with those kinds
		local tab = cur:GetAttribute("ShopTab")
		if type(tab) == "string" and tab ~= "" then
			for id, kinds in HudMath.BOOTHS do
				if kinds[1] == tab then
					return id
				end
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function badge(parent: Instance, color: Color3): TextLabel
	local f = Instance.new("Frame")
	f.Name = "Badge"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.88, 0.12)
	f.Size = UDim2.fromScale(0.42, 0.42)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Visible = false
	f.ZIndex = 4
	Style.round(f)
	Style.stroke(f, C.Ink, 2)
	f.Parent = parent
	local t = Style.text(f, "!", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), ZIndex = 5 }, UI.Font, 24)
	t.ZIndex = 5
	return t
end

local function hudButton(screen: ScreenGui, name: string, face: Color3, word: string, mark: string): (TextButton, TextLabel)
	local b = Style.button(screen, { Name = name, Visible = false })
	b.BackgroundColor3 = face
	Style.corner(b, 16)
	Style.stroke(b, C.Ink, 3)
	Style.text(b, mark, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.8, 0.5),
		TextColor3 = C.White,
	}, UI.Font, 40)
	Style.text(b, word, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.95),
		Size = UDim2.fromScale(0.92, 0.28),
		TextColor3 = C.White,
	}, UI.Font, 20)
	return b, badge(b, C.LoafGold)
end

function Lobby.Start(shop: any, robux: any)
	ShopMod = shop
	RobuxMod = robux
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	local HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	local screen = Style.screen("DSPLobby", 6, false)

	-- READY ----------------------------------------------------------------------------------------------------------
	local ready = Style.button(screen, { Name = "Ready", Visible = false })
	ready.BackgroundColor3 = C.BrainMagenta
	Style.corner(ready, 18)
	local readyStroke = Style.stroke(ready, C.Ink, 4)
	HudLayout.bind(ready, "Ready", HudSlots.slots, HudSlots.opts)
	local readyWord = Style.text(ready, Content.Buttons.Ready, {
		Name = "Word",
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.58),
	}, UI.Font, 40)
	local readyCount = Style.text(ready, "", {
		Name = "Count",
		Position = UDim2.fromScale(0.05, 0.62),
		Size = UDim2.fromScale(0.9, 0.32),
		TextColor3 = C.White,
	}, UI.FontBody, 20)
	local pending: boolean? = nil
	local pendingAt = 0
	local function isReady(): boolean
		if pending ~= nil and os.clock() - pendingAt < 2 then
			return pending
		end
		pending = nil
		return Ctx.attr("Ready") == true
	end
	ready.Activated:Connect(function()
		Style.press(ready)
		local want = not isReady()
		pending = want
		pendingAt = os.clock()
		local r = Ctx.remote("Ready") or Ctx.remote("LobbyReady")
		if r and r:IsA("RemoteEvent") then
			r:FireServer(want)
		end
		Ctx.sound(if want then "Ready" else "Click", { volume = 0.6 })
		if want then
			Style.pop(ready, 1.2)
			local fx = Ctx.kit.fx
			if fx then
				pcall(fx.flash, C.Good, 0.15)
			end
		end
	end)

	-- SHOP / STORE --------------------------------------------------------------------------------------------------------
	local shopBtn, shopBadge = hudButton(screen, "ShopBtn", C.BrainMagenta, Content.Buttons.Shop, "$")
	HudLayout.bind(shopBtn, "ShopBtn", HudSlots.slots, HudSlots.opts)
	local storeBtn, storeBadge = hudButton(screen, "StoreBtn", C.Good, Content.Buttons.Store, "R$")
	HudLayout.bind(storeBtn, "StoreBtn", HudSlots.slots, HudSlots.opts)
	shopBtn.Activated:Connect(function()
		Style.press(shopBtn)
		Ctx.sound("Click", { volume = 0.5 })
		Lobby.openBooth(nil)
	end)
	storeBtn.Activated:Connect(function()
		Style.press(storeBtn)
		Ctx.sound("Click", { volume = 0.5 })
		openStore("offers")
	end)
	if shop then
		shop.onOpenStore = function()
			openStore("products")
		end
	end

	-- "NEW BIRDS!" for a first-time player (welcome {first = true}) for 45 s
	local newBirdsUntil = 0
	Ctx.on("GE:welcome", function(d: Map)
		if d.first then
			newBirdsUntil = os.clock() + 45
		end
	end)
	local newTag = Style.text(screen, Content.Lobby.NewBirds, {
		Name = "NewBirds",
		Visible = false,
		TextColor3 = C.LoafGold,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(150, 30),
	}, UI.Font, 26)

	-- world booths ----------------------------------------------------------------------------------------------------
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= Players.LocalPlayer then
			return
		end
		local b = boothOf(prompt)
		if b then
			Lobby.openBooth(b)
		elseif prompt:GetAttribute("KitAction") == "Shop" then
			Lobby.openBooth(nil)
		end
	end)
	local touchCool: { [string]: number } = {}
	local hooked: { [Instance]: boolean } = {}
	local function hookTouch(p: Instance)
		if hooked[p] or not p:IsA("BasePart") then
			return
		end
		local id = p:GetAttribute("ShopTouch")
		if type(id) ~= "string" or id == "" then
			return
		end
		hooked[p] = true
		p.Touched:Connect(function(hit: BasePart)
			local ch = Ctx.player.Character
			if not ch or not hit:IsDescendantOf(ch) then
				return
			end
			if (touchCool[id] or 0) > os.clock() or (ShopMod and ShopMod.isOpen()) then
				touchCool[id] = os.clock() + 6
				return
			end
			touchCool[id] = os.clock() + 6
			Lobby.openBooth(id)
		end)
	end
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		for _, d in world:GetDescendants() do
			hookTouch(d)
		end
		world.DescendantAdded:Connect(hookTouch)
	end)

	-- per frame -----------------------------------------------------------------------------------------------------------
	local lastLine = ""
	local tick = 0
	RunService.RenderStepped:Connect(function(dt: number)
		tick += dt
		if tick < 0.1 then
			return
		end
		tick = 0
		local ok, err = pcall(function()
			local kp = Ctx.kitPhase()
			local inLobby = kp == "Lobby"
			ready.Visible = inLobby
			if inLobby then
				local r = isReady()
				readyWord.Text = if r then Content.Lobby.Ready else Content.Buttons.Ready
				ready.BackgroundColor3 = if r then C.Good else C.BrainMagenta
				readyWord.TextColor3 = if r then C.Ink else C.White
				readyStroke.Color = if r then C.White else C.Ink
				local rc, qc = tonumber(Ctx.wattr("ReadyCount")), tonumber(Ctx.wattr("QueuedCount"))
				local line = if rc and qc and qc > 0 and rc >= qc and qc >= 2 then Content.Lobby.AllReady
					else HudMath.readyLine(Content, rc, qc)
				readyCount.Text = line
				readyCount.TextColor3 = if r then C.Ink else C.White
				if line ~= lastLine and line ~= "" then
					Style.pop(readyCount, 1.15)
				end
				lastLine = line
			end
			local allowed = ShopMod ~= nil and ShopMod.allowed()
			shopBtn.Visible = allowed
			storeBtn.Visible = allowed
			if allowed then
				-- "!" when an unowned Crumb item is affordable
				local cl = Ctx.kit.client
				local st = cl and cl.state()
				local cat = cl and cl.catalog()
				local can = false
				if st and cat then
					local coins = tonumber(cl.attr(cl.Protocol.Attr.Coins)) or tonumber(st.coins) or 0
					for _, it in HudMath.shopItems(cat, HudMath.KINDS) do
						if HudMath.itemState(it, st.shop, coins, nil) == "buy" and (tonumber(it.price) or 0) > 0 then
							can = true
							break
						end
					end
				end
				shopBadge.Parent.Visible = can
				local of = st and st.offers
				local offer = type(of) == "table"
					and ((type(of.starter) == "table" and of.starter.available == true) or (type(of.deal) == "table" and type(of.deal.key) == "string" and of.deal.key ~= ""))
				storeBadge.Parent.Visible = offer == true
				local showNew = os.clock() < newBirdsUntil
				newTag.Visible = showNew
				if showNew then
					local p = shopBtn.AbsolutePosition - screen.AbsolutePosition
					newTag.Position = UDim2.fromOffset(p.X - 6, p.Y + shopBtn.AbsoluteSize.Y * 0.3)
					newTag.Rotation = math.sin(os.clock() * 4) * 4
				end
			else
				newTag.Visible = false
			end
		end)
		if not ok then
			Ctx.warnOnce("Lobby.step", err)
		end
	end)
end

return Lobby
