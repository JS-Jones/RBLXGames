--!strict
--[[
	Session: one play of the room (gameplay engineer). Builds the props of its level (Levels), the shared rig and the body,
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
	s:LoadLevel(n) / s.level                         play level n (Levels.luau) from a fresh room; onEvent("level", n)
	s.attempt, s.medals                              this try's counts; on "won" the medals it earned (Levels.Medals)
	s:SetInput(at, down)                             the cursor on the play plane and the button, for s.act (Sim/Acts)
	s:Visit(who) / s:Stage(act, opts)                a friend's house / an act outside the list; LoadLevel ends either
	s:StartBridge(): boolean                         after a win: set up the next scene in view (Sim/Stage); s.hurry = faster
	s:Guest(who, x)                                  a friend in their own chair by the back wall (s.guests)
	s:Poke(part, pos)                                a tap that grabbed nothing hit the character: onEvent("poke", { part, pos })
	s:PlaneMouth(): Vector3                          the mouth on the play plane (the win test)
	s.stats: Stats, s.diag: Diag, s:ResetDiag()      the player's attempts / what the physics check reads
	s.onEvent: (kind: string, data: any) -> ()       "won", "lost", "reset", "smash", "spear", "unspear", "grab", "poke", "gust", "ring", "missed", "windup", "bridged" (everything is in place for the next scene), "thrown", "caught", "dropped", "bookback", "splash", "act" ({ kind, data }: Sim/Acts), "shimmy" ("turn", "go", "lift", "land", "bonk", "save", "fell", "up", "arrived"),
	                                                 "wobble" (pulled too fast: a warning), "fling" (a hard yank threw it),
	                                                 "hook" (data "rail" | "lip": the fork's tines caught), "autofix"
	s.touched, s.hooked, s.hooks, s.autoFixes, s.notes  safety net: the cake falling before the player touched
	                                                 anything puts the room back quietly (noted in s.notes)
	s:TrySpear(tine, cakePart): boolean              the fork's tines touched the cake (Touched calls it; tests too)
	s.resets: number, s.wins: number, s.drops: number
	Lose: the cake touches the floor (or the rug), or leaves the room. A beat (Config.LoseBeat), then the reset;
	the room is playable again Config.ResetTime after the drop. Win: the cake within Config.MouthReach of the mouth.
]]

local Props = require(script.Parent.Props)
local Shimmy = require(script.Parent.Shimmy)
local Levels = require(script.Parent.Levels)
local Rig = require(script.Parent.Rig)
local Smash = require(script.Parent.Smash)
local Bodies = require(script.Parent.Bodies)
local Plane = require(script.Parent.Plane)
local Looks = require(script.Parent.Looks)
local IK = require(script.Parent.IK)
local Acts = script.Parent.Acts
local Stage = require(script.Parent.Stage)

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
	latchAt: number,
	fastFor: number,
	rearm: number, -- after a catch ends, seconds of reaching out (tip moving away) before the next catch
	armed: boolean,
	wobbleAt: number,
	latchX: number,
	ghost: boolean,
	who: string, -- who sits in the chair in this level (the level's own character, or bodyName)
	staged: { act: string, opts: any }?,
	visiting: string?, -- whose house this is, on a visit
	act: any, -- this scene's own model (Sim/Acts), if it has one
	input: any, -- { at, down, pressed, released }: the cursor on the plane, for the act
	guests: { any },
	left: { any }, -- what lies about in this scene (Sim/Stage)
	bridge: any, -- on the way to the next scene (Sim/Stage.Bridges)
	seat: any, -- where the chair stands in this scene, if not at home
	hurry: boolean,
	carry: any,
	shimmy: Shimmy.State?, -- the chair on the move (Ring Ring)
	leanInput: number, -- -1..1, from the player
	going: string, -- "" | "look" | "turn" | "go" | "there"
	goAt: number,
	fresh: boolean, -- just arrived at this level (not a reset): the camera shows the way first
	chairRest: CFrame,
	ringAt: number,
	goalDone: boolean, -- switched off, caught enough, window shut
	nextAt: number,
	parcel: Model?,
	parcelWas: string, -- "" | "air" | "held" | "done"
	ringN: number,
	bookAt: { [Model]: number },
	planeAnchor: Attachment,
	ghostAt: number,
	gust: string, -- "calm" | "warn" | "blow"
	locks: { { model: Model, att: Attachment } },
	cakeV: Vector3?,
	jerks: { { t: number, a: number } },
	spearOffAt: number,
	stats: Stats,
	diag: Diag,
	level: number,
	attempt: Attempt,
	medals: any,
}, Session))

-- This room's try (reset by every build): what the level's medals are judged on.
export type Attempt = {
	pulls: number,
	catches: number,
	smashes: number,
	cupGrabs: number,
	spears: number,
	spills: number, -- things that went wrong in an act (a snapped line, a spilled cup, a fall)
	lazy: boolean, -- an act's True Lazy way was done
	gusts: number,
	rings: number,
	falls: number,
	wobbles: number,
	missed: number,
	caught: number,
	thrown: number,
	tiltMax: number,
	tableStartX: number,
	tableX: number,
	tableMoved: number,
}

-- The player's own attempts (kept across resets; the physics check prints a short note of them).
export type Stats = {
	startedAt: number,
	rooms: number,
	firstHookAt: number?,
	firstWinAt: number?,
	pulls: number,
	forkGrabs: number,
	rugGrabs: number,
	wins: number,
	losses: { string },
}

-- What the physics check reads (reset per check with s:ResetDiag()).
export type Diag = {
	cakeJerkMax: number, -- the largest acceleration of the cake (studs/s^2), in the hand or not
	offPlane: number, -- the farthest any locked body got off the play plane (studs)
	offWho: string,
	tiltMax: number, -- the table's largest tilt (degrees)
	latchHeldMax: number, -- the longest a catch lasted (s)
	latchCount: number,
	lastRelease: string, -- why the last catch let go: "push", "lift", "let go", "gone"
	lastHold: number,
	lastPullMoved: number, -- how far the table came in during the last catch (studs, + toward him)
	lossCause: string,
	spearAlong: number, -- the fastest tine poke into the cake along the fork (studs/s)
}

