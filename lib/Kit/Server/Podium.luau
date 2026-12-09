--!strict
--[[
	Kit.Server.Podium: the round's top 3 standing on a podium at an anchor. They stay until the next show/clear.
	Podium.Start({ anchor = CFrame | BasePart | "PodiumAnchor" (a workspace descendant name, the default),
	               spacing = 6, heights = { 3, 2, 1.2 }, colors = { gold, silver, bronze }?, avatars = true })
		The anchor is the centre of the podium's floor; its LookVector is where the winners face.
		spots = { CFrame } | () -> { CFrame }   OPTIONAL: stand on an existing podium instead of building stands:
		        character root CFrames for 1st, 2nd, 3rd (feet 3 studs lower), e.g. Kit.World.Lobby.PodiumSpots(lobby)
	Podium.show(top: { { id, name, score? } })   rank 1 centre, 2 left, 3 right. Real users (id > 0) get their
		avatar via Players:CreateHumanoidModelFromUserId in task.spawn + pcall (a part-built figure stands in until
		it loads, and stays if it fails). Fakes ALWAYS get the part-built figure.
	Podium.clear()    Podium.current(): { { rank, id } }    Podium.model(): Model?   (workspace.KitPodium)
]]
local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent.Shared.Theme)

local Podium = {}

type Settings = {
	anchor: any?,
	spacing: number?,
	heights: { number }?,
	colors: { Color3 }?,
	avatars: boolean?,
	spots: any?,
}

local S: Settings = {}
local current: { { rank: number, id: number } } = {}
local model: Model? = nil
local generation = 0

function Podium.Start(settings: Settings?)
	S = settings or {}
end

local function anchorCFrame(): CFrame
	local a = S.anchor
	if typeof(a) == "CFrame" then
		return a
	end
	if typeof(a) == "Instance" and a:IsA("BasePart") then
		return a.CFrame
	end
	local name = if type(a) == "string" then a else "PodiumAnchor"
	local found = workspace:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found.CFrame
	end
	return CFrame.new(0, 0, -30)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- A simple blocky figure (6 parts), feet at `base`, colours from the id so each player looks different.
local function figure(parent: Instance, id: number, base: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Figure"
	local rng = Random.new(math.abs(id) + 7)
	local body = Color3.fromHSV(rng:NextNumber(), 0.55, 0.95)
	local skin = Color3.fromRGB(255, 214, 170)
	local legs = Color3.fromHSV(rng:NextNumber(), 0.5, 0.55)
	part(m, "LeftLeg", Vector3.new(0.9, 2, 1), base * CFrame.new(-0.5, 1, 0), legs)
	part(m, "RightLeg", Vector3.new(0.9, 2, 1), base * CFrame.new(0.5, 1, 0), legs)
	local torso = part(m, "Torso", Vector3.new(2, 2, 1), base * CFrame.new(0, 3, 0), body)
	part(m, "LeftArm", Vector3.new(0.9, 2, 1), base * CFrame.new(-1.5, 3.2, 0) * CFrame.Angles(0, 0, math.rad(-25)), body)
	part(m, "RightArm", Vector3.new(0.9, 2, 1), base * CFrame.new(1.5, 3.2, 0) * CFrame.Angles(0, 0, math.rad(25)), body)
	part(m, "Head", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, 4.6, 0), skin)
	m.PrimaryPart = torso
	m.Parent = parent
	return m
end

local function nameTag(adornee: BasePart, text: string, color: Color3)
	local bb = Instance.new("BillboardGui")
	bb.Name = "KitPodiumName"
	bb.Size = UDim2.fromOffset(200, 50)
	bb.StudsOffsetWorldSpace = Vector3.zero
	bb.AlwaysOnTop = false
	bb.MaxDistance = 150
	bb.LightInfluence = 0
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Theme.Font
	tl.TextScaled = true
	tl.TextColor3 = color
	tl.TextStrokeTransparency = 0.2
	tl.Text = text
	tl.Parent = bb
	bb.Adornee = adornee
	bb.Parent = adornee
end

function Podium.clear()
	generation += 1
	table.clear(current)
	local m = model
	if m then
		m:Destroy()
		model = nil
	end
	local stale = workspace:FindFirstChild("KitPodium")
	if stale then
		stale:Destroy()
	end
end

function Podium.show(top: { { id: number, name: string, score: number? } })
	Podium.clear()
	local gen = generation
	local root = Instance.new("Model")
	root.Name = "KitPodium"
	root.Parent = workspace
	local anchor = anchorCFrame()
	local spacing = S.spacing or 6
	local heights = S.heights or { 3, 2, 1.2 }
	local colors = S.colors or { Theme.Colors.Gold, Theme.Colors.Silver, Theme.Colors.Bronze }
	local offsets = { 0, -spacing, spacing }
	local spots: { CFrame }? = nil
	if type(S.spots) == "function" then
		local ok, res = pcall(S.spots)
		if ok and type(res) == "table" and #res >= 3 then
			spots = res
		end
	elseif type(S.spots) == "table" and #S.spots >= 3 then
		spots = S.spots
	end
	for rank = 1, math.min(3, #top) do
		local e = top[rank]
		local base: CFrame
		local fig: Model
		if spots then
			base = spots[rank] * CFrame.new(0, -3, 0)
			fig = figure(root, e.id, base)
		else
			local hgt = heights[rank] or 1
			local standCf = anchor * CFrame.new(offsets[rank], hgt / 2, 0)
			local stand = part(root, "Stand" .. rank, Vector3.new(spacing - 0.5, hgt, spacing - 0.5), standCf, colors[rank], Enum.Material.SmoothPlastic)
			stand.CanCollide = true
			base = anchor * CFrame.new(offsets[rank], hgt, 0)
			fig = figure(root, e.id, base)
		end
		local tag = part(root, "Tag" .. rank, Vector3.new(0.2, 0.2, 0.2), base * CFrame.new(0, 7, 0), colors[rank])
		tag.Transparency = 1
		nameTag(tag, "#" .. rank .. "  " .. e.name, colors[rank])
		table.insert(current, { rank = rank, id = e.id })
		if e.id > 0 and S.avatars ~= false then
			task.spawn(function()
				local ok, av = pcall(function()
					return Players:CreateHumanoidModelFromUserId(e.id)
				end)
				if not ok or not av or gen ~= generation or not root.Parent then
					if ok and av then
						av:Destroy()
					end
					return
				end
				local avatar = av :: Model
				for _, d in avatar:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
					elseif d:IsA("Script") or d:IsA("LocalScript") then
						d:Destroy()
					end
				end
				local hum = avatar:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
				local boxCf, size = avatar:GetBoundingBox()
				local pivotToBox = avatar:GetPivot():ToObjectSpace(boxCf)
				avatar.Name = "Avatar"
				avatar:PivotTo(base * CFrame.new(0, size.Y / 2, 0) * pivotToBox:Inverse())
				avatar.Parent = root
				fig:Destroy()
			end)
		end
	end
	model = root
end

function Podium.current(): { { rank: number, id: number } }
	return table.clone(current)
end

function Podium.model(): Model?
	return model
end

return Podium
