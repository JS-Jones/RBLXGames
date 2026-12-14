--!strict
--[[
	Abilities: the card ability buttons (style.md "Buttons"; contract §4.3). HudSlots "Abilities" (pigeon, up to 3
	80 px round buttons: white face, KeyCyan stroke, the card icon, uses left as a magenta badge, key hint 1/2/3) and
	"StormBtn" (turret, BARRAGE: LaserRed, uses left). Buttons only send intents:
	  Control/Input.ability(slot) (keys 1/2/3, E = 1, X/Y/LB, and these buttons) fires Input.abilityRequested; this
	  module listens and sends `PigeonAbility(id)` (pigeon) or `TurretAbility("Barrage")` (turret, slot 1). Without
	  Control/Input the buttons send the remote directly.
	Slot order = HudMath.abilities (PoopBomb, Invisibility): Control/Input maps keys 1/2/3 with the same function.
	"INVISIBLE 4" counts down over the buttons while InvisUntil > now.
	Abilities.Start()   Abilities.ids(): { string }   (the ability id per slot right now)
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)
local CardArt = require(script.Parent.CardArt)

local Abilities = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local AB = UI.AbilityButton
local C = Theme.Colors

local HudLayout: any = nil

local function attrs(): Map
	local p = Ctx.player
	return {
		PoopMax = p:GetAttribute("PoopMax"),
		PoopLeft = p:GetAttribute("PoopLeft"),
		InvisSecs = p:GetAttribute("InvisSecs"),
		InvisLeft = p:GetAttribute("InvisLeft"),
	}
end

function Abilities.ids(): { string }
	local out = {}
	for _, a in HudMath.abilities(attrs()) do
		table.insert(out, a.id)
	end
	return out
end

local function stormId(): string
	local Cards = Ctx.Cards
	local defs = type(Cards) == "table" and (Cards.Defs or Cards.defs) or nil
	if type(defs) == "table" and defs.SnowStorm ~= nil and defs.Barrage == nil then
		return "SnowStorm"
	end
	return "Barrage"
end

local function fireAbility(slot: number)
	if Ctx.isTurret() then
		if slot == 1 and Ctx.phase() == "Crossing" then
			Ctx.fire("TurretAbility", stormId())
		end
		return
	end
	local a = HudMath.abilities(attrs())[slot]
	if a and a.left > 0 and Ctx.state() == "fly" then
		Ctx.fire("PigeonAbility", a.id)
	end
end

-- one path for keys and buttons: Control/Input.ability(slot) fires Input.abilityRequested, which this module turns
-- into the remote; without Control/Input the button fires the remote itself
local wired = false
local function usePigeon(slot: number, _id: string)
	local Input = Ctx.control("Input")
	if wired and Input and type(Input.ability) == "function" then
		local ok = pcall(Input.ability, slot)
		if ok then
			return
		end
	end
	fireAbility(slot)
end

local function useStorm()
	local Input = Ctx.control("Input")
	if wired and Input and type(Input.ability) == "function" then
		local ok = pcall(Input.ability, 1)
		if ok then
			return
		end
	end
	fireAbility(1)
end

local function wireInput()
	task.spawn(function()
		for _ = 1, 20 do
			local Input = Ctx.control("Input")
			local ev = Input and Input.abilityRequested
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function(slot: any)
					local n = tonumber(slot)
					if n then
						fireAbility(n)
					end
				end)
				wired = true
				return
			end
			task.wait(6)
		end
	end)
end

local function roundButton(parent: Instance, color: Color3, stroke: Color3, props: Map?): TextButton
	local b = Style.button(parent, props)
	b.BackgroundColor3 = color
	Style.round(b)
	local s = Style.stroke(b, stroke, 4)
	s.Name = "Ring"
	return b
end

local function badge(parent: Instance, color: Color3): TextLabel
	local f = Instance.new("Frame")
	f.Name = "Badge"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.86, 0.14)
	f.Size = UDim2.fromScale(0.38, 0.38)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = 4
	Style.round(f)
	Style.stroke(f, C.Ink, 2)
	f.Parent = parent
	local t = Style.text(f, "", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), ZIndex = 5 }, UI.Font, 22)
	t.ZIndex = 5
	return t
end

local function message(text: string)
	local fx = Ctx.kit.fx
	if fx then
		pcall(fx.toast, text, "info", 1.4)
	end
end

