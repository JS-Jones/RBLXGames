--!strict
--[[
	UI/Trade: trading on the HUD (U2; gdd §5, style.md "Trade panel"). One Perch panel in the HudSlots "Perch" spot
	(the same spot as Status; it never covers the flight buttons or the thumbstick), shown only while perched:
	  Stall    the goods glyph, "Crusts: 4 each" + Big pile: cheap!, one big FILL button ("6 Crusts for 24") and +1.
	           A blocked FILL says why (SATCHEL FULL!, SOLD OUT, Not enough coins yet!). E / ButtonX = FILL.
	  Chute    the running SOLD total (counts up with every "sold"), or why nothing sells here + the best buyer
	  Counter  (a town's Post Board, Gus's counter) the next tier of Satchel / Wings / Roost; a tap opens UI/Upgrades
	Plus: the gold compass target (Shared/Market.bestBuyer over the replicated levels and your exact cargo, 4 Hz, label "Millwhistle +62"),
	the Market Flash banner (GameEvent flash / flashEnd) and the toasts for bought / full / upgraded.
	The client only sends intents: remote Buy(n) (0 = FILL), Kit Buy(itemId); the server decides.

	Trade.Start(gui, bind, hud, compass, upgrades)
	Trade.view(): string   "" | "Stall" | "Chute" | "Counter" | a registered view ("Board")
	Trade.registerView(name, build, title, update)   another module's Perch view (UI/Mail: the Post Board)
	Trade.toast(text, kind?)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = (require(script.Parent.Ctx) :: any).RunService
local ContextActionService = game:GetService("ContextActionService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local TradeMath = require(script.Parent.TradeMath)
local Order = require(script.Parent.Order)
local HudMath = require(script.Parent.HudMath)
local Full = require(script.Parent.Full)
local TargetView = require(script.Parent.Parent.View.TargetView)
local UserInputService = game:GetService("UserInputService")

local Trade = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors

local function wget(k: string): any
	return workspace:GetAttribute(k)
end

local function goodName(g: string?): string
	return if g and Content.Goods[g] then Content.Goods[g].Name else (g or "")
end

local function townName(t: string?): string
	return if t and Content.Towns[t] then Content.Towns[t].Name else (t or "")
end

local Feedback: any = nil
local function fb(): any
	if Feedback == nil then
		local ok, m = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		Feedback = if ok then m else false
	end
	return if Feedback then Feedback else nil
end

function Trade.toast(text: string, kind: string?)
	local f = fb()
	if f and f.screen then
		pcall(f.toast, text, kind)
	end
end

local view = ""
local myCargo: { { g: string, n: number, npc: boolean } } = {}
-- extra Perch views from other modules (UI/Mail adds "Board"): name -> { frame, title(town) -> string, update(town) }
local extra: { [string]: { frame: Frame, title: (string?) -> string, update: (string?) -> () } } = {}
local bodyFrame: Frame? = nil

-- Trade.registerView(name, build(body) -> Frame, title(town), update(town)): a panel view shown for PerchAt "<T>.<name>"
function Trade.registerView(name: string, build: (Frame) -> Frame, title: (string?) -> string, update: (string?) -> ())
	local b = bodyFrame
	if not b then
		return
	end
	local f = build(b)
	f.Visible = false
	extra[name] = { frame = f, title = title, update = update }
end
function Trade.view(): string
	return view
end

local GoodsModel: any = false
local function glyph(parent: GuiObject, good: string)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if GoodsModel == false then
		local ok, M = pcall(function()
			return require(Ctx.Shared:WaitForChild("Models", 5) :: any)
		end)
		GoodsModel = if ok and type(M) == "table" and type(M.Goods) == "table" then M.Goods else nil
	end
	if GoodsModel and type(GoodsModel.glyph) == "function" then
		pcall(GoodsModel.glyph, parent, good)
	end
end

local function button(parent: Instance, name: string, color: Color3, textColor: Color3): (TextButton, TextLabel, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Text = ""
	b.ZIndex = 3
	Style.round(b, 0.22)
	Style.stroke(b, C.Ink, 2)
	local big = Style.text(b, "Big", "", { max = 30, z = 4, color = textColor, size = UDim2.fromScale(0.9, 0.56), pos = UDim2.fromScale(0.05, 0.04) })
	local small = Style.text(b, "Small", "", { body = true, max = 18, z = 4, color = textColor, size = UDim2.fromScale(0.92, 0.36), pos = UDim2.fromScale(0.04, 0.6) })
	b.Parent = parent
	return b, big, small
end

function Trade.Start(gui: ScreenGui, bind: (GuiObject, string) -> (), hud: any, compass: any, upgrades: any)
	local panel = Style.panel(gui, "Perch")
	panel.Visible = false
	bind(panel, "Perch")
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = C.PostBlue
	header.BorderSizePixel = 0
	header.Size = UDim2.fromScale(1, 0.26)
	header.ZIndex = 2
	Style.round(header)
	header.Parent = panel
	local title = Style.text(header, "Title", "", { max = 24, z = 3, size = UDim2.fromScale(0.94, 0.9), pos = UDim2.fromScale(0.03, 0.05) })
	Style.worldText(title)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.03, 0.32)
	body.Size = UDim2.fromScale(0.94, 0.64)
	body.Parent = panel
	bodyFrame = body

	-- STALL ------------------------------------------------------------------------------------------------------------
	local stall = Instance.new("Frame")
	stall.Name = "Stall"
	stall.BackgroundTransparency = 1
	stall.Size = UDim2.fromScale(1, 1)
	stall.Parent = body
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundColor3 = C.Cream
	icon.Size = UDim2.fromScale(1, 1)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.ZIndex = 3
	Style.round(icon, 0.2)
	Style.stroke(icon, C.Ink, 2)
	icon.Parent = stall
	local fill, fillBig, fillSmall = button(stall, "Fill", UI.Buy, UI.BuyText)
	fill.AnchorPoint = Vector2.new(1, 0)
	fill.Position = UDim2.new(0.8, -4, 0, 0)
	fill.Size = UDim2.new(0.8, -8, 1, 0)
	-- FILL starts right of the icon: the icon is square (body height) so leave that much
	local function fitFill()
		local h = stall.AbsoluteSize.Y
		local w = stall.AbsoluteSize.X
		local plusW = math.max(UI.MinTouch, math.floor(w * 0.2))
		fill.Position = UDim2.fromOffset(h + 6, 0)
		fill.Size = UDim2.fromOffset(math.max(60, w - h - plusW - 12), h)
		fill.AnchorPoint = Vector2.zero
	end
	local plus, plusBig = button(stall, "Plus", UI.Buy, UI.BuyText)
	plus.AnchorPoint = Vector2.new(1, 0)
	plus.Position = UDim2.fromScale(1, 0)
	plus.Size = UDim2.new(0.2, 0, 1, 0)
	plusBig.Size = UDim2.fromScale(0.9, 0.9)
	plusBig.Position = UDim2.fromScale(0.05, 0.05)
	plusBig.Text = Content.Buttons.BuyOne
	stall:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitFill)
	task.defer(fitFill)

	-- CHUTE ------------------------------------------------------------------------------------------------------------
	local chute = Instance.new("Frame")
	chute.Name = "Chute"
	chute.BackgroundTransparency = 1
	chute.Size = UDim2.fromScale(1, 1)
	chute.Visible = false
	chute.Parent = body
	local coinG = Style.coin(chute, UDim2.fromScale(0, 0.62), UDim2.fromScale(0, 0.36))
	coinG.AnchorPoint = Vector2.new(0, 0.5)
	coinG.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coinG.Size = UDim2.fromScale(0.62, 0.62)
	local total = Style.text(chute, "Total", "+0", { max = 44, color = UI.Hud.Coins, size = UDim2.new(0.8, 0, 0.66, 0), pos = UDim2.fromScale(0.2, 0), align = Enum.TextXAlignment.Left })
	Style.stroke(total, C.Ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local chuteLine = Style.text(chute, "Line", "", { body = true, max = 18, size = UDim2.fromScale(1, 0.34), pos = UDim2.fromScale(0, 0.66) })

	-- COUNTER (upgrades) ----------------------------------------------------------------------------------------------
	local counter = Instance.new("Frame")
	counter.Name = "Counter"
	counter.BackgroundTransparency = 1
	counter.Size = UDim2.fromScale(1, 1)
	counter.Visible = false
	counter.Parent = body
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0.02, 0)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = counter
	local tiles: { [string]: { b: TextButton, big: TextLabel, small: TextLabel } } = {}
	for i, kind in { "satchel", "wings", "roost" } do
		local b, big, small = button(counter, kind, C.Cream, C.Ink)
		b.LayoutOrder = i
		b.Size = UDim2.fromScale(0.32, 1)
		tiles[kind] = { b = b, big = big, small = small }
		b.Activated:Connect(function()
			if upgrades and type(upgrades.open) == "function" then
				upgrades.open()
			end
		end)
	end

	-- state ------------------------------------------------------------------------------------------------------------
	local cur: { [string]: any } = {}
	local soldTotal, soldShown, soldUnits, soldGood = 0, 0, 0, ""
	local lastPad = ""

	-- looked up at press time (waiting here would stall UI.Start for 30 s when the remotes are late)
	local function buy(n: number)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local r = remotes and remotes:FindFirstChild("Buy")
		if not (r and r:IsA("RemoteEvent")) then
			return
		end
		if cur.reason then
			local why = if cur.reason == "full" then Content.Toasts.BagFull
				elseif cur.reason == "soldout" then Content.Toasts.SoldOut
				else Content.Toasts.Funds
			Trade.toast(why, "bad")
			Style.pop(fill, 0.9)
			return
		end
		Style.pop(if n == 0 then fill else plus, 1.12)
		r:FireServer(n)
	end
	fill.Activated:Connect(function()
		buy(0)
	end)
	plus.Activated:Connect(function()
		buy(1)
	end)
	if Ctx.RunService:IsClient() then -- client-only API (the headless smoke test runs on the server)
		ContextActionService:BindAction("CooFill", function(_, st)
			if st == Enum.UserInputState.Begin and view == "Stall" then
				buy(0)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	end

	Ctx.on("bought", function(d: any)
		local g = goodName(d.good)
		Trade.toast(Ctx.fmt(Content.Toasts.Bought, { qty = d.n or 0, good = g, coins = d.cost or 0 }), "info")
		Style.pop(icon, 1.25)
	end)
	-- the exact satchel (private): GameEvent "cargo" on every change; UI/Mail relays GameSync's cargo the same way
	Ctx.on("cargo", function(d: any)
		myCargo = TradeMath.cargo(d.cargo)
	end)
	Ctx.on("buyFail", function(d: any)
		local why = tostring(d.reason)
		local text = if why == "full" then Content.Toasts.BagFull
			elseif why == "soldout" then Content.Toasts.SoldOut
			elseif why == "funds" then Content.Toasts.Funds
			else nil
		if text then
			Trade.toast(text, "bad")
			Style.pop(fill, 0.9)
		end
	end)
	Ctx.on("full", function(d: any)
		if type(d) == "table" and d.id ~= nil then
			-- a loose crate you couldn't catch (Game/Loose)
			Trade.toast(Content.Toasts.CatchFull, "info")
			return
		end
		Trade.toast(Content.Toasts.BagFull, "bad")
	end)
	Ctx.on("sold", function(d: any)
		soldTotal = tonumber(d.total) or (soldTotal + (tonumber(d.coins) or 0))
		soldUnits += 1
		soldGood = if type(d.good) == "string" then d.good else soldGood
		Style.pop(total, 1.08)
	end)
	Ctx.on("soldDone", function(d: any)
		local t = tonumber(d.total) or soldTotal
		if t > 0 then
			Trade.toast(Ctx.fmt(Content.Toasts.Sold, { qty = d.units or soldUnits, good = goodName(soldGood), coins = t }), "gold")
			local f = fb()
			-- a FULL DELIVERY stamp is playing for this sale: it carries the moment (no second banner on top)
			if f and not Full.recent(4) then
				pcall(f.banner, Theme.Fx.Stamps.Sold.Text .. " +" .. HudMath.coins(t), Theme.Fx.Stamps.Sold.Color, 1.4)
				if t >= 100 then
					pcall(f.confetti, 30)
				end
			end
		end
	end)
	Ctx.on("flash", function(d: any)
		local f = fb()
		if f then
			pcall(f.banner, Ctx.fmt(Content.Toasts.FlashStart, { town = townName(d.town), good = goodName(d.good) }), UI.Hud.Coins, 3, Content.Hints.Flash)
			pcall(f.flash, UI.Hud.Coins, 0.35)
		end
	end)
	Ctx.on("flashEnd", function(d: any)
		Trade.toast(Ctx.fmt(Content.Toasts.FlashEnd, { town = townName(d.town) }), "info")
	end)

	local function headerFor(town: string?, kind: string): (string, Color3)
		local T = town and Theme.Towns[town]
		local col = if T then T.Roof else C.PostBlue
		if kind == "Stall" then
			return townName(town), col
		elseif kind == "Chute" then
			return Content.Places.Chute.Name, col
		end
		return Content.Upgrades.Counter, C.PostBlue
	end

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(function()
			-- the chute total counts up every frame
			if soldShown ~= soldTotal then
				soldShown = math.min(soldTotal, soldShown + math.max(1, (soldTotal - soldShown) * math.min(1, dt * 10)))
				total.Text = "+" .. HudMath.coins(soldShown)
			end
			acc += dt
			if acc < 0.15 then
				return
			end
			acc = 0
			local now = Ctx.now()
			local pad = Ctx.str("PerchAt")
			local town, kind = TradeMath.town(pad)
			local v = if kind == "Stall" or kind == "Chute" then kind
				elseif kind and extra[kind] then kind
				elseif kind == "Board" or kind == "Counter" then "Counter"
				else ""
			if pad ~= lastPad then
				lastPad = pad
				if v == "Chute" then
					soldTotal, soldShown, soldUnits = 0, 0, 0
					total.Text = "+0"
				end
				if v ~= "" then
					Style.pop(panel, 1.06)
				end
			end
			view = v
			panel.Visible = v ~= ""
			if hud and type(hud.setPerched) == "function" then
				hud.setPerched(v ~= "")
			end
			stall.Visible = v == "Stall"
			chute.Visible = v == "Chute"
			counter.Visible = v == "Counter"
			for name, x in extra do
				x.frame.Visible = v == name
			end
			if v == "" then
				return
			end
			local ex = extra[v]
			if ex then
				local T = town and Theme.Towns[town]
				header.BackgroundColor3 = if T then T.Roof else C.PostBlue
				title.Text = ex.title(town)
				ex.update(town)
				return
			end
			local tt, col = headerFor(town, v)
			header.BackgroundColor3 = col
			local coins = Ctx.num("KitCoins", 0)
			local load, cap = Ctx.num("Load", 0), Ctx.num("Cap", 0)
			if v == "Stall" and town then
				local q = TradeMath.stall(town, wget, coins, load, cap)
				cur = q
				if q.good and icon:GetAttribute("Good") ~= q.good then
					icon:SetAttribute("Good", q.good)
					glyph(icon, q.good)
				end
				local hint = if (q.pile or 0) >= 0.5 then Content.Market.PileBig else Content.Market.PileSmall
				-- phones get the short line (readable size); wide panels add the town and the pile hint
				local line = Ctx.fmt(Content.Market.Stall, { good = goodName(q.good), coins = q.each or 0 })
				title.Text = if panel.AbsoluteSize.X >= 380 then tt .. ": " .. line .. "  " .. hint else line
				-- keyboard players see the key (E) on the button
				local keys = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
				fillBig.Text = if keys then Content.Buttons.FillKeyboard or Content.Buttons.Fill else Content.Buttons.Fill
				if q.reason then
					fill.BackgroundColor3 = C.Cream
					fillBig.TextColor3 = UI.TextDim
					fillSmall.TextColor3 = C.Ink
					fillSmall.Text = if q.reason == "full" then Content.Toasts.BagFull
						elseif q.reason == "soldout" then Content.Toasts.SoldOut
						else Content.Toasts.Funds
				else
					fill.BackgroundColor3 = UI.Buy
					fillBig.TextColor3 = UI.BuyText
					fillSmall.TextColor3 = UI.BuyText
					fillSmall.Text = Ctx.fmt(Content.Market.Fill, { qty = q.fillN, good = goodName(q.good), coins = q.fillCost })
				end
				plus.BackgroundColor3 = if q.reason then C.Cream else UI.Buy
				plusBig.TextColor3 = if q.reason then UI.TextDim else UI.BuyText
			elseif v == "Chute" and town then
				title.Text = if panel.AbsoluteSize.X >= 380 then tt .. " - " .. townName(town) else townName(town)
				local cargo = myCargo
				local units, _, top = TradeMath.chute(town, wget, cargo, now)
				if soldTotal > 0 then
					chuteLine.Text = Ctx.fmt(Content.Toasts.Sold, { qty = soldUnits, good = goodName(soldGood), coins = soldTotal })
				elseif #cargo == 0 then
					local keys = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
					chuteLine.Text = if keys then Content.Hints.BuyKeyboard or Content.Hints.Buy else Content.Hints.Buy
				elseif units == 0 then
					local bt, bp = TradeMath.best(wget, cargo, now)
					chuteLine.Text = Ctx.fmt(Content.Toasts.NotHere, { town = townName(town), good = goodName(top) })
						.. (if bt then "  " .. Content.Market.Best .. ": " .. Ctx.fmt(Content.Hud.TargetBuyer, { town = townName(bt), coins = bp }) else "")
				else
					chuteLine.Text = Content.Places.Chute.Sign[2] or ""
				end
			elseif v == "Counter" then
				title.Text = tt
				local offers = TradeMath.upgrades({ satchel = Ctx.num("Satchel", 1), wings = Ctx.num("Wings", 1), roost = Ctx.num("Roost", 1) }, coins)
				for _, o in offers do
					local tile = tiles[o.kind]
					local U = if o.kind == "satchel" then Content.Upgrades.Satchel elseif o.kind == "wings" then Content.Upgrades.Wings else Content.Upgrades.Roost
					tile.big.Text = U.Tiers[o.tier] or U.Name
					tile.small.Text = if o.maxed then Content.Buttons.Max else HudMath.coins(o.price)
					tile.b.BackgroundColor3 = if o.maxed then C.Cream elseif o.afford then UI.Sell else C.Cream
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("Trade", err)
		end
	end)

	-- the gold compass target: the best buyer for what you carry (4 Hz)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(function()
				local cargo = myCargo
				local t, pay = TradeMath.best(wget, cargo, Ctx.now())
				-- a Big Order: its town wins while your order units pay more there (U5)
				local okO, ot, opay = pcall(Order.buyer, cargo)
				if okO and ot and (opay :: number) > pay then
					t, pay = ot, opay :: number
				end
				local L = Ctx.layout()
				local tt = t and L and L.Towns and L.Towns[t]
				if t and tt and pay > 0 then
					local label = Ctx.fmt(Content.Hud.TargetBuyer, { town = townName(t), coins = pay })
					compass.set("buyer", { pos = tt.chute.Position, label = label })
					-- the gold beam at that chute (TargetView shows it once you're inside the town)
					pcall(TargetView.setBuyer, { town = t, pos = tt.chute.Position, label = label })
				else
					compass.set("buyer", nil)
					pcall(TargetView.setBuyer, nil)
				end
			end)
			if not ok then
				Ctx.warnOnce("Trade.buyer", err)
			end
		end
	end)
end

return Trade
