--!strict
--[[
	Picker: the tiny level picker (ui-engineer). Tapping the level's luggage tag drops a paper strip under it: one row
	per level with its name (Content.Levels), a padlock while it's closed, and the medals earned (Served, Tidy,
	Steady Hand, the sneaky stamp). It hangs from the top-left tag, never near GRAB, and closes itself on a load.

	Picker.new(tag: GuiObject, count, load: (n) -> boolean, cast?): Picker   cast = { list: { id }, can: (id) -> boolean, set: (id) -> boolean }
	picker:SetProgress(progress)    App.progress = { unlocked, levels = { ["n"] = { served, tidy, steady, sneaky } } }
	picker:SetCurrent(n)
	picker:Toggle() / picker:Close()   picker.open: boolean
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local Picker = {}
Picker.__index = Picker

local C = Theme.Colors or {}
local PAPER: Color3 = C.Paper or Color3.fromRGB(244, 234, 212)
local INK: Color3 = C.Ink or Color3.fromRGB(28, 26, 32)
local BRASS: Color3 = C.Brass or Color3.fromRGB(190, 140, 64)
local NAVY: Color3 = C.Navy or Color3.fromRGB(40, 52, 78)
local UI = Theme.UI or {}

-- medal key, Content.Medals key, colour
local MEDALS = {
	{ "served", "Served", C.CakePink or Color3.fromRGB(240, 170, 180) },
	{ "tidy", "Tidy", C.TileTeal or Color3.fromRGB(70, 150, 150) },
	{ "steady", "Steady", BRASS },
	{ "sneaky", "Sneaky", C.Cherry or Color3.fromRGB(190, 40, 50) },
}

local ROW = 46

export type Picker = typeof(setmetatable({} :: {
	panel: Frame,
	rows: { { button: TextButton, name: TextLabel, lock: Frame, num: TextLabel, dots: { Frame }, note: TextLabel } },
	progress: any,
	current: number,
	open: boolean,
	load: (number) -> boolean,
	who: { { id: string, button: TextButton, label: TextLabel } },
	cast: any,
	character: string,
	page: Frame?,
	pageText: any,
}, Picker))

local function corner(p: GuiObject, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = p
end

local function stroke(p: GuiObject, t: number, transp: number?)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = t
	s.Transparency = transp or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function text(parent: Instance, font: Enum.Font, t: string, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font
	l.Text = t
	l.TextColor3 = INK
	l.TextScaled = true
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	return l
end

function Picker.new(tag: GuiObject, count: number, load: (number) -> boolean, cast: any?): Picker
	local panel = Instance.new("Frame")
	panel.Name = "Picker"
	panel.BackgroundColor3 = PAPER
	panel.Position = UDim2.new(0, 0, 1, 6)
	-- more than four levels: two columns, so the list fits a phone held sideways
	local cols = if count > 4 then 2 else 1
	local per = math.ceil(count / cols)
	local who: { string } = if cast and #cast.list > 1 then cast.list else {}
	panel.Size = UDim2.fromOffset(264 * cols + 6, 30 + per * (ROW + 4) + 6 + math.ceil(#who / 3) * (ROW + 4))
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = tag
	corner(panel, UDim.new(0, UI.Radius or 10))
	stroke(panel, 2)
	local title = text(panel, UI.FontLabel or Enum.Font.SpecialElite, Content.LevelSelect.Title, 20)
	title.Position = UDim2.fromOffset(10, 4)
	title.Size = UDim2.new(1, -20, 0, 24)
	title.ZIndex = 21
	local self = setmetatable({ panel = panel, rows = {}, who = {}, cast = cast, character = "Mortimer", progress = { unlocked = 1, levels = {} }, current = 1, open = false, load = load }, Picker)
	for n = 1, count do
		local b = Instance.new("TextButton")
		b.Name = "Level" .. n
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = PAPER
		b.Position = UDim2.fromOffset(6 + 264 * ((n - 1) // per), 30 + ((n - 1) % per) * (ROW + 4))
		b.Size = UDim2.fromOffset(258, ROW)
		b.ZIndex = 21
		b.Parent = panel
		corner(b, UDim.new(0, 8))
		stroke(b, 1.5, 0.4)
		local num = text(b, UI.Font or Enum.Font.PermanentMarker, tostring(n), 24)
		num.Position = UDim2.fromOffset(4, 6)
		num.Size = UDim2.fromOffset(26, ROW - 12)
		num.ZIndex = 22
		-- a padlock drawn from a body and a shackle
		local lock = Instance.new("Frame")
		lock.BackgroundTransparency = 1
		lock.Position = UDim2.fromOffset(6, 8)
		lock.Size = UDim2.fromOffset(22, ROW - 16)
		lock.ZIndex = 22
		lock.Parent = b
		local shackle = Instance.new("Frame")
		shackle.BackgroundTransparency = 1
		shackle.AnchorPoint = Vector2.new(0.5, 0)
		shackle.Position = UDim2.fromScale(0.5, 0)
		shackle.Size = UDim2.fromOffset(12, 14)
		shackle.ZIndex = 22
		shackle.Parent = lock
		corner(shackle, UDim.new(1, 0))
		stroke(shackle, 3)
		local lbody = Instance.new("Frame")
		lbody.BackgroundColor3 = NAVY
		lbody.AnchorPoint = Vector2.new(0.5, 1)
		lbody.Position = UDim2.fromScale(0.5, 1)
		lbody.Size = UDim2.fromOffset(20, 15)
		lbody.ZIndex = 23
		lbody.Parent = lock
		corner(lbody, UDim.new(0, 3))
		local name = text(b, UI.FontBody or Enum.Font.PatrickHand, (Content.Levels[n] or {}).Name or "", 24)
		name.Position = UDim2.fromOffset(34, 4)
		name.Size = UDim2.new(1, -34 - 4 * 24 - 8, 1, -8)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.ZIndex = 22
		local dots = {}
		for i, m in MEDALS do
			local d = Instance.new("Frame")
			d.Name = m[1]
			d.AnchorPoint = Vector2.new(1, 0.5)
			d.Position = UDim2.new(1, -6 - (4 - i) * 24, 0.5, 0)
			d.Size = UDim2.fromOffset(20, 20)
			d.BackgroundColor3 = m[3]
			d.ZIndex = 22
			d.Parent = b
			corner(d, UDim.new(1, 0))
			stroke(d, 1.5)
			local initial = text(d, UI.FontLabel or Enum.Font.SpecialElite, string.sub(Content.Medals[m[2]].Name, 1, 1), 14)
			initial.Size = UDim2.fromScale(1, 1)
			initial.ZIndex = 23
			table.insert(dots, d)
		end
		local note = text(b, UI.FontBody or Enum.Font.PatrickHand, "", 18)
		note.AnchorPoint = Vector2.new(1, 0)
		note.Position = UDim2.new(1, -6, 0, 6)
		note.Size = UDim2.new(0.5, 0, 1, -12)
		note.TextXAlignment = Enum.TextXAlignment.Right
		note.TextTransparency = 0.3
		note.ZIndex = 22
		b.Activated:Connect(function()
			if n <= self.progress.unlocked and self.load(n) then
				self:Close()
			end
		end)
		table.insert(self.rows, { button = b, name = name, lock = lock, num = num, dots = dots, note = note })
	end
	-- the top ten: a page over the list, opened from the title row
	local bb = Instance.new("TextButton")
	bb.Name = "BoardButton"
	bb.Text = ""
	bb.BackgroundColor3 = PAPER
	bb.AnchorPoint = Vector2.new(1, 0)
	bb.Position = UDim2.new(1, -6, 0, 3)
	bb.Size = UDim2.fromOffset(120, 25)
	bb.ZIndex = 21
	bb.Parent = panel
	corner(bb, UDim.new(0, 6))
	stroke(bb, 1.5, 0.4)
	local bt = text(bb, UI.FontBody or Enum.Font.PatrickHand, Content.Board.Title, 18)
	bt.Size = UDim2.new(1, -8, 1, -4)
	bt.Position = UDim2.fromOffset(4, 2)
	bt.ZIndex = 22
	title.Size = UDim2.new(1, -144, 0, 24)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local page = Instance.new("Frame")
	page.Name = "Board"
	page.BackgroundColor3 = PAPER
	page.Position = UDim2.fromOffset(4, 30)
	page.Size = UDim2.new(1, -8, 1, -34)
	page.Visible = false
	page.ZIndex = 30
	page.Parent = panel
	corner(page, UDim.new(0, 8))
	local body = text(page, UI.FontBody or Enum.Font.PatrickHand, "", 22)
	body.Name = "Rows"
	body.Position = UDim2.fromOffset(8, 4)
	body.Size = UDim2.new(1, -16, 1, -8)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.ZIndex = 31
	self.page = page
	self.pageText = body
	bb.Activated:Connect(function()
		page.Visible = not page.Visible
		bt.Text = if page.Visible then Content.LevelSelect.Title else Content.Board.Title
		self:Refresh()
	end)
	-- who sits in the chair: one button per character under the levels
	for i, id in who do
		local b = Instance.new("TextButton")
		b.Name = "Who" .. id
		b.Text = ""
		b.BackgroundColor3 = PAPER
		-- three to a row
		local w = math.floor((264 * cols - 6) / math.min(3, #who))
		b.Position = UDim2.fromOffset(6 + ((i - 1) % 3) * w, 30 + (per + (i - 1) // 3) * (ROW + 4))
		b.Size = UDim2.fromOffset(w - 6, ROW)
		b.ZIndex = 21
		b.Parent = panel
		corner(b, UDim.new(0, 8))
		stroke(b, 1.5, 0.4)
		local t = text(b, UI.FontBody or Enum.Font.PatrickHand, "", 22)
		t.Size = UDim2.new(1, -12, 1, -8)
		t.Position = UDim2.fromOffset(6, 4)
		t.ZIndex = 22
		b.Activated:Connect(function()
			if cast.set(id) then
				self:Close()
			end
		end)
		table.insert(self.who, { id = id, button = b, label = t })
	end
	self:Refresh()
	return self
end

-- The board's text from its rows (pure; tests call it): rows = { { rank, name, score } }.
function Picker.BoardText(rows: any, mine: number): string
	local out = { Content.Board.Sub }
	for _, r in if type(rows) == "table" then rows else {} do
		table.insert(out, string.format(Content.Board.Row, r.rank or 0, tostring(r.name), r.score or 0))
	end
	if #out == 1 then
		table.insert(out, Content.Board.Empty)
	end
	if mine > 0 then
		table.insert(out, string.format(Content.Board.You, mine))
	end
	return table.concat(out, "\n")
end

local function myPulls(p: any, count: number): number
	local sum = 0
	for n = 1, count do
		local l = (p.levels or {})[tostring(n)]
		if not (l and l.served and type(l.bestPulls) == "number" and l.bestPulls >= 0) then
			return 0
		end
		sum += l.bestPulls
	end
	return math.max(1, sum)
end

function Picker.Refresh(self: Picker)
	if self.page and self.page.Visible then
		local ks = game:GetService("ReplicatedStorage"):FindFirstChild("KitState")
		local v = ks and ks:FindFirstChild("Board_Pulls")
		local ok, rows = pcall(function()
			return game:GetService("HttpService"):JSONDecode((v :: StringValue).Value)
		end)
		self.pageText.Text = Picker.BoardText(if ok then rows else {}, myPulls(self.progress, #self.rows))
	end
	for _, w in self.who do
		local can = self.cast.can(w.id)
		local c = (Content.Cast :: any)[w.id]
		w.label.Text = if can then c.Name else c.Name .. ": " .. c.Unlock
		w.label.TextTransparency = if can then 0 else 0.4
		w.button.AutoButtonColor = can
		w.button.BackgroundColor3 = if w.id == self.character then Color3.new(1, 1, 1) else PAPER
	end
	local unlocked = self.progress.unlocked or 1
	for n, r in self.rows do
		local open = n <= unlocked
		local got = (self.progress.levels or {})[tostring(n)] or {}
		r.lock.Visible = not open
		r.num.Visible = open
		r.name.TextTransparency = if open then 0 else 0.5
		r.button.AutoButtonColor = open
		r.button.BackgroundColor3 = if n == self.current then Color3.new(1, 1, 1) else PAPER
		r.note.Text = if open then "" else string.format(Content.LevelSelect.Locked, n - 1)
		r.note.Visible = not open
		r.name.Size = if open then UDim2.new(1, -34 - 4 * 24 - 8, 1, -8) else UDim2.new(0.5, -34, 1, -8)
		for _, d in r.dots do
			local earned = got[d.Name] == true
			d.Visible = open
			d.BackgroundTransparency = if earned then 0 else 0.85
			local l = d:FindFirstChildOfClass("TextLabel")
			if l then
				l.TextTransparency = if earned then 0 else 0.6
			end
		end
	end
end

function Picker.SetProgress(self: Picker, p: any)
	if type(p) == "table" then
		self.progress = p
		self:Refresh()
	end
end

function Picker.SetCharacter(self: Picker, id: string)
	self.character = id
	self:Refresh()
end

function Picker.SetCurrent(self: Picker, n: number)
	self.current = n
	self:Refresh()
end

function Picker.Toggle(self: Picker)
	if self.open then
		self:Close()
		return
	end
	self.open = true
	self:Refresh()
	self.panel.Visible = true
	local sc = self.panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = self.panel
	-- shrink to fit a small screen (ten levels on a phone)
	local cam = workspace.CurrentCamera
	local room = (if cam then cam.ViewportSize.Y else 720) - self.panel.AbsolutePosition.Y - 8
	local fit = math.clamp(room / self.panel.Size.Y.Offset, 0.6, 1)
	sc.Scale = 0.8 * fit
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
end

function Picker.Close(self: Picker)
	self.open = false
	self.panel.Visible = false
end

return Picker
