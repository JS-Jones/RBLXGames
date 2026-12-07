--!strict
--[[
	UI.Feed: every transient text layer (style.md "Banners", story.md "Text placement rules").

	Feed.Start()
	Feed.banner(text, opts?)    -- the game banner ribbon at ~24% height, one at a time (queue of 3), 0.8-1.2 s each
		opts { sub: string?, color: Color3?, line: Color3?, time: number?, priority: boolean? }
		Never reaches below 45% of the screen; it shrinks on short phones.
	Feed.serverBanner(text, color)  -- the slim 4 s ribbon in the centre of the Roblox top-bar strip (never over the score)
	Feed.toast(text, color?, opts?) -- top-right slide-in cards (max 2 stacked, 3 s). HIDDEN in game 1 unless opts.force
	Feed.prompt(id, text, seconds?) -- one prompt at a time in the top third (a new one replaces the old); returns nothing
	Feed.clearPrompt(id?)           -- clears the prompt (only if its id matches, when given)
	Feed.hint(text?)                -- the "HOLD, then let go!" hint above the FLIP button (touch) or as a prompt; nil hides
	Feed.screen: ScreenGui
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Feed = {}
Feed.screen = nil :: ScreenGui?

local topScreen: ScreenGui? = nil -- IgnoreGuiInset, for the server banner strip

---------------------------------------------------------------------------------------------------------------------
-- Layout helpers
---------------------------------------------------------------------------------------------------------------------
local function screenSize(): Vector2
	local s = Feed.screen
	if s then
		return s.AbsoluteSize
	end
	return Vector2.new(1280, 720)
end

-- The banner rect (top px, height px) for the current screen.
local function bannerRect(): (number, number)
	local size = screenSize()
	local h = size.Y
	local bh = math.clamp(math.floor(h * 0.16), 48, UI.Sizes.Banner)
	local top = math.max(math.floor(h * 0.24 - bh / 2), Ctx.hudBottom + 6)
	local maxBottom = math.floor(h * 0.45)
	if top + bh > maxBottom then
		bh = math.max(40, maxBottom - top)
		top = math.min(top, maxBottom - bh)
	end
	return top, bh
end

---------------------------------------------------------------------------------------------------------------------
-- Prompts (needed by the banner logic: a banner hides an overlapping prompt while it shows)
---------------------------------------------------------------------------------------------------------------------
local promptFrame: Frame? = nil
local promptLabel: TextLabel? = nil
local promptId: string? = nil
local promptToken = 0
local bannerShowing = false

local function promptRect(): (number, number)
	return Ctx.hudBottom + 6, math.clamp(math.floor(screenSize().Y * 0.11), 36, 52)
end

local function refreshPromptVisibility()
	local f = promptFrame
	if not f then
		return
	end
	if not promptId then
		f.Visible = false
		Ctx.promptBottom = 0
		return
	end
	local pTop, pH = promptRect()
	local bTop, bH = bannerRect()
	local overlap = bannerShowing and (pTop < bTop + bH and bTop < pTop + pH)
	f.Visible = not overlap
	f.Position = UDim2.new(0.5, 0, 0, pTop)
	f.Size = UDim2.new(0.72, 0, 0, pH)
	Ctx.promptBottom = pTop + pH
end

function Feed.prompt(id: string, text: string, seconds: number?)
	local f, l = promptFrame, promptLabel
	if not f or not l then
		return
	end
	promptToken += 1
	local token = promptToken
	promptId = id
	l.Text = text
	refreshPromptVisibility()
	local sc = f:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = f
	sc.Scale = 0.6
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds or 6, function()
		if promptToken == token then
			Feed.clearPrompt()
		end
	end)
end

function Feed.clearPrompt(id: string?)
	if id and promptId ~= id then
		return
	end
	promptToken += 1
	promptId = nil
	refreshPromptVisibility()
end

function Feed.promptId(): string?
	return promptId
end

---------------------------------------------------------------------------------------------------------------------
-- Banners
---------------------------------------------------------------------------------------------------------------------
type BannerOpts = { sub: string?, color: Color3?, line: Color3?, time: number?, priority: boolean? }
type BannerItem = { text: string, opts: BannerOpts }

local queue: { BannerItem } = {}
local bannerFrame: Frame? = nil
local bannerMain: TextLabel? = nil
local bannerSub: TextLabel? = nil
local bannerLines: { Frame } = {}
local bannerToken = 0
local running = false

local function showNext()
	local item = table.remove(queue, 1)
	local f, main, sub = bannerFrame, bannerMain, bannerSub
	if not item or not f or not main or not sub then
		running = false
		bannerShowing = false
		if f then
			f.Visible = false
		end
		refreshPromptVisibility()
		return
	end
	running = true
	bannerShowing = true
	bannerToken += 1
	local token = bannerToken
	local o = item.opts
	local top, bh = bannerRect()
	f.Position = UDim2.new(0.5, 0, 0, top)
	f.Size = UDim2.new(1, 0, 0, bh)
	main.Text = item.text
	main.TextColor3 = o.color or C.Text
	local hasSub = o.sub ~= nil and o.sub ~= ""
	sub.Visible = hasSub
	sub.Text = o.sub or ""
	main.Size = if hasSub then UDim2.fromScale(0.9, 0.62) else UDim2.fromScale(0.9, 0.86)
	main.Position = if hasSub then UDim2.fromScale(0.5, 0.36) else UDim2.fromScale(0.5, 0.5)
	for _, line in bannerLines do
		line.BackgroundColor3 = o.line or C.Accent
	end
	f.Visible = true
	refreshPromptVisibility()
	local sc = f:FindFirstChildOfClass("UIScale") :: UIScale
	sc.Scale = 0.7
	f.BackgroundTransparency = 1
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(f, TweenInfo.new(0.12), { BackgroundTransparency = 0.1 }):Play()
	local hold = math.clamp(o.time or 1.0, 0.6, 2.2)
	task.delay(hold, function()
		if token ~= bannerToken then
			return
		end
		local t = TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 })
		t:Play()
		TweenService:Create(f, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play()
		task.delay(0.12, function()
			if token == bannerToken then
				f.Visible = false
				showNext()
			end
		end)
	end)
