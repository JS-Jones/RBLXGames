--!strict
--[[
	Goals (client): the GOALS board, one clear place for every quest and milestone (GDD rev 8 §13.1; style.md "Goals
	board"; owner playtest #2).
	- HUD GOALS button (56 px, Gold, left row after DAILY) with a Pink badge = the number of claimable rows.
	- Panel (Kit modal): tabs DAILY QUESTS / MILESTONES. Every row: a category tile, what to do, a progress bar with
	  "37 / 50" and the reward pill; a finished row turns Mint with a pulsing CLAIM.
	  * Daily: the 7-day streak row (CLAIM opens the streak strip, DailyStrip, which owns that claim and its
	    celebration), the reset timer and the Kit Daily quests (the kit pays them when done).
	  * Milestones: one row per track showing its next step (Strength, Speed, Floors, Drops, Rings, Jackpots,
	    Supersize): the server's GameState.goals.milestones rows (Game/Milestones; reward, claimable), else computed
	    from GDD §13.1. CLAIM sends the intent ClaimMilestone(track) (RemoteFunction -> { ok, reward }); the server
	    decides and pays. The badge = goals.claimable + the streak.
	- The plaza GOALS board's prompt (KitAction = "Goals", or the "Open GOALS" action text) opens the panel.

	Goals.Start()    Goals.open(tab?)    Goals.claimable(): number
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local DailyStrip = require(script.Parent.DailyStrip)
local FloorBuy = require(script.Parent.FloorBuy)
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
local TG = Theme.Goals or {}
local CAT = TG.Categories or {}
local W = Content.Goals

local Goals = {}

type Track = { id: string, steps: { number }, mult: { number }?, info: boolean? }

-- GDD §13.1 (fallback when Config.Milestones is absent). mult = reward x the average drop.
local FALLBACK: { Track } = {
	{ id = "strength", steps = {}, mult = nil },
	{ id = "speed", steps = {}, mult = nil },
	{ id = "floors", steps = { 2, 3, 4, 5, 6, 7, 8, 9, 10 }, mult = nil },
	{ id = "drops", steps = { 10, 50, 100, 250, 500, 1000, 2500, 5000 }, mult = { 5, 10, 20, 30, 50, 75, 100, 150 } },
	{ id = "rings", steps = { 10, 100, 500, 2000, 10000, 50000 }, mult = { 5, 15, 30, 60, 100, 200 } },
	{ id = "jackpots", steps = { 1, 5, 25, 100 }, mult = { 20, 50, 100, 200 } },
	{ id = "supersize", steps = { 1, 2, 3, 4, 5, 6 }, mult = nil, info = true },
}

local ICON: { [string]: string } = {
	strength = "💪", speed = "👟", floors = "▲", drops = "⬇", rings = "◎", jackpots = "★", supersize = "⭐",
	pegs = "•", afk = "⏱", bestdrop = "🏆", fever = "🔥", topfloor = "▲", deep = "◎", streak = "🎁",
}

type Row = {
	key: string,
	category: string,
	title: string,
	progress: number,
	target: number,
	reward: string,
	done: boolean,
	claimable: boolean,
	claimed: boolean,
	onClaim: (() -> ())?,
}

local modal: any = nil
local list: ScrollingFrame? = nil
local resetLabel: TextLabel? = nil
local tab = "daily"
local badge: TextLabel? = nil
local claimingTrack: string? = nil
local chooseTab: ((string) -> ())? = nil

local function state(): any
	return Ctx.state
end

local function daily(): any
	local ok, st = pcall(KitClient.state)
	return if ok and type(st) == "table" then st.daily else nil
end

local function avgDrop(): number
	local s = state()
	local g = if type(s) == "table" and type(s.goals) == "table" then s.goals else nil
	local a = if g then tonumber(g.avg) elseif type(s) == "table" then tonumber(s.avgDrop) or tonumber(s.avg) else nil
	return math.max(a or 0, 1000)
end

local function tracks(): { Track }
	local M = Ctx.Config.Milestones
	if type(M) == "table" and #M > 0 then
		return M :: any
	end
	return FALLBACK
end

local function claimRemote(): Instance?
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild("ClaimMilestone")
	return if r and (r:IsA("RemoteFunction") or r:IsA("RemoteEvent")) then r else nil
end

local function trackProgress(id: string): number
	local s = state()
	if type(s) ~= "table" then
		return 0
	end
	local stats = if type(s.stats) == "table" then s.stats else {}
	if id == "strength" or id == "speed" then
		return if type(s[id]) == "table" then tonumber(s[id].level) or 1 else 1
	elseif id == "floors" then
		return FloorBuy.owned()
	elseif id == "supersize" then
		return tonumber(s.supersize) or 0
	end
	return tonumber(stats[id]) or 0
end

local function claimedStep(id: string): number
	local s = state()
	local m = if type(s) == "table" and type(s.milestones) == "table" then s.milestones else {}
	return tonumber(m[id]) or (if id == "floors" then 1 else 0)
end

local function claimMilestone(id: string)
	local r = claimRemote()
	if not r or claimingTrack then
		return
	end
	claimingTrack = id
	task.spawn(function()
		local ok, res = true, nil
		if r:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (r :: RemoteFunction):InvokeServer(id)
			end)
		else
			(r :: RemoteEvent):FireServer(id)
		end
		claimingTrack = nil
		if ok and (res == nil or (type(res) == "table" and res.ok ~= false)) then
			local amount = if type(res) == "table" then tonumber(res.amount) or tonumber(res.reward) else nil
			if amount then
				Feedback.banner("+" .. Format.commas(amount), C.Gold, 2.4, Content.Kit.Currency)
			end
			Feedback.confetti(50)
			Audio.play("Buy", 1, 0.8)
			Audio.play("CoinRoll", 1.1, 0.6)
			Ctx.emit("TicketsArrive", nil)
			Ctx.emit("Resync")
		else
			Audio.play("Deny", 1, 0.5)
		end
	end)
end

-- The server's rows (GameState.goals.milestones, Game/Milestones): { track, step, progress, reward, claimable, info?, done? }
local function serverRows(rowsIn: { any }): { Row }
	local out: { Row } = {}
	local canClaim = claimRemote() ~= nil
	for _, r in rowsIn do
		local id = tostring(r.track or "")
		local step = tonumber(r.step) or 0
		local fmt = W.Tracks[id] or "%s"
		local title = if id == "floors" then string.format(fmt, string.upper(Ctx.floorName(math.clamp(step, 1, Ctx.floors()))))
			elseif id == "drops" or id == "rings" or id == "jackpots" or id == "bestdrop" then string.format(fmt, Format.short(step))
			else string.format(fmt, step)
		local done = r.done == true
		local progress = tonumber(r.progress) or 0
		table.insert(out, {
			key = id,
			category = id,
			title = title,
			progress = if done then math.max(step, 1) else math.min(progress, math.max(step, 1)),
			target = math.max(step, 1),
			reward = if done then W.Claimed elseif r.info then "" else Format.short(tonumber(r.reward) or 0),
			done = done or r.claimable == true or (progress >= step and step > 0),
			claimable = r.claimable == true and canClaim and not r.info,
			claimed = done,
			onClaim = function()
				claimMilestone(id)
			end,
		})
	end
	return out
end

local function milestoneRows(): { Row }
	local st = state()
	local goals = type(st) == "table" and st.goals
	if type(goals) == "table" and type(goals.milestones) == "table" and #goals.milestones > 0 then
		return serverRows(goals.milestones)
	end
	local out: { Row } = {}
	local every = Ctx.cfg("Milestone.Every", 5)
	local mMult = Ctx.cfg("Milestone.Mult", 3)
	local canClaim = claimRemote() ~= nil
	for _, t in tracks() do
		local id = t.id
		local steps: { number } = t.steps or {}
		local progress = trackProgress(id)
		local claimed = claimedStep(id)
		local target: number? = nil
		local mult: number? = nil
		if (id == "strength" or id == "speed") and #steps == 0 then
			target = (math.floor(claimed / every) + 1) * every
			mult = mMult
		else
			for i, step in steps do
				if step > claimed then
					target = step
					mult = if t.mult then t.mult[i] else nil
					break
				end
			end
		end
		local fmt = W.Tracks[id] or "%s"
		if not target then
			-- every step done
			local last = steps[#steps] or claimed
			table.insert(out, {
				key = id,
				category = id,
				title = if id == "floors" then string.format(fmt, Ctx.floorName(last)) else string.format(fmt, last),
				progress = 1,
				target = 1,
				reward = W.Claimed,
				done = true,
				claimable = false,
				claimed = true,
			})
			continue
		end
		local tgt = target :: number
		local title = if id == "floors" then string.format(fmt, string.upper(Ctx.floorName(tgt)))
			elseif id == "strength" or id == "speed" or id == "supersize" then string.format(fmt, tgt)
			else string.format(fmt, Format.short(tgt))
		local reward: string
		if t.info then
			reward = ""
		elseif id == "floors" then
			local F = Ctx.Formula
			local amt = if F and type(F.floorReward) == "function" then F.floorReward(tgt) else (FloorBuy.cost(tgt) or 0) * 0.25
			reward = Format.short(amt)
		else
			reward = Format.short(math.max(Ctx.cfg("Milestone.Min", 100), (mult or 1) * avgDrop()))
		end
		local done = progress >= tgt
		local row: Row = {
			key = id,
			category = id,
			title = title,
			progress = math.min(progress, tgt),
			target = tgt,
			reward = reward,
			done = done,
			claimable = done and canClaim and not t.info,
			claimed = false,
			onClaim = function()
				claimMilestone(id)
			end,
		}
		table.insert(out, row)
	end
	return out
end

local function dailyRows(): { Row }
	local out: { Row } = {}
	local d = daily()
	if type(d) ~= "table" then
		return out
	end
	local streakTitle = Content.DailyStrip and Content.DailyStrip.Title or W.TabDaily
	table.insert(out, {
		key = "streak",
		category = "streak",
		title = streakTitle,
		progress = tonumber(d.streakDay) or 1,
		target = 7,
		reward = Format.short(tonumber(d.nextReward) or 0),
		done = d.claimable == true,
		claimable = d.claimable == true,
		claimed = d.claimable ~= true,
		onClaim = function()
			if modal then
				modal.close()
			end
			DailyStrip.open()
		end,
	})
	local words = Ctx.kit and Ctx.kit.content or {}
	for i, ch in (if type(d.challenges) == "table" then d.challenges else {}) :: { any } do
		local target = math.max(1, tonumber(ch.target) or 1)
		table.insert(out, {
			key = "q" .. i,
			category = tostring(ch.stat or ch.id or "drops"),
			title = Format.challengeText(ch, words),
			progress = math.min(tonumber(ch.progress) or 0, target),
			target = target,
			reward = Format.short(tonumber(ch.reward) or 0),
			done = ch.done == true,
			claimable = false, -- the kit pays a finished quest itself
			claimed = ch.done == true,
		})
	end
	return out
end

function Goals.claimable(): number
	local n = 0
	local st = state()
	local g = type(st) == "table" and st.goals
	if type(g) == "table" and type(g.claimable) == "number" and claimRemote() then
		n = g.claimable
	else
		for _, r in milestoneRows() do
			if r.claimable then
				n += 1
			end
		end
	end
	local d = daily()
	if type(d) == "table" and d.claimable == true then
		n += 1
	end
	return n
end

local function rowUI(parent: Instance, r: Row, order: number)
	local h = TG.RowHeight or 72
	local color = CAT[r.category] or (if r.category == "floors" then Ctx.gem(math.clamp(r.target, 1, Ctx.floors())) else C.Gold)
	local f = Instance.new("Frame")
	f.Name = "Row_" .. r.key
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, h)
	f.BackgroundColor3 = TG.Row or C.Cabinet
	f.BackgroundTransparency = if r.claimed and not r.claimable then 0.5 else (TG.RowTransparency or 0.2)
	HudKit.corner(f, 12)
	local st = HudKit.stroke(f, if r.done then (TG.Claim or C.Mint) else C.Cabinet, 2, if r.done then 0 else 0.6)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	f.Parent = parent
	local tile = Instance.new("Frame")
	tile.Name = "Icon"
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, 10, 0.5, 0)
	tile.Size = UDim2.fromOffset(48, 48)
	tile.BackgroundColor3 = color
	HudKit.corner(tile, 10)
	tile.Parent = f
	local icon = Widgets.text(tile, ICON[r.category] or "★", { Size = UDim2.fromScale(1, 1) }, { max = 28 })
	icon.Font = UI.Font
	local title = Widgets.text(f, r.title, {
		Position = UDim2.fromOffset(68, 8),
		Size = UDim2.new(0.62, -68, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if r.claimed and not r.claimable then C.TextDim or C.Metal else C.Flash,
	}, { max = UI.TextSizes.Body, body = true })
	title.TextWrapped = true
	local _, setBar = HudKit.bar(f, {
		Position = UDim2.new(0, 68, 0, 44),
		Size = UDim2.new(0.62, -130, 0, 12),
	}, color)
	setBar(r.progress / math.max(r.target, 1))
	Widgets.text(f, string.format(W.Progress, Format.short(r.progress), Format.short(r.target)), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(0.62, 0, 0, 38),
		Size = UDim2.fromOffset(58, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextDim or C.Metal,
	}, { max = UI.TextSizes.Small, body = true })
	if r.claimable and r.onClaim then
		local b = Widgets.button(f, W.Claim, r.onClaim :: () -> (), "Good", {
			Name = "Claim",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.34, -10, 0, UI.ButtonHeight),
			BackgroundColor3 = TG.Claim or C.Mint,
		})
		HudKit.pulse(b, C.Flash)
	elseif r.reward ~= "" then
		local pill = Instance.new("Frame")
		pill.Name = "Reward"
		pill.AnchorPoint = Vector2.new(1, 0.5)
		pill.Position = UDim2.new(1, -10, 0.5, 0)
		pill.Size = UDim2.new(0.34, -10, 0, 40)
		pill.BackgroundColor3 = if r.claimed then (TG.Claim or C.Mint) else C.Gold
		pill.BackgroundTransparency = if r.claimed then 0.4 else 0
		HudKit.corner(pill, 20)
		pill.Parent = f
		local txt = if r.claimed and r.reward == W.Claimed then W.Claimed
			elseif r.claimed then "✓ " .. r.reward
			else "🎟 " .. r.reward
		Widgets.text(pill, txt, {
			Position = UDim2.fromScale(0.05, 0.1),
			Size = UDim2.fromScale(0.9, 0.8),
			TextColor3 = UI.TextStroke,
		}, { max = UI.TextSizes.Body, stroke = 0 })
	end
end

local function resetText(): string
	local now = os.time()
	local left = 86400 - (now % 86400)
	return string.format(W.ResetsIn, string.format("%d:%02d", left // 3600, (left % 3600) // 60))
end

local function paint()
	local l = list
	if not l then
		return
	end
	for _, ch in l:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local rows = if tab == "daily" then dailyRows() else milestoneRows()
	-- claimable first, then open rows, then finished rows at the bottom
	local function rank(r: Row): number
		return if r.claimable then 0 elseif r.claimed then 2 else 1
	end
	table.sort(rows, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return a.key < b.key
	end)
	for i, r in rows do
		rowUI(l, r, i)
	end
	local rl = resetLabel
	if rl then
		rl.Visible = tab == "daily"
		rl.Text = resetText()
	end
end

local function paintBadge()
	local b = badge
	if not b then
		return
	end
	local n = Goals.claimable()
	b.Text = tostring(n)
	local holder = b.Parent
	if holder and holder:IsA("GuiObject") then
		holder.Visible = n > 0
	end
end

-- tutorial pointer hooks (owner 2026-12-14: "show players to go to milestones and get the first reward")
Goals.hudButton = nil :: GuiObject?

function Goals.isOpen(): boolean
	return modal ~= nil and modal.isOpen()
end

-- the next thing to tap inside the panel: the MILESTONES tab, then the first CLAIM there
function Goals.milestoneTarget(): GuiObject?
	if not (modal and modal.isOpen()) then
		return nil
	end
	local body = modal.body
	if tab ~= "milestones" then
		local tabs = body:FindFirstChild("Tabs", true)
		local want = string.upper(W.TabMilestones)
		if tabs then
			for _, b in tabs:GetChildren() do
				if b:IsA("TextButton") and b.Text == want then
					return b
				end
			end
		end
		return nil
	end
	for _, d in body:GetDescendants() do
		if d:IsA("TextButton") and d.Name == "Claim" and d.Visible then
			local shown = true
			local a = d.Parent
			while a and a ~= body do
				if a:IsA("GuiObject") and not a.Visible then
					shown = false
					break
				end
				a = a.Parent
			end
			if shown then
				return d
			end
		end
	end
	return nil
end

function Goals.open(which: string?)
	if not modal then
		return
	end
	if which == "daily" or which == "milestones" then
		tab = which
	end
	local ct = chooseTab
	if ct then
		ct(tab)
	end
	paint()
	modal.open()
end

function Goals.Start()
	modal = Widgets.modal("Goals", string.upper(W.Title))
	modal.title.TextColor3 = C.Gold
	local cardStroke = modal.card:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = TG.Border or C.Gold
		cardStroke.Thickness = 4
	end
	Widgets.button(modal.header, string.upper(Content.Tooltip.Close), function()
		modal.close()
	end, "Bad", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(52, 48),
	})
	local body: Frame = modal.body
	chooseTab = Widgets.tabs(body, {
		{ key = "daily", label = string.upper(W.TabDaily) },
		{ key = "milestones", label = string.upper(W.TabMilestones) },
	}, function(key: string)
		tab = key
		Audio.play("Click", 1, 0.4)
		paint()
	end)
	local rl = Widgets.text(body, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 10),
		Size = UDim2.new(0.3, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextDim or C.Metal,
	}, { max = UI.TextSizes.Small, body = true })
	resetLabel = rl
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Rows"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(0, 54)
	scroll.Size = UDim2.new(1, 0, 1, -54)
	scroll.ScrollBarThickness = 8
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	HudKit.list(scroll, 8)
	scroll.Parent = body
	list = scroll
	if chooseTab then
		chooseTab(tab)
	end

	-- HUD button: left row after DAILY (STORE, INVITE, DAILY, GOALS)
	local gui = Widgets.screen("MBDGoalsHud", 7, false)
	local small = Widgets.small()
	local w = if small then 64 else 70
	local b = Widgets.button(gui, W.Button, function()
		Goals.open(nil)
	end, "Gold", {
		Name = "Goals",
		Position = UDim2.fromOffset(12 + 3 * (w + 8), 180),
		Size = UDim2.fromOffset(if small then 84 else 96, if small then 48 else 56),
		BackgroundColor3 = TG.Button or C.Gold,
	})
	local dot = Instance.new("Frame")
	dot.Name = "Badge"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -13, 0, 6) -- inside the row (HudLayout)
	dot.Size = UDim2.fromOffset(26, 26)
	dot.BackgroundColor3 = TG.Badge or C.Pink
	dot.Visible = false
	dot.ZIndex = 5
	HudKit.corner(dot, 13)
	dot.Parent = b
	HudLayout.bind(b, "goals")
	Goals.hudButton = b
	local bt = Widgets.text(dot, "0", { Size = UDim2.fromScale(1, 1), ZIndex = 6 }, { max = 16 })
	bt.Font = UI.Font
	badge = bt

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Goals" or prompt.ActionText == W.OpenPrompt then
			Goals.open(nil)
		end
	end)
	Ctx.on("State", function()
		paintBadge()
		if modal.isOpen() then
			paint()
		end
	end)
	pcall(function()
		KitClient.on(KitClient.Protocol.Events.State, function()
			paintBadge()
			if modal.isOpen() and tab == "daily" then
				paint()
			end
		end)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 2 then
			acc = 0
			paintBadge()
			local rl2 = resetLabel
			if rl2 and modal.isOpen() then
				rl2.Text = resetText()
			end
		end
	end)
	paintBadge()
end

return Goals
