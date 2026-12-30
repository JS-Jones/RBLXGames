--!strict
--[[
	Avatar: Spud + chair + fork and the cakes, drawn from the fork simulation's RenderState (ui-engineer). A small
	interface over the world-builder's Models (Models.Rig, Models.Cake) so swapping looks never touches the loop.
	If Models can't load, clean part stand-ins take their place behind the same interface.

	Avatar.new(parent): Avatar
	Avatar.update(av, rs, fx)    rs = Sim.render(sim); fx = { shake: Vector3?, dip: number?, sink: number?,
	                             wobble: number? (radians added to the fork) } (visual only)
	Avatar.face(av, name)        a Theme.Spud.Faces name; only applied when it changes
	Avatar.look(av, worldDir)    Spud's pupils toward a world direction
	Avatar.flash(av)             the fork's tip flash
	Avatar.cakeModel(av, i): Model?   the i-th cake's model (Fx animates eats and splats)
	Avatar.rebuild(av)           rebuild everything (the mesh packs arrived)
	Avatar.ForkDepth             extra depth (toward the camera) for the drawn fork, so the shaft passes in front
	                             of Spud's face when he aims up (visual only; the sim is 2D)
	Fields: rig (Model), source ("mesh" | "fallback" | "standin")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plane = require(script.Parent.Plane)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local okModels, Models = pcall(function(): any
	return require(Shared:WaitForChild("Models", 5) :: any)
end)
if not okModels then
	warn("[Avatar] Models unavailable, using stand-ins: " .. tostring(Models))
	Models = nil
end

local Avatar = {}

Avatar.ForkDepth = 0.6
local CAKE_KINDS = { "Sponge", "Choc", "Roll", "Cupcake", "Mouldy" }

export type Avatar = { [string]: any }

local function standinPart(parent: Instance, name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function buildStandin(): Model
	local m = Instance.new("Model")
	m.Name = "SpudRig"
	local C = Theme.Colors
	local root = standinPart(m, "Root", Vector3.new(0.2, 0.2, 0.2), C.Ink)
	root.Transparency = 1
	m.PrimaryPart = root
	standinPart(m, "Seat", Vector3.new(3.4, 0.8, 3.2), Theme.Chair.Seat)
	standinPart(m, "Back", Vector3.new(3, 3.2, 0.6), Theme.Chair.Seat)
	standinPart(m, "WheelL", Vector3.new(1, 1, 1), Theme.Chair.Casters, Enum.PartType.Ball)
	standinPart(m, "WheelR", Vector3.new(1, 1, 1), Theme.Chair.Casters, Enum.PartType.Ball)
	standinPart(m, "Body", Vector3.new(3, 3.6, 2.6), Theme.Spud.Skins.Classic.Color, Enum.PartType.Ball)
	standinPart(m, "Shaft", Vector3.new(1, 0.5, 0.5), Theme.Fork.Steel)
	standinPart(m, "Head", Vector3.new(0.6, 1.6, 0.4), Theme.Fork.Steel)
	return m
end

local function poseStandin(m: Model, cx: number, cy: number, ang: number, len: number, aim: number, z: number)
	local base = CFrame.new(Plane.point(cx, cy, 0)) * CFrame.Angles(0, 0, ang)
	local function at(name: string, cf: CFrame)
		local p = m:FindFirstChild(name) :: BasePart?
		if p then
			p.CFrame = cf
		end
	end
	at("Root", base)
	at("Seat", base * CFrame.new(0, -1.3, 0))
	at("Back", base * CFrame.new(0, 0.6, 1.4))
	at("WheelL", base * CFrame.new(-1, -2.4, 0))
	at("WheelR", base * CFrame.new(1, -2.4, 0))
	at("Body", base * CFrame.new(0, 0.3, 0))
	local dir = CFrame.new(Plane.point(cx, cy, z)) * CFrame.Angles(0, 0, aim)
	local shaft = m:FindFirstChild("Shaft") :: BasePart?
	if shaft then
		shaft.Size = Vector3.new(math.max(len - 0.6, 0.2), 0.5, 0.5)
		shaft.CFrame = dir * CFrame.new((len - 0.6) / 2, 0, 0)
	end
	at("Head", dir * CFrame.new(len - 0.3, 0, 0))
end

local function buildRig(av: Avatar)
	if av.rig then
		av.rig:Destroy()
	end
	av.lastFace = nil
	local rig: Model? = nil
	if Models then
		local ok, r = pcall(function()
			return Models.Rig.build({ anchored = true, face = "Determined" })
		end)
		if ok and r then
			rig = r
			-- the fork's plane moves toward the camera (visual only), so the shaft never cuts through Spud's face
			local fork = r:FindFirstChild("Fork") :: Model?
			local froot = fork and fork.PrimaryPart
			local weld = froot and froot:FindFirstChild("RigWeld") :: Weld?
			if weld then
				weld.C0 = weld.C0 * CFrame.new(0, 0, -Avatar.ForkDepth)
			end
			av.source = r:GetAttribute("Source") or "fallback"
		else
			warn("[Avatar] Rig.build failed, using a stand-in: " .. tostring(r))
		end
	end
	if not rig then
		rig = buildStandin()
		av.source = "standin"
	end
	local m = rig :: Model
	m.Parent = av.parent
	av.rig = m
end

local function buildCakes(av: Avatar, n: number)
	for _, c in av.cakes do
		c:Destroy()
	end
	table.clear(av.cakes)
	for i = 1, n do
		local model: Model? = nil
		if Models then
			local ok, r = pcall(function()
				return Models.Cake.build(CAKE_KINDS[(i - 1) % #CAKE_KINDS + 1], { anchored = true })
			end)
			if ok then
				model = r
			end
		end
		if not model then
			local m = Instance.new("Model")
			m.Name = "Cake"
			local body = standinPart(m, "Body", Vector3.new(2.1, 1, 1.4), Theme.Cake.Frosting)
			m.PrimaryPart = body
			model = m
		end
		local mm = model :: Model
		mm.Parent = av.parent
		av.cakes[i] = mm
	end
end

function Avatar.new(parent: Instance): Avatar
	local av: Avatar = { parent = parent, cakes = {}, rig = nil, source = "standin", lastFace = nil, nCakes = 0 }
	buildRig(av)
	if Models and Models.Mesh and Models.Mesh.changed then
		Models.Mesh.changed.Event:Connect(function()
			-- rebuild once the frame settles, so several packs arriving together cost one rebuild
			if av.rebuildQueued then
				return
			end
			av.rebuildQueued = true
			task.delay(0.2, function()
				av.rebuildQueued = false
				Avatar.rebuild(av)
			end)
		end)
	end
	return av
end

function Avatar.rebuild(av: Avatar)
	buildRig(av)
	buildCakes(av, av.nCakes)
end

local CAKE_Y = 0.5

function Avatar.update(av: Avatar, rs: any, fx: { [string]: any }?)
	local f = fx or {}
	local rig = av.rig
	if not rig or not rig.Parent then
		buildRig(av)
		rig = av.rig
	end
	local shake: Vector3 = f.shake or Vector3.zero
	local cx, cy = rs.chairX + shake.X, rs.chairY + shake.Y + (f.dip or 0)
	local ang = Plane.chairAngle(rs.chairCos, rs.chairSin)
	local dx, dy = rs.tipX - rs.chairX, rs.tipY - rs.chairY
	local len = math.sqrt(dx * dx + dy * dy) + (f.sink or 0)
	local aim = Plane.dirAngle(dx, dy) + (f.wobble or 0)
	if av.source == "standin" then
		poseStandin(rig, cx, cy, ang, len, aim, -1.45 - Avatar.ForkDepth)
	else
		local ok, err = pcall(function()
			Models.Rig.setPose(rig, -cx, cy, ang)
			Models.Rig.setFork(rig, len, aim)
		end)
		if not ok then
			warn("[Avatar] pose failed, switching to a stand-in: " .. tostring(err))
			rig:Destroy()
			av.rig = buildStandin()
			av.rig.Parent = av.parent
			av.source = "standin"
		end
	end
	-- cakes
	local cakes = rs.cakes or {}
	if #cakes ~= av.nCakes then
		av.nCakes = #cakes
		buildCakes(av, #cakes)
	end
	for i, c in cakes do
		local m = av.cakes[i]
		if m and not m:GetAttribute("Animating") then
			local live = c.state == 0
			if live then
				m:PivotTo(CFrame.new(Plane.point(c.x, c.y - CAKE_Y, 0)))
			end
			if m:GetAttribute("Shown") ~= live then
				m:SetAttribute("Shown", live)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						if live then
							local t = d:GetAttribute("ShowT")
							d.LocalTransparencyModifier = 0
							if type(t) == "number" then
								d.Transparency = t
							end
						else
							d:SetAttribute("ShowT", d.Transparency)
							d.LocalTransparencyModifier = 1
						end
					end
				end
			end
		end
	end
end

function Avatar.face(av: Avatar, name: string)
	if av.lastFace == name or av.source == "standin" then
		return
	end
	av.lastFace = name
	pcall(Models.Rig.setFace, av.rig, name, { tween = Theme.Spud.FaceTween })
end

function Avatar.look(av: Avatar, worldDir: Vector3)
	if av.source == "standin" or not av.rig then
		return
	end
	local local_ = av.rig:GetPivot():VectorToObjectSpace(worldDir)
	pcall(Models.Rig.look, av.rig, local_)
end

function Avatar.flash(av: Avatar)
	if av.source ~= "standin" then
		pcall(Models.Rig.flash, av.rig)
	end
end

function Avatar.cakeModel(av: Avatar, i: number): Model?
	return av.cakes[i]
end

return Avatar
