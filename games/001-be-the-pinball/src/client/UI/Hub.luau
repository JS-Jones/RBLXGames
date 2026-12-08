--!strict
--[[
	UI.Hub: the results hub card (GDD 17.5, style.md "Results hub card"), by onboarding stage:
	  stage 1: score, the Fossils count-up, INDEX (glowing) with "1/14! Add Bone Raptor to your squad!", Next Goal, PLAY AGAIN
	  stage 2: + "X from your best" / NEW BEST, the FOSSIL SHOP, the streak chest, INVITE, "come back tomorrow"
	  stage 3+: + the challenges card with its countdown, the free LANTERN lines, auto PLAY AGAIN (15 s ring)
	Always: "Progress can't be saved right now" when the Player attribute DataSaves is false.
	The client only sends intents through the Hub RemoteFunction: Play, Invite (after SocialService), and the panels'
	Buy / Equip / SetCompanions / ClaimStreak.

	Hub.Start()
	Hub.show(mode: "Results" | "Welcome"), Hub.hide(), Hub.refresh()
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Audio = require(script.Parent.Audio)
local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Index = require(script.Parent.Index)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)
local Reveal = require(script.Parent.Reveal)
local Shop = require(script.Parent.Shop)
local Streak = require(script.Parent.Streak)

local UI = Theme.UI
local C = UI.Colors

local Hub = {}

local screen: ScreenGui
local card: Frame? = nil
local mode = "Welcome"
local visible = false
local buildToken = 0

local lastOver: { [string]: any }? = nil -- the GameOver payload
local earned: { [string]: any }? = nil -- the FossilsEarned payload
local lastResults: { [string]: any }? = nil -- the RoundResults payload (rev 4 results card)
local resultsToken = 0
local resultsExpired = false -- the 12 s ran out while a panel was open: hide when it closes (QA-18)
local MEDAL_IDS = { "Bronze", "Silver", "Gold" }
local countedEarned: any = nil -- the earned table whose count-up already ran
local lastInputAt = os.clock()
local indexGlowSeen = false
local shopGlowSeen = false
local playing = false
local inviteOk: boolean? = nil
local inviteCheckedAt = -math.huge
local streakOfferedFor: number? = nil
local firstBuild = false -- true while building the first card of a show (one-time cues)

local function k(): number
	return math.clamp(screen.AbsoluteSize.Y / 600, 0.75, 1)
end

local function px(n: number): number
	return math.floor(n * k() + 0.5)
end

---------------------------------------------------------------------------------------------------------------------
-- Invite (SocialService on the client; Hub("Invite") records it)
---------------------------------------------------------------------------------------------------------------------
local function refreshInviteAsync()
	if os.clock() - inviteCheckedAt < 60 then
		return
	end
	inviteCheckedAt = os.clock()
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(Ctx.Player)
		end)
		local before = inviteOk
		inviteOk = ok and can == true
		if inviteOk ~= before and visible then
			Hub.refresh()
		end
	end)
end

function Hub.invite()
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(Ctx.Player)
		end)
		if not ok or not can then
			Feed.toast(Content.Errors.InviteUnavailable, C.Danger, { force = true })
			return
		end
		local shown = pcall(function()
			SocialService:PromptGameInvite(Ctx.Player)
		end)
		if shown then
			Ctx.hub("Invite")
		else
			Feed.toast(Content.Errors.InviteUnavailable, C.Danger, { force = true })
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Next Goal text (GDD 17.3; the server picks, the UI formats)
---------------------------------------------------------------------------------------------------------------------
local function itemName(id: any): string
	local item = if type(id) == "string" then (Content.Shop.Items :: any)[id] else nil
	return if item then item.Name else "?"
end

local function itemPrice(id: any): number?
	for _, it in Config.Shop.Items do
		if it.id == id then
			return it.price
		end
	end
	return nil
end

local function ownedCount(p: any): number
	local n = 0
	if type(p.index) == "table" then
		for _, c in p.index do
			if type(c) == "number" and c > 0 then
				n += 1
			end
		end
	end
	return n
end

