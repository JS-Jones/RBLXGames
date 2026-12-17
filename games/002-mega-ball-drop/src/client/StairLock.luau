--!strict
--[[
	StairLock (client, owner 2026-12-17): the stairs above your highest owned floor are see-through and can't be
	climbed. At the landing where your next (locked) floor's flight starts, a glowing gate shows that floor and its price,
	with an "Unlock" prompt (FloorBuy handles it: BuyFloor attribute; can't afford -> the Robux pack prompt).
	Local only: each player sees and collides with THEIR OWN locked stairs (the server still refuses locked decks).
	- Parts of workspace.World.Stairs carry a Floor attribute (treads, landings, turns, bridges); the rest (stringers,
	  rails, balustrades) get the floor whose band their centre is in. Floor > owned: LocalTransparencyModifier 0.75
	  and CanCollide off (restored when bought). The two tall corner columns are left alone.
	- The gate sits across the inner lane at your top deck's landing (where the next flight starts), on both sides.

	StairLock.Start()
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)
local FloorBuy = require(script.Parent.FloorBuy)

local Theme = Ctx.Theme
local C = Theme.Colors
local GW = Ctx.Content.Guide or {}
local LocalPlayer = Players.LocalPlayer

local StairLock = {}

type Rec = { part: BasePart, floor: number, collide: boolean }
local recs: { Rec } = {}
local applied = -1
local gates: { BasePart } = {}
local folder: Folder? = nil

local LOCKED_ALPHA = 0.75

local function deckY(k: number): number
	local f = Ctx.Config.Floors[k]
	return if f then f.Y else 0
end

local function floorOfY(y: number): number
	local n = #Ctx.Config.Floors
	for k = 1, n do
		if y <= deckY(k) + 2.5 then
			return k
		end
	end
	return n
end

local function collect(stairs: Instance)
	table.clear(recs)
	for _, d in stairs:GetDescendants() do
		if d:IsA("BasePart") and d.Size.Y < 60 then -- skip the full-height corner columns
			local a = d:GetAttribute("Floor")
			local k = if type(a) == "number" then a else floorOfY(d.Position.Y)
			table.insert(recs, { part = d, floor = k, collide = d.CanCollide })
		end
	end
end

local function gatePart(cf: CFrame, k: number): BasePart
	local f = folder
	local g = Instance.new("Part")
	g.Name = "StairGate"
	g.Anchored = true
	g.CanCollide = true
	g.CanQuery = true
	g.CanTouch = false
	g.CastShadow = false
	g.Material = Enum.Material.ForceField
	g.Color = C.Gold
	g.Size = Vector3.new(10, 16, 0.6)
	g.CFrame = cf
	g.Parent = f
	-- a neon frame
	for _, x in { -5.1, 5.1 } do
		local post = Instance.new("Part")
		post.Anchored = true
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.CastShadow = false
		post.Material = Enum.Material.Neon
		post.Color = C.Gold
		post.Size = Vector3.new(0.5, 16, 0.8)
		post.CFrame = cf * CFrame.new(x, 0, 0)
		post.Parent = g
	end
	-- the floor and price, on both faces
	local name = string.upper(Ctx.floorName(k))
	local cost = FloorBuy.cost(k)
	local text = string.format(GW.StairsLocked or "%s\n%s Tickets", name, if cost then Ctx.Format.short(cost) else "?")
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.LightInfluence = 0
		sg.PixelsPerStud = 40
		sg.Parent = g
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0)
		l.Position = UDim2.fromScale(0.5, 0.12)
		l.Size = UDim2.fromScale(0.9, 0.35)
		l.Font = Theme.Font or Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = "🔒 " .. text
		l.TextColor3 = C.Flash
		l.TextStrokeTransparency = 0
		l.Parent = sg
	end
	local p = Instance.new("ProximityPrompt")
	p.Name = "StairGatePrompt"
	p.ActionText = GW.StairsPrompt or "Unlock"
	p.ObjectText = name
	p.HoldDuration = 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p:SetAttribute("BuyFloor", k) -- FloorBuy's PromptTriggered buys it (or opens the can't-afford flow)
	p.Parent = g
	return g
end

local function apply(owned: number)
	if owned == applied then
		return
	end
	applied = owned
	for _, r in recs do
		local p = r.part
		if p.Parent then
			local locked = r.floor > owned
			p.LocalTransparencyModifier = if locked then LOCKED_ALPHA else 0
			p.CanCollide = if locked then false else r.collide
		end
	end
	for _, g in gates do
		g:Destroy()
	end
	table.clear(gates)
	local n = #Ctx.Config.Floors
	if owned >= n then
		return
	end
	-- across the inner lane at the top owned deck's landing, where the next floor's flight starts
	local A = Ctx.Layout.Stairs or {}
	local xIn, xDiv = A.XInner or 67, A.XDivider or 77
	local zTop = A.DeckZ1 or -49
	local y = deckY(owned)
	for _, sx in { -1, 1 } do
		local x = sx * (xIn + xDiv) / 2
		table.insert(gates, gatePart(CFrame.new(x, y + 8, zTop + 0.4), owned + 1))
	end
end

local function refresh()
	apply(FloorBuy.owned())
end

function StairLock.Start()
	local f = Instance.new("Folder")
	f.Name = "MBDStairLock"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local stairs = world and world:WaitForChild("Stairs", 60)
		if not stairs then
			return
		end
		collect(stairs)
		refresh()
	end)
	LocalPlayer:GetAttributeChangedSignal("OwnedFloor"):Connect(refresh)
	Ctx.on("State", function()
		if #recs > 0 then
			refresh()
		end
	end)
end

return StairLock
