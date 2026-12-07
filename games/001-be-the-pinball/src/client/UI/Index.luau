--!strict
--[[
	UI.Index: the Ghost Index panel (GDD 13.1-13.4, style.md "Index panel"): a modal 88% x 86%, 2 rows x 7 cards
	(Raptor row, Trike row; tiers left to right). Owned cards show a 3D squad model in its tier look, the count, the
	3 Mastery pips and the squad bonus; missing ones a dark silhouette, "???" and the odds ("1 in 308").
	Tap an owned card to ADD TO SQUAD / REMOVE (up to 3, Hub("SetCompanions")). The header shows "9/14" and the squad bonus.

	Index.open(), Index.close(), Index.isOpen()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Audio = require(script.Parent.Audio)
local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Kit = require(script.Parent.Kit)
local Juice = require(script.Parent.Juice)
local Reveal = require(script.Parent.Reveal)

local UI = Theme.UI
local C = UI.Colors

local Index = {}

local screen: ScreenGui? = nil
local root: Frame? = nil
local selected: string? = nil
local busy = false
local tapHintShown = false

local function getScreen(): ScreenGui
	if not screen then
		screen = Kit.screen("BTP_Index", 12, false)
	end
	return screen :: ScreenGui
end

local function entryId(species: string, tier: number): string
	return species .. "_" .. Content.Tiers[tier].Id
end

local function parse(id: string): (string?, number?)
	local sp, tierId = string.match(id, "^(%a+)_(%a+)$")
	if not sp then
		return nil, nil
	end
	for i, t in Content.Tiers do
		if t.Id == tierId then
			return sp, i
		end
	end
	return nil, nil
end

local function odds(species: string, tier: number): number
	local sw = (Config.Species :: any)[species].weight
	return sw * Config.Rarity[tier].odds
end

local function squadPct(p: any): number
	local v = if type(p.squadPct) == "number" then p.squadPct else 0
	if v <= 1 then
		v *= 100
	end
	return math.floor(v + 0.5)
end

local function companions(p: any): { string }
	local list = {}
	if type(p.companions) == "table" then
		for _, id in p.companions do
			if type(id) == "string" then
				table.insert(list, id)
			end
		end
	end
	return list
end

local function setSquad(list: { string }, joined: string?)
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local res = Ctx.hub("SetCompanions", list)
		busy = false
		if res.ok then
			if joined then
				Feed.toast(Format.fill(Content.Toasts.SquadJoined, Reveal.entryNameFromId(joined)), C.Social, { force = true })
				Audio.Ui("SquadEquip")
			else
				Audio.Ui("Equip")
			end
		else
			Audio.Ui("Error")
			Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
		end
		if root then
			Index.render()
		end
	end)
end

local function modelFor(species: string, tier: number, owned: boolean): Model?
	local m = Kit.build(if species == "Trike" then "CompanionTrike" else "CompanionRaptor")
	if not m then
		return nil
	end
	if owned then
		Kit.call("ApplyGhostLook", m, Theme.TiersByIndex[tier], true)
	else
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Theme.Colors.Bark
				d.Material = Enum.Material.SmoothPlastic
				d.Transparency = 0
			end
		end
	end
	return m
end

local function card(parent: Instance, species: string, tier: number, p: any, order: number)
	local id = entryId(species, tier)
	local count = if type(p.index) == "table" and type(p.index[id]) == "number" then p.index[id] else 0
	local owned = count > 0
	local stars = if type(p.stars) == "table" and type(p.stars[id]) == "number" then p.stars[id] else 0
	local look = Theme.TiersByIndex[tier]
	local inSquad = table.find(companions(p), id) ~= nil

	local b = Instance.new("TextButton")
	b.Name = id
	b.Text = ""
	b.AutoButtonColor = owned
	b.LayoutOrder = order
	b.BackgroundColor3 = if owned then C.PanelLight else C.Panel
	b.BorderSizePixel = 0
	b.Size = UDim2.new(1 / 7, -6, 1, 0)
	b.Selectable = owned
	Kit.corner(b, UI.Radius.Card)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = UI.Sizes.IndexCardAspect
	ar.Parent = b
	Kit.stroke(b, if owned then look.Text else C.PanelLight, if selected == id or inSquad then 4 else 3, 0)
	if selected == id then
		Kit.glow(b)
	end

	local view = Instance.new("Frame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 0.56)
	view.Parent = b
	local vf = Kit.viewport(view, modelFor(species, tier, owned), nil, 35)
	if not vf then
		Kit.text(view, if owned then Content.Tiers[tier].Name else Content.Index.Unknown, {
			Size = UDim2.fromScale(0.9, 0.6),
			Position = UDim2.fromScale(0.05, 0.2),
		}, { size = 22, color = if owned then look.Text else C.TextDim })
	elseif not owned then
		Kit.text(view, Content.Index.Unknown, { Size = UDim2.fromScale(0.9, 0.4), Position = UDim2.fromScale(0.05, 0.3) }, {
			size = 20,
			color = C.TextDim,
		})
	end
	if owned then
		Kit.text(b, Reveal.entryName(species, tier), { Size = UDim2.new(1, -6, 0.13, 0), Position = UDim2.new(0, 3, 0.56, 0) }, {
			size = 14,
			color = look.Text,
		})
		Kit.text(b, Format.fill(Content.Index.CaughtCount, count), {
			Size = UDim2.new(1, -6, 0.11, 0),
			Position = UDim2.new(0, 3, 0.69, 0),
		}, { size = 12, body = true, color = C.TextDim })
		local pipRow = Instance.new("Frame")
		pipRow.BackgroundTransparency = 1
		pipRow.Size = UDim2.new(1, 0, 0.13, 0)
		pipRow.Position = UDim2.fromScale(0, 0.83)
		pipRow.Parent = b
		Kit.list(pipRow, 4, true)
		for i = 1, 3 do
			local pip = Instance.new("Frame")
			pip.LayoutOrder = i
			pip.Size = UDim2.fromOffset(UI.Sizes.MedalPip, UI.Sizes.MedalPip)
			pip.BackgroundColor3 = if stars >= i then Theme.MedalOrder[i] else C.Panel
			pip.BorderSizePixel = 0
			Kit.round(pip)
			Kit.stroke(pip, C.TextStroke, 1.5, 0.2)
			pip.Parent = pipRow
		end
	else
		Kit.text(b, Format.fill(Content.Index.Odds, Format.odds(odds(species, tier))), {
			Size = UDim2.new(1, -6, 0.16, 0),
			Position = UDim2.new(0, 3, 0.7, 0),
		}, { size = 13, body = true, color = C.TextDim })
	end
	b.Activated:Connect(function()
		if not owned then
			return
		end
		Audio.Ui("Tap")
		Ctx.input()
		selected = if selected == id then nil else id
		tapHintShown = true
		Index.render()
	end)
	b.Parent = parent
end

function Index.render()
	local r = root
	if not r then
		return
	end
	for _, ch in r:GetChildren() do
		if ch.Name ~= "Close" and not ch:IsA("UICorner") and not ch:IsA("UIStroke") then
			ch:Destroy()
		end
	end
	local p: any = Ctx.profile or {}
	local owned = 0
	if type(p.index) == "table" then
		for _, c in p.index do
			if type(c) == "number" and c > 0 then
				owned += 1
			end
		end
	end

	-- header
	Kit.text(r, Content.Index.Title, {
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(0.4, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = UI.TextSize.Title, color = C.Accent })
	Kit.text(
		r,
		Format.fill(Content.Index.Count, owned, 14) .. "  ·  " .. Format.fill(Content.Index.SquadBonus, squadPct(p)),
		{
			Position = UDim2.new(0.4, 0, 0, 12),
			Size = UDim2.new(0.6, -76, 0, 32),
			TextXAlignment = Enum.TextXAlignment.Left,
		},
		{ size = 22 }
	)

	-- grid
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.new(0, 12, 0, 56)
	grid.Size = UDim2.new(1, -24, 1, -56 - 112)
	grid.Parent = r
	for row, species in Config.SpeciesOrder do
		local rowFrame = Instance.new("Frame")
		rowFrame.BackgroundTransparency = 1
		rowFrame.Position = UDim2.fromScale(0, (row - 1) * 0.5)
		rowFrame.Size = UDim2.fromScale(1, 0.5)
		rowFrame.Parent = grid
		local cards = Instance.new("Frame")
		cards.BackgroundTransparency = 1
		cards.Size = UDim2.new(1, 0, 1, -6)
		cards.Parent = rowFrame
		Kit.list(cards, 6, true)
		for tier = 1, 7 do
			card(cards, species, tier, p, tier)
		end
	end

	-- squad strip and actions
	local strip = Instance.new("Frame")
	strip.BackgroundColor3 = C.PanelLight
	strip.BorderSizePixel = 0
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.new(0, 12, 1, -12)
	strip.Size = UDim2.new(1, -24, 0, 96)
	Kit.corner(strip, UI.Radius.Card)
	strip.Parent = r
	local squad = companions(p)
	Kit.text(strip, Content.Index.SquadTitle, {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(0.3, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = 18, color = C.Social })
	for i = 1, Config.Index.MaxCompanions do
		local id = squad[i]
		local slot = Instance.new("Frame")
		slot.BackgroundColor3 = C.Panel
		slot.BorderSizePixel = 0
		slot.Position = UDim2.new((i - 1) * 0.2, 10, 0, 32)
		slot.Size = UDim2.new(0.2, -8, 0, 54)
		Kit.corner(slot, 10)
		slot.Parent = strip
		if id then
			local _, tier = parse(id)
			local look = Theme.TiersByIndex[tier or 1]
			Kit.stroke(slot, look.Text, 2, 0)
			Kit.text(slot, Reveal.entryNameFromId(id), { Size = UDim2.new(1, -8, 0.5, 0), Position = UDim2.fromOffset(4, 4) }, {
				size = 15,
				color = look.Text,
			})
			local pct = Config.Rarity[tier or 1].companionPct
				+ (if type(p.stars) == "table" and type(p.stars[id]) == "number" then p.stars[id] else 0) * Config.Index.StarCompanionPct
			Kit.text(slot, Format.fill(Content.Index.CompanionPct, pct), {
				Size = UDim2.new(1, -8, 0.4, 0),
				Position = UDim2.new(0, 4, 0.52, 0),
			}, { size = 13, body = true, color = C.TextDim })
		else
			Kit.text(slot, "+", { Size = UDim2.fromScale(0.5, 0.7), Position = UDim2.fromScale(0.25, 0.15) }, {
				size = 26,
				color = C.TextDim,
			})
		end
	end

	-- right side: help or the selected entry's action
	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.new(0.6, 6, 0, 6)
	right.Size = UDim2.new(0.4, -16, 1, -12)
	right.Parent = strip
	local sel = selected
	if sel and type(p.index) == "table" and (p.index[sel] or 0) > 0 then
		local count = p.index[sel]
		local stars = if type(p.stars) == "table" and type(p.stars[sel]) == "number" then p.stars[sel] else 0
		local nextStar = Config.Index.StarThresholds[math.min(stars + 1, 3)]
		Kit.text(right, Reveal.entryNameFromId(sel) .. (if stars < 3 then "  " .. Format.fill(Content.Index.StarProgress, count, nextStar) else ""), {
			Size = UDim2.new(1, 0, 0, 22),
		}, { size = 15, body = true })
		local inSquad = table.find(squad, sel)
		if inSquad then
			Kit.button(right, Content.Buttons.RemoveFromSquad, function()
				local list = table.clone(squad)
				table.remove(list, inSquad)
				selected = nil
				setSquad(list, nil)
			end, "Dark", {
				Position = UDim2.fromOffset(0, 28),
				Size = UDim2.new(1, 0, 0, UI.Sizes.MinTouch + 8),
			})
		else
			Kit.button(right, Content.Buttons.AddToSquad, function()
				if #squad >= Config.Index.MaxCompanions then
					Audio.Ui("Error")
					Feed.toast(Content.Index.SquadFull, C.Danger, { force = true })
					return
				end
				local list = table.clone(squad)
				table.insert(list, sel)
				setSquad(list, sel)
			end, "Social", {
				Position = UDim2.fromOffset(0, 28),
				Size = UDim2.new(1, 0, 0, UI.Sizes.MinTouch + 8),
			})
		end
	else
		local hint = if not tapHintShown and Ctx.gamesPlayed() <= 1
			then Content.Onboarding.Hub1IndexTap
			elseif #squad == 0 then Content.Index.SquadEmpty
			else Content.Index.SquadHelp
		Kit.text(right, hint, { Size = UDim2.fromScale(1, 1) }, {
			size = 18,
			color = if not tapHintShown and Ctx.gamesPlayed() <= 1 then C.Accent else C.TextDim,
		})
	end
end

function Index.open()
	local s = getScreen()
	Index.close()
	Ctx.panelOpen = true
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Selectable = false
	backdrop.Parent = s
	local r = Kit.panel(backdrop, {
		Name = "IndexPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.88, 0.86),
		BackgroundTransparency = 0.04,
		Active = true,
	})
	root = r
	local close = Kit.button(r, Content.Buttons.Close, Index.close, "Dark", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(110, UI.Sizes.MinTouch),
	})
	Index.render()
	if Ctx.device == "Gamepad" then
		GuiService.SelectedObject = close
	end
	Juice.Pop(r, 0.88)
end

function Index.close()
	local s = screen
	if s then
		local had = s:FindFirstChild("Backdrop") ~= nil
		s:ClearAllChildren()
		if had then
			root = nil
			Ctx.panelOpen = false
			GuiService.SelectedObject = nil
			Ctx.emit("PanelClosed")
		end
	end
	root = nil
end

function Index.isOpen(): boolean
	return root ~= nil
end

Ctx.onProfile(function()
	if root then
		Index.render()
	end
end)

return Index
