--!strict
--[[
	Models/SeatedBody: the shared seated-character builder on the common rig (owner: world-builder). Mortimer and
	Prudence are configs of it; the API of every character is documented in Models/Mortimer. Nodes a character lacks
	(tusks, hat, glasses, quills) are skipped. cfg.muzzle names the node that flaps for SetTalk (pivot PV[muzzle]).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mesh = require(script.Parent.Mesh)
local MeshNodes = require(script.Parent.MeshNodes)
local Theme = require(ReplicatedStorage.Shared.Theme)

local SeatedBody = {}
local ARM = (MeshNodes :: any).Arm
local UP = Vector3.new(0, 1, 0)
local YAW = CFrame.Angles(0, math.rad(90), 0) -- the model faces -Z; the rig's character faces -X
local YAW_R = CFrame.Angles(0, math.rad(-90), 0) -- turned round, facing +X
local Config = require(ReplicatedStorage.Shared.Config)
-- the same point the rig leans about (Config), in the model's frame
local LEAN_PIVOT = Vector3.new(0, 3.6 + Config.LeanPivotY - Config.HipY, -Config.LeanPivotForward)
local HAND_IN = 0.45 -- the paddle's grip point sits this far past the wrist (on the rig's hand sphere)

export type Config = {
	name: string, nodes: any, pivots: any, muzzle: string, poke: { [string]: string },
	colors: { [string]: Color3 }, skin: Color3, extra: { [string]: { [string]: number } }, mouth: Vector3,
	headNodes: { string }?, bodyNodes: { string }?, rootNodes: { string }?,
}
export type Character = { Build: (Instance) -> Body, Nodes: { string }, Expressions: { string }, PokeParts: { [string]: string } }

export type Arm = { shoulder: Vector3, elbow: Vector3, hand: Vector3, holding: boolean?, curl: number? }
export type Body = {
	model: Model,
	mouth: Vector3,
	parts: { [string]: BasePart },
	mesh: boolean,
	Pose: (Body, any) -> (),
	SetExpression: (Body, string) -> (),
	SetCurl: (Body, number?, number?) -> (),
	SetHolding: (Body, boolean, number?) -> (),
	SetArm: (Body, number, Arm?) -> (),
	SetReachSide: (Body, number?) -> (),
	SetTalk: (Body, number) -> (),
}

function SeatedBody.new(cfg: Config): Character
	local N = cfg.nodes
	local PV = cfg.pivots
	local MUZ = cfg.muzzle
	local HIP = PV.Hip :: Vector3
	local EXTRA = cfg.extra
	local COLORS = cfg.colors
	local Mod = {} :: any
	Mod.Nodes = {}
	for k in N do
		table.insert(Mod.Nodes, k)
	end
	table.sort(Mod.Nodes)
	Mod.Expressions = { "Idle", "Bored", "Strain", "Bend", "Grab", "NearMiss", "Smash", "Tipped", "Floor", "Sulk", "Win" }
	Mod.PokeParts = cfg.poke

	local function setup(p: BasePart, name: string)
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = true
		local poke = cfg.poke[name]
		p.CanQuery = poke ~= nil
		if poke then
			p:SetAttribute("Poke", poke)
		end
	end

	local function fallbackPart(model: Model, name: string): BasePart
		local info = N[name]
		local p = Instance.new("Part")
		p.Size = info.s * (if string.sub(name, 1, 5) == "Upper" then 0.85 else 0.95)
		p.Color = COLORS[name] or cfg.skin
		p.Material = Enum.Material.SmoothPlastic
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		setup(p, name)
		p:SetAttribute("BaseSize", p.Size)
		p.Parent = model
		return p
	end

	local function about(rot: CFrame, piv: Vector3): CFrame
		return CFrame.new(piv) * rot * CFrame.new(-piv)
	end

	local function frameAlong(origin: Vector3, xAxis: Vector3, upHint: Vector3): CFrame
		local x = xAxis.Unit
		local y = upHint - x * upHint:Dot(x)
		if y.Magnitude < 1e-3 then
			y = Vector3.new(0, 0, 1) - x * x.Z
		end
		y = y.Unit
		return CFrame.fromMatrix(origin, x, y, x:Cross(y))
	end

	local function clampf(x: number, a: number, b: number): number
		return math.max(a, math.min(b, x))
	end

	local function tagOf(s: number): string
		return if s == 1 then "R" else "L"
	end

	-- the resting flipper in the model's hip frame (right-side numbers; mirrored for the left): searched clear of the
	-- body and the thighs. OFF = while he leans (tucked higher, rides over his lifted knee).
	local REST = { up = Vector3.new(0.863, -0.165, -0.478), lo = Vector3.new(-0.451, -0.487, -0.748),
		palm = Vector3.new(-0.006, -0.833, -0.553), curl = 13 }
	local OFF = { up = Vector3.new(0.914, -0.268, -0.303), lo = Vector3.new(-0.008, -0.632, -0.775),
		palm = Vector3.new(-0.075, -0.904, -0.421), curl = 15 }
	local REST_UP, REST_LO = 2.1, 1.647 -- rest segment lengths (studs)

	local function Build(parent: Instance): Body
		local model = Instance.new("Model")
		model.Name = cfg.name
		local parts: { [string]: BasePart } = {}
		for _, n in Mod.Nodes do
			parts[n] = fallbackPart(model, n)
		end
		model.PrimaryPart = parts.Body
		model.Parent = parent

		local face: { [string]: number } = { lids = 0.6, brow = 0, mous = 0, tusks = 0, hat = 0, hatx = 0, bobble = 0, pitch = 0,
			glasses = 0, quills = 0 }
		local want = table.clone(face)
		local curlOverride: { [number]: number? } = {}
		local holding: { [number]: boolean } = { [1] = false, [-1] = false }
		local driven: { [number]: Arm? } = {}
		local reachSide: number? = nil
		local talk = 0
		local t0 = os.clock()

		-- place a node: cf maps the model frame; scale (optional) is in the node's own axes about pivot
		local function place(name: string, F: CFrame, pivot: Vector3?, S: Vector3?)
			local p = parts[name]
			if not p then
				return
			end
			local base = p:GetAttribute("BaseSize") :: Vector3
			local off = N[name].c :: Vector3
			if pivot then
				off = off - pivot
			end
			local size = if S then base * S else base
			if (p.Size - size).Magnitude > 1e-3 then
				p.Size = size
			end
			p.CFrame = F * CFrame.new(if S then off * S else off)
		end

		-- one arm function for both flippers: shoulder -> elbow -> hand in WORLD space, clay stretch, curl at the wrist
		local function arm(s: number, sh: Vector3, el: Vector3, hand: Vector3, upHint: Vector3, curl: number)
			local tag = tagOf(s)
			local du = el - sh
			local su = clampf(du.Magnitude / ARM.Upper, 0.3, 1.35)
			local wr = hand - (hand - el).Unit * HAND_IN
			local dl = wr - el
			local sl = clampf(dl.Magnitude / ARM.Fore, 0.3, 1.35)
			local Fu = frameAlong(sh, du * s, upHint)
			local Fl = frameAlong(el, dl * s, upHint)
			place("Upper" .. tag, Fu, PV["Shoulder" .. tag], Vector3.new(su, 1 + (1 - su) * 0.3, 1 + (1 - su) * 0.3))
			place("Lower" .. tag, Fl, PV["Elbow" .. tag], Vector3.new(sl, 1 + (1 - sl) * 0.3, 1 + (1 - sl) * 0.3))
			place("Tip" .. tag, CFrame.new(wr) * Fl.Rotation * CFrame.Angles(0, 0, math.rad(-curl * s)), PV["Wrist" .. tag])
		end

		local function restArm(s: number, a: any, hipF: CFrame)
			local tag = tagOf(s)
			local sh = hipF * (PV["Shoulder" .. tag] :: Vector3)
			local up = hipF:VectorToWorldSpace(Vector3.new(a.up.X * s, a.up.Y, a.up.Z))
			local lo = hipF:VectorToWorldSpace(Vector3.new(a.lo.X * s, a.lo.Y, a.lo.Z))
			local palm = hipF:VectorToWorldSpace(Vector3.new(a.palm.X * s, a.palm.Y, a.palm.Z))
			local el = sh + up * REST_UP
			local wr = el + lo * REST_LO
			arm(s, sh, el, wr + lo * HAND_IN, -palm, curlOverride[s] or a.curl)
		end

		local self: Body
		self = {
			model = model,
			mouth = Vector3.zero,
			parts = parts,
			mesh = false,
			Pose = function(_b: Body, pose: any)
				local now = os.clock() - t0
				for k, v in want do
					face[k] = face[k] + (v - face[k]) * 0.25
				end
				local hip: Vector3 = pose.hip
				local root = CFrame.new(hip) * (if pose.face == 1 then YAW_R else YAW) * CFrame.new(-HIP)
				local d: Vector3 = pose.torsoDir or UP
				local axis = UP:Cross(d)
				local ang = math.acos(clampf(UP:Dot(d), -1, 1))
				local pivW = root * LEAN_PIVOT
				local leanW = if axis.Magnitude > 1e-5 then CFrame.fromAxisAngle(axis.Unit, ang) else CFrame.new()
				local hipF = about(leanW, pivW) * root
				-- head turns toward headLook (limited) plus the expression's pitch
				local neck = PV.Neck :: Vector3
				local lookW: Vector3 = pose.headLook or Vector3.new(-1, 0, 0)
				local lookL = hipF:VectorToObjectSpace(if lookW.Magnitude > 1e-4 then lookW.Unit else Vector3.new(-1, 0, 0))
				local yaw = clampf(math.atan2(-lookL.X, -lookL.Z), math.rad(-35), math.rad(35))
				local pitch = clampf(math.asin(clampf(lookL.Y, -1, 1)), math.rad(-20), math.rad(20)) + math.rad(face.pitch)
				local headF = hipF * about(CFrame.Angles(pitch, yaw, 0), neck)
				place("Body", hipF)
				place("Jumper", hipF)
				place("Head", headF)
				-- talking: the muzzle flaps and the brows bob (CFrames only)
				local flap = talk * (0.5 + 0.5 * math.sin(now * 17)) * (0.6 + 0.4 * math.sin(now * 5.3))
				local m = face.mous
				local mr = PV[MUZ] :: Vector3
				local ms = Vector3.new(1 + 0.04 * m, 1 + 0.1 * m, 1 + 0.14 * m)
				local mp = parts[MUZ]
				local mbase = mp:GetAttribute("BaseSize") :: Vector3
				if (mp.Size - mbase * ms).Magnitude > 0.005 then
					mp.Size = mbase * ms -- only while the puff changes; the talking flap is a rotation
				end
				local mrot = CFrame.Angles(math.rad(12 * math.max(m, 0) + 9 * flap), 0, 0)
				mp.CFrame = headF * CFrame.new(mr) * mrot * CFrame.new(((N[MUZ].c :: Vector3) - mr) * ms)
				local browBob = talk * 6 * math.sin(now * 9.1)
				for _, s in { 1, -1 } do
					local tag = tagOf(s)
					if parts["Tusk" .. tag] then
						place("Tusk" .. tag, headF * about(CFrame.Angles(math.rad(face.tusks), 0, 0), PV["Tusk" .. tag]))
					end
					local b = face.brow + browBob
					local bm = PV["Brow" .. tag] :: Vector3
					place("Brow" .. tag, headF * CFrame.new(0, 0.008 * b, -0.006 * math.abs(b))
						* about(CFrame.Angles(0, 0, math.rad(-1.8 * b * s)), bm))
					local c = clampf(face.lids + (if s == -1 then 0.08 else 0), 0, 1)
					place("Lid" .. tag, headF * about(CFrame.Angles(math.rad(55 - 110 * c * c), 0, 0), PV["Eye" .. tag]))
				end
				if parts.Hat then
					local hatF = headF * about(CFrame.Angles(math.rad(face.hatx), 0, math.rad(face.hat)),
						(PV.HatBase :: Vector3) + Vector3.new(-0.9, 0, 0))
					place("Hat", hatF)
					local bob = face.bobble + 6 * math.sin(now * 2.3)
					place("Bobble", hatF * about(CFrame.Angles(0, 0, math.rad(bob)), (PV.Bobble :: Vector3) - Vector3.new(0, 0.3, 0)))
				end
				if parts.Glasses then -- slides down the snout when she strains
					place("Glasses", headF * CFrame.new(0, -0.012 * face.glasses, -0.01 * face.glasses))
				end
				if parts.Quills then -- bristle: tip back about the neck
					place("Quills", headF * about(CFrame.Angles(math.rad(-face.quills), 0, 0), neck))
				end
				for _, n in cfg.headNodes or {} do -- extra nodes riding the head / the leaning body / the seat
					place(n, headF)
				end
				for _, n in cfg.bodyNodes or {} do
					place(n, hipF)
				end
				for _, n in cfg.rootNodes or {} do
					place(n, root)
				end
				-- legs: thighs on the seat (root frame); shins swing, lift and splay when he strains
				local lean = pose.lean or 0
				local lift = math.max(clampf((lean - 8) / 40, 0, 1), clampf(((pose.stretch or 0) - 0.75) / 0.25, 0, 1))
				for _, s in { 1, -1 } do
					local tag = tagOf(s)
					place("Thigh" .. tag, root)
					local swing = (1 - lift) * (6 + 6 * math.sin(now * 1.4 + (if s == 1 then 0 else 2.1)))
						+ lift * (if s == 1 then 16 else 12)
					local splay = lift * 8
					place("Shin" .. tag, root * about(CFrame.Angles(0, 0, math.rad(splay * s)) * CFrame.Angles(math.rad(swing), 0, 0),
						PV["Knee" .. tag]))
				end
				-- flippers: the reaching side follows the rig, a driven side follows SetArm, the other rests
				local rs = reachSide
				if not rs and pose.shoulder then
					local dR = (pose.shoulder - hipF * (PV.ShoulderR :: Vector3)).Magnitude
					local dL = (pose.shoulder - hipF * (PV.ShoulderL :: Vector3)).Magnitude
					rs = if dR < dL then 1 else -1
				end
				for _, s in { 1, -1 } do
					local a = driven[s]
					if a then
						arm(s, a.shoulder, a.elbow, a.hand, hipF.UpVector, a.curl or curlOverride[s] or (if a.holding then 80 else 12))
					elseif s == rs and pose.shoulder then
						arm(s, pose.shoulder, pose.elbow, pose.hand, hipF.UpVector, curlOverride[s] or (if holding[s] then 80 else 12))
					else
						restArm(s, if lean > 12 then OFF else REST, hipF)
					end
				end
				self.mouth = headF * cfg.mouth
			end,
			SetExpression = function(_b: Body, name: string)
				local e = (Theme.Walrus.Expressions :: any)[name]
				if not e then
					return
				end
				local x = EXTRA[name] or {}
				want.lids, want.brow, want.mous = e.Lids, e.Brow, e.Moustache
				for _, k in { "tusks", "hat", "hatx", "bobble", "pitch", "glasses", "quills" } do
					want[k] = x[k] or 0
				end
				model:SetAttribute("Expression", name)
			end,
			SetCurl = function(_b: Body, deg: number?, side: number?)
				if side then
					curlOverride[side] = deg
				else
					curlOverride[1], curlOverride[-1] = deg, deg
				end
			end,
			SetHolding = function(_b: Body, on: boolean, side: number?)
				if side then
					holding[side] = on
				else
					holding[1], holding[-1] = on, on
				end
			end,
			SetArm = function(_b: Body, side: number, a: Arm?)
				driven[side] = a
			end,
			SetReachSide = function(_b: Body, side: number?)
				reachSide = side
			end,
			SetTalk = function(_b: Body, amount: number)
				talk = clampf(amount, 0, 1)
			end,
		}
		self:SetExpression("Idle")

		Mesh.onReady(cfg.name, function(src: Model)
			if not model.Parent then
				return
			end
			for _, n in Mod.Nodes do
				local mp = src:FindFirstChild(n)
				local old = parts[n]
				if mp and mp:IsA("MeshPart") and old then
					local c = mp:Clone()
					setup(c, n)
					c:SetAttribute("BaseSize", mp:GetAttribute("BaseSize") or mp.Size)
					c.CFrame = old.CFrame
					c.Parent = model
					parts[n] = c
					if model.PrimaryPart == old then
						model.PrimaryPart = c
					end
					old:Destroy()
				end
			end
			self.mesh = true
			model:SetAttribute("Meshes", true)
		end)
		return self
	end
	Mod.Build = Build
	return Mod :: Character
end

return SeatedBody
