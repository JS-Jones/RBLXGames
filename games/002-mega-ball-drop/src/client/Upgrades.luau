--!strict
--[[
	Upgrades: the upgrade panel (Ball Value, Peg Bonus, Bin Power, Ring Reach). Opens from the HUD UPGRADES button or the Upgrade Booth prompt (KitAction = "Upgrades").
	Sends only the intent (Upgrade remote, id); the server checks funds and max level.

	Upgrades.Start()        Upgrades.open()        Upgrades.affordable(state?, balance?): boolean
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local KitContent = Format.content(Content.Kit)
local LocalPlayer = Players.LocalPlayer

local Upgrades = {}

local IDS = { "ballValue", "pegBonus", "binPower", "ringReach" }
local NAMES = { ballValue = "BallValue", pegBonus = "PegBonus", binPower = "BinPower", ringReach = "RingReach" }

type Row = { frame: Frame, level: TextLabel, desc: TextLabel, cost: TextLabel, buy: TextButton, max: TextButton, stopPulse: (() -> ())?, stopMax: (() -> ())? }

local modal: any = nil
local rows: { [string]: Row } = {}

local function balance(): number
	local c = LocalPlayer:GetAttribute("KitCoins")
	return if type(c) == "number" then c else 0
end

function Upgrades.affordable(state: any?, bal: number?): boolean
	local s = state or Ctx.state
	if type(s) ~= "table" or type(s.costs) ~= "table" then
		return false
	end
	local b = bal or balance()
	for _, id in IDS do
		local cost = s.costs[id]
		if type(cost) == "number" and cost <= b then
			return true
		end
	end
	return false
end

local function refresh()
	local s = Ctx.state
	if type(s) ~= "table" then
		return
	end
	local bal = balance()
	for _, id in IDS do
		local r = rows[id]
		if not r then
			continue
		end
		local level = (s.upgrades and s.upgrades[id]) or 1
		local cost = s.costs and s.costs[id]
		local words = Content.Upgrades[NAMES[id]]
		r.level.Text = FallMath.fill(Content.Upgrades.Level, level)
		local now, nxt = FallMath.upgradeValues(id, level)
		r.desc.Text = FallMath.fill(words.Desc, { now, nxt })
		if r.stopPulse then
			r.stopPulse()
			r.stopPulse = nil
		end
		if r.stopMax then
			r.stopMax()
			r.stopMax = nil
		end
		local mb = s.maxBuy and s.maxBuy[id]
		local maxLevels = if type(mb) == "table" then tonumber(mb.levels) or 0 else 0
		r.max.Visible = maxLevels >= 2
		if maxLevels >= 2 then
			r.max.Text = Content.Buttons.BuyMax .. " +" .. maxLevels
		end
		if type(cost) ~= "number" then
			r.cost.Text = ""
			r.buy.Text = Content.Buttons.Max
			Widgets.restyle(r.buy, "Dark")
			r.buy.Active = false
		elseif cost <= bal then
			r.cost.Text = FallMath.fill(Content.Upgrades.Cost, Format.short(cost))
			r.cost.TextColor3 = Theme.Colors.Gold
			r.buy.Text = Content.Buttons.Buy
			Widgets.restyle(r.buy, "Gold")
			r.buy.Active = true
			r.stopPulse = HudKit.pulse(r.buy, Theme.Colors.Flash)
		else
			r.cost.Text = FallMath.fill(Content.Upgrades.NotEnough, Format.short(cost - bal))
			r.cost.TextColor3 = Theme.Colors.TextDim
			r.buy.Text = Content.Buttons.Buy
			Widgets.restyle(r.buy, "Dark")
			r.buy.Active = true
		end
	end
end

local function reasonText(reason: any, cost: number?): string
	if reason == "funds" and cost then
		return FallMath.fill(Content.Upgrades.NotEnough, Format.short(math.max(0, cost - balance())))
	end
	local words = KitContent.Reasons and KitContent.Reasons[tostring(reason)]
	return if type(words) == "string" then words else (KitContent.Reasons and KitContent.Reasons.error) or ""
end

local busy = false
local function buy(id: string, count: number?)
	local s = Ctx.state
	local cost = s and s.costs and s.costs[id]
	if type(cost) ~= "number" then
		return
	end
	-- Owner patch 4: EVERY click on an unaffordable upgrade goes to the can't-afford flow (no in-flight guard first)
	if cost > balance() then
		Ctx.emit("CantAfford", "upgrade:" .. id)
		return
	end
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local remote = Ctx.remote("Upgrade")
		local ok, res = false, nil
		if remote and remote:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (remote :: RemoteFunction):InvokeServer(id, count or 1)
			end)
		end
		busy = false
		if ok and type(res) == "table" and res.ok then
			local words = Content.Upgrades[NAMES[id]]
			Feedback.toast(FallMath.fill(Content.Upgrades.Bought, words.Name), "good")
			Audio.play("Buy", 1, 0.7)
			local r = rows[id]
			if r then
				Feedback.pop(r.frame, 1.08)
				Feedback.floatAt(r.level, FallMath.fill(Content.Upgrades.Level, res.level or 0), Theme.Colors.Gold, 34)
				if type(res.bought) == "number" and res.bought > 1 then
					Feedback.floatAt(r.buy, "+" .. res.bought, Theme.Colors.Gold, 40)
					HudKit.pop(r.frame, 1.15)
				end
			end
			if type(Ctx.state) == "table" and Ctx.state.upgrades and type(res.level) == "number" then
				Ctx.state.upgrades[id] = res.level
			end
			-- Ask for a fresh GameState (new costs); the server also pushes "State".
			Ctx.emit("Resync")
		elseif ok and type(res) == "table" and res.reason == "funds" then
			-- rev 10 §18.4: "Not enough Tickets!" and (server-guarded) the smallest covering pack (Store)
			Ctx.emit("CantAfford", "upgrade:" .. id)
		else
			Feedback.toast(reasonText(if ok and type(res) == "table" then res.reason else "error", cost), "bad")
			Audio.play("Deny", 1, 0.6)
		end
		refresh()
	end)