local function nextGoal(p: any): (string, number, string?)
	local g = p.nextGoal
	if type(g) ~= "table" then
		return Format.fill(Content.NextGoal.Best, Format.commas(p.best or 0)), 0, nil
	end
	local kind = g.kind
	if kind == "Afford" then
		return Format.fill(Content.NextGoal.Afford, itemName(g.itemId)), 1, "Shop"
	elseif kind == "Shop" then
		local price = itemPrice(g.itemId) or 1
		local short = if type(g.n) == "number" then g.n else math.max(0, price - (p.fossils or 0))
		return Format.fill(Content.NextGoal.Shop, itemName(g.itemId), Format.commas(short)), 1 - short / math.max(1, price), "Shop"
	elseif kind == "Index" then
		local owned = if type(g.owned) == "number" then g.owned else ownedCount(p)
		local entry = if type(g.entryId) == "string" then Reveal.entryNameFromId(g.entryId) else "?"
		return Format.fill(Content.NextGoal.Index, owned, 14, entry), owned / 14, "Index"
	elseif kind == "Mastery" then
		local entry = if type(g.entryId) == "string" then Reveal.entryNameFromId(g.entryId) else "?"
		local star = math.clamp(if type(g.star) == "number" then g.star else 1, 1, 3)
		local left = if type(g.n) == "number" then g.n else 1
		local need = Config.Index.StarThresholds[star]
		local have = if type(p.index) == "table" and type(g.entryId) == "string" then (p.index[g.entryId] or 0) else 0
		return Format.fill(Content.NextGoal.Mastery, entry, Content.Index.Stars[star], left), have / math.max(1, need), "Index"
	elseif kind == "Medal" then
		local medal = (Content.Medals :: any)[g.medal]
		local name = if medal then medal.Name else tostring(g.medal)
		local left = if type(g.n) == "number" then g.n else 0
		local target = 1
		for _, m in Config.Cycle.Medals do
			if m.id == g.medal then
				target = m.points
			end
		end
		return Format.fill(Content.NextGoal.Medal, name, Format.commas(left)), 1 - left / math.max(1, target), nil
	end
	local best = if type(g.best) == "number" then g.best else (p.best or 0)
	return Format.fill(Content.NextGoal.Best, Format.commas(best)), 0, nil
end

---------------------------------------------------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------------------------------------------------
local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function line(parent: Instance, text: string, height: number, opts: Kit.TextOpts?, xAlign: Enum.TextXAlignment?): TextLabel
	return Kit.text(parent, text, {
		Size = UDim2.new(1, 0, 0, px(height)),
		LayoutOrder = nextOrder(),
		TextXAlignment = xAlign or Enum.TextXAlignment.Center,
	}, opts)
end

local function box(parent: Instance, height: number?, color: Color3?, strokeColor: Color3?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color or C.PanelLight
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	f.LayoutOrder = nextOrder()
	f.Size = UDim2.new(1, 0, 0, if height then px(height) else 0)
	f.AutomaticSize = if height then Enum.AutomaticSize.None else Enum.AutomaticSize.Y
	Kit.corner(f, UI.Radius.Card)
	if strokeColor then
		Kit.stroke(f, strokeColor, 3, 0)
	end
	Kit.pad(f, px(10))
	f.Parent = parent
	return f
end

local function vlist(parent: Instance, gap: number)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, px(gap))
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Parent = parent
end

