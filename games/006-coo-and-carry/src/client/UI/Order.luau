--!strict
--[[
	UI/Order: the Big Order on the HUD (gdd §12; contract §5.3; U5). Reads only replicated state (workspace attrs
	OrderTown, OrderGood, OrderNeed, OrderGot, OrderUntil, OrderTally) plus GameEvents, so it works whether the server
	sends `order` events or not:
	  start     banner "BIG ORDER!" + "Saucerton's Tea Party needs 30 Fish!" (CoinGold), a bell sfx
	  pill      HudSlots "Order" (bottom centre, only while an order runs): the good glyph, a CoinGold progress bar
	            "12/30", the countdown (pops every second in the last 10 s) and your place "#2"; tablet / desktop add
	            the event name in the town colour and the top 3 ("Ana 7", "You 5")
	  deliver   GameEvent order { what = "delivered", qty, coins, first } -> "+4 for the order! +80" (+ FIRST x1.5)
	  filled    banner FILLED! + confetti (once, from OrderGot >= OrderNeed or the event)
	  end       "{name} wins the Big Order!" or "The party fizzled!", then the podium toast for a top-3 finish:
	            "1st! +54" (coins from the next `pay` event, or without the number)
	Also: the gold compass target points at the order town while you carry the order good and it pays best
	(UI/Trade asks Order.buyer), and View/BeaconView draws the client-side gold beacon from the bell.
	Order.Start(gui, bind)
	Order.state(): OrderMath.State?
	Order.buyer(cargo): (town?, pay)   the order town and what your order units pay there (0 = no order / no units)
]]
local HttpService = game:GetService("HttpService")
local Players = (require(script.Parent.Ctx) :: any).Players

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local OrderMath = require(script.Parent.OrderMath)
local TradeMath = require(script.Parent.TradeMath)

local Order = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local UI = Theme.UI
local C = Theme.Colors
local BO = Config.BigOrder or {}
local BC = Content.BigOrder

local function wget(k: string): any
	return workspace:GetAttribute(k)
end

local function townName(t: string): string
	return (Content.Towns[t] and Content.Towns[t].Name) or t
end
local function goodName(g: string): string
	local c = Content.Goods[g]
	return if type(c) == "table" and c.Name then c.Name else g
end
local function townColor(t: string): Color3
	local tt = Theme.Towns[t]
	return (tt and (tt.Trim or tt.Roof)) or C.Ink
end

local FeedbackMod: any = false
local function fb(): any
	if FeedbackMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		FeedbackMod = if ok then m else nil
	end
	return FeedbackMod
end
local function toast(text: string, kind: string?)
	local f = fb()
	if f and f.screen then
		pcall(f.toast, text, kind or "gold")
	end
end
local function banner(text: string, color: Color3, seconds: number, sub: string?)
	local f = fb()
	if f and f.screen then
		pcall(f.banner, text, color, seconds, sub)
	end
end

local function sfx(name: string)
	local ok, A = pcall(function()
		return require(script.Parent.Parent.View.AudioView) :: any
	end)
	if ok and A then
		A.play(name)
	end
end

local MarketMod: any = false
local function sellBase(town: string, good: string): number?
	if MarketMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Shared:WaitForChild("Market", 5) :: any)
		end)
		MarketMod = if ok and type(m) == "table" then m else nil
	end
	if MarketMod and type(MarketMod.sellBase) == "function" then
		local ok, v = pcall(MarketMod.sellBase, town, good)
		if ok and type(v) == "number" then
			return v
		end
	end
	local g = Config.Goods[good]
	return if type(g) == "table" then g.V else nil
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

local function decodeTally(): any
	local raw = wget("OrderTally")
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok then t else nil
end

local function myId(): string
	local lp = Players.LocalPlayer
	return if lp then "p" .. tostring(lp.UserId) else ""
end

function Order.state(): OrderMath.State?
	return OrderMath.state(wget, Ctx.now(), (Theme.Lighting.BigOrder and Theme.Lighting.BigOrder.LastSeconds) or 30)
end

function Order.buyer(cargo: { { g: string, n: number, npc: boolean } }): (string?, number)
	local s = Order.state()
	if not s or s.filled then
		return nil, 0
	end
	local units = 0
	for _, st in cargo do
		if st.g == s.good then
			units += st.n
		end
	end
	units = math.min(units, s.need - s.got)
	if units <= 0 then
		return nil, 0
	end
	return s.town, OrderMath.pay(s.town, s.good, units, sellBase, BO.Mult)
end

-- per-order memory (keyed by OrderUntil) so attrs and events never announce twice
local seen: { id: number, started: boolean, filled: boolean, ended: boolean, town: string, good: string, tally: any, filledAtEnd: boolean }? = nil
local endedAt = 0
local lastRank = 0

