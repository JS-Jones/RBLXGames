--!strict
--[[
	Pads (client, Rock Tycoon): tycoon pad feedback (GDD §5.1; style "Tycoon pads"). The server spawns World.Pads.Pad_<id>
	(attributes PadId, Price, Chain); buying is server-side (step-on / BuyPrompt).
	- Affordable glow (client-side, live with KitCoins): the pad's "Top" part turns Neon in its own category colour,
	  pulses (Theme.Pads.Affordable) with a soft light; unaffordable = slate top. The price text goes green / red.
	- Label: the pad's own BillboardGui is recoloured (a TextLabel named "Price"); a pad without one gets a client
	  billboard (name + price, Theme.Pads.Label).
	- New pads pop up (scale-in + Unlock tick); PadBought: a puff of marble cubes, "Rock Tank built!" banner, PadBuy.

	Pads.Start()
	Pads.find(id): Model?     Pads.spot(id): Vector3?   (the guide aims at pads)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any
local Tooltip = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Tooltip")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local C = Theme.Colors
local UI = Theme.UI
local P = Theme.Pads
local LocalPlayer = Players.LocalPlayer

local Pads = {}

type Rec = { model: Model, id: string, top: BasePart?, topColor: Color3?, topMat: Enum.Material?, light: PointLight?, price: TextLabel?, afford: boolean? }
local recs: { [Model]: Rec } = {}
local lastSpot: { [string]: Vector3 } = {}

local function padsFolder(): Instance?
	return Ctx.find("Pads")
end

local function idOf(m: Instance): string
	local id = m:GetAttribute("PadId")
	if type(id) == "string" and id ~= "" then
		return id
	end
	return (string.gsub(m.Name, "^Pad_", ""))
end

function Pads.find(id: string): Model?
	local f = padsFolder()
	local m = f and f:FindFirstChild("Pad_" .. id)
	return if m and m:IsA("Model") then m else nil
end

function Pads.spot(id: string): Vector3?
	local m = Pads.find(id)
	if m then
		return m:GetPivot().Position
	end
	return lastSpot[id]
end

local function padName(id: string): string
	local e = Content.Pads[id]
	return if type(e) == "table" and type(e.Name) == "string" then e.Name else id
end

local function price(m: Model): number
	local v = m:GetAttribute("Price")
	return if type(v) == "number" then v else 0
end

local function coins(): number
	local v = LocalPlayer:GetAttribute("KitCoins")
	return if type(v) == "number" then v else 0
end

local function makeLabel(rec: Rec)
	local m = rec.model
	local existing = m:FindFirstChildWhichIsA("BillboardGui", true)
	if existing then
		local pl = existing:FindFirstChild("Price", true)
		if pl and pl:IsA("TextLabel") then
			rec.price = pl
		end
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "RTPadLabel"
	bb.Size = UDim2.fromOffset(170, 58)
	bb.StudsOffsetWorldSpace = Vector3.new(0, (P.Label and P.Label.Offset) or 3, 0)
	bb.MaxDistance = (P.Label and P.Label.MaxDistance) or 80
	bb.LightInfluence = 0
	bb.Adornee = rec.top or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	local n = Instance.new("TextLabel")
	n.Name = "PadName"
	n.BackgroundTransparency = 1
	n.Size = UDim2.fromScale(1, 0.5)
	n.Font = UI.Font
	n.TextScaled = true
	n.TextColor3 = (P.Label and P.Label.Name) or C.Flash
	n.TextStrokeTransparency = 0
	n.TextStrokeColor3 = (P.Label and P.Label.Stroke) or UI.TextStroke
	n.Text = padName(rec.id)
	n.Parent = bb
	local pl = n:Clone()
	pl.Name = "Price"
	pl.Position = UDim2.fromScale(0, 0.5)
	pl.Text = FallMath.fill(Content.Pads.Price, Format.short(price(m)))
	pl.Parent = bb
	bb.Parent = m
	rec.price = pl
end

-- The (i) beside every pad label (GDD §11: tooltips on every pad that stay until dismissed). A BillboardGui in
-- PlayerGui (world billboards can't take taps); hover on PC, tap on mobile; text = name, Desc, price.
local infoGuis: { [Model]: BillboardGui } = {}
local function makeInfo(rec: Rec)
	local m = rec.model
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local adornee = rec.top or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	if not pg or not adornee then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "RTPadInfo_" .. rec.id
	bb.Size = UDim2.fromOffset(48, 48)
	bb.StudsOffsetWorldSpace = Vector3.new(0, ((P.Label and P.Label.Offset) or 3) + 3.2, 0)
	bb.MaxDistance = 45
	bb.Active = true
	bb.AlwaysOnTop = false
	bb.ResetOnSpawn = false
	bb.Adornee = adornee
	local b = Instance.new("TextButton")
	b.Name = "Info"
	b.Size = UDim2.fromOffset(44, 44)
	b.Position = UDim2.fromOffset(2, 2)
	b.BackgroundColor3 = UI.PanelColor
	b.BackgroundTransparency = 0.1
	b.Font = UI.FontBody
	b.TextScaled = true
	b.TextColor3 = C.Flash
	b.Text = Content.Tooltip.Info
	b.AutoButtonColor = true
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = b
	local st = Instance.new("UIStroke")
	st.Color = C.Gold
	st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	b.Parent = bb
	bb.Parent = pg
	infoGuis[m] = bb
	Tooltip.attach(b, function()
		local e = Content.Pads[rec.id]
		local desc = if type(e) == "table" and type(e.Desc) == "string" then e.Desc else ""
		local F = Ctx.Formula
		if F and type(F.padDesc) == "function" then
			local ok, out = pcall(F.padDesc, rec.id, desc)
			if ok and type(out) == "string" then
				desc = out
			end
		end
		return padName(rec.id), desc .. "\n" .. FallMath.fill(Content.Tooltip.Price, Format.short(price(m)))
	end)
end

local function index(m: Instance)
	if not m:IsA("Model") or recs[m] then
		return
	end
	local top = m:FindFirstChild("Top", true)
	local rec: Rec = { model = m, id = idOf(m), top = if top and top:IsA("BasePart") then top else nil }
	if rec.top then
		rec.topColor = rec.top.Color
		rec.topMat = rec.top.Material
	end
	recs[m] = rec
	lastSpot[rec.id] = m:GetPivot().Position
	makeLabel(rec)
	pcall(makeInfo, rec)
	-- pop in
	local t = rec.top
	if t then
		local size = t.Size
		t.Size = size * 0.3
		TweenService:Create(t, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = size }):Play()
	end
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then
			recs[m] = nil
			local g = infoGuis[m]
			if g then
				infoGuis[m] = nil
				g:Destroy()
			end
		end
	end)
end

local function apply(rec: Rec, afford: boolean)
	local t = rec.top
	local A, U = P.Affordable, P.Unaffordable
	if t then
		if afford then
			t.Material = A.TopMaterial
			t.Color = rec.topColor or C.Buy
			if not rec.light then
				local l = Instance.new("PointLight")
				l.Name = "RTAfford"
				l.Color = rec.topColor or C.Buy
				l.Range = A.LightRange or 8
				l.Brightness = A.LightBrightness or 1
				l.Parent = t
				rec.light = l
			end
		else
			t.Material = U.TopMaterial
			t.Color = U.Top
			if rec.light then
				rec.light:Destroy()
				rec.light = nil
			end
		end
	end
	local pl = rec.price
	if pl then
		pl.TextColor3 = if afford then A.Price else U.Price
		pl.Text = FallMath.fill(Content.Pads.Price, Format.short(price(rec.model)))
	end
	if afford and rec.afford == false then
		Audio.play("Chime", 1.5, 0.3)
		if t then
			local size = t.Size
			t.Size = size * 1.2
			TweenService:Create(t, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = size }):Play()
		end
	end
	rec.afford = afford
