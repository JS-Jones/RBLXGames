--!strict
--[[
	Lib.Kit.UI.Results: the end-of-round card (client only), opened by the KitEvent "Results".
	  left   the podium (top 3: 2nd | 1st | 3rd, Theme Gold/Silver/Bronze) and your score, rank and "New best!"
	  right  the currency earned line by line (each line slides in and counts up), the total, the next goal, and
	         Play again (KitAction PlayAgain) + Close
	Confetti and a banner when you won. Closes itself when the next round starts (Playing) if settings.autoClose.

	Results.Start(ctx, settings?)
		settings = { autoClose = true, lineDelay = 0.45 (s between payout lines), confetti = true }
	Results.show(results)      show a Results payload (Protocol PAYLOADS) yourself
	Results.close()            Results.modal: Modal?
	Sounds (ctx.sound): Win, Coin, Results
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

local Results = {}
Results.modal = nil :: { [string]: any }?

type Map = { [string]: any }

local DEFAULTS = { autoClose = true, lineDelay = 0.45, confetti = true }

local ctx: Map = {}
local settings: Map = {}
local token = 0

local function clear(f: Instance)
	for _, ch in f:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

function Results.close()
	local m = Results.modal
	if m then
		m.close()
	end
end

local function podium(parent: Frame, ranking: { Map })
	local C = ctx.theme.Colors
	local words = ctx.content
	local top = Format.podium(ranking)
	local spots = {
		{ rank = 2, x = 0, h = 0.5, color = C.Silver },
		{ rank = 1, x = 1 / 3, h = 0.68, color = C.Gold },
		{ rank = 3, x = 2 / 3, h = 0.36, color = C.Bronze },
	}
	for i, spot in spots do
		local row = top[spot.rank]
		local col = Instance.new("Frame")
		col.Name = "Spot" .. spot.rank
		col.BackgroundTransparency = 1
		col.Position = UDim2.fromScale(spot.x, 0)
		col.Size = UDim2.fromScale(1 / 3, 1)
		col.Parent = parent
		local step = Instance.new("Frame")
		step.Name = "Step"
		step.AnchorPoint = Vector2.new(0.5, 1)
		step.Position = UDim2.fromScale(0.5, 1)
		step.Size = UDim2.new(0.86, 0, 0, 0)
		step.BackgroundColor3 = spot.color
		step.BackgroundTransparency = if row then 0 else 0.7
		step.BorderSizePixel = 0
		HudKit.corner(step, 8)
		step.Parent = col
		Widgets.text(step, tostring(spot.rank), {
			Position = UDim2.fromScale(0.1, 0.05),
			Size = UDim2.new(0.8, 0, 0, 34),
			TextColor3 = Widgets.textOn(spot.color),
		}, { max = 30, stroke = 0 })
		task.delay(0.12 * i, function()
			TweenService:Create(step, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = UDim2.new(0.86, 0, spot.h, 0),
			}):Play()
		end)
		if row then
			local nameY = 1 - spot.h - 0.3
			Widgets.text(col, Format.name(tostring(row.name or ""), 12), {
				Position = UDim2.fromScale(0.02, nameY),
				Size = UDim2.fromScale(0.96, 0.15),
				TextColor3 = if row.id == Players.LocalPlayer.UserId then C.Accent else C.Text,
			}, { body = true, max = 20 })
			Widgets.text(col, Format.commas(tonumber(row.score) or 0), {
				Position = UDim2.fromScale(0.02, nameY + 0.14),
				Size = UDim2.fromScale(0.96, 0.14),
				TextColor3 = spot.color,
			}, { max = 22 })
		end
	end
	if not top[1] then
		Widgets.text(parent, words.ResultsUI.NoWinner, {
			Position = UDim2.fromScale(0.05, 0.05),
			Size = UDim2.fromScale(0.9, 0.2),
			TextColor3 = C.TextDim,
		}, { body = true, max = 22 })
	end
end

function Results.show(res: Map)
	local m = Results.modal
	if not m then
		return
	end
	token += 1
	local my = token
	local C = ctx.theme.Colors
	local words = ctx.content
	local body: Frame = m.body
	clear(body)
	m.title.Text = words.EndReasons[res.reason] or words.Results.Title

	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundTransparency = 1
	left.Size = UDim2.fromScale(0.5, 1)
	left.Parent = body
	local pod = Instance.new("Frame")
	pod.Name = "Podium"
	pod.BackgroundTransparency = 1
	pod.Size = UDim2.fromScale(1, 0.72)
	pod.Parent = left
	podium(pod, if type(res.ranking) == "table" then res.ranking else {})

	local you = res.you
	local youText: string
	if type(you) == "table" then
		youText = words.Results.YourScore .. ": " .. Format.commas(tonumber(you.score) or 0)
		if tonumber(you.rank) then
			youText ..= "  (" .. ctx.content.format(words.ResultsUI.Rank, { rank = Format.ordinal(you.rank) }) .. ")"
		end
	else
		youText = words.ResultsUI.Watched
	end
	Widgets.text(left, youText, {
		Position = UDim2.fromScale(0, 0.75),
		Size = UDim2.fromScale(1, 0.12),
	}, { body = true, max = 22 })
	if type(you) == "table" and you.newBest then
		local nb = Widgets.text(left, words.Results.NewBest, {
			Position = UDim2.fromScale(0.15, 0.87),
			Size = UDim2.fromScale(0.7, 0.12),
			TextColor3 = C.Gold,
		}, { max = 26 })
		HudKit.pulse(nb, C.Gold)
		HudKit.pop(nb, 1.5)
	end

	-- right column
	local right = Instance.new("Frame")
	right.Name = "Right"
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromScale(0.52, 0)
	right.Size = UDim2.fromScale(0.48, 1)
	right.Parent = body
	local lines = Instance.new("Frame")
	lines.Name = "Lines"
	lines.BackgroundTransparency = 1
	lines.Size = UDim2.fromScale(1, 0.5)
	lines.Parent = right
	local ll = HudKit.list(lines, 4)
	ll.HorizontalAlignment = Enum.HorizontalAlignment.Left

	local payout = Format.payoutLines(res.coins, words)
	local rowH = UDim2.new(1, 0, 0.2, -4)
	local function lineRow(order: number, label: string, color: Color3): (Frame, TextLabel)
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = rowH
		row.LayoutOrder = order
		row.Parent = lines
		Widgets.text(row, label, {
			Size = UDim2.fromScale(0.64, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { body = true, max = 20 })
		local amt = Widgets.text(row, "", {
			Position = UDim2.fromScale(0.64, 0),
			Size = UDim2.fromScale(0.36, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = color,
		}, { max = 24 })
		return row, amt
	end

	local goalBox = Widgets.panel(right, {
		Name = "NextGoal",
		Position = UDim2.fromScale(0, 0.52),
		Size = UDim2.fromScale(1, 0.24),
	}, true)
	Widgets.text(goalBox, words.ResultsUI.NextGoal, {
		Position = UDim2.fromScale(0.04, 0.04),
		Size = UDim2.fromScale(0.92, 0.32),
		TextColor3 = C.Accent2,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { body = true, max = 16 })
	Widgets.text(goalBox, Format.nextGoal(res.nextGoal, ctx.client.catalog(), words), {
		Position = UDim2.fromScale(0.04, 0.38),
		Size = UDim2.fromScale(0.92, 0.58),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { max = 22 })

	local buttons = Instance.new("Frame")
	buttons.BackgroundTransparency = 1
	buttons.Position = UDim2.fromScale(0, 0.8)
	buttons.Size = UDim2.fromScale(1, 0.2)
	buttons.Parent = right
	Widgets.button(buttons, words.Results.PlayAgain, function()
		local r = ctx.client.act(ctx.client.Protocol.Actions.PlayAgain)
		if r.ok then
			if type(r.data) == "table" and r.data.next then
				ctx.fx.toast(words.Reasons.next, "good")
			end
			Results.close()
		end
	end, "Good", {
		Name = "PlayAgain",
		Size = UDim2.new(0.62, -6, 1, 0),
	})
	Widgets.button(buttons, words.ResultsUI.Close, function()
		Results.close()
	end, "Dark", {
		Name = "Close",
		Position = UDim2.fromScale(0.64, 0),
		Size = UDim2.new(0.36, 0, 1, 0),
	})

	m.open()
	ctx.sound("Results")

	local won = res.winner ~= nil and res.winner.id == Players.LocalPlayer.UserId
	if won then
		ctx.fx.banner(words.Results.Winner, C.Gold, 2)
		ctx.sound("Win")
		if settings.confetti then
			ctx.fx.confetti(60)
		end
	elseif type(you) == "table" and you.newBest and settings.confetti then
		ctx.fx.confetti(30)
	end

	-- payout lines, one by one
	task.spawn(function()
		task.wait(0.5)
		for i, line in payout do
			if my ~= token or not m.isOpen() then
				return
			end
			local row, amt = lineRow(i, line.label, if line.amount < 0 then C.Bad else C.Coin)
			HudKit.pop(row, 1.15)
			HudKit.countUp(amt, 0, line.amount, 0.35, function(n: number): string
				return (if n >= 0 then "+" else "") .. Format.commas(n)
			end)
			ctx.sound("Coin")
			task.wait(settings.lineDelay or 0.45)
		end
		if my ~= token then
			return
		end
		local coins = res.coins
		if type(coins) == "table" and tonumber(coins.total) then
			local row, amt = lineRow(#payout + 1, words.Results.Total, C.Gold)
			row.BackgroundTransparency = 0.6
			row.BackgroundColor3 = C.PanelDark
			HudKit.corner(row, 6)
			HudKit.countUp(amt, 0, tonumber(coins.total) :: number, 0.6, function(n: number): string
				return Format.commas(n) .. " " .. tostring(words.Currency)
			end)
			HudKit.pop(row, 1.25)
		end
	end)
end

function Results.Start(c: Map, s: Map?)
	ctx = c
	settings = Format.merge(DEFAULTS, s)
	local m = Widgets.modal("Results", ctx.content.Results.Title)
	Results.modal = m
	local client = ctx.client
	local P = client.Protocol
	client.on(P.Events.Results, function(res: Map)
		Results.show(res)
	end)
	workspace:GetAttributeChangedSignal(P.Attr.Phase):Connect(function()
		if settings.autoClose and client.phase() == "Playing" then
			Results.close()
		end
	end)
end

return Results
