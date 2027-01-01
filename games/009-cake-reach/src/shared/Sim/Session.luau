--!strict
--[[
	Session: one play of the room (gameplay engineer). Builds the props from Layout, the shared rig and the body,
	watches smashing, the fork spear (a WeldConstraint torn off by a hard jerk: SpearBreakAccel) and the rules, and resets. The client runs it on locally built parts (so the
	player's machine owns every body: full 3D tumbling, no lag); tests run the very same code on the server.

	Session.new(parent, cfg, bodyName?): Session     builds workspace-ready folder parent.Play
	s:Step(dt)                                       call every frame (Heartbeat)
	s:Reset()                                        rebuild the room now (instant)
	s.state: "play" | "lost" | "won"
	s.rig: Rig, s.smash: Smash, s.folder: Folder
	s:Find(kind): Model?                             first prop of a kind ("Cake", "Fork", "Table", ...)
	s:FindAll(kind): { Model }
	s:Cake(): BasePart?                              the cake's part
	s:Mouth(): Vector3
	s:CakeOnFloor(): boolean                         the cake touches the floor or the rug
	s.onEvent: (kind: string, data: any) -> ()       "won", "lost", "reset", "smash", "spear", "unspear", "grab",
	                                                 "hook" (data "rail" | "lip": the fork's tines caught), "autofix"
	s.touched, s.hooked, s.hooks, s.autoFixes, s.notes  safety net: the cake falling before the player touched
	                                                 anything puts the room back quietly (noted in s.notes)
	s:TrySpear(tine, cakePart): boolean              the fork's tines touched the cake (Touched calls it; tests too)
	s.resets: number, s.wins: number, s.drops: number
	Lose: the cake touches the floor (or the rug), or leaves the room. A beat (Config.LoseBeat), then the reset;
	the room is playable again Config.ResetTime after the drop. Win: the cake within Config.MouthReach of the mouth.
]]

local Props = require(script.Parent.Props)
local Layout = require(script.Parent.Layout)
local Rig = require(script.Parent.Rig)
local Smash = require(script.Parent.Smash)
local Bodies = require(script.Parent.Bodies)

local Session = {}
Session.__index = Session

export type Session = typeof(setmetatable({} :: {
	parent: Instance,
	cfg: any,
	bodyName: string,
	folder: Folder,
	rig: any,
	smash: any,
	body: any,
	state: string,
	stateAt: number,
	now: number,
	resets: number,
	wins: number,
	drops: number,
	onEvent: (string, any) -> (),
	floorParts: { BasePart },
	look: Vector3,
	spearJoint: Instance?,
	spearTine: BasePart?,
	spearV: Vector3,
	conns: { RBXScriptConnection },
	winSince: number?,
	touched: boolean,
	hooked: string?,
	hooks: number,
	autoFixes: number,
	notes: { string },
	tines: { BasePart },
	latch: RopeConstraint?,
	latchPart: BasePart?,
	railNC: { NoCollisionConstraint },
	lastTip: Vector3?,
}, Session))

function Session.new(parent: Instance, cfg: any, bodyName: string?): Session
	local self = setmetatable({
		parent = parent,
		cfg = cfg,
		bodyName = bodyName or "StandIn",
		folder = nil :: any,
		rig = nil,
		smash = nil,
		body = nil,
		state = "play",
		stateAt = 0,
		now = 0,
		resets = 0,
		wins = 0,
		drops = 0,
		onEvent = function(_k: string, _d: any) end,
		floorParts = {},
		look = Vector3.zero,
		spearJoint = nil,
		spearTine = nil,
		spearV = Vector3.zero,
		conns = {},
		winSince = nil,
		touched = false,
		hooked = nil,
		hooks = 0,
		autoFixes = 0,
		notes = {},
		tines = {},
		latch = nil,
		latchPart = nil,
		railNC = {},
		lastTip = nil,
	}, Session)
	self:Build()
	return self
end

function Session.FindAll(self: Session, kind: string): { Model }
	local out = {}
	for _, c in self.folder:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("Kind") == kind then
			table.insert(out, c)
		end
	end
	return out
end

function Session.Find(self: Session, kind: string): Model?
	return self:FindAll(kind)[1]
end

function Session.Cake(self: Session): BasePart?
	local m = self:Find("Cake")
	return if m then m.PrimaryPart else nil
end

function Session.Mouth(self: Session): Vector3
	return self.body and self.body.mouth or Vector3.zero
end

function Session.TrySpear(self: Session, tine: BasePart, other: BasePart): boolean
	if self.spearJoint or self.state ~= "play" then
		return false
	end
	local cake = self:Cake()
	if not cake or other.Parent ~= cake.Parent then
		return false
	end
	local rel = (tine.AssemblyLinearVelocity - other.AssemblyLinearVelocity)
	-- only a poke along the fork (tines first) spears: a sideways brush doesn't
	local along = math.abs(rel:Dot(tine.CFrame.XVector))
	if along < self.cfg.SpearSpeed then
		return false
	end
	local j = Instance.new("WeldConstraint")
	j.Name = "Spear"
	j.Part0 = tine
	j.Part1 = other
	j.Parent = tine
	self.spearJoint = j
	self.spearTine = tine
	self.spearV = tine.AssemblyLinearVelocity
	j.Destroying:Connect(function()
		if self.spearJoint == j then
			self.spearJoint = nil
		end
	end)
	self.onEvent("spear", other)
	return true
end

function Session.Build(self: Session)
	local f = Instance.new("Folder")
	f.Name = "Play"
	self.folder = f
	for _, it in Layout.Items do
		Props.Build(it.name, it.cf, f)
	end
	local room = self:Find("Room") :: Model
	local chair = self:Find("Chair") :: Model
	local rug = self:Find("Rug") :: Model
	self.floorParts = { room:FindFirstChild("Floor") :: BasePart, rug.PrimaryPart :: BasePart }
	self.rig = Rig.new(f, self.cfg, { chair })
	self.rig.onGrab = function(m: Model)
		-- taking the cake in the hand pulls it off the fork
		if m:GetAttribute("Kind") == "Cake" and self.spearJoint then
			(self.spearJoint :: Instance):Destroy()
		end
		self.touched = true
		self.onEvent("grab", m)
	end
	self.smash = Smash.new(f, self.cfg, Props)
	self.smash.born = self.now
	self.smash.onBreak = function(m: Model, pos: Vector3)
		self.onEvent("smash", { kind = m:GetAttribute("Kind"), pos = pos })
	end
	for _, c in f:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("Breakable") then
			self.smash:Track(c)
		end
	end
	local fork = self:Find("Fork")
	self.tines = {}
	if fork then
		for _, t in fork:GetChildren() do
			if t:IsA("BasePart") and t.Name == "Tines" then
				table.insert(self.tines, t)
				table.insert(self.conns, t.Touched:Connect(function(o: BasePart)
					self:TrySpear(t, o)
				end))
			end
		end
	end
	-- one-way rails: while the fork's tip moves away from him, its tines pass over the table's rails and lip (so
	-- re-hooking never pushes the table away); coming back, they catch
	self.railNC = {}
	local tbl = self:Find("Table")
	if tbl then
		for _, rp in tbl:GetChildren() do
			if rp:IsA("BasePart") and (string.sub(rp.Name, 1, 4) == "Rail" or string.sub(rp.Name, 1, 3) == "Lip") then
				for _, t in self.tines do
					local nc = Instance.new("NoCollisionConstraint")
					nc.Part0 = t
					nc.Part1 = rp
					nc.Enabled = false
					nc.Parent = t
					table.insert(self.railNC, nc)
				end
			end
		end
	end
	self.latch = nil
	self.latchPart = nil
	self.lastTip = nil
	self.body = Bodies.Build(self.bodyName, f)
	f.Parent = self.parent
	self.state = "play"
	self.stateAt = self.now
	self.winSince = nil
	self.touched = false
	self.hooked = nil
	self.spearJoint = nil
	self.look = Vector3.zero
	self:PoseBody()
end

function Session.Reset(self: Session)
	for _, c in self.conns do
		c:Disconnect()
	end
	table.clear(self.conns)
	if self.folder then
		self.folder:Destroy()
	end
	self.resets += 1
	self:Build()
	self.onEvent("reset", self.resets)
end

function Session.CakeOnFloor(self: Session): boolean
	local cake = self:Cake()
	if not cake then
		return true
	end
	if cake.Position.Y < -4 or cake.Position.Magnitude > 60 then
		return true
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = self.floorParts
	local pad = self.cfg.FloorTouch * 2
	local hits = workspace:GetPartBoundsInBox(cake.CFrame, cake.Size + Vector3.new(pad, pad, pad), op)
	if #hits == 0 then
		return false
	end
	-- the box test is coarse for a rotated cake: confirm with the cake's lowest corner over the floor or rug
	local lowest = math.huge
	local h = cake.Size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cake.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
				lowest = math.min(lowest, p.Y)
			end
		end
	end
	for _, hp in hits do
		local top = hp.Position.Y + hp.Size.Y / 2
		if hp.Name == "Rug" then
			-- the rug may be tilted a little; its top is close to its centre + half its thickness
			top = hp.Position.Y + 0.1
		end
		if lowest <= top + self.cfg.FloorTouch then
			return true
		end
	end
	return false
end

function Session.PoseBody(self: Session)
	local cake = self:Cake()
	local hand = self.rig.hand.Position
	-- look at the hand while it works, at the cake when the hand rests near the body
	local want = hand
	if cake and not self.rig:Held() and (hand - self.rig.ik.hip).Magnitude < 3.6 then
		want = cake.Position
	end
	if self.look == Vector3.zero then
		self.look = want
	end
	self.look = self.look:Lerp(want, 0.15)
	local pose = self.rig:Pose(self.look)
	self.body:Pose(pose)
	self.body.mouth = pose.mouth
end

-- Which way the fork's tip is going (+1 away from him, -1 toward him, 0 still), from its motion this frame.
local function tipHeading(self: Session, dt: number): number
	local tip = self.rig:TipPosition()
	if not tip then
		self.lastTip = nil
		return 0
	end
	local last = self.lastTip
	self.lastTip = tip
	if not last or dt <= 0 then
		return 0
	end
	local out = Vector3.new(tip.X - self.rig.ik.hip.X, 0, 0).Unit
	local v = (tip - last):Dot(out) / dt
	return if v > 0.6 then 1 elseif v < -0.6 then -1 else 0
end

-- Is this point behind (inside) the table rail or lip part, seen from outside the table?
local function behind(tbl: BasePart, rp: BasePart, p: Vector3): boolean
	local thin = if rp.Size.X < rp.Size.Z then rp.CFrame.XVector else rp.CFrame.ZVector
	local inward = if (tbl.Position - rp.Position):Dot(thin) >= 0 then thin else -thin
	return (p - rp.Position):Dot(inward) > 0
end

-- The forgiving catch. Tines that touch a rail (or the lip) from behind latch on with a short rope: a rope only
-- pulls, so steady pulls drag the table and pushing forward just goes slack. The latch lets go when the player
-- clearly pushes forward (slack past Config.CatchSlack), lifts the tines well above the rail, or lets go of the fork.
-- Moving away from him, tines pass over rails and the lip (one-way), so re-hooking never shoves the table away.
function Session.StepHook(self: Session, dt: number)
	local held = self.rig:Held()
	local tblModel = self:Find("Table")
	local tbl = tblModel and tblModel.PrimaryPart
	local holdingFork = held ~= nil and held:GetAttribute("Kind") == "Fork"
	local heading = tipHeading(self, dt)
	for _, nc in self.railNC do
		nc.Enabled = holdingFork and heading > 0 and self.latch == nil
	end
	local latch = self.latch
	if latch then
		local a0 = latch.Attachment0 :: Attachment
		local a1 = latch.Attachment1 :: Attachment
		local gap = (a0.WorldPosition - a1.WorldPosition).Magnitude
		local rp = self.latchPart :: BasePart
		local lifted = a0.WorldPosition.Y > rp.Position.Y + rp.Size.Y / 2 + self.cfg.CatchLift
		if not holdingFork or lifted or gap < latch.Length - self.cfg.CatchSlack or not rp.Parent then
			latch:Destroy()
			a0:Destroy()
			a1:Destroy()
			self.latch = nil
			self.latchPart = nil
		end
	end
	local hk: string? = nil
	if holdingFork and tblModel and tbl then
		for _, t in self.tines do
			for _, p in t:GetTouchingParts() do
				if p.Parent == tblModel then
					local isRail = string.sub(p.Name, 1, 4) == "Rail"
					local isLip = string.sub(p.Name, 1, 3) == "Lip"
					if (isRail or isLip) and behind(tbl, p, t.Position) then
						hk = if isRail then "rail" else (hk or "lip")
						if not self.latch and heading <= 0 then
							local a0 = Instance.new("Attachment")
							a0.Name = "CatchTine"
							a0.Parent = t
							local a1 = Instance.new("Attachment")
							a1.Name = "CatchRail"
							local lp = p.CFrame:PointToObjectSpace(t.Position)
							local h = p.Size / 2
							a1.Position = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
							a1.Parent = p
							local rope = Instance.new("RopeConstraint")
							rope.Name = "Catch"
							rope.Attachment0 = a0
							rope.Attachment1 = a1
							rope.Length = (a0.WorldPosition - a1.WorldPosition).Magnitude + 0.05
							rope.Visible = false
							rope.Parent = t
							self.latch = rope
							self.latchPart = p
						end
					end
				end
			end
		end
	end
	if self.latch then
		hk = hk or (if self.latchPart and string.sub((self.latchPart :: BasePart).Name, 1, 3) == "Lip" then "lip" else "rail")
	end
	if hk and not self.hooked then
		self.hooks += 1
		self.onEvent("hook", hk)
	end
	self.hooked = hk
end

function Session.Step(self: Session, dt: number)
	self.now += dt
	workspace.Gravity = self.cfg.Gravity
	self.rig:Step(dt)
	self:PoseBody()
	if self.state == "play" then
		self.smash:Step(dt, self.now, self.rig:Held())
		-- a hard jerk of the fork tears the cake off the tines (and it flies on with its own speed)
		local tine = self.spearTine
		if self.spearJoint and tine then
			local v = tine.AssemblyLinearVelocity
			if (v - self.spearV).Magnitude / math.max(dt, 1 / 240) >= self.cfg.SpearBreakAccel then
				(self.spearJoint :: Instance):Destroy()
				self.spearJoint = nil
				self.onEvent("unspear", nil)
			end
			self.spearV = v
		end
		local cake = self:Cake()
		-- has the player touched anything yet? (the safety net below only covers an untouched room)
		if not self.touched then
			for _, p in self.rig.hand:GetTouchingParts() do
				local m = p:FindFirstAncestorOfClass("Model")
				if m and m.Parent == self.folder and m:GetAttribute("Grab") ~= nil then
					self.touched = true
					break
				end
			end
		end
		-- the fork's tines caught behind the table's low rail or under its lip
		self:StepHook(dt)
		if self:CakeOnFloor() and not self.touched then
			-- safety net: the cake fell before the player touched anything (a physics hiccup). Put the room back
			-- quietly and note it for the playtest report.
			self.autoFixes += 1
			table.insert(self.notes, string.format("cake fell untouched %.1fs after a reset; room put back", self.now - self.stateAt))
			self.onEvent("autofix", nil)
			self:Reset()
			return
		end
		if self:CakeOnFloor() then
			self.state = "lost"
			self.stateAt = self.now
			self.drops += 1
			self.rig:Release()
			self.onEvent("lost", nil)
		elseif cake and (cake.Position - self:Mouth()).Magnitude <= self.cfg.MouthReach then
			self.winSince = self.winSince or self.now
			if self.now - (self.winSince :: number) >= self.cfg.WinHold then
				self.state = "won"
				self.stateAt = self.now
				self.wins += 1
				self.onEvent("won", nil)
			end
		else
			self.winSince = nil
		end
	elseif self.state == "lost" then
		self.smash:Step(dt, self.now, self.rig:Held())
		if self.now - self.stateAt >= self.cfg.LoseBeat then
			self:Reset()
		end
	end
end

function Session.Destroy(self: Session)
	for _, c in self.conns do
		c:Disconnect()
	end
	if self.folder then
		self.folder:Destroy()
	end
end

return Session