-- what Session.StepCarry brings along
local RIDES: { [any]: boolean } = { Cake = true, Plate = true, Saucer = true, Teacup = true, Teapot = true, Book = true, Handset = true }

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
		latchAt = 0,
		fastFor = 0,
		rearm = 0,
		armed = true,
		wobbleAt = -10,
		latchX = 0,
		ghost = false,
		who = bodyName or "StandIn",
		staged = nil,
		visiting = nil,
		act = nil,
		input = { at = Vector3.new(0, 4, 0), down = false, pressed = false, released = false },
		guests = {},
		left = {},
		bridge = nil,
		seat = nil,
		hurry = false,
		carry = nil,
		shimmy = nil,
		leanInput = 0,
		going = "",
		goAt = 0,
		fresh = true,
		chairRest = CFrame.identity,
		ringAt = 0,
		goalDone = false,
		nextAt = 0,
		parcel = nil,
		parcelWas = "",
		ringN = 0,
		bookAt = {},
		planeAnchor = nil :: any,
		ghostAt = -math.huge,
		gust = "calm",
		locks = {},
		cakeV = nil,
		jerks = {},
		spearOffAt = -10,
		stats = { startedAt = 0, rooms = 0, firstHookAt = nil, firstWinAt = nil, pulls = 0, forkGrabs = 0, rugGrabs = 0, wins = 0, losses = {} },
		diag = nil :: any,
		level = 1,
		attempt = nil :: any,
		medals = nil,
	}, Session)
	self:ResetDiag()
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
	local goal = self:Goal()
	local m = self:Find(if goal == "ear" then "Handset" else "Cake")
	return if m then m.PrimaryPart else nil
end

-- What this level wants: "mouth" (eat the cake) or "ear" (answer the telephone).
function Session.Goal(self: Session): string
	local lv = Levels.List[self.level]
	if self.visiting then
		return "visit"
	end
	return if lv and lv.goal then lv.goal else "mouth"
end

-- Where the goal thing has to come, on the play plane.
function Session.GoalSpot(self: Session): Vector3
	local m = self:PlaneMouth()
	return if self:Goal() == "ear" then m + Vector3.new(-self.rig.face * self.cfg.EarBack, self.cfg.EarUp, 0) else m
end

function Session.Mouth(self: Session): Vector3
	return self.body and self.body.mouth or Vector3.zero
end

-- The mouth as the play plane sees it (the win test): the cake only has to come to his mouth on the plane.
function Session.PlaneMouth(self: Session): Vector3
	local m = self:Mouth()
	return if self.cfg.PlaneLock then Vector3.new(m.X, m.Y, self.cfg.PlaneZ) else m
end

function Session.TrySpear(self: Session, tine: BasePart, other: BasePart): boolean
	if self:Goal() ~= "mouth" then
		return false -- nobody spears a telephone
	end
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
	self.diag.spearAlong = math.max(self.diag.spearAlong, along)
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
	self.attempt.spears += 1
	self.onEvent("spear", other)
	return true
end

-- While the fork is hooked (or the hand drags the table or the rug), the fork and the hand pass freely by whatever
-- stands on the table: the fork's shaft lies across the tabletop and would hold the cake back.
function Session.StepGhost(self: Session)
	local held = self.rig:Held()
	local kind = held and held:GetAttribute("Kind")
	if self.latch or kind == "Table" or kind == "Rug" then
		self.ghostAt = self.now
	end
	local want = self.now - self.ghostAt < 0.5
	if want == self.ghost then
		return
	end
	self.ghost = want
	local group = if want then Plane.GHOST else "Default"
	self.rig.hand.CollisionGroup = group
	local fork = self:Find("Fork")
	for _, p in if fork then fork:GetChildren() else {} do
		if p:IsA("BasePart") then
			p.CollisionGroup = group
		end
	end
end

-- How fast a table may come before it counts as a yank: pulled by the rug it starts harder, so it gets more.
function Session.FlingSpeed(self: Session): number
	local held = self.rig:Held()
	return self.cfg.PullFlingSpeed * (if held and held:GetAttribute("Kind") == "Rug" then 1.7 else 1)
end

-- Things ride what they stand on: while a table, rug or train moves, whatever rests on it (directly or stacked) is
-- eased to the same speed along the floor, so a pull brings the cake and the cups along instead of sliding out from
-- under them. Not while it's held or speared, falling, or on a table tipped past 20 degrees; a yank past
-- Config.PullFlingSpeed still leaves them behind.
function Session.StepCarry(self: Session, dt: number)
	if dt <= 0 then
		return
	end
	local held = self.rig:Held()
	local k = 1 - math.exp(-self.cfg.CarryGrip * dt)
	local done: { [Instance]: boolean } = {} -- each thing rides only what it stands on: the table before the rug under it
	for _, kind in { "Table", "Rug" } do
		local host = self:Find(kind)
		local hp = host and host.PrimaryPart
		if not (host and hp) then
			continue
		end
		local hv = hp.AssemblyLinearVelocity
		local go = math.abs(hv.X) >= 0.15 and math.abs(hv.X) <= self:FlingSpeed() and hp.CFrame.UpVector.Y >= 0.94
		local top = hp.Position.Y + hp.Size.Y / 2
		local half = hp.Size.X / 2
		for _, m in self.folder:GetChildren() do
			local root = if m:IsA("Model") and m ~= host and m ~= held and not done[m] then m.PrimaryPart else nil
			local what = m:GetAttribute("Kind")
			if not root or root.Anchored or not RIDES[what] then
				continue
			end
			if what == "Cake" and self.spearJoint then
				continue
			end
			local base = (m :: Model):GetPivot().Position
			local v = root.AssemblyLinearVelocity
			-- resting: over the host, not falling or flying, upright enough to be standing, no higher than a stack
			if math.abs(base.X - hp.Position.X) <= half and base.Y > top - 0.25 and base.Y < top + 3.2 then
				done[m] = true
				if not go or math.abs(v.Y) >= 2 then
					continue
				end
				root.AssemblyLinearVelocity = Vector3.new(v.X + (hv.X - v.X) * k, v.Y, v.Z)
			end
		end
	end
end

