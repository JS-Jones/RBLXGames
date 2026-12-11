--!strict
--[[
	DailyStrip (client): the daily streak panel (GDD §10; Content.DailyStrip), replacing the kit's popup layout.
	- DAILY gift button (HUD, left row after STORE / INVITE) that pulses gold while a reward is claimable.
	- The 7-day strip: one tile per day with its amount (the kit state's daily.rewards = exactly what the server pays),
	  claimed days ticked, today glowing, day 7 a double-width BIG CHEST. CLAIM (KitAction ClaimDaily: an intent;
	  the server decides) -> a count-up, confetti, flash and Buy + CoinRoll. "Miss a day and the streak restarts".
	- The 3 daily challenges with progress bars (Format.challengeText).
	- Opens itself once per session when claimable (8 s after the data arrives, never in a fall or over another panel).

	DailyStrip.Start()     DailyStrip.open()
]]

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local KitClient = require(KitUI:WaitForChild("Client")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local C = Theme.Colors
local W = Content.DailyStrip

local DailyStrip = {}

local modal: any = nil
local button: TextButton? = nil
local stopPulse: (() -> ())? = nil
local fallActive = false
local autoDone = false
local claiming = false

local function daily(): any
	local st = KitClient.state()
	return if type(st) == "table" then st.daily else nil
end

local function claimable(): boolean
	local d = daily()
	return type(d) == "table" and d.claimable == true
end

local function paintButton()
	local b = button
	if not b then
		return
	end
	local on = claimable()
	if on and not stopPulse then
		stopPulse = HudKit.pulse(b, C.Gold)
	elseif not on and stopPulse then
		stopPulse()
		stopPulse = nil
	end
	local dot = b:FindFirstChild("Dot")
	if dot and dot:IsA("GuiObject") then
		dot.Visible = on
	end
end

local paint: () -> () = function() end

local function claim()
	if claiming then
		return
	end
	claiming = true
	task.spawn(function()
		local r = KitClient.act(KitClient.Protocol.Actions.ClaimDaily)
		claiming = false
		if type(r) == "table" and r.ok then
			local reward = if type(r.data) == "table" then tonumber(r.data.reward) or 0 else 0
			Feedback.banner("+" .. Format.commas(reward), C.Gold, 2.4, Content.Kit.Currency)
			Feedback.confetti(70)
			Feedback.flash(C.Gold, 0.25)
			Audio.play("Buy", 1, 0.8)
			Audio.play("CoinRoll", 1.1, 0.6)
			Ctx.emit("TicketsArrive", nil)
		else
			Audio.play("Deny", 1, 0.5)
		end
		paint()
		paintButton()
	end)
end

paint = function()
	local m = modal
	if not m then
		return
	end
	local body: Frame = m.body
	for _, ch in body:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local d = daily()
	if type(d) ~= "table" then
		return
	end
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromScale(1, 0.34)
	strip.Parent = body
	local l = HudKit.list(strip, 6, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local days = Format.dailyDays(d)
	for _, dd in days do
		local big = dd.day == 7
		local state = dd.state
		local color = if state == "today" then C.Gold elseif state == "claimed" then C.Mint else C.Backboard
		local tile = Widgets.panel(strip, {
			Name = "Day" .. dd.day,
			Size = UDim2.new(if big then 2 / 8 else 1 / 8, -6, 1, 0),
			LayoutOrder = dd.day,
		})
		tile.BackgroundColor3 = color
		tile.BackgroundTransparency = if state == "future" then 0.15 else 0
		HudKit.stroke(tile, if big then C.Pink else C.Gold, if big or state == "today" then 3 else 1, 0)
		local tc = if state == "future" then C.Flash else UI.TextStroke
		Widgets.text(tile, if big then W.BigChest else string.format(W.Day, dd.day), {
			Position = UDim2.fromScale(0.05, 0.05),
			Size = UDim2.fromScale(0.9, 0.28),
			TextColor3 = if big and state == "future" then C.Pink else tc,
		}, { max = 18, stroke = 0 })
		local amt = Widgets.text(tile, if state == "claimed" then "✓" else Format.short(tonumber(dd.reward) or 0), {
			Position = UDim2.fromScale(0.05, 0.38),
			Size = UDim2.fromScale(0.9, 0.5),
			TextColor3 = if state == "future" then C.Gold else tc,
		}, { max = if big then 34 else 26, stroke = 0 })
		amt.Font = UI.Font
		if state == "today" then
			HudKit.pulse(tile, C.Flash)
		end
	end
	if d.claimable then
		local b = Widgets.button(body, W.Claim .. "  +" .. Format.commas(tonumber(d.nextReward) or 0), claim, "Good", {
			Name = "Claim",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.37),
			Size = UDim2.new(0.55, 0, 0, 52),
		})
		HudKit.pulse(b, C.Gold)
	else
		Widgets.text(body, W.Claimed, {
			Position = UDim2.fromScale(0.1, 0.38),
			Size = UDim2.fromScale(0.8, 0.09),
			TextColor3 = C.Mint,
		}, { max = 22 })
	end
	Widgets.text(body, W.Reset, {
		Position = UDim2.fromScale(0.1, 0.49),
		Size = UDim2.fromScale(0.8, 0.06),
		TextColor3 = C.Metal,
	}, { body = true, max = 14 })
	local challenges = if type(d.challenges) == "table" then d.challenges else {}
	if #challenges == 0 then
		return
	end
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0, 0.58)
	list.Size = UDim2.fromScale(1, 0.42)
	list.Parent = body
	HudKit.list(list, 4)
	for i, ch in challenges do
		local row = Widgets.panel(list, { Size = UDim2.new(1, 0, 1 / math.max(#challenges, 3), -4), LayoutOrder = i }, true)
		local target = math.max(1, tonumber(ch.target) or 1)
		local progress = math.min(tonumber(ch.progress) or 0, target)
		Widgets.text(row, Format.challengeText(ch, Ctx.kit and Ctx.kit.content or {}), {
			Position = UDim2.fromScale(0.02, 0.08),
			Size = UDim2.fromScale(0.46, 0.84),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if ch.done then C.Mint else C.Flash,
		}, { body = true, max = 18 })
		local _, set = HudKit.bar(row, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.28, 0, 0, 12),
		}, if ch.done then C.Mint else C.Peg)
		set(progress / target)
		Widgets.text(row, (if ch.done then "✓ " else "+") .. Format.short(tonumber(ch.reward) or 0), {
			Position = UDim2.fromScale(0.8, 0.1),
			Size = UDim2.fromScale(0.18, 0.8),
			TextColor3 = if ch.done then C.Mint else C.Gold,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, { max = 20 })
	end
end

function DailyStrip.open()
	if modal and daily() then
		paint()
		modal.open()
	end
end

function DailyStrip.Start()
	modal = Widgets.modal("DailyStrip", W.Title)
	modal.title.TextColor3 = C.Gold
	Widgets.button(modal.header, "X", function()
		modal.close()
	end, "Bad", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(48, 46),
	}).Name = "Close"

	local gui = Widgets.screen("MBDDailyHud", 7, false)
	local small = Widgets.small()
	local w = if small then 64 else 70
	local b = Widgets.button(gui, "🎁", DailyStrip.open, "Gold", {
		Name = "Daily",
		Position = UDim2.fromOffset(12 + 2 * (w + 8), 180),
		Size = UDim2.fromOffset(w, if small then 48 else 56),
	})
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -8, 0, 0) -- inside the row (HudLayout)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BackgroundColor3 = C.Pink
	dot.Visible = false
	dot.ZIndex = 5
	HudKit.corner(dot, 8)
	dot.Parent = b
	button = b
	HudLayout.bind(b, "daily")

	local P = KitClient.Protocol
	KitClient.on(P.Events.State, function()
		paintButton()
		if modal.isOpen() and not claiming then
			paint()
		end
	end)
	Ctx.on("FallActive", function(on: boolean)
		fallActive = on
	end)
	KitClient.onReady(function()
		paintButton()
		task.delay(8, function()
			if autoDone then
				return
			end
			autoDone = true
			if claimable() and not fallActive and not Widgets.anyOpen() and KitClient.phase() ~= "Playing" then
				DailyStrip.open()
			end
		end)
	end)
end

return DailyStrip
