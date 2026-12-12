--!strict
--[[
	Lib.Kit.UI.ProgressMap (Kit v2): a slim side map of progress (a tower's floors, an obby's stages, a depth meter):
	ticks with labels, locked steps with their cost, YOU and other players as dots. Generalised from game 002's
	HeightMap. place() is PURE (QA tests it); the rest is client only.

	ProgressMap.place(ticks, value, height, minV?, maxV?): ({ number }, number)
		PURE. ticks = { { value } } (any order); returns each tick's y in px from the TOP of a track `height` px tall
		(the highest value at the top) and the y of `value` (clamped to the track).
	ProgressMap.new(parent, settings, theme?): Map
		settings = { ticks = { { value, label, locked?, cost?, color? } }, min?, max?, width = 72, labelWidth = 110,
		             title = "TOP"?, value = fn(player) -> number (each player's progress; nil = hidden),
		             others = true, hz = 5, onTick = fn(tick)? (clicked / tapped) }
		Map = { frame, setTicks(ticks), refresh(), destroy() }
		Size and position: put map.frame in a HudLayout slot (HudLayout.bind(map.frame, "map", slots)).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local KitTheme = require(script.Parent.Parent.Shared.Theme)

type Map = { [string]: any }

local ProgressMap = {}

function ProgressMap.place(ticks: { Map }, value: number, height: number, minV: number?, maxV: number?): ({ number }, number)
	local lo, hi = minV, maxV
	for _, t in ticks do
		local v = tonumber(t.value) or 0
		lo = if lo == nil then v else math.min(lo, v)
		hi = if hi == nil then v else math.max(hi, v)
	end
	lo, hi = lo or 0, hi or 1
	local span = math.max(1e-6, hi - lo)
	local ys = {}
	for i, t in ticks do
		local f = math.clamp(((tonumber(t.value) or 0) - lo) / span, 0, 1)
		ys[i] = math.floor((1 - f) * height + 0.5)
	end
	local fv = math.clamp(((tonumber(value) or 0) - lo) / span, 0, 1)
	return ys, math.floor((1 - fv) * height + 0.5)
end

function ProgressMap.new(parent: Instance, settings: Map, t: Map?): Map
	local theme = KitTheme.merge(t)
	local C = theme.Colors
	local S = settings
	local width = S.width or 72
	local labelW = S.labelWidth or 110
	local frame = Instance.new("Frame")
	frame.Name = "KitProgressMap"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(0, width + labelW, 0.5, 0)
	frame.Parent = parent
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(1, 0)
	track.Position = UDim2.fromScale(1, 0)
	track.Size = UDim2.new(0, width, 1, 0)
	track.BackgroundColor3 = C.PanelDark
	track.BackgroundTransparency = 0.25
	track.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = track
	if S.title then
		local tl = Instance.new("TextLabel")
		tl.Name = "Title"
		tl.BackgroundTransparency = 1
		tl.AnchorPoint = Vector2.new(1, 1)
		tl.Position = UDim2.new(1, 0, 0, -2)
		tl.Size = UDim2.fromOffset(width, 20)
		tl.Font = theme.Font
		tl.TextSize = 18
		tl.TextColor3 = C.Gold
		tl.Text = S.title
		tl.Parent = frame
	end
	local tickHolder = Instance.new("Folder")
	tickHolder.Name = "Ticks"
	tickHolder.Parent = frame
	local dots: { [Player]: Frame } = {}
	local ticks: { Map } = S.ticks or {}
	local alive = true

	local function drawTicks()
		tickHolder:ClearAllChildren()
		local hgt = math.max(1, track.AbsoluteSize.Y)
		local ys = ProgressMap.place(ticks, 0, hgt, S.min, S.max)
		for i, tk in ticks do
			local bar = Instance.new("TextButton")
			bar.Name = "Tick" .. i
			bar.Text = ""
			bar.AutoButtonColor = false
			bar.AnchorPoint = Vector2.new(1, 0.5)
			bar.Position = UDim2.new(1, -width / 2 + 8, 0, ys[i])
			bar.Size = UDim2.fromOffset(16, 4)
			bar.BackgroundColor3 = if tk.locked then C.TextDim else (tk.color or C.Accent2)
			bar.Parent = tickHolder
			local hit = Instance.new("TextButton")
			hit.Name = "Hit"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.AnchorPoint = Vector2.new(0.5, 0.5)
			hit.Position = UDim2.fromScale(0.5, 0.5)
			hit.Size = UDim2.fromOffset(44, 44)
			hit.Parent = bar
			local lab = Instance.new("TextLabel")
			lab.Name = "Label"
			lab.BackgroundTransparency = 1
			lab.AnchorPoint = Vector2.new(1, 0.5)
			lab.Position = UDim2.new(0, -width / 2 - 4, 0.5, 0)
			lab.Size = UDim2.fromOffset(labelW, 18)
			lab.TextXAlignment = Enum.TextXAlignment.Right
			lab.Font = theme.FontBody
			lab.TextSize = 14
			lab.TextStrokeTransparency = 0.4
			lab.TextColor3 = if tk.locked then C.Gold else C.Text
			lab.Text = if tk.locked and tk.cost then tostring(tk.label or "") .. "  " .. tostring(tk.cost) else tostring(tk.label or "")
			lab.Parent = bar
			if S.onTick then
				hit.Activated:Connect(function()
					S.onTick(tk)
				end)
			end
		end
	end

	local function dotFor(plr: Player): Frame
		local d = dots[plr]
		if d and d.Parent then
			return d
		end
		local me = plr == Players.LocalPlayer
		local f = Instance.new("Frame")
		f.Name = if me then "You" else "Dot_" .. plr.UserId
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = if me then UDim2.fromOffset(24, 24) else UDim2.fromOffset(12, 12)
		f.BackgroundColor3 = if me then C.Gold else C.Accent2
		f.ZIndex = if me then 5 else 3
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = f
		if me then
			local tag = Instance.new("TextLabel")
			tag.BackgroundTransparency = 1
			tag.AnchorPoint = Vector2.new(1, 0.5)
			tag.Position = UDim2.new(0, -4, 0.5, 0)
			tag.Size = UDim2.fromOffset(40, 18)
			tag.Font = theme.Font
			tag.TextSize = 16
			tag.TextColor3 = C.Gold
			tag.TextStrokeTransparency = 0.3
			tag.Text = "YOU"
			tag.Parent = f
		end
		f.Parent = track
		dots[plr] = f
		return f
	end

	local function refresh()
		local hgt = math.max(1, track.AbsoluteSize.Y)
		for _, plr in Players:GetPlayers() do
			local me = plr == Players.LocalPlayer
			local ok, v = pcall(S.value or function()
				return nil
			end, plr)
			if ok and type(v) == "number" and (me or S.others ~= false) then
				local _, y = ProgressMap.place(ticks, v, hgt, S.min, S.max)
				local d = dotFor(plr)
				d.Visible = true
				d.Position = UDim2.new(0.5, if me then 0 else ((plr.UserId % 5) - 2) * 6, 0, y)
			elseif dots[plr] then
				dots[plr].Visible = false
			end
		end
		for plr, d in dots do
			if plr.Parent ~= Players then
				d:Destroy()
				dots[plr] = nil
			end
		end
	end

	track:GetPropertyChangedSignal("AbsoluteSize"):Connect(drawTicks)
	task.defer(drawTicks)
	local acc = 0
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if alive and acc >= 1 / (S.hz or 5) then
			acc = 0
			refresh()
		end
	end)
	return {
		frame = frame,
		setTicks = function(list: { Map })
			ticks = list
			drawTicks()
		end,
		refresh = refresh,
		destroy = function()
			alive = false
			conn:Disconnect()
			frame:Destroy()
		end,
	}
end

return ProgressMap