-- A "label ... +N [fossil]" row. Returns the amount label.
local function fossilRow(parent: Instance, label: string, amount: number, big: boolean): TextLabel
	local h = if big then 34 else 30
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, px(h))
	row.LayoutOrder = nextOrder()
	row.Parent = parent
	Kit.text(row, label, {
		Size = UDim2.fromScale(0.62, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = px(if big then 22 else 18), body = not big, color = if big then C.Fossil else C.TextDim })
	local amt = Kit.text(row, Format.fill(Content.Hub.Lines.Amount, Format.commas(amount)), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -px(26), 0, 0),
		Size = UDim2.new(0.34, 0, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, { size = px(if big then 28 else 24), color = C.Fossil })
	Kit.fossil(row, px(20), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	return amt
end

local function lineLabel(l: { [string]: any }): string?
	local id = l.id
	local tmpl = (Content.Hub.Lines :: any)[id]
	if type(tmpl) ~= "string" then
		return nil
	end
	if id == "Catches" or id == "Assists" then
		return Format.fill(tmpl, if type(l.count) == "number" then l.count else 0)
	elseif id == "FriendBoost" then
		return Format.fill(tmpl, if type(l.pct) == "number" then l.pct else 0)
	elseif id == "Squad" then
		return Format.fill(tmpl, if type(l.amount) == "number" then l.amount else 0)
	end
	return tmpl
end

---------------------------------------------------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------------------------------------------------
type Count = { label: TextLabel, amount: number, bonus: boolean }

local function fossilsSection(parent: Instance, e: { [string]: any }): { Count }
	local counts: { Count } = {}
	line(parent, Content.Hub.FossilsTitle, 26, { size = px(20), color = C.TextDim })
	local lines = if type(e.lines) == "table" then e.lines else {}
	local total = if type(e.total) == "number" then e.total else 0
	for _, l in lines do
		if type(l) == "table" and l.id ~= "Total" and type(l.amount) == "number" and l.amount > 0 then
			local label = lineLabel(l)
			if label then
				local amt = fossilRow(parent, label, l.amount, false)
				table.insert(counts, { label = amt, amount = l.amount, bonus = l.id == "FirstGame" or l.id == "Welcome" })
			end
		end
		if type(l) == "table" and l.id == "Total" and type(l.amount) == "number" then
			total = l.amount
		end
	end
	local totalAmt = fossilRow(parent, Content.Hub.Lines.Total, total, true)
	table.insert(counts, { label = totalAmt, amount = total, bonus = false })
	local extras = if type(e.extras) == "table" then e.extras else {}
	local anyExtra = false
	for _, x in extras do
		if type(x) == "table" and type(x.amount) == "number" and x.amount > 0 then
			anyExtra = true
		end
	end
	if anyExtra then
		line(parent, Content.Hub.Lines.AlsoEarned, 22, { size = px(16), color = C.TextDim, body = true })
		for _, x in extras do
			if type(x) == "table" and type(x.amount) == "number" and x.amount > 0 then
				local label = lineLabel(x)
				if label then
					local amt = fossilRow(parent, label, x.amount, false)
					table.insert(counts, { label = amt, amount = x.amount, bonus = false })
				end
			end
		end
	end
	local balance = if type(e.balance) == "number" then e.balance else (Ctx.attr("Fossils") or 0)
	line(parent, Format.fill(Content.Hub.Lines.Balance, Format.commas(balance)), 26, { size = px(20), color = C.Fossil })
	return counts
end

local function runCountUp(counts: { Count }, myToken: number, onDone: () -> ())
	for _, c in counts do
		c.label.Text = Format.fill(Content.Hub.Lines.Amount, "0")
		c.label.TextTransparency = 0.6
	end
	task.spawn(function()
		local step = UI.Motion.CountUpLine
		for i, c in counts do
			if myToken ~= buildToken then
				return
			end
			c.label.TextTransparency = 0
			local t0 = os.clock()
			while os.clock() - t0 < step do
				if myToken ~= buildToken then
					return
				end
				local a = (os.clock() - t0) / step
				c.label.Text = Format.fill(Content.Hub.Lines.Amount, Format.commas(math.floor(c.amount * a)))
				Audio.Ui("CountTick", (i - 1 + a) / math.max(1, #counts))
				task.wait()
			end
			c.label.Text = Format.fill(Content.Hub.Lines.Amount, Format.commas(c.amount))
			Juice.Pop(c.label, 1.15)
			Audio.Ui(if c.bonus then "Bonus" else "CountLine")
		end
		onDone()
	end)
end

local function challengesSection(parent: Instance, p: any)
	local list = if type(p.challenges) == "table" then p.challenges else {}
	if #list == 0 then
		return
	end
	local f = box(parent, nil, C.PanelLight)
	vlist(f, 6)
	line(f, Content.ChallengeCard.Title, 24, { size = px(20) })
	local allDone = true
	for _, ch in list do
		if type(ch) ~= "table" then
			continue
		end
		local info = (Content.Challenges :: any)[ch.id]
		local done = ch.done == true
		if not done then
			allDone = false
		end
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, px(44))
		row.LayoutOrder = nextOrder()
		row.Parent = f
		local diff = (Content.ChallengeCard.Difficulty :: any)[ch.diff] or ""
		Kit.text(row, diff, { Size = UDim2.new(0.2, 0, 0, px(18)), TextXAlignment = Enum.TextXAlignment.Left }, {
			size = px(12),
			color = C.TextDim,
			body = true,
		})
		Kit.text(row, if info then info.Name else tostring(ch.id), {
			Position = UDim2.new(0.2, 0, 0, 0),
			Size = UDim2.new(0.56, 0, 0, px(20)),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { size = px(16), body = true })
		local right = if done
			then Content.ChallengeCard.Done
			else Format.fill(Content.ChallengeCard.Progress, ch.progress or 0, ch.target or 1)
				.. "  "
				.. Format.fill(Content.ChallengeCard.Reward, ch.reward or 0)
		Kit.text(row, right, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0.24, 0, 0, px(20)),
			TextXAlignment = Enum.TextXAlignment.Right,
		}, { size = px(16), color = if done then C.Accent else C.Fossil })
		local _, setBar = Kit.bar(row, {
			Position = UDim2.new(0, 0, 0, px(26)),
			Size = UDim2.new(1, 0, 0, px(UI.Sizes.ChallengeBar)),
		})
		setBar(if done then 1 else (ch.progress or 0) / math.max(1, ch.target or 1))
		if ch.id == "OTHERS_GAME" and not done and Ctx.unlocked("invite") and inviteOk == true then
			row.Size = UDim2.new(1, 0, 0, px(44) + UI.Sizes.MinTouch + 4)
			Kit.button(row, Content.Buttons.Invite, Hub.invite, "Social", {
				Position = UDim2.new(0, 0, 0, px(42)),
				Size = UDim2.new(1, 0, 0, UI.Sizes.MinTouch),
			})
		end
	end
	line(
		f,
		if allDone then Content.ChallengeCard.AllDone else Format.fill(Content.ChallengeCard.AllDoneGoal, Config.Challenges.AllDoneFossils),
		22,
		{ size = px(15), color = C.TextDim, body = true }
	)
	local refresh = line(f, "", 20, { size = px(14), color = C.TextDim, body = true })
	local function tick()
		local reset = if type(p.challengesResetAt) == "number" then p.challengesResetAt else 0
		local h, m = Format.hoursMinutes(reset - Ctx.serverNow())
		refresh.Text = Format.fill(Content.ChallengeCard.Refresh, h, m)
	end
	tick()
	local myToken = buildToken
	task.spawn(function()
		while myToken == buildToken and refresh.Parent do
			task.wait(20)
			if myToken == buildToken and refresh.Parent then
				tick()
			end
		end
	end)
end

local function stageNotes(parent: Instance, p: any)
	local gp = Ctx.gamesPlayed()
	if mode ~= "Results" then
		return
	end
	if gp == 1 then
		-- "1/14! Add Bone Raptor to your squad!" with the best entry owned
		local owned = ownedCount(p)
		local bestId: string? = nil
		local bestTier = 0
		if type(p.index) == "table" then
			for id, c in p.index do
				if type(c) == "number" and c > 0 then
					local _, tierId = string.match(id, "^(%a+)_(%a+)$")
					for i, t in Content.Tiers do
						if t.Id == tierId and i > bestTier then
							bestTier = i
							bestId = id
						end
					end
				end
			end
		end
		if bestId then
			local f = box(parent, nil, C.PanelLight, C.Accent)
			vlist(f, 4)
			line(f, Format.fill(Content.Onboarding.Hub1Index, owned, 14, Reveal.entryNameFromId(bestId)), 30, {
				size = px(22),
				color = C.Accent,
			})
			if firstBuild then
				Audio.Ui("IndexNew")
			end
		end
	elseif gp == 2 and Ctx.unlocked("shop") then
		local f = box(parent, nil, C.PanelLight, C.Accent)
		vlist(f, 4)
		line(f, Content.Onboarding.Hub2Shop, 30, { size = px(22), color = C.Accent })
	elseif gp == 3 then
		local f = box(parent, nil, C.PanelLight, C.Accent)
		vlist(f, 4)
		if Ctx.unlocked("challenges") then
			line(f, Content.Onboarding.Hub3Challenges, 26, { size = px(20), color = C.Accent })
		end
		if Ctx.unlocked("lantern") then
			line(f, Content.Onboarding.Hub3Lantern, 26, { size = px(20), color = C.Lantern })
			line(f, Format.fill(Content.Onboarding.Hub3LanternHow, (Content.Input.Lantern :: any)[Ctx.device] or ""), 22, {
				size = px(16),
				color = C.TextDim,
				body = true,
			})
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
local playButton: TextButton? = nil

local function doPlay()
	if playing then
		return
	end
	playing = true
	local b = playButton
	if b then
		b.AutoButtonColor = false
		b.BackgroundTransparency = 0.4
	end
	task.spawn(function()
		local res = Ctx.hub("Play")
		if not res.ok and (res.reason == "NotLoaded" or res.reason == "Busy") then
			task.wait(1.5)
			res = Ctx.hub("Play")
		end
		playing = false
		if b and b.Parent then
			b.AutoButtonColor = true
			b.BackgroundTransparency = 0
		end
		if res.ok or res.reason == "InGame" then
			return
		end
		Audio.Ui("Error")
		local r: any = res
		if r.reason == "Wait" or r.reason == "Entered" then
			local at = if type(r.nextAt) == "number" then r.nextAt else Ctx.gameState("RoundEndsAt")
			local left = if type(at) == "number" then at - Ctx.serverNow() else 0
			Feed.toast(Format.fill(Content.Round.WaitNext, Format.countdown(left, Content.Cycle.Countdown)), C.TextDim, {
				force = true,
			})
			return
		end
		Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
	end)
end

local counting = false
local pendingRefresh = false

local function build(animate: boolean)
	firstBuild = animate
	buildToken += 1
	local myToken = buildToken
	order = 0
	if card then
		(card :: Frame):Destroy()
		card = nil
	end
	local p: any = Ctx.profile or {}
	local margin = UI.Padding.Screen
	local c = Kit.panel(screen, {
		Name = "HubCard",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -margin, 0, margin),
		Size = UDim2.new(UI.Sizes.HubWidthScale, 0, 1, -margin * 2),
		BackgroundTransparency = 0.08,
	})
	local minW = Instance.new("UISizeConstraint")
	minW.MinSize = Vector2.new(300, 0)
	minW.MaxSize = Vector2.new(620, math.huge)
	minW.Parent = c
	card = c

	-- bottom buttons
	local shopOn = Ctx.unlocked("shop")
	local playH = math.max(UI.Sizes.MinTouch, px(UI.Sizes.PlayAgain))
	local rowH = math.max(UI.Sizes.MinTouch, px(UI.Sizes.HubButton))
	-- rev 4 (GDD 26.1): no auto PLAY AGAIN and no PLAY AGAIN on the results card (the next round drops you in)
	local autoOn = false
	local autoH = 0
	local results = mode == "Results"
	if results then
		playH = rowH -- the CONTINUE slot
	end
	local bottomH = playH + rowH + autoH + px(12) * 3
	local bottom = Instance.new("Frame")
	bottom.BackgroundTransparency = 1
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.new(0, px(12), 1, -px(12))
	bottom.Size = UDim2.new(1, -px(24), 0, bottomH - px(12))
	bottom.Parent = c
	local play: TextButton? = nil
	if results then
		-- CONTINUE: back to the terrace now (the lobby column returns)
		play = Kit.button(bottom, (Content.Buttons :: any).Continue or Content.Buttons.Ok, function()
			Hub.hide()
		end, "Accent", {
			Name = "Continue",
			Size = UDim2.new(1, 0, 0, playH),
		})
	else
		local pb = Kit.button(bottom, Content.Buttons.Play, doPlay, "Accent", {
			Name = "Play",
			Size = UDim2.new(1, 0, 0, playH),
			Position = UDim2.fromOffset(0, autoH),
		})
		local ptc = pb:FindFirstChildOfClass("UITextSizeConstraint")
		if ptc then
			ptc.MaxTextSize = 40
		end
		play = pb
	end
	playButton = play
	local rowY = autoH + playH + px(12)
	local idx = Kit.button(bottom, Content.Buttons.Squad, function()
		indexGlowSeen = true
		Index.open()
	end, "Secondary", {
		Name = "Index",
		Size = if shopOn then UDim2.new(0.5, -px(6), 0, rowH) else UDim2.new(1, 0, 0, rowH),
		Position = UDim2.new(0, 0, 0, rowY),
	})
	if Ctx.gamesPlayed() == 1 and not indexGlowSeen then
		Kit.glow(idx)
	end
	if shopOn then
		local shop = Kit.button(bottom, Content.Buttons.Shop, function()
			shopGlowSeen = true
			Shop.open()
		end, "Secondary", {
			Name = "Shop",
			Size = UDim2.new(0.5, -px(6), 0, rowH),
			Position = UDim2.new(0.5, px(6), 0, rowY),
		})
		if Ctx.gamesPlayed() == 2 and not shopGlowSeen then
			Kit.glow(shop)
		end
	end

	-- scrolling content
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(px(12), px(12))
	scroll.Size = UDim2.new(1, -px(24), 1, -(bottomH + px(14)))
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = C.TextDim
	scroll.Parent = c
	vlist(scroll, UI.Padding.Row)
	local inner = Instance.new("UIPadding")
	inner.PaddingRight = UDim.new(0, 8)
	inner.Parent = scroll

	local rr = lastResults
	if mode == "Results" and rr then
		-- rev 4 round results: place, medal, points, best / NEW BEST
		line(scroll, Content.Hub.Title, 26, { size = px(24), color = C.TextDim })
		if type(rr.place) == "number" and type(rr.of) == "number" and rr.of > 1 then
			line(scroll, Format.fill(Content.Hub.Place, rr.place, rr.of), 40, { size = px(34), color = C.Gold })
		end
		local pts = if type(rr.points) == "number" then rr.points else 0
		line(scroll, Format.fill(Content.Hub.Score, Format.commas(pts)), 60, { size = px(UI.TextSize.HubScore), stroke = 3 })
		local mid = if type(rr.medal) == "number" then MEDAL_IDS[rr.medal] else rr.medal
		local medal = if type(mid) == "string" then (Content.Medals :: any)[mid] else nil
		if medal then
			line(scroll, medal.Caps, 30, { size = px(26), color = (Theme.Medals :: any)[mid] or C.Gold })
		else
			line(scroll, Content.Medals.None, 24, { size = px(18), color = C.TextDim, body = true })
		end
		if type(rr.podiumFossils) == "number" and rr.podiumFossils > 0 and type(rr.place) == "number" then
			line(scroll, Format.fill(Content.Podium.Reward, rr.place, rr.podiumFossils), 28, { size = px(22), color = C.Gold })
		end
		if rr.isNewBest then
			local nb = line(scroll, Content.Hub.NewBest, 34, { size = px(30), color = C.Gold })
			Juice.Pop(nb, 1.3)
		elseif type(rr.best) == "number" and rr.best > 0 then
			line(scroll, Format.fill(Content.Hub.Best, Format.commas(rr.best)), 24, { size = px(18), color = C.TextDim, body = true })
		end
	elseif mode == "Results" then
		line(scroll, Content.Banners.GameOver, 26, { size = px(24), color = C.TextDim })
		local score = if lastOver and type(lastOver.score) == "number" then lastOver.score else (Ctx.attr("Score") or 0)
		line(scroll, Format.fill(Content.Hub.Score, Format.commas(score)), 60, { size = px(UI.TextSize.HubScore), stroke = 3 })
		if Ctx.gamesPlayed() >= 2 and lastOver then
			if lastOver.isNewBest then
				local nb = line(scroll, Content.Hub.NewBest, 34, { size = px(30), color = C.Gold })
				Juice.Pop(nb, 1.3)
			elseif type(lastOver.best) == "number" and lastOver.best > score then
				line(scroll, Format.fill(Content.Hub.FromBest, Format.commas(lastOver.best - score)), 24, {
					size = px(18),
					color = C.TextDim,
					body = true,
				})
			end
		end
	else
		line(scroll, Content.Hub.WelcomeTitle, 40, { size = px(36), color = C.Accent })
		local best = Ctx.attr("Best")
		if type(best) == "number" and best > 0 then
			line(scroll, Format.fill(Content.Hub.Best, Format.commas(best)), 26, { size = px(22), color = C.TextDim })
		end
		local bal = Ctx.attr("Fossils")
		if type(bal) == "number" then
			line(scroll, Format.fill(Content.Hub.Lines.Balance, Format.commas(bal)), 26, { size = px(20), color = C.Fossil })
		end
	end

	if Ctx.attr("DataSaves") == false or p.dataSaves == false then
		line(scroll, Content.Errors.DataNotSaved, 26, { size = px(18), color = C.Danger, body = true })
	end

	local counts: { Count }? = nil
	if mode == "Results" and earned then
		counts = fossilsSection(scroll, earned :: any)
	end

	stageNotes(scroll, p)

	-- Next Goal
	if Ctx.profile then
		local text, progress, target = nextGoal(p)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.LayoutOrder = nextOrder()
		holder.Parent = scroll
		local goal = box(holder, nil, C.PanelLight, C.Accent)
		vlist(goal, 6)
		line(goal, Content.Hub.NextGoalTitle, 18, { size = px(14), color = C.TextDim, body = true })
		line(goal, text, 30, { size = px(22) })
		local _, setBar = Kit.bar(goal, { Size = UDim2.new(1, 0, 0, px(UI.Sizes.NextGoalBar)), LayoutOrder = nextOrder() })
		setBar(progress)
		if target then
			local hit = Instance.new("TextButton")
			hit.BackgroundTransparency = 1
			hit.Text = ""
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 5
			hit.Activated:Connect(function()
				Audio.Ui("Tap")
				if target == "Shop" and Ctx.unlocked("shop") then
					Shop.open()
				elseif target == "Index" then
					Index.open()
				end
			end)
			hit.Parent = holder
		end
		-- "Tomorrow: Day 3 chest, 100 Fossils + LANTERN"
		if Ctx.unlocked("streak") and type(p.streak) == "table" then
			local s = p.streak
			local nr = if type(s.nextReward) == "table" then s.nextReward else {}
			local t = Format.fill(Content.ComeBackTomorrow.Line, s.nextDay or 1, nr.fossils or 0)
			if type(nr.lanterns) == "number" and nr.lanterns > 0 then
				t ..= Content.ComeBackTomorrow.Lantern
			end
			if nr.rareLure then
				t ..= Content.ComeBackTomorrow.Lure
			end
			line(scroll, t, 22, { size = px(16), color = C.TextDim, body = true })
		end
	end

	if Ctx.unlocked("challenges") then
		challengesSection(scroll, p)
	end

	-- INVITE (Friend Boost below +30% and invites possible)
	if Ctx.unlocked("invite") then
		refreshInviteAsync()
		local boost = if type(p.friendBoostPct) == "number" then p.friendBoostPct else (Ctx.attr("FriendBoost") or 0)
		if inviteOk == true and boost < 30 then
			local f = box(scroll, nil, C.PanelLight)
			vlist(f, 6)
			line(f, Format.fill(Content.Hub.InviteLabel, math.floor(Config.Social.FriendBoostPer * 100 + 0.5)), 22, {
				size = px(16),
				color = C.Social,
				body = true,
			})
			Kit.button(f, Content.Buttons.Invite, Hub.invite, "Social", {
				Size = UDim2.new(1, 0, 0, math.max(UI.Sizes.MinTouch, px(UI.Sizes.Invite))),
				LayoutOrder = nextOrder(),
			})
		end
	end

	-- the count-up runs once per FossilsEarned
	local function afterCount()
		if myToken ~= buildToken then
			return
		end
		-- the streak chest (from stage 2) after the count-up
		local s = p.streak
		if Ctx.unlocked("streak") and type(s) == "table" and s.claimable == true and streakOfferedFor ~= s.day then
			streakOfferedFor = s.day
			Streak.open()
		end
	end
	if counts and earned ~= countedEarned then
		countedEarned = earned
		counting = true
		runCountUp(counts, myToken, function()
			counting = false
			afterCount()
			if pendingRefresh and myToken == buildToken then
				pendingRefresh = false
				Hub.refresh()
			end
		end)
	else
		task.delay(if mode == "Welcome" then 0.8 else 0.3, afterCount)
	end

	-- slide in from the right (first show only)
	if animate then
		c.Position = UDim2.new(1, screen.AbsoluteSize.X * UI.Sizes.HubWidthScale + margin * 2, 0, margin)
		TweenService:Create(c, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(1, -margin, 0, margin),
		}):Play()
	end

	if Ctx.device == "Gamepad" then
		GuiService.SelectedObject = play or idx
	end

	-- auto PLAY AGAIN (Could): a 15 s countdown, paused by open panels or no input for 60 s
	if autoOn then
		local label = Kit.text(bottom, "", { Size = UDim2.new(1, 0, 0, autoH) }, { size = px(16), color = C.TextDim, body = true })
		task.spawn(function()
			local left = Config.Onboarding.AutoReplayTime
			while myToken == buildToken and visible and left > 0 do
				local active = os.clock() - lastInputAt < 60
				if Ctx.panelOpen or not active then
					label.Text = ""
				else
					label.Text = Format.fill(Content.Hub.AutoPlay, math.ceil(left))
					left -= 0.25
				end
				task.wait(0.25)
			end
			if myToken == buildToken and visible and left <= 0 and not Ctx.panelOpen then
				doPlay()
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------------------------
function Hub.show(m: string)
	mode = m
	visible = true
	Ctx.hubVisible = true
	screen.Enabled = true
	Ctx.tableCall("SetInputEnabled", false)
	Audio.SetHub(true)
	Feed.hint(nil)
	counting = false
	pendingRefresh = false
	build(true)
	Ctx.emit("HubShown")
	ContextActionService:BindAction("BTP_HubPlay", function(_, state)
		if state == Enum.UserInputState.Begin and visible and not Ctx.panelOpen then
			doPlay()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Return)
end

function Hub.hide()
	if not visible then
		return
	end
	visible = false
	Ctx.hubVisible = false
	buildToken += 1
	ContextActionService:UnbindAction("BTP_HubPlay")
	Index.close()
	Shop.close()
	Streak.close()
	local c = card
	card = nil
	if c then
		local t = TweenService:Create(c, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(1, c.AbsoluteSize.X + 40, 0, UI.Padding.Screen),
		})
		t.Completed:Once(function()
			c:Destroy()
		end)
		t:Play()
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	Ctx.emit("HubShown")
end

