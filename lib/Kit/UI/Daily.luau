--!strict
--[[
	Lib.Kit.UI.Daily (optional): the daily rewards popup (client only). Seven day tiles (claimed / today / later),
	a Claim button (KitAction ClaimDaily), and the daily challenges with progress bars. Opens by itself once per
	session when a reward is claimable (never during a round). Also toasts KitEvent "Challenge" and "Coins" with a
	non-round reason.

	Daily.Start(ctx, settings?)
		settings = { autoOpen = true, autoOpenDelay = 3 (s after the data loads) }
	Daily.open()   Daily.close()   Daily.isOpen(): boolean   Daily.modal: Modal?
	Daily.claimable(): boolean     (the lobby menu shows a dot on its button)
	Sounds (ctx.sound): Claim
]]

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

local Daily = {}
Daily.modal = nil :: { [string]: any }?

type Map = { [string]: any }

local DEFAULTS = { autoOpen = true, autoOpenDelay = 3 }

local ctx: Map = {}
local settings: Map = {}

local function daily(): Map?
	local st = ctx.client.state()
	return if st then st.daily else nil
end

function Daily.claimable(): boolean
	local d = daily()
	return d ~= nil and d.claimable == true
end

local function paint()
	local m = Daily.modal
	if not m then
		return
	end
	local C = ctx.theme.Colors
	local words = ctx.content
	local body: Frame = m.body
	for _, ch in body:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local d = daily()
	if not d then
		return
	end
	local days = Instance.new("Frame")
	days.Name = "Days"
	days.BackgroundTransparency = 1
	days.Size = UDim2.fromScale(1, 0.32)
	days.Parent = body
	local dl = HudKit.list(days, 6, true)
	dl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for _, dd in Format.dailyDays(d) do
		local color = if dd.state == "today" then C.Accent elseif dd.state == "claimed" then C.Good else C.PanelDark
		local tile = Widgets.panel(days, { Name = "Day" .. dd.day, Size = UDim2.new(1 / 7, -6, 1, 0), LayoutOrder = dd.day })
		tile.BackgroundColor3 = color
		tile.BackgroundTransparency = if dd.state == "future" then 0.2 else 0
		local tcol = Widgets.textOn(color)
		Widgets.text(tile, words.format(words.Daily.Day, { day = dd.day }), {
			Position = UDim2.fromScale(0.05, 0.05),
			Size = UDim2.fromScale(0.9, 0.3),
			TextColor3 = tcol,
		}, { body = true, max = 16, stroke = 0 })
		Widgets.text(tile, if dd.state == "claimed" then words.DailyUI.Claimed else Format.short(dd.reward), {
			Position = UDim2.fromScale(0.05, 0.4),
			Size = UDim2.fromScale(0.9, 0.5),
			TextColor3 = tcol,
		}, { max = 26, stroke = 0 })
		if dd.state == "today" then
			HudKit.pulse(tile, C.Gold)
		end
	end
	if d.claimable then
		Widgets.button(body, words.Daily.Claim .. " +" .. Format.commas(tonumber(d.nextReward) or 0), function()
			local r = ctx.client.act(ctx.client.Protocol.Actions.ClaimDaily)
			if r.ok then
				local reward = if type(r.data) == "table" then tonumber(r.data.reward) or 0 else 0
				ctx.fx.toast(words.format(words.Ok.Claim, { reward = Format.commas(reward), currency = words.Currency }), "gold")
				ctx.fx.confetti(40)
				ctx.sound("Claim")
			end
			paint()
		end, "Good", {
			Name = "Claim",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.35),
			Size = UDim2.new(0.5, 0, 0.14, 0),
		})
	else
		Widgets.text(body, words.DailyUI.Tomorrow, {
			Position = UDim2.fromScale(0.1, 0.36),
			Size = UDim2.fromScale(0.8, 0.1),
			TextColor3 = C.TextDim,
		}, { body = true, max = 20 })
	end
	local challenges = if type(d.challenges) == "table" then d.challenges else {}
	if #challenges > 0 then
		Widgets.text(body, words.Daily.Challenges, {
			Position = UDim2.fromScale(0, 0.52),
			Size = UDim2.fromScale(1, 0.09),
			TextColor3 = C.Accent2,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { max = 22 })
		local list = Instance.new("Frame")
		list.BackgroundTransparency = 1
		list.Position = UDim2.fromScale(0, 0.62)
		list.Size = UDim2.fromScale(1, 0.38)
		list.Parent = body
		HudKit.list(list, 4)
		for i, ch in challenges do
			local row = Widgets.panel(list, { Size = UDim2.new(1, 0, 1 / math.max(#challenges, 3), -4), LayoutOrder = i }, true)
			local target = math.max(1, tonumber(ch.target) or 1)
			local progress = math.min(tonumber(ch.progress) or 0, target)
			Widgets.text(row, Format.challengeText(ch, words), {
				Position = UDim2.fromScale(0.02, 0.08),
				Size = UDim2.fromScale(0.46, 0.84),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if ch.done then C.Good else C.Text,
			}, { body = true, max = 18 })
			local _, set = HudKit.bar(row, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0.28, 0, 0, 12),
			}, if ch.done then C.Good else C.Accent2)
			set(progress / target)
			Widgets.text(row, if ch.done then words.DailyUI.Done else "+" .. Format.commas(tonumber(ch.reward) or 0), {
				Position = UDim2.fromScale(0.8, 0.1),
				Size = UDim2.fromScale(0.18, 0.8),
				TextColor3 = if ch.done then C.Good else C.Coin,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, { max = 20 })
		end
	end
end

function Daily.open()
	local m = Daily.modal
	if m and daily() then
		paint()
		m.open()
	end
end

function Daily.close()
	local m = Daily.modal
	if m then
		m.close()
	end
end

function Daily.isOpen(): boolean
	local m = Daily.modal
	return m ~= nil and m.isOpen()
end

function Daily.Start(c: Map, s: Map?)
	ctx = c
	settings = Format.merge(DEFAULTS, s)
	local words = ctx.content
	Daily.modal = Widgets.modal("Daily", words.Daily.Title)
	local client = ctx.client
	local P = client.Protocol
	client.on(P.Events.State, function()
		if Daily.isOpen() then
			paint()
		end
	end)
	client.on(P.Events.Challenge, function(p: Map)
		ctx.fx.toast(words.CoinReasons.Challenge .. " +" .. Format.commas(tonumber(p.reward) or 0), "gold", 3)
		ctx.sound("Claim")
	end)
	client.on(P.Events.Coins, function(p: Map)
		local reason = tostring(p.reason or "")
		if reason ~= "Round" and reason ~= "Challenge" and reason ~= "Daily" then
			local label = words.CoinReasons[reason]
			if label then
				ctx.fx.toast(label .. " +" .. Format.commas(tonumber(p.amount) or 0), "gold")
			end
		end
	end)
	if settings.autoOpen then
		client.onReady(function()
			task.wait(settings.autoOpenDelay or 3)
			local phase = client.phase()
			if Daily.claimable() and phase ~= "Playing" and not Widgets.anyOpen() then
				Daily.open()
			end
		end)
	end
end

return Daily
