--!strict
--[[
	Lib.Kit.UI.Tags (Kit v2): one compact overhead row of chips per player, drawn by every client from player
	attributes (VIP, prestige level, rank, title ...). Generalised from game 002's Tags. Client only.

	Tags.Start(theme?, chips?, settings?)
		chips = { { attr, text = fn(value, player) -> string?, color = fn(value, player) -> Color3?,
		            bg = Color3?, order? } }   a nil text hides that chip
		default chips: VIP (attribute KitPass_Vip, or KitPass_VIP for a pass keyed "VIP") and prestige "P3" (KitPrestige,
		from 1)
	Tags.defaults(): { chip }   the default chip list (pure; tests)
		settings = { maxDistance = 160, offset = 3.6, alwaysOnTop = true }
	Tags.refresh(player)
]]
local Players = game:GetService("Players")

local HudKit = require(script.Parent.Parent.Parent.HudKit)
local KitTheme = require(script.Parent.Parent.Shared.Theme)

type Map = { [string]: any }

local Tags = {}

local theme: Map = KitTheme.merge()
local chips: { Map } = {}
local S: Map = { maxDistance = 160, offset = 3.6, alwaysOnTop = true }

local function defaults(): { Map }
	local C = theme.Colors
	-- the VIP chip under both pass-key spellings Kit.Robux may set (KitPass_<Key>): "Vip" and "VIP"
	local function vip(attr: string): Map
		return {
			attr = attr,
			order = 1,
			bg = C.Gold,
			text = function(v: any): string?
				return if v == true then "VIP" else nil
			end,
			color = function(): Color3
				return C.PanelDark
			end,
		}
	end
	return {
		vip("KitPass_Vip"),
		vip("KitPass_VIP"),
		{
			attr = "KitPrestige",
			order = 2,
			text = function(v: any): string?
				local n = tonumber(v) or 0
				return if n >= 1 then "P" .. tostring(n) else nil
			end,
			color = function(v: any): Color3
				local n = tonumber(v) or 0
				local list = { C.Accent2, C.Good, C.Gold, C.Bad }
				return list[math.clamp(n, 1, #list)]
			end,
		},
	}
end

function Tags.defaults(): { Map }
	return defaults()
end

local function chip(parent: Instance, name: string, text: string, bg: Color3, fg: Color3, order: number)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.LayoutOrder = order
	l.Size = UDim2.new(0, 30, 1, 0)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.BackgroundColor3 = bg
	l.BackgroundTransparency = 0.1
	l.Text = text
	l.Font = theme.Font
	l.TextSize = 20
	l.TextColor3 = fg
	l.TextStrokeTransparency = 0.4
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = l
	HudKit.corner(l, 8)
	l.Parent = parent
end

function Tags.refresh(plr: Player)
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("KitTag")
	if old then
		old:Destroy()
	end
	local shown = {}
	for _, c in chips do
		local v = plr:GetAttribute(c.attr)
		local ok, text = pcall(c.text, v, plr)
		if ok and type(text) == "string" and text ~= "" then
			table.insert(shown, { c = c, text = text, v = v })
		end
	end
	if #shown == 0 then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "KitTag"
	bb.Size = UDim2.fromOffset(260, 26)
	bb.StudsOffset = Vector3.new(0, S.offset, 0)
	bb.MaxDistance = S.maxDistance
	bb.LightInfluence = 0
	bb.AlwaysOnTop = S.alwaysOnTop
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = bb
	local l = HudKit.list(row, 4, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	for i, e in shown do
		local okC, fg = pcall(e.c.color or function()
			return theme.Colors.Text
		end, e.v, plr)
		chip(row, e.c.attr, e.text, e.c.bg or theme.Colors.PanelDark, if okC and typeof(fg) == "Color3" then fg else theme.Colors.Text, e.c.order or i)
	end
	bb.Parent = head
end

local function watch(plr: Player)
	for _, c in chips do
		plr:GetAttributeChangedSignal(c.attr):Connect(function()
			Tags.refresh(plr)
		end)
	end
	plr.CharacterAdded:Connect(function(char: Model)
		char:WaitForChild("Head", 10)
		Tags.refresh(plr)
	end)
	if plr.Character then
		task.spawn(Tags.refresh, plr)
	end
end

function Tags.Start(t: Map?, list: { Map }?, settings: Map?)
	theme = KitTheme.merge(t)
	chips = list or defaults()
	for k, v in settings or {} do
		S[k] = v
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return Tags