-- Catch!: a parcel sails in from the left every few seconds (after a warning) and floats down past the hand. Held
-- before it lands = caught; Config.CatchCount catches win.
function Session.ThrowParcel(self: Session): Model
	local cfg = self.cfg
	local from = Vector3.new(-8.6, 4.6, cfg.PlaneZ)
	local right = self.seat ~= nil -- by the telephone: out of the hatch in the end wall
	-- a landing spot within easy reach, a different one each time
	local spots = { Vector3.new(3.4, 4.6, 0), Vector3.new(1.6, 5.6, 0), Vector3.new(4.2, 6.4, 0), Vector3.new(2.4, 3.6, 0) }
	if right then
		from = Vector3.new(32.2, 3.3, cfg.PlaneZ)
		spots = { Vector3.new(30.6, 4.6, 0), Vector3.new(29.4, 5.6, 0), Vector3.new(31.0, 6.2, 0), Vector3.new(29.8, 3.8, 0), Vector3.new(30.2, 6.6, 0) }
	end
	local to = spots[self.attempt.thrown % #spots + 1]
	local g = cfg.Gravity * (1 - cfg.ParcelFloat)
	local t = cfg.ParcelAir
	local cf = CFrame.new(from)
	local m = Props.Build("Parcel", cf, self.folder)
	local root = m.PrimaryPart :: BasePart
	for _, l in Plane.Lock(root, self.planeAnchor, cfg) do
		l:SetAttribute("Parcel", true)
	end
	local a = Instance.new("Attachment")
	a.Parent = root
	local lift = Instance.new("VectorForce")
	lift.Name = "Lift"
	lift.ApplyAtCenterOfMass = true
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.Attachment0 = a
	lift.Force = Vector3.new(0, root.AssemblyMass * cfg.Gravity * cfg.ParcelFloat, 0)
	lift.Parent = root
	root.AssemblyLinearVelocity = Vector3.new((to.X - from.X) / t, (to.Y - from.Y) / t + g * t / 2, 0)
	root.AssemblyAngularVelocity = Vector3.new(0, 0, -5)
	Looks.Dress(m, cf)
	self.attempt.thrown += 1
	return m
end

function Session.StepCatch(self: Session)
	if self:Goal() ~= "catch" or self.goalDone then
		return
	end
	local p = self.parcel
	local root = p and p.PrimaryPart
	if p and root and self.parcelWas == "air" then
		if self.rig:Held() == p then
			self.parcelWas = "held"
			self.attempt.caught += 1
			self.onEvent("caught", self.attempt.caught)
			if self.attempt.caught >= self.cfg.CatchCount then
				self.goalDone = true
				return
			end
			self.nextAt = self.now + 1.6
		elseif root.Position.Y < 0.75 then
			self.parcelWas = "done"
			self.onEvent("dropped", p)
			self.nextAt = self.now + 1.2
		end
	end
	if self.now >= self.nextAt then
		if self.parcelWas ~= "warn" and self.parcelWas ~= "air" then
			if p then
				if self.rig:Held() == p then
					self.rig:Release()
				end
				p:Destroy()
				self.parcel = nil
			end
			self.parcelWas = "warn"
			self.nextAt = self.now + self.cfg.ParcelWarn
			self.onEvent("windup", nil)
		elseif self.parcelWas == "warn" then
			self.parcel = self:ThrowParcel()
			self.parcelWas = "air"
			self.nextAt = self.now + self.cfg.ParcelEvery
			self.onEvent("thrown", self.parcel)
		else
			self.parcelWas = "done" -- it got stuck somewhere: move on
			self.nextAt = self.now + 0.5
		end
	end
end

-- Thrown things that have come to rest out of reach return to the stool after Config.BookBack.
function Session.Return(self: Session, kind: string, skip: { [Model]: boolean }?): number
	local top = 0
	for _, b in self:FindAll(kind) do
		local root = b.PrimaryPart
		if not root or root.Anchored or self.rig:Held() == b or (skip and skip[b]) then
			continue
		end
		top = math.max(top, root.AssemblyLinearVelocity.Magnitude)
		local away = root.Position.X < 1 or root.Position.Y < 1 and math.abs(root.Position.X - Levels.StoolX) > 1.2
		if away and root.AssemblyLinearVelocity.Magnitude < 1.5 then
			local t0 = self.bookAt[b]
			if not t0 then
				self.bookAt[b] = self.now
			elseif self.now - t0 > self.cfg.BookBack then
				self.bookAt[b] = nil
				b:PivotTo(CFrame.new(Levels.StoolX, 3.9, self.cfg.PlaneZ))
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				self.onEvent("bookback", b)
			end
		else
			self.bookAt[b] = nil
		end
	end
	return top
end

-- Laundry Basketball: a sock that drops into the basket stays there; Config.TossCount of them win. The tiny striped one
-- isn't his, and never stays: it's back on the stool a moment later.
function Session.StepToss(self: Session)
	if self:Goal() ~= "toss" or self.goalDone then
		return
	end
	local inside: { [Model]: boolean } = {}
	for _, kind in { "Sock", "TinySock" } do
		for _, c in self:FindAll(kind) do
			local root = c.PrimaryPart
			if not root then
				continue
			end
			if c:GetAttribute("InTub") then
				inside[c] = true
			elseif self.rig:Held() ~= c and math.abs(root.Position.X - self.cfg.TubX) < 1.25 and root.Position.Y < 1.5 then
				if kind == "TinySock" then
					c:PivotTo(CFrame.new(Levels.StoolX, 3.9, self.cfg.PlaneZ))
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					self.onEvent("act", { kind = "tinysock" })
					continue
				end
				c:SetAttribute("InTub", true)
				inside[c] = true
				self.attempt.caught += 1
				root.Anchored = true -- it stays where it fell, out of the way of the next one
				c:PivotTo(CFrame.new(self.cfg.TubX - 0.9 + (self.attempt.caught - 1) * 0.6, 0.9, self.cfg.PlaneZ - 0.3) * CFrame.Angles(0, 0, self.attempt.caught * 1.3))
				for _, p in c:GetChildren() do
					if p:IsA("BasePart") then
						p.CanCollide = false
					end
				end
				self.onEvent("splash", self.attempt.caught)
				if self.attempt.caught >= self.cfg.TossCount then
					self.goalDone = true
					return
				end
			end
		end
	end
	self:Return("Sock", inside)
	self:Return("TinySock", inside)
end

-- ------------------------------------------------------------------ acts (Sim/Acts): the scenes with a model of their own
-- The player's input for the act, set by App every frame (and by tests).
function Session.SetInput(self: Session, at: Vector3, down: boolean)
	local was = self.input.down
	self.input = { at = Vector3.new(at.X, at.Y, self.cfg.PlaneZ), down = down,
		pressed = self.input.pressed or down and not was, released = self.input.released or was and not down } -- an edge waits for the next step
end

function Session.StepAct(self: Session, dt: number)
	local act = self.act
	if not act then
		return
	end
	if self.goalDone then
		self.input = { at = self.input.at, down = false, pressed = false, released = false }
	end
	act:Step(dt, self.input)
	self.input.pressed, self.input.released = false, false
	if not act.rig then
		-- his hand goes where the act wants it, never past his reach
		local want = act.hand or self.input.at
		local seat = act.seat
		if seat then
			local face = if seat.yaw > math.pi / 2 then 1 else -1
			if self.rig.atX ~= seat.x or self.rig.face ~= face then
				self.rig:Place(seat.x, face)
			end
		end
		local t = IK.clampTarget(self.rig.ik, want)
		t = Vector3.new(t.X, t.Y, self.cfg.PlaneZ)
		self.rig.target = t
		self.rig.align.Position = t
		self.rig.hand.Anchored = true
		self.rig.hand.Transparency = if Looks.body then 1 else 0 -- his own paw is there; the physical one is only in the way
		local p = self.rig.hand.Position
		self.rig.hand.CFrame = CFrame.new(if seat or (p - t).Magnitude > 4 then t else p:Lerp(t, 1 - math.exp(-16 * dt)))
	end
	if act.done then
		self.goalDone = true
	end
end

-- Another of the friends, sitting in their own chair by the back wall, facing the camera (x along the room).
function Session.Guest(self: Session, who: string, x: number)
	if Looks.body == nil then
		return
	end
	local ik = IK.rig(self.cfg)
	local hold = Instance.new("Folder")
	hold.Name = "Guest" .. who
	hold.Parent = self.folder
	local b = Looks.body(who, hold)
	b:Pose(IK.solve(ik, Vector3.new(ik.hip.X - 3.1, ik.hip.Y + 0.35, self.cfg.HipZ + 1.5), Vector3.new(-6, 5, 0)))
	local spot = CFrame.new(x, 0, -2.3) * CFrame.Angles(0, math.rad(68), 0) * CFrame.new(-self.cfg.HipX, 0, -self.cfg.HipZ)
	for _, p in b.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = spot * p.CFrame
		end
	end
	-- a round velvet pouf under each of them
	for i, v in { Vector3.new(1.75, 3.9, 0.9), Vector3.new(0.3, 4.1, 1.92), Vector3.new(0.24, 4.1, 0.14) } do
		local p = Instance.new("Part")
		p.Name = "Pouf"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(v.X, v.Y, v.Y)
		p.CFrame = CFrame.new(x, v.Z, -2.3) * CFrame.Angles(0, 0, math.rad(90))
		p.Color = if i == 1 then Color3.fromRGB(176, 72, 60) else Color3.fromRGB(214, 168, 84)
		p.Material = Enum.Material.Fabric
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = hold
	end
	table.insert(self.guests, { who = who, body = b, x = x })
end

-- The telephone rings every Config.RingEvery seconds; after RingCount rings the caller gives up, and tries again a
-- little later. Never a hard fail: a missed call only costs the stamp and some dignity.
function Session.StepRing(self: Session)
	if self:Goal() ~= "ear" or self.now < self.ringAt then
		return
	end
	if self.ringN >= self.cfg.RingCount then
		self.ringN = 0
		self.attempt.missed += 1
		self.ringAt = self.now + self.cfg.RingPause
		self.onEvent("missed", self.attempt.missed)
		return
	end
	self.ringN += 1
	self.attempt.rings += 1
	self.ringAt = self.now + self.cfg.RingEvery
	self.onEvent("ring", self.ringN)
end

function Session.ResetDiag(self: Session)
	self.diag = { cakeJerkMax = 0, offPlane = 0, offWho = "", tiltMax = 0, latchHeldMax = 0, latchCount = 0, lastRelease = "", lastHold = 0, lastPullMoved = 0, lossCause = "", spearAlong = 0 }
end

-- A short look at a friend's house: their room, them in their chair, nothing to play. LoadLevel ends it.
function Session.Visit(self: Session, who: string)
	self.visiting = who
	self.staged = nil
	self:Reset()
end

-- An act on its own, outside the list of scenes (the secret ending). LoadLevel ends it.
function Session.Stage(self: Session, act: string, opts: any)
	self.visiting = "Mortimer"
	self.staged = { act = act, opts = opts }
	self:Reset()
end

function Session.Build(self: Session)
	Plane.Groups()
	local f = Instance.new("Folder")
	f.Name = "Play"
	self.folder = f
	local visiting = self.visiting
	for _, it in if visiting then Levels.Visit else Levels.Items(self.level) do
		local m = Props.Build(it.name, it.cf, f, it.opts)
		if RIDES[it.name] then
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") then
					p.CollisionGroup = Plane.RIDE
				end
			end
		end
		if it.name == (if self:Goal() == "ear" then "Handset" else "Cake") then
			m:SetAttribute("Wanted", true)
		end
		Looks.Dress(m, it.cf)
	end
	-- the one play plane: every loose prop (and the hand, below) moves only in it
	local anchor = Plane.Anchor(f, self.cfg)
	self.planeAnchor = anchor
	self.locks = {}
	for _, m in f:GetChildren() do
		local root = if m:IsA("Model") then m.PrimaryPart else nil
		if root and not root.Anchored and m:GetAttribute("Grab") ~= nil then
			local made = Plane.Lock(root, anchor, self.cfg)
			if made[1] then
				table.insert(self.locks, { model = m :: Model, att = made[1] :: Attachment })
			end
		end
	end
	local room = self:Find("Room") :: Model
	local chair = self:Find("Chair") :: Model
	local rug = self:Find("Rug") -- some levels have bare boards
	self.floorParts = { room:FindFirstChild("Floor") :: BasePart }
	if rug then
		table.insert(self.floorParts, rug.PrimaryPart :: BasePart)
	end
	self.rig = Rig.new(f, self.cfg, { chair })
	self.chairRest = chair:GetPivot()
	self.shimmy = nil
	self.leanInput = 0
	self.going = ""
	local lvl = Levels.List[self.level]
	if lvl and lvl.shimmy and not visiting then
		local blocks = {}
		for _, b in Levels.Blocks do
			table.insert(blocks, { x = b.x, need = math.rad(b.need) })
		end
		self.shimmy = Shimmy.new(self.cfg, self.cfg.HipX, self.cfg.HipX, self.cfg.ChairStop, blocks)
		self.going = "look"
		self.goAt = self.now + (if self.fresh then self.cfg.ShimmyIntro else 0.6)
		self.rig.hand.Anchored = true -- his hands are busy holding on
	end
	self.fresh = false
	self.seat = if lvl and not visiting then Stage.Seats[self.level] else nil
	if self.seat then
		self.rig:Place(self.seat.x, self.seat.face)
	end
	Plane.Lock(self.rig.hand, anchor, self.cfg)
	-- the hand passes through the rug (it can't pin it to the floor by pressing on it) but still grabs it
	for _, rp in if rug then rug:GetDescendants() else {} do
		if rp:IsA("BasePart") then
			local nc = Instance.new("NoCollisionConstraint")
			nc.Part0 = self.rig.hand
			nc.Part1 = rp
			nc.Parent = self.rig.hand
		end
	end
	self.rig.onGrab = function(m: Model)
		local kind = m:GetAttribute("Kind")
		if kind == "Handset" then
			local hook = self:Find("PhoneHook")
			local hol = hook and hook.PrimaryPart and hook.PrimaryPart:FindFirstChild("Holster")
			if hol then
				hol:Destroy()
			end
		end
		if kind == "Fork" then
			local pot = self:Find("ForkStand")
			local hol = pot and pot.PrimaryPart and pot.PrimaryPart:FindFirstChild("Holster")
			if hol then
				hol:Destroy()
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "Look" then
						p.CanCollide = true
					end
				end
				self.ghostAt = self.now + 0.6 -- drawing it out doesn't knock the cake or the cups over
			end
			self.stats.forkGrabs += 1
			if not self:Find("Table") and not self.act then
				self.attempt.pulls += 1 -- no table to pull: each go with the fork counts
			end
		elseif kind == "Rug" then
			self.stats.rugGrabs += 1
		elseif kind == "Sock" or kind == "TinySock" then
			self.attempt.pulls += 1 -- each sock taken up is a throw
		elseif kind == "Teacup" or kind == "Saucer" then
			self.attempt.cupGrabs += 1
		end
		-- taking the cake in the hand pulls it off the fork
		if m:GetAttribute("Kind") == "Cake" and self.spearJoint then
			(self.spearJoint :: Instance):Destroy()
		end
		self.touched = true
		self.onEvent("grab", m)
	end
	-- the telephone's cord
	local phone, handset = self:Find("Phone") or self:Find("PhoneHook"), self:Find("Handset")
	if phone and phone.PrimaryPart and handset and handset.PrimaryPart then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(-0.6, 0, 0)
		a0.Parent = phone.PrimaryPart
		a1.Position = Vector3.new(-0.7, 0, 0)
		a1.Parent = handset.PrimaryPart
		local cord = Instance.new("RopeConstraint")
		cord.Name = "Cord"
		cord.Attachment0 = a0
		cord.Attachment1 = a1
		cord.Length = self.cfg.CordLen
		cord.Visible = true
		cord.Thickness = 0.09
		cord.Color = BrickColor.new("Black")
		cord.Parent = phone.PrimaryPart
		if self:Find("PhoneHook") then
			-- it hangs on its hook until it's taken
			a0.Position = Vector3.new(0.5, -0.9, 0)
			local w = Instance.new("WeldConstraint")
			w.Name = "Holster"
			w.Part0 = phone.PrimaryPart
			w.Part1 = handset.PrimaryPart
			w.Parent = phone.PrimaryPart
		end
	end
	self.smash = Smash.new(f, self.cfg, Props)
	self.smash.born = self.now
	self.smash.onBreak = function(m: Model, pos: Vector3)
		self.attempt.smashes += 1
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
	-- the fork waits in its stand until it's taken
	local stand = self:Find("ForkStand")
	if fork and fork.PrimaryPart and stand and stand.PrimaryPart then
		local w = Instance.new("WeldConstraint")
		w.Name = "Holster"
		w.Part0 = stand.PrimaryPart
		w.Part1 = fork.PrimaryPart
		w.Parent = stand.PrimaryPart
		-- in its stand it's in nobody's way: the hand and the table pass it
		for _, p in fork:GetChildren() do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end
	self.latch = nil
	self.latchPart = nil
	self.ghost = false
	self.ringAt = self.now + 1.5
	self.goalDone = false
	self.nextAt = self.now + 2.5
	self.parcel = nil
	self.parcelWas = ""
	self.ringN = 0
	self.ghostAt = -math.huge
	self.gust = "calm"
	self.lastTip = nil
	self.cakeV = nil
	table.clear(self.jerks)
	self.stats.rooms += 1
	local tm = self:Find("Table")
	local tx = if tm and tm.PrimaryPart then (tm.PrimaryPart :: BasePart).Position.X else 0
	self.attempt = { pulls = 0, catches = 0, smashes = 0, cupGrabs = 0, spears = 0, spills = 0, lazy = false, gusts = 0, rings = 0, falls = 0, wobbles = 0, missed = 0, caught = 0, thrown = 0, tiltMax = 0, tableStartX = tx, tableX = tx, tableMoved = 0 }
	self.medals = nil
	local lb = Looks.body
	local lv = Levels.List[self.level]
	self.who = visiting or self.bodyName
	self.body = if lb then lb(self.who, f) else Bodies.Build(self.who, f)
	f.Parent = self.parent
	self.bridge = nil
	self:LayOut(f)
	self.state = "play"
	self.stateAt = self.now
	self.winSince = nil
	self.touched = false
	self.hooked = nil
	self.spearJoint = nil
	self.look = if self.carry then self.carry.look else Vector3.zero
	self.act = nil
	self.guests = {}
	self.input = { at = self.input.at, down = self.input.down, pressed = false, released = false }
	local play: any = if visiting then self.staged else lv
	if play and play.act then
		self.act = (require(Acts:FindFirstChild(play.act) :: ModuleScript) :: any).new(self, play.opts or {})
		if self.carry and not self.act.seat then
			self.rig.hand.CFrame = CFrame.new(self.carry.hand)
		end
		self:StepAct(1 / 60)
	end
	self:PoseBody()
end

-- The day's things lying about: scenery, out of the way, never part of the play.
function Session.LayOut(self: Session, f: Folder)
	self.left = {}
	if self.visiting then
		return
	end
	for _, l in Stage.LeftAt(self.level) do
		local m = Stage.Make(l.kind, l.variant)
		m.Name = "Left" .. l.kind
		m:SetAttribute("Kind", nil)
		m:PivotTo(l.cf)
		m.Parent = f
		if l.pose then
			Stage.Pose(m, l.pose, 0, -1)
		end
		table.insert(self.left, { kind = l.kind, variant = l.variant, model = m })
	end
	local bn = Levels.Find("Up the Bunting")
	if self.level > bn and self.level < Levels.Count then
		(require(Acts.Bunting) :: any).Hung(self, Levels.List[bn].opts)
	end
end

-- On to the next scene, in view (Stage.Bridges): everything it needs comes from somewhere, everything it doesn't goes
-- somewhere. onEvent("bridged", level) when it's all in place.
function Session.StartBridge(self: Session): boolean
	local b = Stage.Bridges[self.level]
	if not b or self.visiting then
		return false
	end
	self.rig:Release()
	local moves = {}
	for _, m in b.moves do
		local model: Model? = nil
		if m.live then
			local nth = m.nth or 1
			if m.left then
				for _, l in self.left do
					if l.kind == m.kind then
						nth -= 1
						if nth == 0 then
							model = l.model
							break
						end
					end
				end
			else
				for _, c in self:FindAll(m.kind) do
					if m.kind ~= "Cup" or (c:GetAttribute("Variant") == 2) == (m.old == true) then
						nth -= 1
						if nth == 0 then
							model = c
							break
						end
					end
				end
			end
		else
			model = Stage.Make(m.kind, m.variant)
			;(model :: Model):SetAttribute("Kind", nil)
		end
		if model then
			table.insert(moves, { m = m, model = model, from = m.from })
		end
	end
	self.bridge = { b = b, t = 0, moves = moves, light = if self.act then self.act.light else nil }
	return true
end

function Session.StepBridge(self: Session, dt: number)
	local br = self.bridge
	dt *= if self.hurry then 2.5 else 1
	br.t += dt
	local k = math.clamp(br.t / br.b.time, 0, 1)
	local act = self.act
	if act and act.Leave then
		act:Leave(k, dt)
	end
	if br.b.dark and br.t > br.b.dark.at then
		br.light = br.b.dark.to
	end
	-- his hand comes to rest
	local rig = self.rig
	if act and act.castor then
		rig:Place(act.castor.x, act.castor.face)
	end
	local rest = IK.clampTarget(rig.ik, Vector3.new(rig.ik.hip.X + rig.face * 2.8, rig.ik.hip.Y + 1.7, self.cfg.PlaneZ))
	rig.hand.Anchored = true
	rig.hand.CFrame = CFrame.new(rig.hand.Position:Lerp(Vector3.new(rest.X, rest.Y, self.cfg.PlaneZ), 1 - math.exp(-3 * dt)))
	for _, mv in br.moves do
		local m = mv.m
		local t = (br.t - (m.at or 0)) / (m.dur or 1)
		if t < 0 or mv.done then
			continue
		end
		if not mv.going then
			mv.going = true
			mv.from = mv.from or mv.model:GetPivot()
			for _, d in mv.model:GetDescendants() do
				if d:IsA("BasePart") and not d:FindFirstAncestor("Look") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
			if not mv.model.Parent then
				mv.model.Parent = self.folder
			end
		end
		local e = math.clamp(t, 0, 1)
		e = e * e * (3 - 2 * e)
		local p = mv.from:Lerp(m.to, e) + Vector3.new(0, (m.arc or 0) * math.sin(e * math.pi), 0)
		mv.model:PivotTo(p * CFrame.Angles(0, 0, (m.spin or 0) * 2 * math.pi * e))
		if m.pose then
			Stage.Pose(mv.model, if t >= 1 and m.pose ~= "nap" then "sit" elseif t < 1 and m.pose == "nap" and m.arc then "leap" else m.pose, br.t, if m.to.X >= mv.from.X then 1 else -1)
		end
		if t >= 1 then
			mv.done = true
			if m.gone then
				mv.model.Parent = nil
			end
		end
	end
	if br.t >= br.b.time and not br.over then
		br.over = true
		self.onEvent("bridged", self.level)
	end
end

-- Play level n (1..Levels.Count) from a fresh room.
-- carry: straight on from the scene before (he keeps looking where he looked, his hand stays where it was).
function Session.LoadLevel(self: Session, n: number, carry: boolean?)
	self.carry = if carry and self.rig then { look = self.look, hand = self.rig.hand.Position } else nil
	self.visiting = nil
	self.staged = nil
	self.level = math.clamp(math.floor(n), 1, Levels.Count)
	self.fresh = true
	self:Reset()
	self.carry = nil
	self.onEvent("level", self.level)
end

-- A tap that didn't grab anything landed on the character (part = the body part's name): a poke. It never touches
-- the physics or the rules; the client plays the noise and the face (decision 11).
function Session.Poke(self: Session, partName: string, pos: Vector3)
	self.onEvent("poke", { part = partName, pos = pos })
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
	if self:Goal() ~= "mouth" then
		return false -- a dropped telephone still works
	end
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
	local sh = self.shimmy
	if sh then
		self:PoseChair(sh)
		return
	end
	if self.act and self.act.seat then
		self:Seat(self.act.seat, self.look)
		return
	elseif self.seat then
		self:Seat({ x = self.seat.x, yaw = if self.seat.face == 1 then math.pi else 0, angle = 0, hop = 0 }, self.look)
		return
	end
	local pose = self.rig:Pose(self.look)
	self.body:Pose(pose)
	self.body.mouth = pose.mouth
end

-- The chair and him in it, as one (the shimmy: Ring Ring).
function Session.PoseChair(self: Session, sh: Shimmy.State)
	local cfg = self.cfg
	local yaw = 0
	if self.going == "turn" then
		local t = math.clamp(1 - (self.goAt - self.now) / cfg.ShimmyTurn, 0, 1)
		yaw = math.pi * t
	elseif self.going == "go" or self.going == "there" then
		yaw = math.pi
	end
	local face = if yaw > math.pi / 2 then 1 else -1
	local there = self.going == "there"
	if not there and (self.rig.atX ~= sh.x or self.rig.face ~= face) then
		self.rig:Place(sh.x, face)
	end
	-- three little hops while he turns it round
	local hop = if self.going == "turn" then math.abs(math.sin(yaw * 3)) * 0.35 else 0
	local move = self:Seat({ x = sh.x, yaw = yaw, angle = sh.angle, hop = hop }, if there then self.look else self.rig.hand.Position + Vector3.new(face * 6, 2, -1))
	if not there then
		self.rig.hand.CFrame = CFrame.new((move * self.rig.ik.hip) + Vector3.new(face * 2.2, 0.6, 0)) -- unseen, along for the ride
	end
end

-- Poses him and his chair: where it stands, which way it faces (yaw: 0 left, pi right), how far it tips (radians, + right),
-- a hop, and how far forward of its place it is (dz). Returns the move that was applied.
function Session.Seat(self: Session, seat: any, look: Vector3): CFrame
	local cfg = self.cfg
	local face = if seat.yaw > math.pi / 2 then 1 else -1
	local pose = self.rig:Pose(look)
	self.body:Pose(pose)
	local foot = seat.x + math.sign(seat.angle) * cfg.ShimmyBase
	local tip = CFrame.new(foot, seat.hop, cfg.HipZ + (seat.dz or 0)) * CFrame.Angles(0, 0, -seat.angle) * CFrame.new(-foot, 0, -cfg.HipZ)
	local spin = seat.yaw - (if face == 1 then math.pi else 0)
	local move = tip * CFrame.new(seat.x, 0, cfg.HipZ) * CFrame.Angles(0, spin, 0) * CFrame.new(-seat.x, 0, -cfg.HipZ)
	local chair = self:Find("Chair")
	if chair then
		chair:PivotTo(tip * CFrame.new(seat.x, 0, cfg.HipZ) * CFrame.Angles(0, seat.yaw, 0) * CFrame.new(-cfg.HipX, 0, -cfg.HipZ) * self.chairRest)
	end
	if seat.rise and seat.rise ~= 0 then
		move = CFrame.new(0, seat.rise, 0) * move -- only him: the chair stays where it is
	end
	if move ~= CFrame.identity then
		for _, p in self.body.model:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = move * p.CFrame
			end
		end
	end
	self.body.mouth = move * pose.mouth
	return move
end

-- Is he still on his way in the chair (no arm to use yet)?
function Session.Travelling(self: Session): boolean
	return self.shimmy ~= nil and self.going ~= "there" or self.act ~= nil and self.act.sh ~= nil
end

function Session.StepShimmy(self: Session, dt: number)
	local sh = self.shimmy
	if not sh then
		return
	end
	if self.going == "look" and self.now >= self.goAt then
		self.going = "turn"
		self.goAt = self.now + self.cfg.ShimmyTurn
		self.onEvent("shimmy", "turn")
	elseif self.going == "turn" and self.now >= self.goAt then
		self.going = "go"
		self.onEvent("shimmy", "go")
	elseif self.going == "go" then
		for _, e in Shimmy.step(sh, math.clamp(self.leanInput, -1, 1), dt) do
			if e == "fell" then
				self.attempt.falls += 1
			elseif e == "land" or e == "bonk" then
				self.attempt.pulls += 1 -- effort
			elseif e == "arrived" then
				self.going = "there"
				self.rig:Place(sh.goalX, 1)
				sh.x = sh.goalX
				self.rig.hand.Anchored = false
			end
			self.onEvent("shimmy", e)
		end
	end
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
	-- a new catch needs a fresh reach: let go of the fork, or move the tines out again for a moment
	if not holdingFork then
		self.armed = true
	elseif not self.armed and heading > 0 then
		self.rearm += dt
		if self.rearm >= 0.15 then
			self.armed = true
		end
	end
	local latch = self.latch
	if latch then
		local a0 = latch.Attachment0 :: Attachment
		local a1 = latch.Attachment1 :: Attachment
		local gap = (a0.WorldPosition - a1.WorldPosition).Magnitude
		local rp = self.latchPart :: BasePart
		local lifted = a0.WorldPosition.Y > rp.Position.Y + rp.Size.Y / 2 + self.cfg.CatchLift
		-- one stroke brings the table in at most PullStroke: then the tines slip off (reach out and catch again)
		local stroke = (if tbl then tbl.Position.X else self.latchX) - self.latchX
		local spent = math.abs(stroke) >= self.cfg.PullStroke
		if not holdingFork or lifted or spent or gap < latch.Length - self.cfg.CatchSlack or not rp.Parent then
			local d = self.diag
			d.lastRelease = if not rp.Parent then "gone" elseif not holdingFork then "let go" elseif spent then "stroke done" elseif lifted then "lift" else "push"
			d.lastHold = self.now - self.latchAt
			d.latchHeldMax = math.max(d.latchHeldMax, d.lastHold)
			local tx = if tbl then tbl.Position.X else self.latchX
			d.lastPullMoved = tx - self.latchX
			if d.lastPullMoved >= 0.3 then
				self.stats.pulls += 1
				self.attempt.pulls += 1
			end
			self.rig.pullFrom = nil
			self.armed = false
			self.rearm = 0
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
						if not self.latch and heading <= 0 and self.armed then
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
							local hp = self.rig.hand.Position
							local piv = Vector3.new(self.rig.ik.hip.X, self.rig.ik.hip.Y + self.rig.ik.torsoLen + 0.4, hp.Z)
							self.rig.pullFrom = (hp - piv).Magnitude
							self.latchAt = self.now
							self.latchX = tbl.Position.X
							self.diag.latchCount += 1
							self.attempt.catches += 1
							if not self.stats.firstHookAt then
								self.stats.firstHookAt = self.now - self.stats.startedAt
							end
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

-- Pulling the table too fast: first the cake wobbles (a warning), then a hard yank flings it off, tumbling, so a
-- miss is always a visible, funny moment (never a silent fail). Steady pulls are safe.
function Session.StepYank(self: Session, dt: number)
	local t = self:Find("Table")
	local cake = self:Cake()
	if not (t and t.PrimaryPart and cake) or self.rig:Held() == cake.Parent or self.spearJoint then
		self.fastFor = 0
		return
	end
	local tp = t.PrimaryPart :: BasePart
	-- only while the cake still rides the table
	if (cake.Position - tp.Position).Magnitude > self.cfg.TableW then
		self.fastFor = 0
		return
	end
	local v = tp.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, v.Y, 0).Magnitude
	local cfg = self.cfg
	if speed > cfg.PullWobbleSpeed then
		-- rock the cake about the plane's normal, harder the faster the pull
		local k = math.clamp((speed - cfg.PullWobbleSpeed) / math.max(cfg.PullFlingSpeed - cfg.PullWobbleSpeed, 0.1), 0, 1)
		local w = math.sin(self.now * 22) * (2 + 6 * k)
		cake.AssemblyAngularVelocity = Vector3.new(0, 0, w)
		if self.now - self.wobbleAt > 0.6 then
			self.wobbleAt = self.now
			self.attempt.wobbles += 1
			self.onEvent("wobble", speed)
		end
	end
	if speed > self:FlingSpeed() then
		self.fastFor += dt
		if self.fastFor >= cfg.PullFlingTime then
			self.fastFor = 0
			-- the cake stays behind as the table shoots out from under it: up, back and spinning
			local back = if v.X >= 0 then -1 else 1
			cake.AssemblyLinearVelocity = Vector3.new(back * (2 + speed * 0.4), 9 + speed * 0.6, 0)
			cake.AssemblyAngularVelocity = Vector3.new(0, 0, back * 9)
			self.onEvent("fling", speed)
		end
	else
		self.fastFor = 0
	end