end

local function refreshAll()
	local c = coins()
	for _, rec in recs do
		local a = c >= price(rec.model)
		if a ~= rec.afford then
			apply(rec, a)
		end
	end
end

local function pulse()
	local A = P.Affordable
	local k = 0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / (A.PulsePeriod or 1.2))
	for _, rec in recs do
		if rec.afford and rec.top and rec.topColor then
			rec.top.Color = (rec.topColor :: Color3):Lerp(C.Flash, 0.25 * k)
			if rec.light then
				rec.light.Brightness = (A.LightBrightness or 1) * (A.PulseDim + (1 - A.PulseDim) * k)
			end
		end
	end
end

local function bought(p: any)
	if type(p) ~= "table" or type(p.id) ~= "string" then
		return
	end
	local pos = Pads.spot(p.id)
	Audio.play(if Audio.has("PadBuy") then "PadBuy" else "Buy", 1, 0.8)
	Feedback.toast(FallMath.fill(Content.Pads.Bought, padName(p.id)), "good", 2.5)
	if pos then
		local B = P.Buy or {}
		for _ = 1, B.PuffCubes or 8 do
			local q = Instance.new("Part")
			q.Size = Vector3.one * 0.8
			q.Color = B.PuffColor or C.Marble
			q.Material = Enum.Material.SmoothPlastic
			q.CanCollide = false
			q.CanQuery = false
			q.CanTouch = false
			q.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0))
			q.Parent = workspace
			q.AssemblyLinearVelocity = Vector3.new(math.random(-14, 14), math.random(14, 26), math.random(-14, 14))
			TweenService:Create(q, TweenInfo.new(0.8), { Transparency = 1, Size = Vector3.one * 0.3 }):Play()
			Debris:AddItem(q, 0.85)
		end
		pcall(Feedback.float, pos + Vector3.new(0, 4, 0), padName(p.id), C.Gold)
	end
	Feedback.shake(0.15, 0.2)
end

function Pads.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local f = world and world:WaitForChild("Pads", 60)
		if not f then
			return
		end
		for _, m in f:GetChildren() do
			index(m)
		end
		f.ChildAdded:Connect(function(m)
			task.defer(function()
				index(m)
				refreshAll()
				Audio.play("Unlock", 1.2, 0.4)
			end)
		end)
		refreshAll()
	end)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(refreshAll)
	Ctx.on("GE:PadBought", bought)
	RunService.Heartbeat:Connect(pulse)
end

return Pads
