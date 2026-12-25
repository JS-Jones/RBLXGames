--!strict
--[[
	View/TagView: one small overhead tag per OTHER bird (contract §13 U4 "Tags"; style.md "NPC Postbirds"): the name
	(white, Ink stroke) and a chip row under it, so you can read who is safe to snatch and who is not:
	  FLEDGLING  SproutGreen  (attr Fledgling): can't snatch or be snatched
	  RUFFLED    SproutGreen  (RuffledUntil): just snatched, safe for 45 s
	  DIZZY      Cheese       (DizzyUntil, or a Postbird's stream state "dizzy")
	  Postbird   PostBlue     NPC Postbirds (Content.Npc.Tag), with their Name attr from workspace.Npcs.<key>
	Your own state is in the HUD chips (UI/Hud), so your bird has no tag. Drawn with BillboardGuis (MaxDistance 160),
	refreshed at 4 Hz, streaming-safe (a bird that isn't streamed in just has no tag).
	TagView.Start()
	TagView.chips(s): { string }     PURE: which chips for { fledgling, ruffled, dizzy, npc } (tests)
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players

local Ctx = require(script.Parent.Parent.UI.Ctx)
local ActorView = require(script.Parent.ActorView)
local Who = require(script.Parent.Who)

local TagView = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local H = Theme.UI.Hud.Chips
local RANGE = 160

local CHIP: { [string]: { bg: Color3, text: Color3, label: string } } = {
	Postbird = { bg = (Theme.Postbird and Theme.Postbird.Tag) or C.PostBlue, text = C.White, label = Content.Npc.Tag },
	Fledgling = { bg = H.Fledgling, text = H.Text, label = Content.Hud.Fledgling },
	Ruffled = { bg = H.Ruffled, text = H.Text, label = Content.Hud.Ruffled },
	Dizzy = { bg = C.Cheese, text = C.Ink, label = Content.Hud.Dizzy },
}

function TagView.chips(s: { [string]: any }): { string }
	local out = {}
	if s.npc then
		table.insert(out, "Postbird")
	end
	if s.fledgling then
		table.insert(out, "Fledgling")
	end
	if s.ruffled then
		table.insert(out, "Ruffled")
	end
	if s.dizzy then
		table.insert(out, "Dizzy")
	end
	return out
end

type Tag = { gui: BillboardGui, name: TextLabel, row: Frame, sig: string }
local tags: { [string]: Tag } = {}

local function build(): Tag
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooTag"
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.MaxDistance = RANGE
	bb.Size = UDim2.fromOffset(200, 46)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	local n = Instance.new("TextLabel")
	n.Name = "Name"
	n.BackgroundTransparency = 1
	n.Size = UDim2.new(1, 0, 0, 22)
	n.Font = Theme.UI.FontBody
	n.TextSize = 18
	n.TextColor3 = Theme.UI.TextOnWorld
	n.TextStrokeColor3 = Theme.UI.TextStroke
	n.TextStrokeTransparency = 0
	n.Parent = bb
	local row = Instance.new("Frame")
	row.Name = "Chips"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 24)
	row.Size = UDim2.new(1, 0, 0, 20)
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Padding = UDim.new(0, 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = row
	row.Parent = bb
	bb.Parent = workspace:FindFirstChild("CooClientFx") or workspace
	return { gui = bb, name = n, row = row, sig = "" }
end

local function chipRow(t: Tag, keys: { string })
	local sig = table.concat(keys, ",")
	if sig == t.sig then
		return
	end
	t.sig = sig
	for _, c in t.row:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	for i, k in keys do
		local spec = CHIP[k]
		local l = Instance.new("TextLabel")
		l.Name = k
		l.LayoutOrder = i
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.new(0, 20, 1, 0)
		l.BackgroundColor3 = spec.bg
		l.Font = Theme.UI.Font
		l.TextSize = 15
		l.Text = spec.label
		l.TextColor3 = spec.text
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = l
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.5, 0)
		cr.Parent = l
		local s = Instance.new("UIStroke")
		s.Color = C.Ink
		s.Thickness = 1.5
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = l
		l.Parent = t.row
	end
end

local function refresh()
	local now = Ctx.now()
	local cam = workspace.CurrentCamera
	local cp = cam and cam.CFrame.Position
	local seen: { [string]: boolean } = {}
	local function show(key: string, name: string, keys: { string }, tower: string)
		local part = Who.part(key)
		local p = part and part.Position
		if not (part and p and cp and (p - cp).Magnitude < RANGE + 20) then
			return
		end
		seen[key] = true
		local t = tags[key]
		if not t then
			t = build()
			tags[key] = t
		end
		local tg = t :: Tag
		tg.gui.Adornee = part
		-- sit above the crate tower, never inside it
		tg.gui.StudsOffset = Vector3.new(0, 3.2 + #tower * ((Ctx.Config.Tower and Ctx.Config.Tower.CrateHeight) or 1.2), 0)
		tg.name.Text = name
		chipRow(tg, keys)
	end
	for _, p in Players:GetPlayers() do
		if p ~= Players.LocalPlayer then
			show("p" .. p.UserId, p.DisplayName, TagView.chips({
				fledgling = p:GetAttribute("Fledgling") == true,
				ruffled = Ctx.num("RuffledUntil", 0, p) > now,
				dizzy = Ctx.num("DizzyUntil", 0, p) > now,
			}), Ctx.str("Tower", p))
		end
	end
	for _, key in ActorView.keys(2) do
		local a = ActorView.get(key)
		local f = workspace:FindFirstChild("Npcs")
		local nf = f and f:FindFirstChild(key)
		local ru = nf and nf:GetAttribute("RuffledUntil")
		local tw = nf and nf:GetAttribute("Tower")
		local dz = nf and nf:GetAttribute("DizzyUntil")
		show(key, Who.name(key), TagView.chips({
			npc = true,
			ruffled = type(ru) == "number" and ru > now,
			dizzy = (a ~= nil and a.state == 2) or (type(dz) == "number" and dz > now),
		}), if type(tw) == "string" then tw else "")
	end
	for key, t in tags do
		if not seen[key] then
			t.gui:Destroy()
			tags[key] = nil
		end
	end
end

local started = false
function TagView.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(refresh)
			if not ok then
				Ctx.warnOnce("TagView", err)
			end
		end
	end)
end

return TagView