end

-- Per frame: the cake's acceleration (jerks), how far anything got off the plane, the table's tilt.
function Session.StepDiag(self: Session, dt: number)
	local d = self.diag
	local cake = self:Cake()
	if cake and dt > 0 then
		local v = cake.AssemblyLinearVelocity
		if self.cakeV then
			local a = (v - (self.cakeV :: Vector3)).Magnitude / math.max(dt, 1 / 240)
			d.cakeJerkMax = math.max(d.cakeJerkMax, a)
			table.insert(self.jerks, { t = self.now, a = a })
			while #self.jerks > 0 and self.now - self.jerks[1].t > 0.7 do
				table.remove(self.jerks, 1)
			end
		end
		self.cakeV = v
	end
	for _, l in self.locks do
		if l.att.Parent then
			local off = math.abs(l.att.WorldPosition.Z - self.cfg.PlaneZ)
			if off > d.offPlane then
				d.offPlane = off
				d.offWho = tostring(l.model:GetAttribute("Kind"))
			end
		end
	end
	local off = math.abs(self.rig.hand.Position.Z - self.cfg.PlaneZ)
	if off > d.offPlane then
		d.offPlane = off
		d.offWho = "Hand"
	end
	local t = self:Find("Table")
	if t and t.PrimaryPart then
		local tilt = math.deg(math.acos(math.clamp((t.PrimaryPart :: BasePart).CFrame.UpVector.Y, -1, 1)))
		d.tiltMax = math.max(d.tiltMax, tilt)
		self.attempt.tiltMax = math.max(self.attempt.tiltMax, tilt)
	end
	if self.spearJoint then
		self.spearOffAt = self.now
	end
