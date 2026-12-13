--!strict
--[[
	Supersize (client): the prestige panel (contract §1.11, GDD §10). Opens from the Supersize Pad prompt
	(KitAction = "Supersize"), the next-goal line, or the HUD badge.
	- A big, clear multiplier: "x2.5 TICKETS FOREVER" (1 + 0.5 x the NEXT level), your current S level
	- the cost and a progress bar with the NUMBER on it (owner patch 5: "640K / 1M Tickets"), and under it
	  "360K more Tickets to SUPERSIZE" / "READY! Costs 1M Tickets"
	- patch 5: the same count + bar floats over the Supersize Pad in the world (a BillboardGui, client-only)
	- what resets and what stays (Content.Supersize.Resets / Keeps)
	- SUPERSIZE -> a confirm step ("Do it!" / "Not yet") -> the Supersize remote (true). The server decides.
	- Success: "SUPERSIZED! S3" banner, confetti, the Supersize sound, a flash.

	Supersize.Start()     Supersize.open()
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local KitContent = Format.content(Content.Kit)
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer
local W = Content.Supersize

local Supersize = {}

local modal: any = nil
local multLabel: TextLabel? = nil
local levelLabel: TextLabel? = nil
local needLabel: TextLabel? = nil
local setProgress: ((number) -> ())? = nil
local countLabel: TextLabel? = nil
local padCount: TextLabel? = nil
local padSet: ((number) -> ())? = nil
local goBtn: TextButton? = nil
local confirmRow: Frame? = nil
local confirming = false
local busy = false

local function balance(): number
	local c = LocalPlayer:GetAttribute("KitCoins")
	return if type(c) == "number" then c else 0
end

local function level(): number
	local s = Ctx.state
	return if type(s) == "table" then tonumber(s.supersize) or 0 else 0
end

local function cost(): number
	local s = Ctx.state
	local c = if type(s) == "table" then tonumber(s.supersizeCost) else nil
	if c then
		return c
	end
	return Ctx.cfg("Supersize.Base", 50e6) * Ctx.cfg("Supersize.Growth", 5) ^ level()
end

local function tierColor(S: number): Color3
	local tiers = Theme.Ball.Tiers
	return tiers[math.clamp(S + 1, 1, #tiers)] or Theme.Colors.Gold
end

-- "640K / 1M Tickets" (or MAX)
local function countText(bal: number, c: number): string
	local s = Ctx.state
	if type(s) == "table" and s.supersizeMax == true then
		return W.Max or "MAX"
	end
	return FallMath.fill(W.Count, { Format.short(math.min(bal, c)), Format.short(c) })
end

local function refreshPad()
	local pc = padCount
	if not pc then
		return
	end
	local c = cost()
	local bal = balance()
	pc.Text = countText(bal, c)
	pc.TextColor3 = if bal >= c then Theme.Colors.Good else Theme.Colors.Flash
	if padSet then
		padSet(math.clamp(bal / math.max(1, c), 0, 1))
	end
end

-- The world board over the pad: the count and a bar (owner patch 5: "tell you how much money you need").
local function buildPad()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local pad = world and world:WaitForChild("SupersizePad", 60)
		if not pad or not pad:IsA("BasePart") then
			return
		end
		local bb = Instance.new("BillboardGui")
		bb.Name = "MBDSupersizeCount"
		bb.Size = UDim2.fromOffset(230, 58)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
		bb.MaxDistance = 90
		bb.LightInfluence = 0
		bb.AlwaysOnTop = false
		bb.Adornee = pad
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = UI.PanelColor
		bg.BackgroundTransparency = 0.2
		HudKit.corner(bg, 12)
		bg.Parent = bb
		local l = Widgets.text(bg, "", {
			Position = UDim2.new(0, 8, 0, 4),
			Size = UDim2.new(1, -16, 0, 30),
			TextColor3 = Theme.Colors.Flash,
		}, { max = 26 })
		l.Font = UI.Font
		padCount = l
		local _, set = HudKit.bar(bg, {
			Position = UDim2.new(0, 12, 0, 38),
			Size = UDim2.new(1, -24, 0, 12),
		}, Theme.Colors.Gold)
		padSet = set
		bb.Parent = pad
		refreshPad()
	end)
end

local function refresh()
	refreshPad()
	if not modal then
		return
	end
	local S = level()
	local c = cost()
	local bal = balance()
	local nextMult = 1 + Ctx.cfg("Supersize.Bonus", 0.5) * (S + 1)
	local ml = multLabel
	if ml then
		ml.Text = FallMath.fill(W.Multiplier, FallMath.mult(nextMult))
		ml.TextColor3 = tierColor(S + 1)
	end
	local ll = levelLabel
	if ll then
		ll.Text = FallMath.fill(Content.Hud.SupersizeBadge, S) .. "  ->  " .. FallMath.fill(Content.Hud.SupersizeBadge, S + 1)
	end
	local pct = math.clamp(bal / math.max(1, c), 0, 1)
	if setProgress then
		setProgress(pct)
	end
	local cl = countLabel
	if cl then
		cl.Text = countText(bal, c)
	end
	local nl = needLabel
	if nl then
		nl.Text = if bal >= c then FallMath.fill(W.Ready, Format.short(c)) else FallMath.fill(W.More, Format.short(c - bal))
		nl.TextColor3 = if bal >= c then Theme.Colors.Good else Theme.Colors.Flash
	end
	local b = goBtn
	if b then
		b.Visible = not confirming
		Widgets.restyle(b, if bal >= c then "Gold" else "Dark")
	end
	local row = confirmRow
	if row then
		row.Visible = confirming
	end
end

local function reasonText(reason: any): string
	if reason == "funds" then
		return FallMath.fill(W.Need, Format.short(cost()))
	end
	local words = KitContent.Reasons and KitContent.Reasons[tostring(reason)]
	return if type(words) == "string" then words else (KitContent.Reasons and KitContent.Reasons.error) or ""
end

local function go()
	if balance() < cost() then
		-- Owner patch 4: every unaffordable click -> the can't-afford flow ("Not enough Tickets!" + the pack prompt)
		Ctx.emit("CantAfford", "supersize")
		return
	end
	confirming = true
	refresh()
end

local function confirm()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local r = Ctx.remote("Supersize")
		local ok, res = false, nil
		if r and r:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (r :: RemoteFunction):InvokeServer(true)
			end)
		end
		busy = false
		confirming = false
		if ok and type(res) == "table" and res.ok then
			local lv = tonumber(res.level) or (level() + 1)
			if modal then
				modal.close()
			end
			Feedback.banner(FallMath.fill(W.Done, lv), tierColor(lv), 3, FallMath.fill(W.Multiplier, FallMath.mult(1 + Ctx.cfg("Supersize.Bonus", 0.5) * lv)))
			Audio.play("Supersize", 1, 0.9)
			Fx.flash(Theme.Colors.Flash, 0.2, 0.3, tierColor(lv))
			Fx.shake(0.5, 0.4)
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 90, Theme.Ball.Tiers)
			end
			Ctx.emit("Resync")
		elseif ok and type(res) == "table" and res.reason == "funds" then
			Ctx.emit("CantAfford", "supersize")
		else
			Feedback.toast(reasonText(if ok and type(res) == "table" then res.reason else "error"), "bad")
			Audio.play("Deny", 1, 0.5)
		end
		refresh()
	end)
