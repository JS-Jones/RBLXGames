--!strict
-- store/scene.luau (world-builder; review round 1 F4): the store-art SHOWCASE. render_map runs it after
-- World.Build() and before the dump:
--   python3 scripts/render_map.py games/002-mega-ball-drop --version N --setup games/002-mega-ball-drop/store/scene.luau
-- It stages workspace.World.Showcase (render only, never in a live server):
--   Avatar  a blocky player on the Treetops rail deck (floor 2), arms up, holding a 3-ball Mega Ball totem
--   Storm   16 Mega Balls (gold Neon / cyan) in one stream from the floor-2 rail down through the Emerald and Golden
--           rings to the bins
--   Jackpot the x1,000 cup lit: Neon gold body, white rim, a spray of gold cubes above it, parked under the stream
-- and points the hero camera (World HeroCamera) at it: a low poster angle from the plaza's front-left.
-- Extra shots: --shot icon:-2,80,-34:-14,77,-53:1024x1024 (the avatar and its totem, close)
-- Text ("MEGA BALL DROP", "x1,000 JACKPOT") is overlaid by store_art.py; the renderer can't draw SurfaceGuis.

local RS = game:GetService("ReplicatedStorage")
local Models: any = require(RS.Shared.Models)
local Theme: any = require(RS.Shared.Theme)
local Layout: any = require(RS.Shared.Layout)
local Config: any = require(RS.Shared.Config)

local C = Theme.Colors
local world = workspace:FindFirstChild("World") :: Model
local old = world:FindFirstChild("Showcase")
if old then
	old:Destroy()
end
local root = Instance.new("Model")
root.Name = "Showcase"
root.Parent = world

local Z = Layout.Board.Z
local ANCH = { anchored = true }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Avatar on the floor-2 deck, facing the plaza, arms up under a 3-ball totem ------------------------------------------
local deckY = Config.Floors[2].Y
local railZ = Layout.RailZ
local ax = -14
local avatar = Instance.new("Model")
avatar.Name = "Avatar"
avatar.Parent = root
local base = CFrame.new(ax, deckY, railZ) * CFrame.Angles(0, math.rad(-12), 0) -- facing +Z (the camera), a little turned
local skin = Color3.fromRGB(255, 205, 150)
local shirt = C.Pink
local pants = C.Cabinet
for _, s in { -0.5, 0.5 } do
	part(avatar, "Leg", Vector3.new(1, 2, 1), base * CFrame.new(s, 1, 0), pants)
end
part(avatar, "Torso", Vector3.new(2, 2, 1), base * CFrame.new(0, 3, 0), shirt)
part(avatar, "Head", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, 4.6, 0), skin)
part(avatar, "Face", Vector3.new(0.7, 0.2, 0.05), base * CFrame.new(0, 4.45, 0.62), C.Backboard) -- the smile
for _, s in { -1, 1 } do
	-- arms straight up beside the head, hands under the bottom ball
	part(avatar, "Arm", Vector3.new(1, 2.4, 1), base * CFrame.new(s * 1.5, 4.9, 0), shirt)
	part(avatar, "Hand", Vector3.new(0.9, 0.6, 0.9), base * CFrame.new(s * 1.4, 6.3, 0), skin)
end
local totem: Model = Models.buildCarryStack(3, 0, ANCH)
totem:PivotTo(base * CFrame.new(0, 5.2 + Theme.Ball.HeadGap, 0))
totem.Parent = avatar

-- The storm: 16 balls in one stream through ring 2 (y 58) and ring 1 (y 34), both at x 0 ---------------------------
local storm = Instance.new("Model")
storm.Name = "Storm"
storm.Parent = root
local gold = C.Gold
local cyan = C.Peg
local d = Theme.Ball.Diameter
local rings = world:FindFirstChild("Machine") and world.Machine:FindFirstChild("Rings")
local ringX = 0
-- keyframes (x, y) of the stream: from the rail under the avatar, through both rings, into the cup
local keys = {
	Vector2.new(ax + 2, deckY + 1), Vector2.new(-6, 66), Vector2.new(0, 58), Vector2.new(4, 48),
	Vector2.new(0, 34), Vector2.new(6, 22), Vector2.new(10, 11),
}
local function along(t: number): Vector2
	local f = t * (#keys - 1)
	local i = math.clamp(math.floor(f) + 1, 1, #keys - 1)
	local u = f - (i - 1)
	return keys[i]:Lerp(keys[i + 1], u)
end
local rng = Random.new(1000)
-- 4 balls sit exactly on the stream through the rings (2 per ring); the other 12 scatter round it like a storm
local spots = {
	{ 0.5, 0, 0 }, { 0.58, 1.5, 0 }, -- through ring 1 (Golden, y 34)
	{ 0.333, 0, 0 }, { 0.27, -1.4, 0 }, -- through ring 2 (Emerald, y 58)
}
for i = 1, 12 do
	local t = (i - 0.5) / 12
	table.insert(spots, { t, rng:NextNumber(-16, 16) * (0.5 + t * 0.6), rng:NextNumber(-3, 3) })
end
for _, sp in spots do
	local p = along(sp[1])
	local x, y = p.X + sp[2], p.Y + sp[3]
	-- gold Neon below the first ring (it threaded one); cyan above it and for a few strays
	local threaded = y < 56 and math.abs(sp[2]) < 10
	local ball = part(storm, "Ball", Vector3.new(d, d, d), CFrame.new(x, y, Z), if threaded then gold else cyan, if threaded then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	ball.Shape = Enum.PartType.Ball
	ball.CastShadow = false
end
if rings then
	for _, k in { 1, 2 } do
		local r = rings:FindFirstChild("Ring_" .. k)
		if r and r:IsA("Model") then
			r:PivotTo(CFrame.new(ringX, Layout.Rings[k].y, Z))
		end
	end
end

-- The lit x1,000 cup under the stream --------------------------------------------------------------------------------
local cupX = 10
local jb = world.Machine:FindFirstChild("JackpotBin")
if jb and jb:IsA("Model") then
	jb:PivotTo(jb:GetPivot() + Vector3.new(cupX - jb:GetPivot().Position.X, 0, 0))
	for _, p in jb:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Wall" or p.Name == "Floor") then
			p.Material = Enum.Material.Neon
			p.Color = gold
		end
	end
end
local spray = Instance.new("Model")
spray.Name = "JackpotSpray"
spray.Parent = root
for i = 1, 14 do
	local a = i / 14 * math.pi * 2
	local r = rng:NextNumber(3, 8)
	local c = part(spray, "Coin", Vector3.new(1, 1, 0.4), CFrame.new(cupX + math.cos(a) * r, 13 + rng:NextNumber(0, 9), Z + 1) * CFrame.Angles(0, 0, a), gold, Enum.Material.Neon)
	c.CastShadow = false
end
part(spray, "Burst", Vector3.new(16, 0.6, 0.6), CFrame.new(cupX, 12, Z + 2.6), C.Flash, Enum.Material.Neon)

-- The poster camera: low from the plaza's front-left, looking up the stream to the avatar
local eye = Vector3.new(-62, 30, 66)
local target = Vector3.new(-4, 46, -58)
world:SetAttribute("HeroCamera", CFrame.lookAt(eye, target))