end

local function build()
	modal = Widgets.modal("MBDUpgrades", Content.Upgrades.Title)
	local body: Frame = modal.body
	-- owner 2026-12-13 ("ring reach is going off the screen"): the rows sit in a vertical scrolling list with a fixed
	-- row height, so all four fit any screen and you scroll to the rest
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Rows"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Theme.Colors.Gold
	scroll.Parent = body
	local list = HudKit.list(scroll, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	local rowH = if Widgets.small() then 128 else 160
	for i, id in IDS do
		local words = Content.Upgrades[NAMES[id]]
		local f = Widgets.panel(scroll, { Name = id, LayoutOrder = i, Size = UDim2.new(1, -14, 0, rowH) }, true)
		local name = Widgets.text(f, words.Name, {
			Position = UDim2.new(0, 14, 0, 6),
			Size = UDim2.new(0.6, -14, 0.38, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.Colors.Gold,
		}, { max = Theme.UI.TextSizes.Big })
		name.Font = Theme.UI.Font
		local level = Widgets.text(f, "", {
			Position = UDim2.new(0.6, 0, 0, 6),
			Size = UDim2.new(0.12, 0, 0.38, 0),
		}, { max = Theme.UI.TextSizes.Body })
		local desc = Widgets.text(f, "", {
			Position = UDim2.new(0, 14, 0.42, 0),
			Size = UDim2.new(0.52, -14, 0.28, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { body = true, max = Theme.UI.TextSizes.Small + 2, color = Theme.Colors.TextDim })
		local cost = Widgets.text(f, "", {
			Position = UDim2.new(0, 14, 0.7, 0),
			Size = UDim2.new(0.52, -14, 0.26, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { body = true, max = Theme.UI.TextSizes.Small + 2 })
		local b = Widgets.button(f, Content.Buttons.Buy, function()
			buy(id)
		end, "Gold", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.new(0.22, 0, 0, math.max(Theme.UI.ButtonHeight, 56)),
		})
		local mx = Widgets.button(f, Content.Buttons.BuyMax, function()
			buy(id, 1000)
		end, "Gold", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(0.78, -20, 0.5, 0),
			Size = UDim2.new(0.2, 0, 0, math.max(Theme.UI.MinTouch, 48)),
			Visible = false,
		})
		rows[id] = { frame = f, level = level, desc = desc, cost = cost, buy = b, max = mx, stopPulse = nil, stopMax = nil }
	end
	modal.onOpen(refresh)
end

-- tutorial pointer hooks (owner 2026-12-14): is the panel open, and the BUY button of the cheapest affordable row
function Upgrades.isOpen(): boolean
	return modal ~= nil and modal.isOpen()
end

function Upgrades.closeButton(): GuiObject?
	local h = modal and modal.header
	return if h then h:FindFirstChildWhichIsA("TextButton") else nil
end

function Upgrades.affordableBuy(): GuiObject?
	local s = Ctx.state
	if type(s) ~= "table" or type(s.costs) ~= "table" then
		return nil
	end
	local b, best, bestCost = balance(), nil, math.huge
	for _, id in IDS do
		local cost = s.costs[id]
		local r = rows[id]
		if r and type(cost) == "number" and cost <= b and cost < bestCost then
			best, bestCost = r.buy, cost
		end
	end
	return best
end

function Upgrades.open()
	if not modal then
		build()
	end
	refresh()
	modal.open()
	Ctx.emit("UpgradesOpened") -- the guide chain's "upgrades" step (Guide -> GuideSeen)
end

function Upgrades.Start()
	Ctx.on("OpenUpgrades", Upgrades.open)
	Ctx.on("State", function()
		if modal and modal.isOpen() then
			refresh()
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		if modal and modal.isOpen() then
			refresh()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Upgrades" then
			Upgrades.open()
		end
	end)
end

return Upgrades