end

function Feed.banner(text: string, opts: BannerOpts?)
	local o = opts or {}
	if o.priority then
		table.clear(queue)
		table.insert(queue, { text = text, opts = o })
		bannerToken += 1
		showNext()
		return
	end
	-- drop exact duplicates already waiting
	for _, q in queue do
		if q.text == text then
			return
		end
	end
	if #queue >= 3 then
		table.remove(queue, 1)
	end
	table.insert(queue, { text = text, opts = o })
	if not running then
		showNext()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Server banners (top-bar strip, 4 s, one at a time, queue of 2)
---------------------------------------------------------------------------------------------------------------------
local serverQueue: { { text: string, color: Color3 } } = {}
local serverFrame: Frame? = nil
local serverLabel: TextLabel? = nil
local serverRunning = false

local function serverNext()
	local item = table.remove(serverQueue, 1)
	local f, l = serverFrame, serverLabel
	if not item or not f or not l then
		serverRunning = false
		return
	end
	serverRunning = true
	l.Text = item.text
	l.TextColor3 = item.color
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = item.color
	end
	f.Visible = true
	f.Position = UDim2.new(0.5, 0, 0, -60)
	TweenService:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 2),
	}):Play()
	task.delay(UI.Sizes.ServerBannerTime, function()
		local t = TweenService:Create(f, TweenInfo.new(0.2), { Position = UDim2.new(0.5, 0, 0, -60) })
		t:Play()
		t.Completed:Wait()
		f.Visible = false
		serverNext()
	end)
end

function Feed.serverBanner(text: string, color: Color3)
	if #serverQueue >= 2 then
		table.remove(serverQueue, 1)
	end
	table.insert(serverQueue, { text = text, color = color })
	if not serverRunning then
		serverNext()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Toasts (slide-in cards, top right, max 2 visible, 3 s)
---------------------------------------------------------------------------------------------------------------------
type ToastOpts = { force: boolean?, time: number? }
local toastQueue: { { text: string, color: Color3, time: number } } = {}
local toastSlots: { Frame? } = { nil, nil }

local function toastSize(): Vector2
	local size = screenSize()
	return Vector2.new(math.min(UI.Sizes.SlideIn.X, math.floor(size.X * 0.28)), UI.Sizes.SlideIn.Y)
end

local function pumpToasts()
	local screen = Feed.screen
	if not screen then
		return
	end
	for slot = 1, 2 do
		if not toastSlots[slot] and #toastQueue > 0 then
			local item = table.remove(toastQueue, 1) :: { text: string, color: Color3, time: number }
			local ts = toastSize()
			local y = 8 + (slot - 1) * (ts.Y + 8)
			local card = Kit.panel(screen, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, ts.X + 24, 0, y),
				Size = UDim2.fromOffset(ts.X, ts.Y),
				ZIndex = 20,
			})
			Kit.corner(card, UI.Radius.Card)
			local bar = Instance.new("Frame")
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = item.color
			bar.Size = UDim2.new(0, UI.Sizes.SlideInBar, 1, -12)
			bar.Position = UDim2.fromOffset(6, 6)
			bar.ZIndex = 21
			Kit.corner(bar, 3)
			bar.Parent = card
			Kit.text(card, item.text, {
				Size = UDim2.new(1, -28, 1, -10),
				Position = UDim2.fromOffset(20, 5),
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 21,
			}, { size = 20 })
			toastSlots[slot] = card
			TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.new(1, -UI.Padding.Screen, 0, y),
			}):Play()
			task.delay(item.time, function()
				local t = TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(1, ts.X + 24, 0, y),
				})
				t:Play()
				t.Completed:Wait()
				card:Destroy()
				toastSlots[slot] = nil
				pumpToasts()
			end)
		end
	end
end

function Feed.toast(text: string, color: Color3?, opts: ToastOpts?)
	local o = opts or {}
	if Ctx.isGame1() and not o.force then
		return
	end
	for _, q in toastQueue do
		if q.text == text then
			return
		end
	end
	if #toastQueue >= 4 then
		table.remove(toastQueue, 1)
	end
	table.insert(toastQueue, { text = text, color = color or C.Accent, time = o.time or UI.Sizes.SlideInTime })
	pumpToasts()
