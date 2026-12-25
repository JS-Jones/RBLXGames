--!strict
--[[
	View/ActorView: hawks and NPC Postbirds drawn from the server's Actors stream (contract §5.9; style.md "Hawks",
	"NPC Postbirds"). The stream (unreliable remote ReplicatedStorage.Remotes.Actors, 10 Hz, Shared/Rules.unpackActors)
	carries only data; this module interpolates each entity 100 ms behind (View/DangerMath), draws it from a pool of
	client-only models, and hides it beyond Config.Net.ActorDrawRange. Poses: the same Pigeon.Poses on both rigs
	(Glide / Flap / Dive / Perch / Dash from the interpolated motion). Postbirds carry towers (TowerView.track with
	the public attr Tower on workspace.Npcs.<key>), show their names and the Postbird tag (View/TagView), and are
	snatch targets (View/SnatchView reads ActorView.pos).
	Hawk models: Models.Hawk.build() when the world-builder adds it, else Models.Mesh.get("Hawk"), else a
	hawk-coloured pigeon rig x2.2 (same 5 nodes), so a missing mesh never hides the threat.
	An entity missing from the stream for 1.5 s is parked (the pool keeps its model).

	ActorView.Start()
	ActorView.pos(key): Vector3?           the RENDERED position ("h<id>" hawk, "n<id>" Postbird)
	ActorView.cframe(key): CFrame?         the rendered pivot
	ActorView.get(key): { kind, state, pos, vel, model }?
	ActorView.keys(kind?): { string }      live keys (kind 1 hawks, 2 Postbirds)
	ActorView.setPath(key, fn?)            fn(now) -> (CFrame?, pose?): overrides a hawk's stream position while it
	                                       dives (TelegraphView); fn returns nil to hand back to the stream
	ActorView.ingest(buf: buffer)          feed one stream packet (tests / the remote)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local DangerMath = require(script.Parent.DangerMath)
local TowerView = require(script.Parent.TowerView)

local ActorView = {}

type Entity = {
	key: string,
	kind: number,
	id: number,
	track: DangerMath.Track,
	seen: number,
	model: Model?,
	pos: Vector3?,
	cf: CFrame?,
	vel: Vector3,
	state: number,
	pose: { [string]: number },
	phase: number,
	tracked: boolean,
}

local Theme = Ctx.Theme
local Config = Ctx.Config
local RANGE = (Config.Net and Config.Net.ActorDrawRange) or 900
local POSE_RANGE = 350
local STALE = 1.5
local PARK = CFrame.new(0, -6000, 0)

local entities: { [string]: Entity } = {}
local paths: { [string]: (number) -> (CFrame?, any) } = {}
local pool: { [number]: { Model } } = { [1] = {}, [2] = {} }
local Models: any = nil
local RulesMod: any = nil
local folder: Folder? = nil

local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "CooActors"
	n.Parent = workspace
	folder = n
	return n
end

local function prep(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Anchored = false
			d.Massless = true
		end
	end
	local body = m:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		body.Anchored = true
		m.PrimaryPart = body
	elseif m.PrimaryPart then
		m.PrimaryPart.Anchored = true
	end
end

-- the hawk: Models.Hawk -> the hawk mesh -> a hawk-coloured pigeon rig (same 5 nodes, so the poses still work)
local function buildHawk(): Model?
	if Models and type(Models.Hawk) == "table" and type(Models.Hawk.build) == "function" then
		local ok, m = pcall(Models.Hawk.build, { anchored = false })
		if ok and typeof(m) == "Instance" and m:IsA("Model") then
			return m
		end
	end
	if Models and Models.Mesh and type(Models.Mesh.get) == "function" then
		local ok, src = pcall(Models.Mesh.get, "Hawk")
		if ok and typeof(src) == "Instance" and src:IsA("Model") then
			return (src :: Model):Clone()
		end
	end
	if Models and Models.Pigeon and type(Models.Pigeon.build) == "function" then
		local H = Theme.Hawk
		local ok, m = pcall(Models.Pigeon.build, { bird = "Crow", postie = false, color = H.Back, scale = (H.Wingspan or 16) / (Theme.Pigeon.Wingspan or 7.2), trail = false })
		if ok and typeof(m) == "Instance" and m:IsA("Model") then
			local mm = m :: Model
			for _, d in mm:GetDescendants() do
				if d:IsA("BasePart") then
					if d.Name == "Head" then
						d.Color = H.Chest
					elseif string.find(d.Name, "Beak") then
						d.Color = H.Beak
					elseif string.find(d.Name, "Wing") then
						d.Color = H.Back
					end
				end
			end
			return mm
		end
	end
	return nil
end

local LOOKS = (Theme.Postbird and Theme.Postbird.Looks) or { "Dove", "Sparrow", "Crow" }
local function buildPostbird(id: number): Model?
	if not (Models and Models.Pigeon and type(Models.Pigeon.build) == "function") then
		return nil
	end
	local look = LOOKS[((id - 1) % #LOOKS) + 1]
	local ok, m = pcall(Models.Pigeon.build, { bird = look, npc = true, postie = true, tubes = 1 })
	return if ok and typeof(m) == "Instance" and m:IsA("Model") then m else nil
end

local function take(kind: number, id: number): Model?
	local list = pool[kind]
	local m = list and table.remove(list)
	if not m then
		m = if kind == 1 then buildHawk() else buildPostbird(id)
		if m then
			prep(m)
		end
	end
	if m then
		m.Name = (if kind == 1 then "Hawk" else "Postbird") .. id
		m.Parent = getFolder()
	end
	return m
end

local function park(e: Entity)
	local m = e.model
	if m then
		m:PivotTo(PARK)
		m.Parent = nil
		table.insert(pool[e.kind], m)
		e.model = nil
	end
	if e.tracked then
		TowerView.untrack(e.key)
		e.tracked = false
	end
end

local function npcFolder(key: string): Instance?
	local f = workspace:FindFirstChild("Npcs")
	return f and f:FindFirstChild(key)
end

local function trackTower(e: Entity)
	if e.kind ~= 2 or e.tracked then
		return
	end
	e.tracked = true
	TowerView.track(e.key, {
		tower = function(): string
			local f = npcFolder(e.key)
			local v = f and f:GetAttribute("Tower")
			return if type(v) == "string" then v else ""
		end,
		anchor = function(): CFrame?
			local m = e.model
			local body = m and m:FindFirstChild("Body")
			local a = body and body:FindFirstChild("TowerAttach")
			if a and a:IsA("Attachment") then
				return a.WorldCFrame
			end
			local cf = e.cf
			return if cf then cf * CFrame.new(0, 2.65, 0.55) else nil
		end,
		zone = function(): string
			return if e.pos and e.pos.Y > ((Config.Sky and Config.Sky.CloudLineY) or 180) then "high" else "low"
		end,
	})
end

function ActorView.ingest(buf: buffer)
	if not RulesMod then
		return
	end
	local ok, list = pcall(RulesMod.unpackActors, buf)
	if not ok or type(list) ~= "table" then
		return
	end
	local t = os.clock()
	for _, a in list do
		if (a.kind == 1 or a.kind == 2) and typeof(a.pos) == "Vector3" and a.pos == a.pos then
			local key = DangerMath.key(a.kind, a.id)
			local e = entities[key]
			if not e then
				e = {
					key = key,
					kind = a.kind,
					id = a.id,
					track = DangerMath.track(),
					seen = t,
					vel = Vector3.zero,
					state = a.state,
					pose = {},
					phase = math.random() * 3,
					tracked = false,
				}
				entities[key] = e
			end
			local en = e :: Entity
			en.seen = t
			DangerMath.push(en.track, t, a.pos, tonumber(a.yaw) or 0, tonumber(a.state) or 0)
		end
	end
end

function ActorView.setPath(key: string, fn: ((number) -> (CFrame?, any))?)
	paths[key] = fn
end

function ActorView.get(key: string): { [string]: any }?
	local e = entities[key]
	if not e or not e.pos then
		return nil
	end
	return { kind = e.kind, state = e.state, pos = e.pos, vel = e.vel, model = e.model }
end

function ActorView.pos(key: string): Vector3?
	local e = entities[key]
	return e and e.pos
end

function ActorView.cframe(key: string): CFrame?
	local e = entities[key]
	return e and e.cf
end

function ActorView.keys(kind: number?): { string }
	local out = {}
	for k, e in entities do
		if e.pos and (kind == nil or e.kind == kind) then
			table.insert(out, k)
		end
	end
	return out
end

local FIELDS = { "wingRoll", "wingYaw", "headPitch", "tailPitch", "bodyBob" }
local function poseStep(e: Entity, m: Model, dt: number, override: any?)
	local PM = Models and (if e.kind == 1 and Models.Hawk and Models.Hawk.Poses then Models.Hawk else Models.Pigeon)
	if not (PM and PM.Poses and type(PM.pose) == "function") then
		return
	end
	local P = PM.Poses
	local v = e.vel
	local hs = Vector3.new(v.X, 0, v.Z).Magnitude
	local pose: any
	local flapping = false
	if type(override) == "string" and P[override] then
		pose = if type(P[override]) == "function" then P[override](e.phase) else P[override]
		flapping = override == "Flap"
		if flapping then
			e.phase += dt * 1.4
		end
	elseif e.kind == 2 and (e.state == 1 or (hs < 3 and math.abs(v.Y) < 2)) then
		pose = if P.Perch then P.Perch(e.phase) else P.Idle(e.phase)
		e.phase += dt
	elseif v.Y > 3 then
		e.phase += dt * (if e.kind == 1 then 0.7 else 1.2)
		pose = P.Flap(e.phase)
		flapping = true
	elseif v.Y < -22 then
		pose = P.Dive
	else
		pose = P.Glide
		-- a hawk circling: a slow soaring flap now and then
		if e.kind == 1 then
			e.phase += dt
			if (e.phase % 6) < 1.2 then
				pose = P.Flap(e.phase * 0.6)
				flapping = true
			end
		end
	end
	local k = math.min(1, dt * (if flapping then 20 else 10))
	local cur = e.pose
	for _, f in FIELDS do
		local want = tonumber(pose[f]) or 0
		local c = tonumber(cur[f]) or want
		cur[f] = c + (want - c) * k
	end
	pcall(PM.pose, m, cur)
end

local function camPos(): Vector3?
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local function frame(dt: number)
	local t = os.clock()
	local now = Ctx.now()
	local cp = camPos()
	for key, e in entities do
		if t - e.seen > STALE and not paths[key] then
			park(e)
			e.pos = nil
			e.cf = nil
			continue
		end
		local pos, yaw, state, vel = DangerMath.sample(e.track, t)
		e.state = state
		local cf: CFrame? = nil
		local overridePose: any = nil
		local fn = paths[key]
		if fn then
			local okP, c2, p2 = pcall(fn, now)
			if okP and typeof(c2) == "CFrame" then
				cf = c2
				overridePose = p2
			else
				paths[key] = nil
			end
		end
		if not cf and pos then
			-- face the way it moves (smooth); fall back to the streamed yaw when nearly still
			local flat = Vector3.new(vel.X, 0, vel.Z)
			local look = if flat.Magnitude > 4 then flat.Unit else DangerMath.yawLook(yaw)
			local pitch = if e.kind == 1 then math.clamp(-vel.Y / 120, -0.6, 0.6) else 0
			cf = CFrame.lookAt(pos, pos + look) * CFrame.Angles(-pitch, 0, 0)
		end
		if cf then
			local prev = e.pos
			e.vel = if prev and dt > 0 and fn then (cf.Position - prev) / dt else vel
			e.pos = cf.Position
			-- smooth the turn so 10 Hz yaw steps never snap
			local old = e.cf
			e.cf = if old and not fn then old:Lerp(cf, math.min(1, dt * 12)) else cf
		end
		local here = e.cf
		local far = not (here and cp) or (here.Position - (cp :: Vector3)).Magnitude > RANGE
		if far then
			if e.model then
				park(e)
			end
			continue
		end
		if not e.model then
			e.model = take(e.kind, e.id)
		end
		local m = e.model
		if m and here then
			m:PivotTo(here)
			trackTower(e)
			if (here.Position - (cp :: Vector3)).Magnitude < POSE_RANGE then
				poseStep(e, m, dt, overridePose)
			end
		end
	end
end

local started = false
function ActorView.Start()
	if started then
		return
	end
	started = true
	local okM, M = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 10) :: any)
	end)
	Models = if okM and type(M) == "table" then M else nil
	local okR, R = pcall(function()
		return require(Ctx.Shared:WaitForChild("Rules", 10) :: any)
	end)
	RulesMod = if okR and type(R) == "table" and type(R.unpackActors) == "function" then R else nil
	task.spawn(function()
		if not RunService:IsClient() then
			return -- headless smoke test: packets come through ActorView.ingest
		end
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		local ev = remotes and remotes:WaitForChild("Actors", 120)
		if ev and (ev:IsA("UnreliableRemoteEvent") or ev:IsA("RemoteEvent")) then
			(ev :: any).OnClientEvent:Connect(function(buf: any)
				if typeof(buf) == "buffer" then
					ActorView.ingest(buf)
				end
			end)
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(frame, dt)
		if not ok then
			Ctx.warnOnce("ActorView", err)
		end
	end)
end

return ActorView
