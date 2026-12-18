--!strict
--[[
	Panels (client, Rock Tycoon M2): the kit panels, wired rather than rebuilt (RULES: kit first).
	- menu (HUD slot L): GOALS (badge = claimable count) / SHOP / STORE / DAILY buttons; a column on desktop, a row
	  on phones (the slot's aspect decides).
	- Kit.UI.Shop (ball trails, pickaxe skins, abilities), Kit.UI.Goals (Milestones; labels from Content.Goals.Tracks),
	  Kit.UI.Daily (streak + quests; auto-opens once, after the intro card), Kit.UI.Robux (Offers: Starter Bundle,
	  Daily Deal; Passes; Cash packs with the server's exact amounts; KitEvent Offer = the guardrailed can't-afford
	  toast; the server does every prompt and guardrail), Kit.UI.Feed, Kit.UI.Tags (the overhead "R2" rebirth chip).
	- The global boards: Kit.UI.BoardWall on the world's board face (Best Drop = kit Top, Board_Total (richest run),
	  Board_Rebirths).
	- The REBIRTH confirm card: GameEvent RebirthCard (the altar) -> what resets, what refills, what stays, the
	  multiplier; "Do it!" sends KitAction Prestige(true). KitEvent Prestige -> banner + confetti + fanfare.
	- World prompts with attribute KitAction = "Goals" / "Shop" / "Passes" open their panel (kit modules handle theirs).

	- Review F6: with Config.Monetization.Enabled false (or nil: no approved pass/product ids) the STORE button, the
	  Kit Robux panel (offers, Daily Deal, the can't-afford offer toast) and the Starter pulse are never built.

	Panels.Start()
	Panels.monetized(): boolean          Config.Monetization.Enabled == true
	Panels.goalLabels(): { [trackId]: string }   PURE: Content.Goals.Tracks with the kit's {target} hole (QA)
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Audio = require(script.Parent.Fall.Audio)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Panels = {}

local function kitModule(name: string): any
	local m = KitUI:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok and type(res) == "table" then
			return res
		end
		Ctx.report("Kit.UI." .. name, res)
	end
	return nil
end

local function safe(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.report("Panels." .. name, err)
	end
end

function Panels.goalLabels(): { [string]: string }
	local out: { [string]: string } = {}
	local T = Content.Goals and Content.Goals.Tracks
	if type(T) == "table" then
		for id, t in T do
			if type(t) == "string" then
				local ok, s = pcall(string.format, t, "{target}")
				out[id] = if ok then s else t
			end
		end
		-- the GDD track id is "best"; Content calls it "bestdrop"
		out.best = out.best or out.bestdrop
	end
	return out
end

-- Menu ----------------------------------------------------------------------------------------------------------------
local menuButtons: { [string]: TextButton } = {}

local function buildMenu(open: { [string]: () -> () })
	local holder = Instance.new("Frame")
	holder.Name = "Menu"
	holder.BackgroundTransparency = 1
	holder.Parent = Hud.screen
	Hud.slot(holder, "menu")
	local list = Instance.new("UIGridLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.CellPadding = UDim2.fromOffset(4, 4)
	list.Parent = holder
	local items = {
		{ "goals", Content.Buttons.Goals, C.Gold },
		{ "shop", Content.Buttons.Shop, UI.Secondary },
		{ "store", Content.Buttons.Store, UI.Buy },
		{ "daily", (Ctx.kit.content.Menu and Ctx.kit.content.Menu.Daily) or Content.DailyStrip.Title, UI.Factory },
	}
	if not Panels.monetized() then
		table.remove(items, 3) -- review F6: no STORE until the owner approves products
	end
	local function layout()
		local w, h = holder.AbsoluteSize.X, holder.AbsoluteSize.Y
		local n = #items
		if w > h then -- a row (phones)
			list.CellSize = UDim2.fromOffset(math.floor((w - 4 * (n - 1)) / n), h)
		else
			list.CellSize = UDim2.fromOffset(w, math.floor((h - 4 * (n - 1)) / n))
		end
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	for i, it in items do
		local key, text, color = it[1], it[2], it[3]
		local b = Instance.new("TextButton")
		b.Name = key
		b.LayoutOrder = i
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = color
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, UI.Radius)
		cr.Parent = b
		local st = Instance.new("UIStroke")
		st.Color = UI.ButtonStroke
		st.Transparency = UI.ButtonStrokeTransparency
		st.Thickness = 2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, -6, 1, -6)
		l.Position = UDim2.fromOffset(3, 3)
		l.Font = UI.Font
		l.TextScaled = true
		l.TextColor3 = C.Flash
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = UI.TextStroke
		l.Text = text
		local mx = Instance.new("UITextSizeConstraint")
		mx.MaxTextSize = 26
		mx.Parent = l
		l.Parent = b
		b.Parent = holder
		b.Activated:Connect(function()
			Audio.play("Click", 1, 0.4)
			HudKit.pop(b, 1.1)
			local fn = open[key]
			if fn then
				local ok, err = pcall(fn)
				if not ok then
					Ctx.report("Panels.open." .. key, err)
				end
			end
		end)
		menuButtons[key] = b
	end
	layout()
end

-- a small red dot on the DAILY button while today's reward waits
local function dailyDot(Daily: any)
	local b = menuButtons.daily
	if not b or not Daily then
		return
	end
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -4, 0, 4)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BackgroundColor3 = (Theme.Goals and Theme.Goals.Badge) or C.Unaffordable
	dot.ZIndex = 3
	dot.Visible = false
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = dot
	dot.Parent = b
	local function refresh()
		local ok, v = pcall(Daily.claimable)
		dot.Visible = ok and v == true
	end
	Ctx.kit.client.on("State", refresh)
	refresh()
end

-- Rebirth card --------------------------------------------------------------------------------------------------------
local card: any = nil

local function rebirthView(): (number, number, number)
	local s = Ctx.state
	local rb = type(s) == "table" and s.rebirth
	local st = Ctx.kit.client.state()
	local pr = type(st) == "table" and st.prestige
	local level = (type(rb) == "table" and tonumber(rb.level)) or (type(pr) == "table" and tonumber(pr.level)) or 0
	local cost = (type(rb) == "table" and tonumber(rb.cost)) or (type(pr) == "table" and tonumber(pr.cost)) or 1e12
	local factor = Ctx.cfg("Rebirth.Factor", 2)
	return level, cost, factor ^ (level + 1)
end

local function buildCard()
	local m = Widgets.modal("RTRebirth", Content.Rebirth.Title)
	card = m
	local body: Frame = m.body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body
	local function line(order: number, color: Color3, max: number, h: number): TextLabel
		local l = Widgets.text(body, "", { Size = UDim2.new(1, -20, 0, h), LayoutOrder = order, TextColor3 = color }, { max = max })
		return l
	end
	local mult = line(1, C.Gold, 40, 48)
	local cost = line(2, C.Flash, 24, 30)
	local resets = line(3, C.Unaffordable, 20, 26)
	local refills = line(4, UI.Buy, 20, 26)
	local keeps = line(5, C.Flash, 20, 26)
	resets.Text = Content.Rebirth.Resets
	refills.Text = Content.Rebirth.Refills
	keeps.Text = Content.Rebirth.Keeps
	local lastRun = line(6, C.Gold, 20, 24) -- F7: "Last run: 1h 58m" (a time to beat), hidden on the first run
	lastRun.Visible = false
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -20, 0, 56)
	row.LayoutOrder = 7
	row.Parent = body
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.Padding = UDim.new(0, 12)
	rl.Parent = row
	local yes = Widgets.button(row, Content.Buttons.Confirm, function()
		m.close()
		Ctx.kit.client.actAsync("Prestige", true, nil, function(r: any)
			if type(r) == "table" and not r.ok then
				local reason = tostring(r.reason or "error")
				local words = Ctx.kit.content.Reasons
				if reason == "funds" then
					local _, c = rebirthView()
					Feedback.toast(FallMath.fill(Content.Rebirth.Need, Format.short(c)), "bad")
				else
					Feedback.toast((words and words[reason]) or reason, "bad")
				end
			end
		end)
	end, "Gold", { Size = UDim2.fromOffset(170, 52) })
	Widgets.button(row, Content.Buttons.Cancel, function()
		m.close()
	end, "Dark", { Size = UDim2.fromOffset(150, 52) })
	m.setLastRun = function(text: any)
		local t = if type(text) == "string" and text ~= "" and type(Content.Rebirth.LastRun) == "string" then FallMath.fill(Content.Rebirth.LastRun, text) else nil
		lastRun.Visible = t ~= nil
		lastRun.Text = t or ""
	end
	m.refresh = function()
		local _, c, nextMult = rebirthView()
		mult.Text = FallMath.fill(Content.Rebirth.Multiplier, FallMath.mult(nextMult))
		local have = tonumber(LocalPlayer:GetAttribute("KitCoins")) or 0
		local ready = have >= c
		cost.Text = if ready then FallMath.fill(Content.Rebirth.Ready, Format.short(c)) else FallMath.fill(Content.Rebirth.Need, Format.short(c))
		cost.TextColor3 = if ready then UI.Buy else C.Unaffordable
		yes.Active = ready
		yes.AutoButtonColor = ready
		yes.BackgroundTransparency = if ready then 0 else 0.5
	end
end

local function openCard(p: any)
	if not card then
		safe("card", buildCard)
	end
	if card then
		card.setLastRun(type(p) == "table" and p.lastRunText or nil)
		card.refresh()
		card.open()
	end
end

-- Board wall ----------------------------------------------------------------------------------------------------------
local function boardWall(BoardWall: any)
	local world = workspace:WaitForChild("World", 60)
	if not world or not BoardWall then
		return
	end
	local function findFace(): BasePart?
		for _, d in world:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "BoardFace" or d:GetAttribute("KitBoardFace") == true) then
				return d
			end
		end
		return nil
	end
	local face = findFace()
	if not face then
		local deadline = os.clock() + 120
		while not face and os.clock() < deadline do
			task.wait(2)
			face = findFace()
		end
	end
	if not face then
		return
	end
	local fmtCash = function(v: any): string?
		return "$" .. Format.short(tonumber(v) or 0)
	end
	BoardWall.Surface(face, {
		{ source = "Top", title = Content.Signs.BoardBest, format = fmtCash },
		{ source = "Board_Total", title = Content.Signs.BoardRichest, format = fmtCash },
		{ source = "Board_Rebirths", title = Content.Signs.BoardRebirths },
	}, Ctx.KitTheme, { rows = 10 })
