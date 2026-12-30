--!strict
--[[
	Notes: Mum's handwritten notes (ui-engineer; style.md "Handwritten notes", gdd 10).
	- In the world: a NoteCream card on the near wall (z +5) at each course note with a MumLilac Neon pin.
	- On screen: a paper card bottom-centre (420 x 150, phone 340 x 130), rotated -2 degrees, ruled lines, the hand's
	  font; it moves to the top when the chair is in the bottom third, never pauses play, fades after 7 s or on tap.
	- Prologue notes open by themselves when the chair comes within 8 studs, once per generation (unless the
	  player's "Note pop-ups" setting is "Notebook only"). The turn note uses the big variant (Notes.big).

	Notes.Start(app)              world cards for app.course.notes that have text in Content.Notes.Pinned
	Notes.update(app, dt)         proximity opening
	Notes.show(id or { Text, From, Hand }, opts?)   opts { big: boolean?, time: number? }
	Notes.hide()
	Notes.isOpen(): boolean
	Notes.opened: { [string]: boolean }   this generation's opened ids
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plane = require(script.Parent.Plane)
local UiKit = require(script.Parent.UiKit)
local Sound = require(script.Parent.Sound)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local Notes = {}

Notes.opened = {} :: { [string]: boolean }
Notes.Range = 8
local TN = Theme.Note
local card: Frame? = nil
local textLabel: TextLabel? = nil
local smallLabel: TextLabel? = nil
local fromLabel: TextLabel? = nil
local token = 0
local worldFolder: Folder? = nil

local function entry(id: any): any
	if type(id) == "table" then
		return id
	end
	return Content.Notes.Pinned[id]
end

local function small(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500
end

local function build(gui: Instance)
	local U = Theme.UI.NoteCard
	local f = Instance.new("Frame")
	f.Name = "NoteCard"
	f.Visible = false
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -24)
	f.BackgroundColor3 = U.Paper
	f.BorderSizePixel = 0
	f.Rotation = U.Rotation
	f.ZIndex = 6
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = Theme.UI.StrokeColor
	s.Thickness = 2
	s.Parent = f
	for i = 1, 4 do
		local line = Instance.new("Frame")
		line.BackgroundColor3 = U.Lines
		line.BackgroundTransparency = U.LinesTransparency
		line.BorderSizePixel = 0
		line.Size = UDim2.new(0.9, 0, 0, 2)
		line.Position = UDim2.new(0.05, 0, i * 0.2, 0)
		line.ZIndex = 6
		line.Parent = f
	end
	local pin = Instance.new("Frame")
	pin.BackgroundColor3 = TN.Pin
	pin.Size = UDim2.fromOffset(18, 18)
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.new(0.5, 0, 0, 4)
	pin.ZIndex = 7
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(1, 0)
	pc.Parent = pin
	pin.Parent = f
	local t = UiKit.label(f, "", Theme.UI.TextSizes.Note, { Name = "Text", Size = UDim2.new(0.9, 0, 0.62, 0), Position = UDim2.new(0.05, 0, 0.1, 0), ZIndex = 7, TextScaled = true, TextColor3 = U.Text })
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = Theme.UI.TextSizes.Note
	tc.MinTextSize = 14
	tc.Parent = t
	local sm = UiKit.label(f, "", Theme.UI.TextSizes.Small, { Name = "Small", Visible = false, Size = UDim2.new(0.9, 0, 0.2, 0), Position = UDim2.new(0.05, 0, 0.62, 0), ZIndex = 7, TextScaled = true, Font = TN.Hands.Mum })
	local fr = UiKit.label(f, "", Theme.UI.TextSizes.Small, { Name = "From", Size = UDim2.new(0.9, 0, 0.18, 0), Position = UDim2.new(0.05, 0, 0.8, 0), ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Right, Font = TN.Hands.Mum })
	-- a tap anywhere on the card closes it
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 8
	hit.Parent = f
	hit.Activated:Connect(function()
		Notes.hide()
	end)
	card, textLabel, smallLabel, fromLabel = f, t, sm, fr
end

function Notes.show(id: any, opts: { big: boolean?, time: number?, chairLow: boolean? }?)
	local e = entry(id)
	local f, t, sm, fr = card, textLabel, smallLabel, fromLabel
	if not e or not f or not t or not sm or not fr then
		return
	end
	local o = opts or {}
	local U = Theme.UI.NoteCard
	local hand = e.Hand or "Mum"
	local paper = TN.HandPaper[hand] == "OldPaper" and U.OldPaper or U.Paper
	f.BackgroundColor3 = paper
	if o.big then
		f.Size = if small() then UDim2.fromOffset(440, 220) else UDim2.fromOffset(620, 300)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
	else
		local sz = if small() then U.SizePhone else U.Size
		f.Size = UDim2.fromOffset(sz.X, sz.Y)
		if o.chairLow then
			f.AnchorPoint = Vector2.new(0.5, 0)
			f.Position = UDim2.new(0.5, 0, 0, 100)
		else
			f.AnchorPoint = Vector2.new(0.5, 1)
			f.Position = UDim2.new(0.5, 0, 1, -24)
		end
	end
	local shout = e.Shout
	t.Text = if type(shout) == "string" then shout else (e.Text or "")
	t.Font = if type(shout) == "string" then TN.Hands.Shout else (TN.Hands[hand] or TN.Hands.Mum)
	t.Size = if type(e.Small) == "string" then UDim2.new(0.9, 0, 0.5, 0) else UDim2.new(0.9, 0, 0.62, 0)
	sm.Visible = type(e.Small) == "string"
	sm.Text = if type(e.Small) == "string" then e.Small else ""
	fr.Text = if type(e.From) == "string" then "- " .. e.From else ""
	f.Visible = true
	local sc = f:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = f;
	(sc :: UIScale).Scale = 0.2
	TweenService:Create(sc :: UIScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Sound.play("NoteOpen")
	token += 1
	local my = token
	task.delay(o.time or 7, function()
		if token == my then
			Notes.hide()
		end
	end)
end

function Notes.hide()
	token += 1
	if card then
		card.Visible = false
	end
end

function Notes.isOpen(): boolean
	return card ~= nil and (card :: Frame).Visible
end

local function worldCard(folder: Folder, n: any)
	local p = Instance.new("Part")
	p.Name = "Note_" .. tostring(n.id)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = TN.Size
	p.Color = TN.Paper
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = CFrame.new(Plane.point(n.x, n.y, Theme.PlayPlane.NearWall[1])) * CFrame.Angles(0, 0, math.rad(((#tostring(n.id) * 37) % 13) - 6))
	p.Parent = folder
	local pin = Instance.new("Part")
	pin.Name = "Pin"
	pin.Anchored = true
	pin.CanCollide = false
	pin.CanQuery = false
	pin.CanTouch = false
	pin.Shape = Enum.PartType.Ball
	pin.Size = Vector3.new(0.35, 0.35, 0.35)
	pin.Material = Enum.Material.Neon
	pin.Color = TN.Pin
	pin.CFrame = p.CFrame * CFrame.new(0, TN.Size.Y / 2 - 0.2, -0.15)
	pin.Parent = folder
end

function Notes.Start(app: any)
	if app.gui then
		build(app.gui)
	end
	Notes.rebuild(app)
end

function Notes.rebuild(app: any)
	if worldFolder then
		worldFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Notes"
	folder.Parent = app.world
	worldFolder = folder
	table.clear(Notes.opened)
	for _, n in (app.course and app.course.notes) or {} do
		if Content.Notes.Pinned[n.id] and (n.kind ~= "rebirth" or (app.gen or 0) > 0) then
			worldCard(folder, n)
		end
	end
end

function Notes.update(app: any)
	local rs = app.rs
	if not rs or app.phase ~= "Prologue" and app.phase ~= "Climb" then
		return
	end
	if app.settings and app.settings.notePopups == 0 then
		return
	end
	for _, n in (app.course and app.course.notes) or {} do
		if n.kind == "prologue" and not Notes.opened[n.id] and Content.Notes.Pinned[n.id] then
			if (n.x - rs.chairX) ^ 2 + (n.y - rs.chairY) ^ 2 <= Notes.Range * Notes.Range then
				Notes.opened[n.id] = true
				local low = false
				local cam = app.cam
				if cam and cam.st then
					low = rs.chairY < cam.st.y - cam.st.h / 6
				end
				Notes.show(n.id, { chairLow = low })
			end
		end
	end
end

return Notes
