--!strict
--[[
	UI/Upgrades: Gus's upgrade card (gdd §6; Kit Shop with K8 canBuy). Opened from the Perch panel's tiles while
	perched at a town's Post Board or Gus's counter on Roost Row; closes itself when you fly off. Shows the NEXT tier
	only of Satchel, Wings and Roost: its name, what it gives (Content.Upgrades), the price and one BUY button
	(PostBlue; Cream with the reason when you can't). BUY = Kit action Buy(itemId) ("satchel3"); the server checks
	the order, the perch and the coins. On GameEvent "upgraded": toast, confetti, a gold flash.
	The card sits on the left so the flight buttons stay free on every phone.

	Upgrades.Start(gui)   Upgrades.open()   Upgrades.close()   Upgrades.isOpen(): boolean
]]
local RunService = (require(script.Parent.Ctx) :: any).RunService

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local TradeMath = require(script.Parent.TradeMath)
local HudMath = require(script.Parent.HudMath)

local Upgrades = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local UI = Theme.UI
local C = Theme.Colors

local card: Frame? = nil

function Upgrades.isOpen(): boolean
	return card ~= nil and (card :: Frame).Visible
end

function Upgrades.open()
	local c = card
	if c and not c.Visible then
		c.Visible = true
		Style.pop(c, 1.05)
	end
end

function Upgrades.close()
	local c = card
	if c then
		c.Visible = false
	end
end

-- what the next tier gives, in Content's words
function Upgrades.describe(kind: string, tier: number): string
	if kind == "satchel" then
		local U = Content.Upgrades.Satchel
		local s = Ctx.fmt(U.Desc, { cap = Config.Satchel[tier] and Config.Satchel[tier].cap or 0 })
		if tier == 3 then
			s ..= " " .. U.Perk3
		elseif tier == 5 then
			s ..= " " .. U.Perk5
		end
		return s
	elseif kind == "wings" then
		return Content.Upgrades.Wings.Desc
	end
	return Content.Upgrades.Roost.Desc[tier] or ""
end

local function kitClient(): any
	local ok, m = pcall(function()
		return require(Ctx.Lib.Kit.UI.Client) :: any
	end)
	return if ok then m else nil
end

local function toast(text: string, kind: string?)
	local ok, F = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	if ok and F and F.screen then
		pcall(F.toast, text, kind)
	end
end

function Upgrades.Start(gui: ScreenGui)
	local c = Style.panel(gui, "Upgrades")
	c.Visible = false
	c.ZIndex = 20
	c.AnchorPoint = Vector2.new(0, 0.5)
	c.Position = UDim2.new(0, 12, 0.5, 0)
	c.Size = UDim2.new(0.58, 0, 0.94, 0)
	local cons = Instance.new("UISizeConstraint")
	cons.MaxSize = Vector2.new(560, 520)
	cons.Parent = c
	card = c
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = C.PostBlue
	header.BorderSizePixel = 0
	header.Size = UDim2.fromScale(1, 0.16)
	header.ZIndex = 21
	Style.round(header)
	header.Parent = c
	local title = Style.text(header, "Title", Content.Upgrades.Counter, { z = 22, max = 32, size = UDim2.fromScale(0.7, 0.9), pos = UDim2.fromScale(0.03, 0.05), align = Enum.TextXAlignment.Left })
	Style.worldText(title)
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.BackgroundColor3 = C.White
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -6, 0.5, 0)
	close.Size = UDim2.new(0.26, 0, 0, UI.MinTouch)
	close.Font = UI.FontBody
	close.Text = Content.Buttons.Close
	close.TextScaled = true
	close.TextColor3 = C.Ink
	close.ZIndex = 23
	Style.round(close, 0.3)
	Style.stroke(close, C.Ink, 2)
	close.Parent = header
	close.Activated:Connect(Upgrades.close)

	type Row = { frame: Frame, name: TextLabel, desc: TextLabel, buy: TextButton, price: TextLabel, kind: string, id: string }
	local rows: { Row } = {}
	for i, kind in { "satchel", "wings", "roost" } do
		local r = Instance.new("Frame")
		r.Name = kind
		r.BackgroundColor3 = C.White
		r.BackgroundTransparency = 0.3
		r.Position = UDim2.fromScale(0.03, 0.19 + (i - 1) * 0.27)
		r.Size = UDim2.fromScale(0.94, 0.25)
		r.ZIndex = 21
		Style.round(r)
		r.Parent = c
		local name = Style.text(r, "Name", "", { z = 22, max = 26, size = UDim2.fromScale(0.6, 0.4), pos = UDim2.fromScale(0.03, 0.04), align = Enum.TextXAlignment.Left })
		local desc = Style.text(r, "Desc", "", { body = true, z = 22, max = 20, min = 12, size = UDim2.fromScale(0.62, 0.54), pos = UDim2.fromScale(0.03, 0.44), align = Enum.TextXAlignment.Left })
		desc.TextWrapped = true
		local buy = Instance.new("TextButton")
		buy.Name = "Buy"
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(0.98, 0, 0.5, 0)
		buy.Size = UDim2.new(0.32, 0, 0.82, 0)
		buy.BackgroundColor3 = UI.Buy
		buy.Text = ""
		buy.ZIndex = 22
		Style.round(buy, 0.22)
		Style.stroke(buy, C.Ink, 2)
		buy.Parent = r
		local cons2 = Instance.new("UISizeConstraint")
		cons2.MinSize = Vector2.new(UI.MinTouch, UI.MinTouch)
		cons2.Parent = buy
		Style.text(buy, "Label", Content.Buttons.Buy, { z = 23, max = 22, color = UI.BuyText, size = UDim2.fromScale(0.9, 0.46), pos = UDim2.fromScale(0.05, 0.04) })
		local price = Style.text(buy, "Price", "", { z = 23, max = 22, color = UI.Hud.Coins, size = UDim2.fromScale(0.9, 0.44), pos = UDim2.fromScale(0.05, 0.52) })
		Style.stroke(price, C.Ink, 1.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		local row: Row = { frame = r, name = name, desc = desc, buy = buy, price = price, kind = kind, id = "" }
		table.insert(rows, row)
		buy.Activated:Connect(function()
			if row.id == "" then
				return
			end
			local K = kitClient()
			if not K then
				return
			end
			Style.pop(buy, 1.1)
			K.actAsync("Buy", row.id, nil, function(res: any)
				if type(res) == "table" and res.ok == false then
					local why = tostring(res.reason)
					if why == "funds" then
						toast(Content.Toasts.Funds, "bad")
					elseif why == "perch" then
						toast(Content.Hints.Upgrade, "bad")
					end
				end
			end)
		end)
	end

	Ctx.on("upgraded", function(d: any)
		local id = tostring(d.id or "")
		local kind, n = string.match(id, "^(%a+)(%d+)$")
		local U = if kind == "satchel" then Content.Upgrades.Satchel elseif kind == "wings" then Content.Upgrades.Wings else Content.Upgrades.Roost
		local item = (U and U.Tiers[tonumber(n) or 0]) or id
		local ok, F = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		if ok and F and F.screen then
			pcall(F.banner, Ctx.fmt(Content.Toasts.Upgraded, { item = item }), UI.Hud.Coins, 2.2, Upgrades.describe(kind or "", tonumber(n) or 0))
			pcall(F.confetti, 40)
			pcall(F.flash, UI.Hud.Coins, 0.3)
		end
	end)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			if not c.Visible then
				return
			end
			local _, kind = TradeMath.town(Ctx.str("PerchAt"))
			if kind ~= "Board" and kind ~= "Counter" then
				Upgrades.close()
				return
			end
			local coins = Ctx.num("KitCoins", 0)
			local offers = TradeMath.upgrades({ satchel = Ctx.num("Satchel", 1), wings = Ctx.num("Wings", 1), roost = Ctx.num("Roost", 1) }, coins)
			for i, o in offers do
				local row = rows[i]
				local U = if o.kind == "satchel" then Content.Upgrades.Satchel elseif o.kind == "wings" then Content.Upgrades.Wings else Content.Upgrades.Roost
				row.id = o.id
				row.name.Text = U.Tiers[o.tier] or U.Name
				row.desc.Text = if o.maxed then Content.Buttons.Max else Upgrades.describe(o.kind, o.tier)
				row.price.Text = if o.maxed then "" else HudMath.coins(o.price)
				row.buy.Visible = not o.maxed
				row.buy.BackgroundColor3 = if o.afford then UI.Buy else C.Cream
			end
		end)
		if not ok then
			Ctx.warnOnce("Upgrades", err)
		end
	end)
end

return Upgrades