end

local function build()
	modal = Widgets.modal("MBDSupersize", W.Title)
	local body: Frame = modal.body
	local ml = Widgets.text(body, "", {
		Position = UDim2.fromScale(0.04, 0.02),
		Size = UDim2.fromScale(0.92, 0.2),
		TextColor3 = Theme.Colors.Gold,
	}, { max = UI.TextSizes.Big + 12 })
	ml.Font = UI.Font
	multLabel = ml
	local ll = Widgets.text(body, "", {
		Position = UDim2.fromScale(0.04, 0.22),
		Size = UDim2.fromScale(0.92, 0.1),
	}, { max = UI.TextSizes.Body })
	ll.Font = UI.Font
	levelLabel = ll
	local barBack, setBar = HudKit.bar(body, {
		Position = UDim2.fromScale(0.1, 0.33),
		Size = UDim2.new(0.8, 0, 0, 26),
	}, Theme.Colors.Gold)
	setProgress = setBar
	-- patch 5: the number ON the bar ("640K / 1M Tickets")
	local cnt = Widgets.text(barBack, "", {
		Size = UDim2.fromScale(1, 1),
		ZIndex = (barBack.ZIndex or 1) + 2,
		TextColor3 = Theme.Colors.Flash,
	}, { max = 20 })
	cnt.Font = UI.Font
	countLabel = cnt
	needLabel = Widgets.text(body, "", {
		Position = UDim2.fromScale(0.04, 0.42),
		Size = UDim2.fromScale(0.92, 0.09),
	}, { body = true, max = UI.TextSizes.Small + 2 })
	Widgets.text(body, W.Resets, {
		Position = UDim2.fromScale(0.04, 0.53),
		Size = UDim2.fromScale(0.92, 0.09),
		TextColor3 = Theme.Colors.Bad,
	}, { body = true, max = UI.TextSizes.Small + 2 })
	Widgets.text(body, W.Keeps, {
		Position = UDim2.fromScale(0.04, 0.62),
		Size = UDim2.fromScale(0.92, 0.09),
		TextColor3 = Theme.Colors.Good,
	}, { body = true, max = UI.TextSizes.Small + 2 })
	goBtn = Widgets.button(body, Content.Buttons.Supersize, go, "Gold", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(0.6, 0, 0, UI.ButtonHeight),
	})
	local row = Instance.new("Frame")
	row.Name = "Confirm"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -8)
	row.Size = UDim2.new(0.9, 0, 0, UI.ButtonHeight)
	row.Visible = false
	row.Parent = body
	Widgets.button(row, Content.Buttons.Confirm, confirm, "Gold", {
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.new(0.48, 0, 1, 0),
	})
	Widgets.button(row, Content.Buttons.Cancel, function()
		confirming = false
		refresh()
	end, "Dark", {
		Position = UDim2.fromScale(0.52, 0),
		Size = UDim2.new(0.48, 0, 1, 0),
	})
	confirmRow = row
	modal.onOpen(function()
		confirming = false
		refresh()
	end)
end

function Supersize.open()
	if not modal then
		build()
	end
	confirming = false
	refresh()
	modal.open()
end

function Supersize.Start()
	Ctx.on("OpenSupersize", Supersize.open)
	buildPad()
	Ctx.on("State", function()
		if modal and modal.isOpen() then
			refresh()
		else
			refreshPad()
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		if modal and modal.isOpen() then
			refresh()
		else
			refreshPad()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Supersize" then
			Supersize.open()
		end
	end)
end

return Supersize