local function announceStart(s: OrderMath.State)
	local ev = BC.Events[s.town] or townName(s.town)
	banner(BC.Title, C.CoinGold, 3.5, ev .. ": " .. Ctx.fmt(BC.Announce, { town = townName(s.town), need = s.need, good = goodName(s.good) }) .. " " .. TradeMath.clock(s.left))
	sfx("Bell")
end

local function announceFilled()
	banner(BC.Filled, C.CoinGold, 3)
	local f = fb()
	if f then
		pcall(f.confetti, 40)
	end
	sfx("Fanfare")
end

local function announceEnd(rec: any)
	local t = OrderMath.tally(rec.tally, myId())
	local top = t.top[1]
	if rec.filled then
		if top then
			toast(Ctx.fmt(BC.Winner, { name = if top.me then Players.LocalPlayer.DisplayName else top.name }), "gold")
		end
	else
		banner(BC.Fizzled, C.Cream, 2.5, if top then Ctx.fmt(BC.Winner, { name = top.name }) else nil)
		sfx("OrderFizzle")
	end
	lastRank = if t.mine then t.mine.rank else 0
	endedAt = os.clock()
	-- no pay event within 2 s: the podium line without the number
	local rank = lastRank
	if rank >= 1 and rank <= 3 then
		task.delay(2, function()
			if lastRank == rank and os.clock() - endedAt >= 1.9 then
				lastRank = 0
				toast((string.gsub(Ctx.fmt(BC.Podium[rank], { coins = "" }), "%s*%+%s*$", "")), "gold")
			end
		end)
	end
end

local function watch()
	local s = Order.state()
	local rec = seen
	if s then
		if not rec or rec.id ~= s.id then
			if rec and not rec.ended then
				rec.ended = true
				announceEnd(rec)
			end
			rec = { id = s.id, started = false, filled = false, ended = false, town = s.town, good = s.good, tally = nil, filledAtEnd = false }
			seen = rec
		end
		local r = rec :: any
		if not r.started then
			r.started = true
			-- a late joiner (or a reload) mid-order gets the banner too, with the time left
			announceStart(s)
		end
		r.tally = decodeTally() or r.tally
		if s.filled and not r.filled then
			r.filled = true
			announceFilled()
		end
	elseif rec and not rec.ended then
		rec.ended = true
		rec.tally = decodeTally() or rec.tally
		local need, got = wget("OrderNeed"), wget("OrderGot")
		if type(need) == "number" and type(got) == "number" and got >= need then
			rec.filled = true
		end
		announceEnd(rec)
	end
end