end

---------------------------------------------------------------------------------------------------------------------
-- The plunger-idle hint above the FLIP button
---------------------------------------------------------------------------------------------------------------------
local hintFrame: Frame? = nil
local hintLabel: TextLabel? = nil

function Feed.hint(text: string?)
	local f, l = hintFrame, hintLabel
	if not f or not l then
		return
	end
	if not text then
		f.Visible = false
		if promptId == "PlungerIdle" then
			Feed.clearPrompt("PlungerIdle")
		end
		return
	end
	if not Ctx.isTouch() then
		Feed.prompt("PlungerIdle", text, 12)
		return
	end
	-- above FLIP (and above LANTERN when it shows): FLIP diameter = 36% of the height, clamped 140-200, 20 px margin
	local size = screenSize()
	local d = math.clamp(size.Y * UI.Sizes.FlipOfHeight, UI.Sizes.FlipMin, UI.Sizes.FlipMax)
	local bottom = UI.Sizes.FlipMargin + d + 10
	if Ctx.lanternVisible then
		bottom += UI.Sizes.Lantern + 12
	end
	l.Text = text
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(1, -(UI.Sizes.FlipMargin + d / 2), 1, -bottom)
	f.Size = UDim2.fromOffset(math.max(d + 40, 220), 44)
	f.Visible = true
	Kit.glow(f)
	task.delay(3, function()
		local g = f:FindFirstChild("NewGlow")
		if g then
			g:Destroy()
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
function Feed.Start()
	local screen = Kit.screen("BTP_Feed", 8, false)
	Feed.screen = screen
	topScreen = Kit.screen("BTP_TopStrip", 8, true)

	-- banner ribbon: Panel with a transparency gradient (1 -> 0 -> 0 -> 1) and Glow lines top and bottom
	local f = Instance.new("Frame")
	f.Name = "Banner"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.BackgroundColor3 = C.Panel
	f.BackgroundTransparency = 0.1
	f.BorderSizePixel = 0
	f.Visible = false
	f.ZIndex = 30
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	Instance.new("UIScale").Parent = f
	for i, y in { 0, 1 } do
		local line = Instance.new("Frame")
		line.Name = "Line" .. i
		line.BorderSizePixel = 0
		line.BackgroundColor3 = C.Accent
		line.AnchorPoint = Vector2.new(0, y)
		line.Position = UDim2.fromScale(0, y)
		line.Size = UDim2.new(1, 0, 0, 3)
		line.ZIndex = 31
		local lg = g:Clone()
		lg.Parent = line
		line.Parent = f
		table.insert(bannerLines, line)
	end
	bannerMain = Kit.text(f, "", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 32 }, {
		size = UI.TextSize.Banner,
		stroke = UI.Stroke.TextBig,
	})
	bannerSub = Kit.text(f, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.8),
		Size = UDim2.fromScale(0.9, 0.3),
		ZIndex = 32,
	}, { size = 24 })
	f.Parent = screen
	bannerFrame = f

	-- prompt pill
	local p = Kit.panel(screen, { AnchorPoint = Vector2.new(0.5, 0), Visible = false, ZIndex = 25, Name = "Prompt" })
	local ps = p:FindFirstChildOfClass("UIStroke")
	if ps then
		ps.Color = C.Accent
		ps.Thickness = 3
		ps.Transparency = 0
	end
	local pc = Instance.new("UISizeConstraint")
	pc.MaxSize = Vector2.new(760, 60)
	pc.Parent = p
	promptLabel = Kit.text(p, "", {
		Size = UDim2.new(1, -24, 1, -8),
		Position = UDim2.fromOffset(12, 4),
		ZIndex = 26,
	}, { size = 30 })
	promptFrame = p

	-- hint (above FLIP)
	local h = Kit.panel(screen, { Visible = false, ZIndex = 25, Name = "Hint" })
	hintLabel = Kit.text(h, "", { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), ZIndex = 26 }, {
		size = 24,
		color = C.Accent,
	})
	hintFrame = h

	-- server banner strip (centre of the top bar)
	local sf = Kit.panel(topScreen, {
		Name = "ServerBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -60),
		Size = UDim2.new(0.46, 0, 0, 40),
		Visible = false,
		ZIndex = 40,
	})
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(620, UI.Sizes.ServerBanner)
	sc.MinSize = Vector2.new(200, 32)
	sc.Parent = sf
	serverLabel = Kit.text(sf, "", { Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), ZIndex = 41 }, {
		size = UI.TextSize.ServerBanner,
	})
	serverFrame = sf
	-- keep the strip inside the top bar's height when there is one
	local GuiService = game:GetService("GuiService")
	local function fitStrip()
		local inset = GuiService:GetGuiInset()
		local hgt = if inset.Y >= 30 then inset.Y - 4 else 40
		sf.Size = UDim2.new(0.46, 0, 0, hgt)
	end
	fitStrip()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fitStrip()
		refreshPromptVisibility()
	end)
end

return Feed