function Hub.refresh()
	if not visible then
		return
	end
	if counting or Ctx.panelOpen then
		pendingRefresh = true
		return
	end
	build(false)
end

function Hub.Start()
	screen = Kit.screen("BTP_Hub", 10, false)
	UserInputService.InputBegan:Connect(function()
		lastInputAt = os.clock()
	end)

	Ctx.on("GameStart", function()
		earned = nil
		lastResults = nil
		lastOver = nil
		Hub.hide()
		Audio.SetHub(false)
		Ctx.inGame = true
		Ctx.tableCall("SetInputEnabled", true)
	end)
	Ctx.on("GameOver", function(p)
		-- rev 4: an OUT player spectates (UI.Round shows the OUT card with LOBBY); a quit goes to the lobby
		-- and at a round end the RoundResults event opens the card (it follows GameOver)
		if p.reason == "Out" or p.reason == "Quit" or p.reason == "RoundEnd" then
			lastOver = p
			earned = nil
			return
		end
		lastOver = p
		earned = nil
		local myOver = p
		task.delay(2.1, function()
			if lastOver == myOver then
				Ctx.inGame = false
				Hub.show("Results")
			end
		end)
	end)
	Ctx.on("FossilsEarned", function(p)
		earned = p
		if visible and mode == "Results" then
			counting = false
			build(false)
		end
	end)
	-- rev 4 (GDD 26.1/26.3): no Welcome card (the terrace and UI.Round's lobby buttons replace it). The results card
	-- shows on RoundResults: at round end for everyone who entered, and early (personal) after OUT + LOBBY.
	Ctx.on("RoundResults", function(p)
		lastResults = p
		if Ctx.attr("InGame") == true then
			return
		end
		Ctx.inGame = false
		Hub.show("Results")
		-- the card stays for the Results time (12 s), then the player is back on the terrace
		resultsToken += 1
		resultsExpired = false
		local token = resultsToken
		task.delay(Config.Cycle.ResultsTime or 12, function()
			if token == resultsToken and visible and mode == "Results" then
				if Ctx.panelOpen then
					resultsExpired = true -- PanelClosed hides it
					return
				end
				Hub.hide()
			end
		end)
	end)
	Ctx.onProfile(function()
		Hub.refresh()
	end)
	Ctx.on("OnboardStep", function()
		Hub.refresh()
	end)
	Ctx.on("ShopUnlocked", function()
		shopGlowSeen = false
		Hub.refresh()
	end)
	Ctx.listen("PanelClosed", function()
		if resultsExpired then
			resultsExpired = false
			if visible and mode == "Results" then
				task.defer(Hub.hide)
				return
			end
		end
		if pendingRefresh then
			pendingRefresh = false
		end
		Hub.refresh()
	end)
end

return Hub
