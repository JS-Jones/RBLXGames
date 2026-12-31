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
		local hk: string? = nil
		local held = self.rig:Held()
		local tableModel = self:Find("Table")
		if held and held:GetAttribute("Kind") == "Fork" and tableModel then
			for _, t in self.tines do
				for _, p in t:GetTouchingParts() do
					if p.Parent == tableModel then
						if string.sub(p.Name, 1, 4) == "Rail" then
							hk = "rail"
						elseif string.sub(p.Name, 1, 3) == "Lip" and hk == nil then
							hk = "lip"
						end
					end
				end
			end
		end
		if hk and not self.hooked then
			self.hooks += 1
			self.onEvent("hook", hk)
		end
		self.hooked = hk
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
