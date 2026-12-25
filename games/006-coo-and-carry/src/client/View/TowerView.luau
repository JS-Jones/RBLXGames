--!strict
--[[
	View/TowerView: every bird's wobbling crate tower, drawn on this client (contract §8, style.md "The crate tower").
	The game's signature image: a chunky stack that sways in turns, leans back on a DASH, squashes and bounces on a
	landing, and spits its top crate up and off on a hit.

	Input: the public attr `Tower` (one char per crate, bottom -> top; Shared/Cargo.encode) on each Player, anchored on
	the character's Look.Body "TowerAttach" (the satchel top). Others (NPC Postbirds from Stream, U4) join with
	TowerView.track. Crates are client-only anchored Parts from a pool (Models.Goods.crate; CanCollide/Query/Touch
	false), moved in ONE RenderStepped with workspace:BulkMoveTo. Rebuilt only when the string changes (diffed
	top-down, so a pop animates the top crate and a buy drops new crates on). LOD by camera distance: own bird and
	<= Config.View.TowerWobbleRange full wobble; <= TowerStaticRange a rigid stack at 15 Hz; beyond, hidden.
	Streaming-safe: a character (or Look) that isn't streamed in simply hides its tower.

	TowerView.Start()
	TowerView.track(key, src: { tower: () -> string, anchor: () -> CFrame?, zone: (() -> string)? })   add a tower
	TowerView.untrack(key)
	TowerView.kick(key, lean: Vector2?, squash: number?)   key "p<UserId>" or a tracked key (lean x = right, y = forward)
	TowerView.top(key): CFrame?                            the top crate's world CFrame (pops, snatch fx)
	TowerView.popTo(key, pos?, seconds?)                   for `seconds`, popped crates arc into pos (the chute)
	TowerView.dive(key, k)                                 the Dive's tuck 0..1: the stack bends back and rattles
	TowerView.flush()                                      drop pooled crates + rebuild towers (the Gear pack arrived)
	TowerView.claimPop(key): boolean                       LooseView draws the popped crate: hide the pop animation
	TowerView.count(): number                              live crates (budget check: <= 225)
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local TowerMath = require(script.Parent.TowerMath)

local TowerView = {}

type Source = { tower: () -> string, anchor: () -> CFrame?, zone: (() -> string)? }
-- a crate is whatever Models.Goods.crate builds (one part or a textured mesh with several): every part moves with
-- the crate pivot (base centre) using its offset captured at build time
type Crate = { good: string, model: Model, parts: { BasePart }, rel: { CFrame }, colors: { Color3 }, cf: CFrame }
type Pop = { c: Crate, cf0: CFrame, t: number, dir: Vector3, spin: Vector3, target: Vector3?, key: string? }
type Tower = {
	key: string,
	src: Source,
	str: string,
	crates: { Crate },
	st: TowerMath.State,
	drop: { [number]: number },
	lod: string,
	acc: number,
	parked: boolean,
	glintAt: number,
	glintUntil: number,
	glinting: boolean?,
	popTarget: Vector3?,
	popUntil: number?,
}

local Theme = Ctx.Theme
local Config = Ctx.Config
local TT = Theme.Tower
local V = Config.View or {}
local WOBBLE = V.TowerWobbleRange or 150
local STATIC = V.TowerStaticRange or 500
local PARK = CFrame.new(0, -5000, 0)
local POP_TIME = 0.7
local GLINT_TIME = 0.18

local towers: { [string]: Tower } = {}
local external: { [string]: Source } = {}
local pops: { Pop } = {}
local claims: { [string]: { n: number, untilAt: number } } = {}
local dives: { [string]: number } = {}
local pool: { [string]: { Crate } } = {}
local folder: Folder? = nil
local crateBuilder: any = false
local live = 0

local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "CooTowers"
	n.Parent = workspace
	folder = n
	return n
end

local function builder(): any
	if crateBuilder == false then
		crateBuilder = nil
		local ok, Models = pcall(function()
			return require(Ctx.Shared:WaitForChild("Models", 5) :: any)
		end)
		if ok and type(Models) == "table" and type(Models.Goods) == "table" and type(Models.Goods.crate) == "function" then
			crateBuilder = Models.Goods.crate
		end
	end
	return crateBuilder
end

local function plainCrate(good: string): Model
	local m = Instance.new("Model")
	m.Name = "Crate"
	local p = Instance.new("Part")
	p.Name = "Crate"
	p.Size = TT.CrateSize
	p.Color = (Theme.Goods[good] or Theme.Goods.Crusts).Crate
	p.Material = TT.Material
	p.PivotOffset = CFrame.new(0, -TT.CrateSize.Y / 2, 0) -- pivot = base centre, like Models.Goods.crate
	p.Parent = m
	m.PrimaryPart = p
	return m
end

local function take(good: string): Crate
	local list = pool[good]
	if list and #list > 0 then
		local c = table.remove(list) :: Crate
		live += 1
		return c
	end
	local b = builder()
	local m: Model
	if b then
		local ok, res = pcall(b, good, { anchored = true })
		m = if ok and typeof(res) == "Instance" and res:IsA("Model") then res else plainCrate(good)
	else
		m = plainCrate(good)
	end
	if not m:FindFirstChildWhichIsA("BasePart", true) then
		m:Destroy()
		m = plainCrate(good)
	end
	if not m.PrimaryPart then
		m.PrimaryPart = m:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	end
	m:PivotTo(CFrame.identity)
	local parts, rel, colors = {}, {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = true
			d.Massless = true
			table.insert(parts, d)
			table.insert(rel, d.CFrame)
			table.insert(colors, d.Color)
		end
	end
	m:PivotTo(PARK)
	m.Parent = getFolder()
	live += 1
	return { good = good, model = m, parts = parts, rel = rel, colors = colors, cf = PARK }
end

local function moveNow(c: Crate, cf: CFrame)
	for i, p in c.parts do
		p.CFrame = cf * c.rel[i]
	end
	c.cf = cf
end

local function tint(c: Crate, white: number?)
	for i, p in c.parts do
		p.Color = if white then Color3.new(1, 1, 1):Lerp(c.colors[i], white) else c.colors[i]
	end
end

local function fade(c: Crate, t: number)
	for _, p in c.parts do
		p.LocalTransparencyModifier = t
	end
end

local function release(c: Crate)
	moveNow(c, PARK)
	fade(c, 0)
	tint(c, nil)
	local list = pool[c.good]
	if not list then
		list = {}
		pool[c.good] = list
	end
	table.insert(list, c)
	live -= 1
end

local function park(t: Tower)
	if t.parked then
		return
	end
	t.parked = true
	for _, c in t.crates do
		moveNow(c, PARK)
	end
end

-- a crate leaves the top: it springs up Tower.PopUp studs and spins off sideways (LooseView shows the loose item)
local function startPop(t: Tower, c: Crate)
	if c.cf == PARK then
		release(c)
		return
	end
	local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
	local lean = t.st.lean
	local cfAnchor = t.src.anchor()
	if cfAnchor and lean.Magnitude > 0.05 then
		side = cfAnchor.RightVector * lean.X + cfAnchor.LookVector * lean.Y
	end
	side = if side.Magnitude > 1e-3 then Vector3.new(side.X, 0, side.Z).Unit else Vector3.xAxis
	-- selling at a chute: the crate hops up and arcs INTO the hopper instead of flying off
	local target = if t.popTarget and os.clock() < (t.popUntil or 0) then t.popTarget else nil
	-- a loose item (LooseView) already draws this crate: no second copy
	local cl = claims[t.key]
	if not target and cl and os.clock() < cl.untilAt and cl.n > 0 then
		cl.n -= 1
		release(c)
		return
	end
	table.insert(pops, {
		target = target,
		c = c,
		key = t.key,
		cf0 = c.cf,
		t = 0,
		dir = side,
		spin = Vector3.new(math.random() * 8 - 4, math.random() * 10 - 5, math.random() * 8 - 4),
	})
end

local function sync(t: Tower, new: string)
	local old = t.str
	if new == old then
		return
	end
	local goods = TowerMath.parse(new)
	local kind, n = TowerMath.diff(old, new)
	t.str = new
	if kind == "pop" then
		for _ = 1, n do
			local c = table.remove(t.crates)
			if c then
				startPop(t, c)
			end
		end
		TowerMath.kick(t.st, Vector2.new((math.random() - 0.5) * 6, -3), -1.5)
		-- the MaxCrates window: a hidden bottom crate comes back into view
		while #t.crates < #goods do
			table.insert(t.crates, 1, take(goods[1 + (#goods - #t.crates - 1)]))
		end
	elseif kind == "add" then
		if #new == #old then
			local bottom = table.remove(t.crates, 1)
			if bottom then
				release(bottom)
			end
			-- shifting down one: the drops shift too
			local shifted: { [number]: number } = {}
			for k, v in t.drop do
				if k > 1 then
					shifted[k - 1] = v
				end
			end
			t.drop = shifted
		end
		for k = #t.crates + 1, #goods do
			t.crates[k] = take(goods[k])
			t.drop[k] = 0
		end
		TowerMath.kick(t.st, nil, -0.8)
	end
	-- reconcile (rebuilds and any mismatch after a window shift)
	for k = #t.crates, #goods + 1, -1 do
		release(table.remove(t.crates, k) :: Crate)
	end
	for k = 1, #goods do
		local c = t.crates[k]
		if not c then
			t.crates[k] = take(goods[k])
		elseif c.good ~= goods[k] then
			release(c)
			t.crates[k] = take(goods[k])
		end
	end
	t.parked = false
end

local function playerSource(p: Player): Source
	local function anchor(): CFrame?
		local ch = p.Character
		if not ch then
			return nil
		end
		local look = ch:FindFirstChild("Look")
		local body = look and look:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			local a = body:FindFirstChild("TowerAttach")
			if a and a:IsA("Attachment") then
				return a.WorldCFrame
			end
		end
		local root = ch:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and look then
			return root.CFrame * CFrame.new(0, 2.65, 0.55) -- the satchel top on the 004 rig (fallback looks)
		end
		return nil
	end
	return {
		tower = function(): string
			return Ctx.str("Tower", p)
		end,
		anchor = anchor,
		zone = function(): string
			return Ctx.str("Zone", p)
		end,
	}
end

local function ensure(key: string, src: Source): Tower
	local t = towers[key]
	if not t then
		t = {
			key = key,
			src = src,
			str = "",
			crates = {},
			st = TowerMath.newState(),
			drop = {},
			lod = "hidden",
			acc = 0,
			parked = true,
			glintAt = 0,
			glintUntil = 0,
		}
		towers[key] = t
	end
	return t
end

local function drop(key: string)
	local t = towers[key]
	if not t then
		return
	end
	for _, c in t.crates do
		release(c)
	end
	towers[key] = nil
end

function TowerView.track(key: string, src: Source)
	external[key] = src
end

function TowerView.untrack(key: string)
	external[key] = nil
	drop(key)
end

function TowerView.kick(key: string, lean: Vector2?, squash: number?)
	local t = towers[key]
	if t then
		TowerMath.kick(t.st, lean, squash)
	end
end

function TowerView.top(key: string): CFrame?
	local t = towers[key]
	local c = t and t.crates[#t.crates]
	return if c and c.cf ~= PARK then c.cf * CFrame.new(0, TT.CrateSize.Y / 2, 0) else nil
end

function TowerView.popTo(key: string, pos: Vector3?, seconds: number?)
	local t = towers[key]
	if t then
		t.popTarget = pos
		t.popUntil = if pos then os.clock() + (seconds or 1) else nil
	end
end

-- LooseView: a loose crate from this tower is now drawn by LooseView, so the pop animation hides at once (a pop
-- already flying is released; one that hasn't happened yet is skipped when the Tower attr catches up)
function TowerView.claimPop(key: string): boolean
	for i = #pops, 1, -1 do
		local p = pops[i]
		if p.key == key and not p.target and p.t < 0.5 then
			release(p.c)
			table.remove(pops, i)
			return true
		end
	end
	local cl = claims[key]
	if cl and os.clock() < cl.untilAt then
		cl.n += 1
	else
		claims[key] = { n = 1, untilAt = os.clock() + 0.8 }
	end
	return false
end

function TowerView.count(): number
	return live
end

local myKey = ""
local parts: { BasePart } = {}
local cfs: { CFrame } = {}
local half = CFrame.new(0, -TT.CrateSize.Y / 2, 0) -- TowerMath gives crate centres; the pivot is the base centre

local function queue(c: Crate, cf: CFrame)
	c.cf = cf
	for i, p in c.parts do
		table.insert(parts, p)
		table.insert(cfs, cf * c.rel[i])
	end
end

local function frame(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local now = os.clock()
	table.clear(parts)
	table.clear(cfs)
	-- which towers exist this frame
	local seen: { [string]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local key = "p" .. p.UserId
		seen[key] = true
		if not towers[key] then
			ensure(key, playerSource(p))
		end
	end
	for key, src in external do
		seen[key] = true
		if not towers[key] then
			ensure(key, src)
		end
	end
	for key in towers do
		if not seen[key] then
			drop(key)
		end
	end
	for key, t in towers do
		local ok, err = pcall(function()
			sync(t, t.src.tower())
			local n = #t.crates
			local anchor = if n > 0 then t.src.anchor() else nil
			if not anchor then
				park(t)
				t.st.lastPos = nil
				return
			end
			local a = anchor :: CFrame
			local mine = key == myKey
			local lod = TowerMath.lod((a.Position - camPos).Magnitude, mine, WOBBLE, STATIC)
			t.lod = lod
			if lod == "hidden" then
				park(t)
				t.st.lastPos = nil
				return
			end
			local offs: { CFrame }
			if lod == "static" then
				t.acc += dt
				t.st.lastPos = nil
				if t.acc < 1 / 15 and not t.parked then
					return
				end
				t.acc = 0
				offs = TowerMath.offsets(n, t.st, 0, { rigid = true })
			else
				TowerMath.step(t.st, dt, a.Position, a.LookVector, a.RightVector)
				-- the Dive: the stack bends back against the drop and rattles (DiveView sets the tuck 0..1)
				local dk = dives[key]
				if dk and dk > 0.01 then
					TowerMath.dive(t.st, dt, dk, math.random() - 0.5)
				end
				for k, v in t.drop do
					local nv = v + dt / TowerMath.DropTime
					t.drop[k] = if nv >= 1 then nil else nv
				end
				offs = TowerMath.offsets(n, t.st, t.st.t, { drop = t.drop })
			end
			t.parked = false
			for k = 1, n do
				local c = t.crates[k]
				queue(c, a * offs[k] * half)
			end
			-- the top crate (the one you'd lose) glints white every TopGlint.Every s in the high sky
			local G = TT.TopGlint
			local top = t.crates[n]
			if top then
				local high = t.src.zone and t.src.zone() == "high"
				if high and now - t.glintAt >= (G.Every or 2) then
					t.glintAt = now
					t.glintUntil = now + GLINT_TIME
				end
				if now < t.glintUntil then
					tint(top, 1 - (t.glintUntil - now) / GLINT_TIME)
					t.glinting = true
				elseif t.glinting then
					tint(top, nil)
					t.glinting = false
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("TowerView." .. key, err)
		end
	end
	-- popped crates: up PopUp studs, then off sideways with a spin, fading
	local popUp = (Config.Tower and Config.Tower.PopUp) or TT.PopUp or 3
	for i = #pops, 1, -1 do
		local p = pops[i]
		p.t += dt
		local k = p.t / POP_TIME
		if k >= 1 then
			release(p.c)
			table.remove(pops, i)
		else
			local pos: Vector3
			local tgt = p.target
			if tgt then
				-- a parabola from the tower top into the chute, PopUp + 4 studs high at the middle
				local e = k * k * (3 - 2 * k)
				pos = p.cf0.Position:Lerp(tgt, e) + Vector3.new(0, (popUp + 4) * 4 * k * (1 - k), 0)
			else
				local up = popUp * math.sin(math.min(1, k * 1.6) * math.pi * 0.5) - math.max(0, k - 0.6) * 6
				pos = p.cf0.Position + Vector3.new(0, up, 0) + p.dir * (k * 7)
			end
			local rot = p.cf0.Rotation * CFrame.Angles(p.spin.X * p.t, p.spin.Y * p.t, p.spin.Z * p.t)
			fade(p.c, if tgt then math.clamp((k - 0.85) / 0.15, 0, 1) else math.clamp((k - 0.55) / 0.45, 0, 1))
			queue(p.c, CFrame.new(pos) * rot)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local started = false
-- the Gear mesh pack arrived after crates were built as parts: drop every pooled crate and rebuild every tower,
-- so nobody keeps flat part crates for the whole session (popped crates still in the air finish as they are)
function TowerView.dive(key: string, k: number)
	dives[key] = if k > 0.01 then math.clamp(k, 0, 1) else nil
end

function TowerView.flush()
	for _, t in towers do
		for _, c in t.crates do
			release(c)
		end
		t.crates = {}
		t.drop = {}
		t.str = ""
		t.parked = true
	end
	for _, list in pool do
		for _, c in list do
			c.model:Destroy()
		end
	end
	table.clear(pool)
end

local function watchGear()
	local okM, Models = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 5) :: any)
	end)
	local Scenery = okM and type(Models) == "table" and (Models :: any).Scenery
	if not Scenery then
		local m = Ctx.Shared:FindFirstChild("Models")
		local s = m and m:FindFirstChild("Scenery")
		if s then
			local okS, r = pcall(require, s)
			Scenery = if okS then r else nil
		end
	end
	local done = false
	local function check(pack: any)
		if done or (pack ~= nil and pack ~= "Gear") then
			return
		end
		local ready = Scenery and type(Scenery.ready) == "function" and Scenery.ready("Gear")
		if ready then
			done = true
			TowerView.flush()
		end
	end
	if Scenery and Scenery.changed then
		Scenery.changed.Event:Connect(check)
	end
	-- on a client the pack arrives by replication (ReplicatedStorage.Assets.Pack_Gear, attr Ready)
	task.spawn(function()
		local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 120)
		if not assets then
			return
		end
		local function onPack(f: Instance)
			if f.Name == "Pack_Gear" then
				if f:GetAttribute("Ready") then
					task.defer(check, nil)
				end
				f:GetAttributeChangedSignal("Ready"):Connect(function()
					task.defer(check, nil)
				end)
			end
		end
		for _, f in assets:GetChildren() do
			onPack(f)
		end
		assets.ChildAdded:Connect(onPack)
	end)
	-- crates built before this point may be parts: if the pack is already here, nothing was wrong
	if Scenery and type(Scenery.ready) == "function" and Scenery.ready("Gear") then
		done = true
	end
end

function TowerView.Start()
	if started then
		return
	end
	started = true
	myKey = "p" .. Players.LocalPlayer.UserId
	getFolder()
	watchGear()
	-- the DASH: the stack lags behind (own bird instantly from the Pilot, others from DashAt)
	task.spawn(function()
		for _ = 1, 30 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					TowerView.kick(myKey, Vector2.new(0, -9), 0.6)
				end)
				return
			end
			task.wait(2)
		end
	end)
	local function watch(p: Player)
		if p == Players.LocalPlayer then
			return
		end
		p:GetAttributeChangedSignal("DashAt"):Connect(function()
			TowerView.kick("p" .. p.UserId, Vector2.new(0, -9), 0.6)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(frame, dt)
		if not ok then
			Ctx.warnOnce("TowerView.frame", err)
		end
	end)
end

return TowerView