function Order.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	local panel = Style.panel(gui, "Order", { round = 0.2 })
	panel.Visible = false
	bind(panel, "Order")
	local header = Style.text(panel, "Header", "", { size = UDim2.new(1, -16, 0.22, 0), pos = UDim2.new(0, 8, 0, 4), max = 22 })
	local icon = Instance.new("Frame")
	icon.Name = "Glyph"
	icon.BackgroundTransparency = 1
	icon.ZIndex = 3
	icon.Parent = panel
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundColor3 = C.Cream
	bar.BorderSizePixel = 0
	Style.round(bar, 0.5)
	Style.stroke(bar, C.Ink, 2)
	bar.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = C.CoinGold
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Style.round(fill, 0.5)
	fill.Parent = bar
	local count = Style.text(bar, "Count", "", { z = 4, max = 26 })
	Style.worldText(count)
	local timer = Style.text(panel, "Timer", "", { align = Enum.TextXAlignment.Left, max = 26 })
	local place = Style.text(panel, "Place", "", { align = Enum.TextXAlignment.Right, max = 26, color = C.Ink })
	local rows: { TextLabel } = {}
	for i = 1, 3 do
		rows[i] = Style.text(panel, "Row" .. i, "", { body = true, align = Enum.TextXAlignment.Left, max = 18 })
	end

	local lastGood = ""
	local lastSec = -1
	local lastGot = -1
	local function layout(small: boolean)
		header.Visible = not small
		for _, r in rows do
			r.Visible = not small
		end
		if small then
			icon.Size = UDim2.fromOffset(22, 22)
			icon.Position = UDim2.fromOffset(6, 5)
			bar.Position = UDim2.new(0, 32, 0, 6)
			bar.Size = UDim2.new(1, -38, 0, 20)
			timer.Position = UDim2.new(0, 8, 0, 29)
			timer.Size = UDim2.new(0.55, -8, 0, 22)
			place.Position = UDim2.new(0.55, 0, 0, 29)
			place.Size = UDim2.new(0.45, -8, 0, 22)
		else
			icon.Size = UDim2.fromOffset(28, 28)
			icon.Position = UDim2.fromOffset(8, 30)
			bar.Position = UDim2.new(0, 42, 0, 32)
			bar.Size = UDim2.new(0.62, -42, 0, 24)
			timer.Position = UDim2.new(0.64, 4, 0, 30)
			timer.Size = UDim2.new(0.2, 0, 0, 28)
			place.Position = UDim2.new(0.84, 0, 0, 30)
			place.Size = UDim2.new(0.16, -8, 0, 28)
			for i, r in rows do
				r.Position = UDim2.new(0, 10, 0, 60 + (i - 1) * 17)
				r.Size = UDim2.new(1, -20, 0, 17)
			end
		end
	end

	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(function()
				watch()
				local s = Order.state()
				panel.Visible = s ~= nil
				if not s then
					return
				end
				local small = panel.AbsoluteSize.Y < 80
				layout(small)
				if s.good ~= lastGood then
					lastGood = s.good
					glyph(icon, s.good)
				end
				header.Text = BC.Events[s.town] or townName(s.town)
				header.TextColor3 = townColor(s.town)
				fill.Size = UDim2.fromScale(math.max(s.frac, 0.02), 1)
				count.Text = Ctx.fmt(BC.Progress, { n = s.got, need = s.need })
				if s.got ~= lastGot then
					if lastGot >= 0 then
						Style.pop(bar, 1.12)
					end
					lastGot = s.got
				end
				local sec = math.ceil(s.left)
				timer.Text = TradeMath.clock(s.left)
				timer.TextColor3 = if s.last then C.Ink else UI.Text
				if sec ~= lastSec then
					lastSec = sec
					if sec <= 10 then
						Style.pop(timer, 1.3)
						if not s.filled then
							-- the last 10 s: a woodblock tick every second, alternating pitch 1 / 0.84
							local okA, A = pcall(function()
								return require(script.Parent.Parent.View.AudioView) :: any
							end)
							if okA and A then
								A.play("OrderTick", { pitch = if sec % 2 == 0 then 1 else 0.84 })
							end
						end
					end
				end
				local t = OrderMath.tally(decodeTally(), myId())
				place.Text = if t.mine then OrderMath.rank(t.mine.rank) else ""
				for i, r in rows do
					local e = t.top[i]
					if e then
						r.Text = if e.me then Ctx.fmt(BC.TallyYou, { n = e.n }) else Ctx.fmt(BC.Tally, { name = e.name, n = e.n })
						r.TextColor3 = if e.me then C.PostBlue else UI.Text
					elseif i == 3 and t.mine and t.mine.rank > 3 then
						r.Text = Ctx.fmt(BC.TallyYou, { n = t.mine.n }) .. "  " .. OrderMath.rank(t.mine.rank)
						r.TextColor3 = C.PostBlue
					else
						r.Text = ""
					end
				end
			end)
			if not ok then
				Ctx.warnOnce("Order", err)
			end
		end
	end)

	-- server events (any of these may come; the attrs above are the fallback)
	Ctx.on("order", function(d: any)
		local what = string.lower(tostring(d.what or d.kind or d.phase or ""))
		if what == "delivered" or what == "deliver" then
			local qty, coins = tonumber(d.qty) or 0, tonumber(d.coins) or 0
			if d.first then
				toast(BC.First, "gold")
			end
			toast(Ctx.fmt(BC.Delivered, { qty = qty, coins = coins }), "gold")
		elseif what == "filled" then
			local rec = seen
			if rec and not rec.filled then
				rec.filled = true
				announceFilled()
			end
		elseif what == "podium" then
			local rank = tonumber(d.rank) or 0
			if BC.Podium[rank] then
				lastRank = 0
				toast(Ctx.fmt(BC.Podium[rank], { coins = tonumber(d.coins) or 0 }), "gold")
			end
		end
	end)
	-- the end bonuses arrive as a pay event after the order: name the podium place with the real coins
	Ctx.on("pay", function(d: any)
		local reason = string.lower(tostring(d.reason or ""))
		if os.clock() - endedAt < 6 and (string.find(reason, "order", 1, true) or string.find(reason, "podium", 1, true)) then
			local total = tonumber(d.total) or 0
			if lastRank >= 1 and lastRank <= 3 and total > 0 then
				local r = lastRank
				lastRank = 0
				toast(Ctx.fmt(BC.Podium[r], { coins = total }), "gold")
			elseif total > 0 then
				toast(Ctx.fmt(BC.FillBonus, { coins = total }), "gold")
			end
		end
	end)
end

return Order