end

function Panels.monetized(): boolean
	local m = Ctx.Config.Monetization
	return type(m) == "table" and m.Enabled == true
end

function Panels.Start()
	local kit = Ctx.kit
	-- the kit panels' words: Kit defaults <- the kit UI words <- this game's Content.Kit, plus the daily quests
	local words = table.clone(Content.Kit)
	words.Challenges = Content.Challenges
	kit.content = Format.content(words)

	-- shop item names come from Content (the server catalog sends ids only)
	kit.client.onReady(function(cat: any)
		for _, it in (type(cat) == "table" and type(cat.shop) == "table" and cat.shop or {}) :: { any } do
			if type(it) == "table" and (type(it.name) ~= "string" or it.name == "") then
				it.name = Content.ShopItems[it.id]
			end
		end
	end)

	local Shop = kitModule("Shop")
	local Goals = kitModule("Goals")
	local Daily = kitModule("Daily")
	local Robux = if Panels.monetized() then kitModule("Robux") else nil
	local Feed = kitModule("Feed")
	local Tags = kitModule("Tags")
	local BoardWall = kitModule("BoardWall")

	if Shop then
		safe("Shop", function()
			Shop.Start(kit, { autoEquip = true, confetti = true })
		end)
	end
	local names: { [string]: string } = {}
	local descs: { [string]: string } = {}
	for k, v in (Content.Robux.Passes or {}) :: any do
		names[k], descs[k] = v.Name, v.Desc
	end
	for k, v in (Content.Robux.Products or {}) :: any do
		names[k], descs[k] = v.Name, v.Desc
	end
	if Robux then
		safe("Robux", function()
			Robux.Start(kit, { names = names, descs = descs, starterKey = "StarterBundle" })
		end)
	end
	if Daily then
		-- after the intro card (<= 15 s) and never on top of another panel
		safe("Daily", function()
			Daily.Start(kit, { autoOpen = true, autoOpenDelay = 18 })
		end)
	end
	if Feed then
		safe("Feed", function()
			Feed.Start(kit, { chat = false })
		end)
	end
	if Tags then
		safe("Tags", function()
			local chips = Tags.defaults()
			for _, c in chips do
				if c.attr == "KitPrestige" then
					c.text = function(v: any): string?
						local n = tonumber(v) or 0
						return if n >= 1 then FallMath.fill(Content.Hud.RebirthBadge, n) else nil
					end
				end
			end
			Tags.Start(Ctx.KitTheme, chips)
		end)
	end

	local open = {
		goals = function()
			if Goals then
				Goals.open()
			end
		end,
		shop = function()
			if Shop then
				Shop.open()
			end
		end,
		store = function()
			if Robux then
				Robux.open("offers")
			end
		end,
		daily = function()
			if Daily then
				Daily.open()
			end
		end,
	}
	safe("menu", function()
		buildMenu(open)
	end)
	if Goals then
		safe("Goals", function()
			Goals.Start(kit, { labels = Panels.goalLabels(), button = menuButtons.goals })
		end)
	end
	safe("dailyDot", function()
		dailyDot(Daily)
	end)
	-- the STORE button pulses while the Starter Bundle window runs (nothing ever opens or prompts by itself)
	safe("storePulse", function()
		local b = menuButtons.store
		if not b then
			return
		end
		local stop: (() -> ())? = nil
		local function refresh()
			local ends = tonumber(LocalPlayer:GetAttribute("KitStarterEnds")) or 0
			local on = ends > Ctx.now()
			if on and not stop and b then
				stop = HudKit.pulse(b, C.Gold)
			elseif not on and stop then
				stop()
				stop = nil
			end
		end
		LocalPlayer:GetAttributeChangedSignal("KitStarterEnds"):Connect(refresh)
		refresh()
	end)

	-- world prompts that open panels
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local a = prompt:GetAttribute("KitAction")
		if a == "Goals" then
			open.goals()
		elseif a == "Shop" then
			open.shop()
		end
	end)

	-- Rebirth
	Ctx.on("GE:RebirthCard", openCard)
	kit.client.on("Prestige", function(p: any)
		local level = tonumber(type(p) == "table" and p.level) or 0
		local mult = tonumber(type(p) == "table" and p.mult) or 2 ^ level
		if card and card.isOpen() then
			card.close()
		end
		Feedback.banner(FallMath.fill(Content.Rebirth.Done, { level, FallMath.mult(mult) }), C.Gold, 4)
		Audio.play("Rebirth", 1, 0.8)
		local gui = Hud.screen
		if gui then
			HudKit.confetti(gui, 90, Theme.Fall.Confetti)
		end
		Ctx.emit("Resync")
	end)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		if card and card.isOpen() then
			card.refresh()
		end
	end)

	task.spawn(function()
		safe("BoardWall", function()
			boardWall(BoardWall)
		end)
	end)
end

return Panels
