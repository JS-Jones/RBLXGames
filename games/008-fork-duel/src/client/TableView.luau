--!strict
--[[
	TableView: draws one duel table's two forks, the cake and the grip rings from snapshots (ui-engineer).
	Models come from Shared.Models (world-builder: Fork.build / Fork.pose, Cake.build); until they land, simple
	stand-ins of our own are used so nothing ever breaks. Everything is local, anchored and non-colliding.

	TableView.new(tableModel, parent, cfg): View
	TableView.render(view, sample, dt, own?)     sample = Interp.sample(); own = { side, fork } (the predicted fork
	                                              replaces that side's snapshot fork)
	TableView.toWorld(view, x, y, z): Vector3     table space -> world
	TableView.tip(view, side): Vector3            the drawn fork tip (world)
	TableView.grips(view, side, rightShoulder?, leftShoulder?): (right, left)   where each hand holds the fork: the
	                                              point on the handle / shaft nearest that shoulder (world)
	TableView.pivotCF(view, side): CFrame          where the avatar holds the drawn fork (DuelMath.holdPivot)
	TableView.munch(view, side)                   the cake is eaten at that side's plate (shrinks, crumbs)
	TableView.splat(view)                         the cake is gone until a new one is served
	TableView.destroy(view)
	view fields: model, origin, cfg, forks = { [1|2] = Model }, cake: Model?, rings, state = { tips, cakeHidden }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DuelMath = require(script.Parent.DuelMath)
local Style = require(script.Parent.Style)

local TableView = {}

TableView.Lift = 1.4 -- how high an un-stabbed tip hovers over the table
TableView.RingDots = 12
TableView.RingRadius = 1.7

local Models: { Fork: any?, Cake: any? } = {}
pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = shared and shared:FindFirstChild("Models")
	if folder then
		local f = folder:FindFirstChild("Fork")
		local c = folder:FindFirstChild("Cake")
		if f and f:IsA("ModuleScript") then
			Models.Fork = require(f) :: any
		end
		if c and c:IsA("ModuleScript") then
			Models.Cake = require(c) :: any
		end
	end
end)

export type View = { [string]: any }

local function bare(name: string, size: Vector3, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- stand-ins (used only until Shared.Models lands) ------------------------------------------------------------------

local function standInFork(): Model
	local m = Instance.new("Model")
	m.Name = "Fork"
	local handle = bare("Handle", Vector3.new(0.55, 0.55, 3), Style.Ink, Enum.Material.SmoothPlastic)
	handle.Parent = m
	local shaft = bare("Shaft", Vector3.new(0.3, 0.3, 1), Color3.fromRGB(205, 210, 220), Enum.Material.Metal)
	shaft.Parent = m
	local head = bare("Head", Vector3.new(1.3, 0.2, 0.5), Color3.fromRGB(215, 220, 230), Enum.Material.Metal)
	head.Parent = m
	for i = 1, 4 do
		local t = bare("Tine" .. i, Vector3.new(0.14, 0.14, 1.1), Color3.fromRGB(225, 230, 238), Enum.Material.Metal)
		t.Parent = m
	end
	m.PrimaryPart = handle
	return m
end

local function standInPose(m: Model, pivot: CFrame, tipWorld: Vector3, _down: number)
	local p = pivot.Position
	local d = tipWorld - p
	local len = math.max(d.Magnitude, 0.5)
	local cf = CFrame.lookAt(p, tipWorld)
	local handle = m:FindFirstChild("Handle") :: BasePart?
	local shaft = m:FindFirstChild("Shaft") :: BasePart?
	local head = m:FindFirstChild("Head") :: BasePart?
	local headLen = 1.7
	if handle then
		handle.CFrame = cf * CFrame.new(0, 0, 0.5)
	end
	local shaftLen = math.max(len - headLen - 1, 0.2)
	if shaft then
		shaft.Size = Vector3.new(0.3, 0.3, shaftLen)
		shaft.CFrame = cf * CFrame.new(0, 0, -1 - shaftLen / 2)
	end
	if head then
		head.CFrame = cf * CFrame.new(0, 0, -(len - headLen + 0.25))
	end
	for i = 1, 4 do
		local t = m:FindFirstChild("Tine" .. i) :: BasePart?
		if t then
			t.CFrame = cf * CFrame.new(-0.48 + (i - 1) * 0.32, 0, -(len - 0.55))
		end
	end
end

local function standInCake(): Model
	local m = Instance.new("Model")
	m.Name = "Cake"
	local base = bare("Base", Vector3.new(0.2, 3.4, 3.4), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	base.Parent = m
	local sponge = bare("Sponge", Vector3.new(1.4, 3, 3), Style.Sponge, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	sponge.Parent = m
	local top = bare("Frosting", Vector3.new(0.4, 3.15, 3.15), Style.Frosting, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	top.Parent = m
	local berry = bare("Berry", Vector3.new(0.7, 0.7, 0.7), Color3.fromRGB(220, 40, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	berry.Parent = m
	-- the cylinders lie along x, so stand them up
	local up = CFrame.Angles(0, 0, math.pi / 2)
	base.CFrame = CFrame.new(0, 0.1, 0) * up
	sponge.CFrame = CFrame.new(0, 0.9, 0) * up
	top.CFrame = CFrame.new(0, 1.7, 0) * up
	berry.CFrame = CFrame.new(0, 2.15, 0)
	m.PrimaryPart = base
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m
end

-- Models' forks and cakes are an anchored Root with every part WELDED to it (Fork.pose moves the welds), so only
-- the Root may be anchored here; anchoring the rest would leave them behind
local function anchorAll(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d == m.PrimaryPart then
				d.Anchored = true
			end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

local function buildFork(side: number): (Model, (Model, CFrame, Vector3, number) -> ())
	if Models.Fork and type(Models.Fork.build) == "function" and type(Models.Fork.pose) == "function" then
		local ok, m = pcall(Models.Fork.build, side)
		if ok and typeof(m) == "Instance" and m:IsA("Model") then
			anchorAll(m)
			return m, Models.Fork.pose
		end
	end
	local m = standInFork()
	local h = m:FindFirstChild("Handle") :: BasePart
	h.Color = Style.side(side)
	return m, standInPose
end

-- Config.Duel.CakeKinds -> Models.Cake kinds (unknown ones fall back to Strawberry inside Cake.build)
TableView.KindMap = { strawberry = "Strawberry", chocolate = "Choc", choc = "Choc", lemon = "Lemon" }

function TableView.cakeKind(kind: any): string
	if type(kind) ~= "string" then
		return "Strawberry"
	end
	return TableView.KindMap[string.lower(kind)] or kind
end

local function buildCake(kind: any): Model
	if Models.Cake and type(Models.Cake.build) == "function" then
		local ok, m = pcall(Models.Cake.build, kind)
		if ok and typeof(m) == "Instance" and m:IsA("Model") then
			anchorAll(m)
			return m
		end
	end
	return standInCake()
end

local function ringModel(parent: Instance): { Part }
	local dots = {}
	for i = 1, TableView.RingDots do
		local p = bare("GripDot" .. i, Vector3.new(0.38, 0.38, 0.38), Style.Good, Enum.Material.Neon, Enum.PartType.Ball)
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = parent
		dots[i] = p
	end
	return dots
end

function TableView.new(tableModel: Model, parent: Instance, cfg: any): View
	local folder = Instance.new("Folder")
	folder.Name = "View_" .. tableModel.Name
	folder.Parent = parent
	local view: View = {
		model = tableModel,
		folder = folder,
		cfg = cfg,
		forks = {},
		poses = {},
		rings = {},
		cake = nil,
		cakeKind = nil,
		state = { tips = {}, cakeHidden = false, munch = 0, munchSide = 0, splatT = 0, scale = 1 },
	}
	for side = 1, 2 do
		local m, pose = buildFork(side)
		m.Name = "Fork" .. side
		m.Parent = folder
		view.forks[side] = m
		view.poses[side] = pose
		view.rings[side] = ringModel(folder)
	end
	return view
end

local function origin(view: View): CFrame
	local pp = view.model.PrimaryPart
	return if pp then pp.CFrame else view.model:GetPivot()
end

function TableView.toWorld(view: View, x: number, y: number, z: number): Vector3
	return origin(view) * Vector3.new(x, y, z)
end

-- the drawn fork's pivot (its collar, where the hands hold it): DuelMath.holdPivot, beside and above the right
-- shoulder, lifting and moving out as the tip comes near; looking down the table
local function pivotCF(view: View, side: number): CFrame
	local last = view.state.aim and view.state.aim[side]
	local p = DuelMath.holdPivot(view.cfg, side, last and last.X, last and last.Z)
	return origin(view) * CFrame.lookAt(p, p + Vector3.new(0, 0, -DuelMath.sgn(side)))
end
TableView.pivotCF = pivotCF

function TableView.tip(view: View, side: number): Vector3
	return view.state.tips[side] or TableView.toWorld(view, 0, TableView.Lift, 0)
end

local function nearestOn(a: Vector3, b: Vector3, p: Vector3): Vector3
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return a + ab * t
end

-- where the hands hold the fork: each hand takes the point nearest its shoulder, the right one on the handle
-- (behind the collar), the left one on the shaft ahead. Shoulders unknown: fixed points.
function TableView.grips(view: View, side: number, rightShoulder: Vector3?, leftShoulder: Vector3?): (Vector3, Vector3)
	local pv = pivotCF(view, side).Position
	local d = TableView.tip(view, side) - pv
	local dir = if d.Magnitude > 1e-3 then d.Unit else origin(view).LookVector
	local r = if rightShoulder then nearestOn(pv - dir * 2.0, pv - dir * 0.2, rightShoulder) else pv - dir * 0.4
	local l = if leftShoulder then nearestOn(pv + dir * 0.3, pv + dir * 3.0, leftShoulder) else pv + dir * 0.9
	return r, l
end

local function setRing(view: View, side: number, f: any, tipFlat: Vector3, t: number)
	local dots = view.rings[side]
	local show = f and f.hooked
	local grip = if f then math.clamp(f.grip or 1, 0, 1) else 1
	local lit = math.ceil(grip * #dots)
	local col = if grip > 0.5 then Style.Good:Lerp(Style.Warn, (1 - grip) * 2) else Style.Warn:Lerp(Style.Bad, (0.5 - grip) * 2)
	local pulse = if grip < 0.3 then 0.5 + 0.5 * math.sin(t * 20) else 1
	for i, p in dots do
		if not show then
			p.Transparency = 1
		else
			local a = (i - 1) / #dots * math.pi * 2 + t * 1.5
			local cf = origin(view)
			p.Position = tipFlat + cf:VectorToWorldSpace(Vector3.new(math.cos(a) * TableView.RingRadius, 0.25, math.sin(a) * TableView.RingRadius))
			p.Color = col
			p.Transparency = if i <= lit then 0.05 + (1 - pulse) * 0.5 else 0.85
		end
	end
end

function TableView.render(view: View, sample: any, dt: number, own: any?)
	if not view.model.Parent or not sample then
		return
	end
	local t = os.clock()
	local st = view.state
	for side = 1, 2 do
		local f = sample.forks[side]
		if own and own.side == side and own.fork then
			f = own.fork
		end
		if f then
			local lift = TableView.Lift * (1 - math.clamp(f.down or 0, 0, 1))
			local tipW = TableView.toWorld(view, f.x, DuelMath.TipY + lift, f.z)
			st.tips[side] = tipW
			st.aim = st.aim or {}
			st.aim[side] = Vector3.new(f.x, 0, f.z)
			local pcf = pivotCF(view, side)
			local drawn = DuelMath.drawnTip(pcf.Position, tipW)
			-- a short fork doesn't tip its head down for the stab (its shaft would kink up and swing the handle
			-- into the lap); the tip still drops onto the table
			local reachK = math.clamp(((drawn - pcf.Position).Magnitude - DuelMath.MinDrawn) / 2.5, 0, 1)
			local ok = pcall(view.poses[side], view.forks[side], pcf, drawn, (f.down or 0) * reachK)
			if not ok and view.poses[side] ~= standInPose then
				-- a pose error must never stop the duel: fall back to the stand-in for this fork
				view.forks[side]:Destroy()
				local m = standInFork()
				m.Name = "Fork" .. side
				m.Parent = view.folder
				view.forks[side] = m
				view.poses[side] = standInPose
			end
			setRing(view, side, f, TableView.toWorld(view, f.x, 0, f.z), t)
		end
	end
	-- cake
	local c = sample.cake
	if c and (view.cake == nil or view.cakeKind ~= c.kind) then
		if view.cake then
			view.cake:Destroy()
		end
		view.cake = buildCake(TableView.cakeKind(c.kind))
		view.cakeKind = c.kind
		view.cake.Name = "Cake"
		view.cake.Parent = view.folder
		st.scale = 1
	end
	local cake = view.cake
	if not (cake and c) then
		return
	end
	st.cakeAt = Vector3.new(c.x, 0, c.z)
	local T = view.cfg
	-- a new cake is served at the centre: undo a munch or a splat
	if st.cakeHidden and st.munch <= 0 and math.abs(c.z) < T.PlateZ * 0.4 and t - st.splatT > 0.6 then
		st.cakeHidden = false
	end
	if st.munch > 0 then
		st.munch = math.max(st.munch - dt, 0)
		if st.munch <= 0 then
			st.cakeHidden = true
		end
	end
	local scale = if st.munch > 0 then 0.25 + 0.75 * (st.munch / 0.9) else 1
	if cake.PrimaryPart and math.abs(scale - st.scale) > 0.02 then
		pcall(function()
			cake:ScaleTo(math.max(scale, 0.05))
		end)
		st.scale = scale
	elseif st.munch <= 0 and st.scale ~= 1 and not st.cakeHidden then
		pcall(function()
			cake:ScaleTo(1)
		end)
		st.scale = 1
	end
	local wob = if st.munch > 0 then math.sin(t * 40) * 0.08 else 0
	if st.munch > 0 and st.munchAt then
		cake:PivotTo(origin(view) * CFrame.new(st.munchAt.X, 0, st.munchAt.Z) * CFrame.Angles(0, wob, 0))
	elseif st.cakeHidden then
		cake:PivotTo(origin(view) * CFrame.new(0, -50, 0))
	else
		cake:PivotTo(origin(view) * CFrame.new(c.x, 0, c.z) * CFrame.Angles(0, (c.rot or 0) + wob, 0))
	end
end

function TableView.munch(view: View, side: number)
	local T = view.cfg
	local at = view.state.cakeAt or Vector3.zero
	-- eaten on that side's plate (snapped there if the snapshot already moved on)
	if math.abs(at.Z) < T.PlateZ * 0.8 then
		at = Vector3.new(0, 0, DuelMath.sgn(side) * (T.PlateZ + 0.8))
	end
	view.state.munchAt = at
	view.state.munch = 0.9
	view.state.munchSide = side
end

function TableView.splat(view: View, x: number?, z: number?)
	local st = view.state
	st.cakeHidden = true
	st.splatT = os.clock()
	if st.splatModel then
		st.splatModel:Destroy()
		st.splatModel = nil
	end
	-- the splatted cake, left on the table edge where it went over for a moment
	local T = view.cfg
	local at = st.cakeAt or Vector3.zero
	local sx = math.clamp(x or at.X, -(T.HalfWidth - 0.6), T.HalfWidth - 0.6)
	local sz = math.clamp(z or at.Z, -(T.HalfLength - 0.6), T.HalfLength - 0.6)
	local kind = "Splat:" .. TableView.cakeKind(view.cakeKind)
	local m = buildCake(kind)
	m.Name = "Splat"
	m.Parent = view.folder
	m:PivotTo(origin(view) * CFrame.new(sx, 0, sz) * CFrame.Angles(0, math.random() * 6.28, 0))
	st.splatModel = m
	task.delay(2.2, function()
		if st.splatModel == m then
			m:Destroy()
			st.splatModel = nil
		end
	end)
end

function TableView.destroy(view: View)
	view.folder:Destroy()
end

return TableView
