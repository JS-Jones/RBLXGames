--!strict
--[[
	Lib.Kit.UI.Goals (Kit v2): the GOALS board for Kit.Server.Milestones (client only). One row per track: what to
	do, a progress bar "37 / 50", the reward and a CLAIM that pulses when ready (KitAction ClaimMilestone). The
	server decides and pays. Generalised from game 002's Goals panel.

	Goals.Start(ctx, settings?)   ctx = { client, content, theme, fx, sound? }
		settings = { labels = { [trackId]: string } (e.g. "Play {target} rounds"), button = GuiButton? (gets a badge
		             with the claimable count) }
	Goals.open()   Goals.claimable(): number   Goals.modal
	A prompt with KitAction = "Goals" opens it.
]]
local ProximityPromptService = game:GetService("ProximityPromptService")

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

type Map = { [string]: any }

local Goals = {}
Goals.modal = nil :: Map?

local ctx: Map = {}
local S: Map = {}
local badge: TextLabel? = nil

local function miles(): Map?
	local st = ctx.client.state()
	return if st then st.miles else nil
end

function Goals.claimable(): number
	local m = miles()
	return if m then m.claimable or 0 else 0
end

local function paint()
	local m = Goals.modal
	local data = miles()
	if badge then
		local n = Goals.claimable()
		badge.Visible = n > 0
		badge.Text = tostring(n)
	end
	if not m or not data or not m.isOpen() then
		return
	end
	local C = ctx.theme.Colors
	local words = ctx.content.Milestones
	local list: ScrollingFrame = m.list
	for _, ch in list:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	for i, r in data.rows or {} do
		local row = Widgets.panel(list, { Size = UDim2.new(1, -8, 0, 70), LayoutOrder = i }, true)
		local label = (S.labels and S.labels[r.id]) or Format.itemName({ id = r.id })
		Widgets.text(row, ctx.content.format(label, { target = Format.short(r.target) }), {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -150, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { max = 22 })
		local _, set = HudKit.bar(row, { Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -150, 0, 16) }, if r.claimable then C.Good else C.Accent)
		set(if r.done then 1 elseif r.target > 0 then math.clamp(r.progress / r.target, 0, 1) else 0)
		Widgets.text(row, if r.done then words.Done else ctx.content.format(words.Progress, { progress = Format.short(math.min(r.progress, r.target)), target = Format.short(r.target) }), {
			Position = UDim2.fromOffset(10, 56),
			Size = UDim2.new(1, -150, 0, 14),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextDim,
		}, { body = true, max = 14 })
		if not r.info and not r.done then
			local b = Widgets.button(row, if r.claimable then words.Claim else ctx.content.format(words.Reward, { reward = Format.short(r.reward) }), function()
				if not r.claimable then
					return
				end
				ctx.client.actAsync("ClaimMilestone", r.id, nil, function(res: Map)
					if res.ok then
						if ctx.sound then
							ctx.sound("Claim")
						end
						ctx.fx.toast(ctx.content.format(words.Reward, { reward = Format.short(res.data and res.data.reward or 0) }), "gold")
						ctx.fx.confetti(25)
					end
				end)
			end, if r.claimable then "Good" else "Dark", { Size = UDim2.fromOffset(124, 50), Position = UDim2.new(1, -132, 0, 10) })
			if r.claimable then
				HudKit.pulse(b, C.Good)
			end
		end
	end
end

function Goals.open()
	local m = Goals.modal
	if m then
		m.open()
		paint()
	end
end

function Goals.Start(c: Map, settings: Map?)
	ctx = c
	S = settings or {}
	local m = Widgets.modal("KitGoals", ctx.content.Milestones.Title)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Size = UDim2.fromScale(1, 1)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.Parent = m.body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	m.list = list
	Goals.modal = m
	if S.button then
		local b = Instance.new("TextLabel")
		b.Name = "Badge"
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(1, -4, 0, 4)
		b.Size = UDim2.fromOffset(24, 24)
		b.BackgroundColor3 = ctx.theme.Colors.Bad
		b.TextColor3 = ctx.theme.Colors.Text
		b.Font = ctx.theme.Font
		b.TextSize = 16
		b.Visible = false
		b.ZIndex = (S.button :: GuiObject).ZIndex + 2
		HudKit.corner(b, 12)
		b.Parent = S.button
		badge = b
	end
	ctx.client.on("State", paint)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("KitAction") == "Goals" then
			Goals.open()
		end
	end)
end

return Goals