function Abilities.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	wireInput()
	local screen = Style.screen("DSPAbilities", 7, false)

	-- pigeon row --------------------------------------------------------------------------------------------------------
	local row = Instance.new("Frame")
	row.Name = "Abilities"
	row.BackgroundTransparency = 1
	row.Visible = false
	row.Parent = screen
	HudLayout.bind(row, "Abilities", HudSlots.slots, HudSlots.opts)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	-- "INVISIBLE 4" sits just above the button row (its own frame on the same slot, outside the list layout)
	local invisHolder = Instance.new("Frame")
	invisHolder.Name = "InvisHolder"
	invisHolder.BackgroundTransparency = 1
	invisHolder.Parent = screen
	HudLayout.bind(invisHolder, "Abilities", HudSlots.slots, HudSlots.opts)
	local invisLabel = Style.text(invisHolder, "", {
		Name = "Invisible",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 0, -4),
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.KeyCyan,
		Visible = false,
	}, UI.Font, 26)

	type Btn = { button: TextButton, id: string, badge: TextLabel, icon: Frame, key: TextLabel }
	local buttons: { Btn } = {}
	local currentKey = ""

	local function rebuild(list2: { Map })
		for _, b in buttons do
			b.button:Destroy()
		end
		table.clear(buttons)
		for i, a in list2 do
			if i > AB.Max then
				break
			end
			local b = roundButton(row, AB.Color, AB.Stroke, {
				Name = "Ability" .. i,
				LayoutOrder = i,
				Size = UDim2.fromScale(1, 1),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
			})
			local icon = CardArt.icon(b, a.id, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.62, 0.62),
			})
			local label = Style.text(b, Content.Buttons[a.kind] or "", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.96),
				Size = UDim2.fromScale(0.9, 0.24),
				TextColor3 = C.Ink,
				TextStrokeTransparency = 1,
				ZIndex = 3,
			}, UI.Font, 18)
			label.ZIndex = 3
			local keyText = Content.Input["Ability" .. i]
			local key = Style.text(b, if Ctx.keyboard() and keyText then keyText.Keyboard else "", {
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.fromScale(0.02, 0.02),
				Size = UDim2.fromScale(0.3, 0.3),
				TextColor3 = C.Ink,
				TextStrokeTransparency = 1,
				ZIndex = 3,
			}, UI.FontBody, 18)
			key.ZIndex = 3
			local bt = badge(b, AB.Badge)
			local entry: Btn = { button = b, id = a.id, badge = bt, icon = icon, key = key }
			table.insert(buttons, entry)
			b.Activated:Connect(function()
				Style.press(b)
				local cur = HudMath.abilities(attrs())
				local me = cur[i]
				if not me then
					return
				end
				if me.left <= 0 then
					message(Content.Pops.AbilityUsed)
					return
				end
				if Ctx.state() ~= "fly" then
					return
				end
				Ctx.sound("Ability", { volume = 0.6 })
				usePigeon(i, me.id)
			end)
		end
	end

	-- turret BARRAGE ------------------------------------------------------------------------------------------------------
	local stormBtn = roundButton(screen, UI.FireButton.Color, C.Ink, { Name = "StormBtn", Visible = false })
	HudLayout.bind(stormBtn, "StormBtn", HudSlots.slots, HudSlots.opts)
	local stormIcon = CardArt.icon(stormBtn, "Barrage", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.56, 0.56),
	})
	stormIcon.BackgroundTransparency = 1
	Style.text(stormBtn, Content.Buttons.Storm, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.94),
		Size = UDim2.fromScale(0.86, 0.24),
		TextColor3 = C.White,
		ZIndex = 3,
	}, UI.Font, 18)
	local stormKey = Style.text(stormBtn, if Ctx.keyboard() then Content.Input.Storm.Keyboard else "", {
		Position = UDim2.fromScale(0.04, 0.04),
		Size = UDim2.fromScale(0.3, 0.3),
		ZIndex = 3,
	}, UI.FontBody, 18)
	stormKey.ZIndex = 3
	local stormBadge = badge(stormBtn, C.Ink)
	stormBtn.Activated:Connect(function()
		Style.press(stormBtn)
		local left = tonumber(Ctx.wattr("StormLeft") or Ctx.attr("StormLeft")) or 0
		if left <= 0 then
			message(Content.Pops.AbilityUsed)
			return
		end
		if Ctx.phase() ~= "Crossing" then
			message(Content.Pops.Loading)
			return
		end
		Ctx.sound("Ability", { volume = 0.7 })
		useStorm()
	end)

	local lastInvis = -1
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local inMatch = Ctx.inMatch()
			local turret = Ctx.isTurret()
			local st = Ctx.state()
			-- pigeon
			local list2 = HudMath.abilities(attrs())
			local key = ""
			for _, a in list2 do
				key ..= a.id .. ","
			end
			if key ~= currentKey then
				currentKey = key
				rebuild(list2)
			end
			local showRow = inMatch and not turret and (st == "nest" or st == "fly") and #list2 > 0
			row.Visible = showRow
			for i, b in buttons do
				local a = list2[i]
				if a then
					b.badge.Text = tostring(a.left)
					local usable = a.left > 0 and st == "fly"
					b.button.BackgroundTransparency = if usable then 0 else 0.45
					b.icon.BackgroundTransparency = if usable then 0 else 0.5
					local ring = b.button:FindFirstChild("Ring")
					if ring and ring:IsA("UIStroke") then
						ring.Color = if usable then AB.Stroke else AB.Cooldown
					end
				end
			end
			local now = Ctx.now()
			local iu = tonumber(Ctx.attr("InvisUntil")) or 0
			local invis = showRow and iu > now
			invisLabel.Visible = invis
			if invis then
				local n = math.ceil(iu - now)
				if n ~= lastInvis then
					lastInvis = n
					invisLabel.Text = string.format(Content.Pops.Invisible, n)
					Style.pop(invisLabel)
				end
			elseif lastInvis > 0 then
				lastInvis = -1
				if showRow then
					message(Content.Pops.Visible)
				end
			end
			-- turret
			local owned = (tonumber(Ctx.wattr("StormSecs")) or 0) > 0
			local showStorm = inMatch and turret and owned
			stormBtn.Visible = showStorm
			if showStorm then
				local left = tonumber(Ctx.wattr("StormLeft") or Ctx.attr("StormLeft")) or 0
				stormBadge.Text = tostring(left)
				local active = (tonumber(Ctx.wattr("StormUntil")) or 0) > now
				stormBtn.BackgroundTransparency = if (left > 0 and Ctx.phase() == "Crossing") or active then 0 else 0.45
			end
		end)
		if not ok then
			Ctx.warnOnce("Abilities.step", err)
		end
	end)
end

return Abilities