end

-- Why the cake just fell (for the reports): in the hand, off the fork, the table tipped, a jerk, or a knock.
function Session.LossCause(self: Session): string
	local held = self.rig:Held()
	if held and held:GetAttribute("Kind") == "Cake" then
		return "dropped from the hand"
	end
	if self.now - self.spearOffAt < 0.8 then
		return "fell off the fork"
	end
	if self.now - self.wobbleAt < 2.5 then
		return "flung by a hard yank"
	end
	local t = self:Find("Table")
	if t and t.PrimaryPart and (t.PrimaryPart :: BasePart).CFrame.UpVector.Y < math.cos(math.rad(25)) then
		return "the table tipped"
	end
	local peak = 0
	for _, j in self.jerks do
		if self.now - j.t > 0.15 then -- not the landing itself
			peak = math.max(peak, j.a)
		end
	end
	if peak >= 300 then
		return string.format("jerked off (%.0f studs/s2)", peak)
	end
	return "slid or was knocked off"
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
		self:StepGhost()
		self:StepCarry(dt)
		self:StepYank(dt)
		self:StepRing()
		self:StepShimmy(dt)
		self:StepAct(dt)
		self:StepCatch()
		self:StepToss()
		self:StepDiag(dt)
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
			local cause = self:LossCause()
			self.diag.lossCause = cause
			table.insert(self.stats.losses, cause)
			self.state = "lost"
			self.stateAt = self.now
			self.drops += 1
			self.rig:Release()
			self.onEvent("lost", nil)
		elseif self.goalDone or cake and not self:Travelling() and (self:Goal() == "mouth" or self:Goal() == "ear") and (cake.Position - self:GoalSpot()).Magnitude
			<= (if self:Goal() == "ear" then self.cfg.EarReach elseif self.spearJoint then self.cfg.MouthReachFork else self.cfg.MouthReach) then
			self.winSince = self.winSince or self.now
			if self.now - (self.winSince :: number) >= self.cfg.WinHold then
				self.state = "won"
				self.stateAt = self.now
				self.wins += 1
				local tm = self:Find("Table")
				local a = self.attempt
				a.tableX = if tm and tm.PrimaryPart then (tm.PrimaryPart :: BasePart).Position.X else a.tableStartX
				a.tableMoved = a.tableX - a.tableStartX
				self.medals = Levels.Medals(self.level, a, self.cfg)
				self.stats.wins += 1
				if not self.stats.firstWinAt then
					self.stats.firstWinAt = self.now - self.stats.startedAt
				end
				self.onEvent("won", nil)
			end
		else
			self.winSince = nil
		end
	elseif self.state == "won" then
		if self.bridge then
			self:StepBridge(dt)
		else
			self:StepAct(dt)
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
