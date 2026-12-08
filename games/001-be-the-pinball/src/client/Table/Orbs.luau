--!strict
--[[
	Table/Orbs: every orb on this client, own and remote, with the avatar upright inside (design/contract.md 7.1, 7.2).
	Owner: gameplay-engineer (WP-Table).

	Own orb: Models.Orb + ApplyOrbSkin/ApplyTrail from the OrbSkin / Trail attributes; ScaleTo(r / 4) over
	Ball.SizeTweenTime; rolls with the velocity; the outline Highlight (Theme.Fx.OwnRim: white, Grow red while GIANT,
	Shrink cyan while tiny, Glow during ball save). Ramp: follows Layout.rampPath by state time. Nest: at
	Ctx.ownOrbWorld (Table/Nest). Hidden when Off or in the Tunnel.
	Remote orbs: OrbStream frames buffered per slot, rendered at view time (server time - Net.InterpDelay - the
	slow-motion lag) with Hermite interpolation; extrapolate at most Net.ExtrapolateMax; snap past Net.SnapDistance;
	Ramp by state time; hidden in Tunnel / Nest; a name tag (display name, 12 chars); faded near your ball
	(Theme.Fx.OtherOrbNearTransparency) or when AFK (Theme.Fx.AfkOrbTransparency, "AFK" tag). Flash flags light the
	bumpers and slings through Ctx.flash.
	Avatars: a local anchored clone of player.Character (Archivable set locally first), stripped of scripts, sounds,
	ForceFields and tools; re-cloned on AvatarVersion and CharacterAppearanceLoaded; Models.Mannequin("Stand", "Kid")
	if the clone fails or takes more than 8 s. Height = Ball.AvatarHeightFrac x diameter, yaw only, toward the velocity,
	smoothed over Ball.AvatarTurnTime.
	Decor: companions (Table/Companions) on every orb; the crown (Models.Crown + a gold Beam pillar, Theme.Crown.Pillar)
	on GameState.CrownHolder's orb (hidden for game-1 clients; Bus "CrownOrb" {holder} when it moves, for the UI);
	the CrownShield ball until its untilT; the ball-save halo (Theme.Fx.BallSaveHalo) on your own orb.
	GIANT contact claims: own ball GIANT and within rOwn + rOther + 2 of a remote Play orb -> Play("GiantTouch", slot,
	x, y, t), at most once per second per target.
	Rival collisions (GDD 26.5): every frame the remote orbs in Play go to Sim.setRivals (not for SNAP_GRACE after a
	snap, nor while extrapolated past Net.ExtrapolateMax); the Ability attribute "ab_ironshell" sets the sim's
	knockMult to Abilities.IronShellKnockMult.

	Orbs.init()
	Orbs.updateOwn(dt) / Orbs.updateRemote(dt)
	Orbs.getRemoteBall(userId): { x, y, radius, state }?
	Orbs.getOrbPart(userId?): BasePart?
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local Models = require(Shared:WaitForChild("Models"))
local Sim = require(Shared:WaitForChild("Sim"))
local Theme = require(Shared:WaitForChild("Theme"))
local Wire = require(Shared:WaitForChild("Wire"))

local Ctx = require(script.Parent.Ctx)
local Companions = require(script.Parent.Companions)

local Orbs = {}

local B = Config.Ball
local NET = Config.Net
local CLONE_TIMEOUT = 8
local MAX_SAMPLES = 12
local STALE_AFTER = 1.0

type Avatar = {
	player: Player,
	model: Model?,
	baseHeight: number, -- bounding-box height at scale 1
	baseOffset: Vector3, -- bounding-box centre relative to the pivot at scale 1
	scale: number,
	yaw: number,
	token: number,
}

type Visual = {
	orb: Model,
	parts: { BasePart },
	light: PointLight?,
	lightBase: number,
	shownR: number,
	fromR: number,
	toR: number,
	tweenT: number,
	scaleR: number,
	rot: CFrame,
	lastPos: Vector3?,
	visible: boolean,
	avatar: Avatar,
	ltm: number,
	trailOffFrames: number,
}

type Sample = { t: number, x: number, y: number, vx: number, vy: number, radius: number, state: number, flags: number }

type Remote = {
	slot: number,
	player: Player?,
	samples: { Sample },
	lastSeen: number,
	rampStart: number?,
	visual: Visual?,
	tag: BillboardGui?,
	tagLabel: TextLabel?,
	giantAt: number,
	prevX: number?, -- last frame's drawn position (snap detection for rival collisions)
	prevY: number?,
	solidAfter: number?, -- os.clock(): not collidable before this (just snapped)
}

local inited = false
local own: Visual? = nil
local launchAt = -math.huge
local remotes: { [number]: Remote } = {}
local slotOf: { [Player]: number } = {}
local slotScanAt = -math.huge
local remoteBalls: { [number]: { x: number, y: number, radius: number, state: string } } = {}
local avatarConns: { [Player]: { RBXScriptConnection } } = {}
local centres: { [number]: { pos: Vector3, r: number } } = {} -- userId -> this frame's orb centre (visible orbs)
local crown: Model? = nil
local crownHidden = true
local crownHolder = 0
local crownScale = 1
local pillar: Beam? = nil
local pillarA0: Attachment? = nil
local pillarA1: Attachment? = nil
local shield: Part? = nil
local shieldVictim = 0
local shieldUntil = 0
local halo: Part? = nil
local updateHalo: (Vector3?, number) -> ()
local updateDecor: () -> ()

---------------------------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------------------------
local function folder(name: string): Instance
	local fx = Ctx.fx
	local f = fx and fx:FindFirstChild(name)
	return f or workspace
end

local function partsOf(m: Instance): { BasePart }
	local out: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function setLtm(parts: { BasePart }, ltm: number)
	for _, p in parts do
		p.LocalTransparencyModifier = ltm
	end
end

local function angleLerp(a: number, b: number, w: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * w
end

local function attrString(p: Player?, name: string, default: string): string
	if not p then
		return default
	end
	local v = p:GetAttribute(name)
	return if type(v) == "string" and v ~= "" then v else default
end

---------------------------------------------------------------------------------------------------------------------
-- avatars
---------------------------------------------------------------------------------------------------------------------
local STRIP: { string } = { "LuaSourceContainer", "Sound", "ForceField", "Tool", "BillboardGui", "ProximityPrompt" }

local function stripClone(m: Model)
	for _, d in m:GetDescendants() do
		local kill = false
		for _, cls in STRIP do
			if d:IsA(cls) then
				kill = true
				break
			end
		end
		if kill then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("Humanoid") then
			d.EvaluateStateMachine = false
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
end

local function measure(av: Avatar, m: Model)
	local s = m:GetScale()
	local bbCF, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	av.baseHeight = math.max(0.5, size.Y / s)
	av.baseOffset = pivot:PointToObjectSpace(bbCF.Position) / s
	av.scale = s
end

local function setAvatarModel(av: Avatar, m: Model)
	local old = av.model
	av.model = m
	measure(av, m)
	if old then
		local parent = old.Parent
		old:Destroy()
		m.Parent = parent
	end
end

local function cloneCharacter(player: Player): Model?
	local char = player.Character
	if not char then
		return nil
	end
	local ok, clone = pcall(function()
		char.Archivable = true
		return char:Clone()
	end)
	if not ok or not clone then
		return nil
	end
	local m = clone :: Model
	if #partsOf(m) == 0 then
		m:Destroy()
		return nil
	end
	m.Name = "Avatar_" .. player.UserId
	stripClone(m)
	return m
end

local function refreshAvatar(av: Avatar)
	av.token += 1
	local token = av.token
	task.spawn(function()
		local deadline = os.clock() + CLONE_TIMEOUT
		local m: Model? = nil
		while os.clock() < deadline and av.token == token do
			if av.player.Parent == nil then
				return
			end
			local char = av.player.Character
			if char and char:FindFirstChildWhichIsA("Humanoid") then
				m = cloneCharacter(av.player)
				if m then
					break
				end
			end
			task.wait(0.5)
		end
		if av.token ~= token then
			if m then
				m:Destroy()
			end
			return
		end
		if m then
			setAvatarModel(av, m)
		elseif not av.model then
			local ok, man = pcall(Models.Mannequin, "Stand", "Kid")
			if ok and man then
				setAvatarModel(av, man)
			end
		end
	end)
end

local function newAvatar(player: Player): Avatar
	local av: Avatar = {
		player = player,
		model = nil,
		baseHeight = 5,
		baseOffset = Vector3.zero,
		scale = 1,
		yaw = 0,
		token = 0,
	}
	-- the mannequin stands in at once; the clone replaces it when ready
	local ok, man = pcall(Models.Mannequin, "Stand", "Kid")
	if ok and man then
		av.model = man
		measure(av, man)
	end
	refreshAvatar(av)
	local conns = avatarConns[player] or {}
	avatarConns[player] = conns
	table.insert(
		conns,
		player:GetAttributeChangedSignal("AvatarVersion"):Connect(function()
			refreshAvatar(av)
		end)
	)
	table.insert(
		conns,
		player.CharacterAppearanceLoaded:Connect(function()
			refreshAvatar(av)
		end)
	)
	return av
end

local function placeAvatar(av: Avatar, centre: Vector3, r: number, wvel: Vector3, dt: number, show: boolean)
	local m = av.model
	if not m then
		return
	end
	if not show then
		if m.Parent ~= nil then
			m.Parent = nil
		end
		return
	end
	if m.Parent == nil then
		m.Parent = folder("Avatars")
	end
	local want = B.AvatarHeightFrac * 2 * r / av.baseHeight
	if math.abs(want - av.scale) > 1e-3 * want then
		local ok = pcall(function()
			m:ScaleTo(want)
		end)
		if ok then
			av.scale = want
		end
	end
	local flat = Vector3.new(wvel.X, 0, wvel.Z)
	if flat.Magnitude > 2 then
		local target = math.atan2(-flat.X, -flat.Z)
		local w = 1 - math.exp(-dt / math.max(0.01, B.AvatarTurnTime))
		av.yaw = angleLerp(av.yaw, target, w)
	end
	local cf = CFrame.new(centre) * CFrame.Angles(0, av.yaw, 0)
	m:PivotTo(cf * CFrame.new(-av.baseOffset * av.scale))
end

---------------------------------------------------------------------------------------------------------------------
-- orb visuals
---------------------------------------------------------------------------------------------------------------------
local function newVisual(player: Player, r: number, skin: string, trail: string): Visual
	local orb = Models.Orb(4)
	pcall(Models.ApplyOrbSkin, orb, skin)
	pcall(Models.ApplyTrail, orb, trail)
	local shell = orb.PrimaryPart
	local light = shell and shell:FindFirstChild("Light")
	local v: Visual = {
		orb = orb,
		parts = partsOf(orb),
		light = if light and light:IsA("PointLight") then light else nil,
		lightBase = if light and light:IsA("PointLight") then light.Range else 8,
		shownR = r,
		fromR = r,
		toR = r,
		tweenT = 1,
		scaleR = 4,
		rot = CFrame.identity,
		lastPos = nil,
		visible = false,
		avatar = newAvatar(player),
		ltm = 0,
		trailOffFrames = 0,
	}
	return v
end

local function reskin(v: Visual, skin: string, trail: string)
	pcall(Models.ApplyOrbSkin, v.orb, skin)
	pcall(Models.ApplyTrail, v.orb, trail)
	v.parts = partsOf(v.orb)
	local shell = v.orb.PrimaryPart
	local light = shell and shell:FindFirstChild("Light")
	if light and light:IsA("PointLight") then
		v.light = light
		v.lightBase = light.Range
	end
	setLtm(v.parts, v.ltm)
end

local function setTrail(v: Visual, on: boolean)
	for _, d in v.orb:GetDescendants() do
		if d:IsA("Trail") then
			d.Enabled = on
		end
	end
end

-- moves one orb; centre in world space; vx, vy in table units
local function drive(v: Visual, show: boolean, centre: Vector3, r: number, vx: number, vy: number, dt: number)
	if not show then
		if v.visible then
			v.visible = false
			v.orb.Parent = nil
			v.lastPos = nil
		end
		placeAvatar(v.avatar, centre, r, Vector3.zero, dt, false)
		return
	end
	if not v.visible then
		v.visible = true
		v.orb.Parent = folder("Orbs")
		v.trailOffFrames = 2
	end
	-- size tween
	if math.abs(r - v.toR) > 1e-3 then
		v.fromR, v.toR, v.tweenT = v.shownR, r, 0
	end
	if v.tweenT < 1 then
		v.tweenT = math.min(1, v.tweenT + dt / math.max(0.01, B.SizeTweenTime))
		v.shownR = v.fromR + (v.toR - v.fromR) * v.tweenT
	else
		v.shownR = v.toR
	end
	local shownR = v.shownR
	if math.abs(shownR - v.scaleR) > 1e-3 then
		v.scaleR = shownR
		pcall(function()
			v.orb:ScaleTo(shownR / 4)
		end)
		if v.light then
			v.light.Range = v.lightBase * shownR / 4
		end
	end
	-- teleports (plunger reset, ramp exit, Nest exit) never streak the trail
	local last = v.lastPos
	if last and (centre - last).Magnitude > NET.SnapDistance then
		v.trailOffFrames = 2
	end
	if v.trailOffFrames > 0 then
		v.trailOffFrames -= 1
		setTrail(v, v.trailOffFrames == 0)
	end
	-- roll
	local wvel = Layout.tableCFrame():VectorToWorldSpace(Vector3.new(vx, 0, -vy))
	if last then
		local step = centre - last
		local dist = step.Magnitude
		if dist > 1e-4 and dist < NET.SnapDistance then
			local axis = Layout.tableCFrame().UpVector:Cross(step)
			if axis.Magnitude > 1e-6 then
				v.rot = CFrame.fromAxisAngle(axis.Unit, dist / math.max(0.5, shownR)) * v.rot
			end
		end
	end
	v.lastPos = centre
	v.orb:PivotTo(CFrame.new(centre) * v.rot)
	pcall(Models.StepOrbSkin, v.orb, os.clock())
	placeAvatar(v.avatar, centre, shownR, wvel, dt, true)
end

local function destroyVisual(v: Visual)
	v.avatar.token += 1
	if v.avatar.model then
		v.avatar.model:Destroy()
	end
	Companions.remove(v)
	v.orb:Destroy()
	local conns = avatarConns[v.avatar.player]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		avatarConns[v.avatar.player] = nil
	end
end

---------------------------------------------------------------------------------------------------------------------
-- own orb
---------------------------------------------------------------------------------------------------------------------
local highlight: Highlight? = nil

local function ensureOwn(): Visual?
	if own then
		return own
	end
	local player = Ctx.player
	if not player then
		return nil
	end
	local v = newVisual(player, Ctx.sim.radius, attrString(player, "OrbSkin", "orb_classic"), attrString(player, "Trail", "trail_none"))
	v.orb.Name = "OwnOrb"
	local h = Instance.new("Highlight")
	h.Name = "OwnRim"
	h.FillTransparency = 1
	h.OutlineTransparency = 0
	h.OutlineColor = Theme.Fx.OwnRim.Normal
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = v.orb
	h.Parent = v.orb
	highlight = h
	own = v
	player.AttributeChanged:Connect(function(name: string)
		if (name == "OrbSkin" or name == "Trail") and own then
			reskin(own, attrString(player, "OrbSkin", "orb_classic"), attrString(player, "Trail", "trail_none"))
		end
	end)
	return v
end

local function ownCentre(): (Vector3?, boolean)
	local sim = Ctx.sim
	local st = sim.state
	if st == "Off" or st == "Tunnel" then
		return nil, false
	elseif st == "Nest" then
		local p = Ctx.ownOrbWorld
		return p, p ~= nil
	elseif st == "Ramp" then
		local p = Layout.rampPoint(math.clamp(sim.stateT / Config.Ramp.RideTime, 0, 1))
		return Layout.toWorld(p.X, p.Y, p.Z), true
	end
	return Layout.toWorld(sim.x, sim.y, sim.radius), true
end

function Orbs.updateOwn(dt: number)
	table.clear(centres) -- rebuilt every frame by updateOwn + updateRemote
	local v = ensureOwn()
	if not v then
		return
	end
	local sim = Ctx.sim
	local centre, show = ownCentre()
	drive(v, show, centre or Vector3.zero, sim.radius, sim.vx, sim.vy, dt)
	local me = Ctx.player
	centres[me.UserId] = if show and centre then { pos = centre, r = v.shownR } else nil
	Companions.update(v, me, centre or Vector3.zero, v.shownR, dt, show)
	local saving = show and Ctx.inGame and not Ctx.ballSaveUsed and os.clock() - launchAt < Ctx.ballSaveSecs
	updateHalo(if saving then centre else nil, v.shownR)
	local h = highlight
	if h and show then
		local rim = Theme.Fx.OwnRim
		local c = rim.Normal
		if Sim.isGiant(sim) then
			c = rim.Giant
		elseif Sim.isTiny(sim) then
			c = rim.Tiny
		elseif Ctx.inGame and not Ctx.ballSaveUsed and os.clock() - launchAt < Ctx.ballSaveSecs then
			c = rim.BallSave
		end
		h.OutlineColor = c
	end
end

---------------------------------------------------------------------------------------------------------------------
-- remote orbs
---------------------------------------------------------------------------------------------------------------------
local FLASH_KEYS: { { number | string } } = {
	{ Wire.OrbFlag.FlashBumperL, "BumperL" },
	{ Wire.OrbFlag.FlashBumperR, "BumperR" },
	{ Wire.OrbFlag.FlashBumperC, "BumperC" },
	{ Wire.OrbFlag.FlashNest, "BumperNest" },
	{ Wire.OrbFlag.FlashSlingL, "SlingL" },
	{ Wire.OrbFlag.FlashSlingR, "SlingR" },
	{ Wire.OrbFlag.FlipHit, "RemoteFlipHit" },
}

local function scanSlots()
	table.clear(slotOf)
	for _, p in Players:GetPlayers() do
		local s = p:GetAttribute("Slot")
		if type(s) == "number" then
			slotOf[p] = s
		end
	end
end

local function playerForSlot(slot: number): Player?
	for p, s in slotOf do
		if s == slot and p.Parent ~= nil then
			return p
		end
	end
	return nil
end

local function onFrame(frame: any)
	local t, list = Wire.decodeOrbs(frame)
	if t <= 0 then
		return
	end
	local me = Ctx.player
	local mySlot = me and me:GetAttribute("Slot")
	local clock = os.clock()
	for _, o in list do
		if o.slot == mySlot then
			continue
		end
		local r = remotes[o.slot]
		if not r then
			r = { slot = o.slot, player = nil, samples = {}, lastSeen = clock, rampStart = nil, giantAt = -math.huge }
			remotes[o.slot] = r
		end
		local rr = r :: Remote
		rr.lastSeen = clock
		local prev = rr.samples[#rr.samples]
		if prev and t <= prev.t then
			continue
		end
		if o.state == Wire.State.Ramp then
			if not prev or prev.state ~= Wire.State.Ramp then
				rr.rampStart = t
			end
		end
		table.insert(rr.samples, {
			t = t,
			x = o.x,
			y = o.y,
			vx = o.vx,
			vy = o.vy,
			radius = math.max(0.5, o.radius),
			state = o.state,
			flags = o.flags,
		})
		while #rr.samples > MAX_SAMPLES do
			table.remove(rr.samples, 1)
		end
		for _, fk in FLASH_KEYS do
			if Wire.hasFlag(o.flags, fk[1] :: number) then
				Ctx.flash(fk[2] :: string)
			end
		end
	end
end

-- (x, y, vx, vy, radius, state) at view time vt
local function sampleAt(r: Remote, vt: number): (number, number, number, number, number, number)
	local s = r.samples
	local n = #s
	local newest = s[n]
	if vt >= newest.t then
		local e = math.min(vt - newest.t, NET.ExtrapolateMax)
		if newest.state ~= Wire.State.Play then
			e = 0
		end
		return newest.x + newest.vx * e, newest.y + newest.vy * e, newest.vx, newest.vy, newest.radius, newest.state
	end
	local a, b = s[1], s[1]
	if vt <= s[1].t then
		return a.x, a.y, a.vx, a.vy, a.radius, a.state
	end
	for i = n - 1, 1, -1 do
		if s[i].t <= vt then
			a, b = s[i], s[i + 1]
			break
		end
	end
	local span = b.t - a.t
	if span <= 1e-4 then
		return b.x, b.y, b.vx, b.vy, b.radius, b.state
	end
	local u = (vt - a.t) / span
	local dx, dy = b.x - a.x, b.y - a.y
	if dx * dx + dy * dy > NET.SnapDistance * NET.SnapDistance or a.state ~= b.state then
		local c = if u < 0.5 then a else b
		return c.x, c.y, c.vx, c.vy, c.radius, c.state
	end
	local u2, u3 = u * u, u * u * u
	local h00 = 2 * u3 - 3 * u2 + 1
	local h10 = u3 - 2 * u2 + u
	local h01 = -2 * u3 + 3 * u2
	local h11 = u3 - u2
	local x = h00 * a.x + h10 * span * a.vx + h01 * b.x + h11 * span * b.vx
	local y = h00 * a.y + h10 * span * a.vy + h01 * b.y + h11 * span * b.vy
	local vx = a.vx + (b.vx - a.vx) * u
	local vy = a.vy + (b.vy - a.vy) * u
	local rad = a.radius + (b.radius - a.radius) * u
	return x, y, vx, vy, rad, b.state
end

local function ensureTag(r: Remote, v: Visual, p: Player)
	if r.tag then
		return
	end
	local shell = v.orb.PrimaryPart
	if not shell then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name = "NameTag"
	g.Size = UDim2.fromOffset(160, 28)
	g.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	g.AlwaysOnTop = false
	g.LightInfluence = 0
	g.MaxDistance = 250
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Theme.UI.Font
	l.TextSize = Theme.UI.TextSize.NameTag
	l.TextColor3 = Theme.UI.Colors.Text
	l.TextStrokeColor3 = Theme.UI.Colors.TextStroke
	l.TextStrokeTransparency = 0.2
	local name = p.DisplayName
	if utf8.len(name) and (utf8.len(name) :: number) > 12 then
		name = string.sub(name, 1, (utf8.offset(name, 13) or 13) - 1)
	end
	l.Text = name
	l.Parent = g
	g.Adornee = shell
	g.Parent = shell
	r.tag = g
	r.tagLabel = l
end

-- GDD 26.5 rival collisions: rivals in Play are solid for our sim, except right after a snap (SNAP_GRACE) or while
-- their stream is extrapolated past Net.ExtrapolateMax (we'd be colliding with a guess)
local SNAP_GRACE = 0.2
local rivals: { Sim.Rival } = {}
local knockMult = 1

function Orbs.updateRemote(dt: number)
	local clock = os.clock()
	table.clear(rivals)
	local ability = Ctx.player and Ctx.player:GetAttribute("Ability")
	local wantKnock = if ability == "ab_ironshell" then ((Config :: any).Abilities or {}).IronShellKnockMult or 0.7 else 1
	if wantKnock ~= knockMult then
		knockMult = wantKnock
		Sim.setRules(Ctx.sim, { knockMult = wantKnock })
	end
	if clock - slotScanAt > 1 then
		slotScanAt = clock
		scanSlots()
	end
	local vt = Ctx.serverNow() - NET.InterpDelay - Ctx.viewLag
	local sim = Ctx.sim
	local me = Ctx.player
	local mySlot = me and me:GetAttribute("Slot")
	table.clear(remoteBalls)
	local ownWorld = Layout.toWorld(sim.x, sim.y, sim.radius)
	for slot, r in remotes do
		local p = playerForSlot(slot)
		if p ~= r.player then
			if r.visual then
				destroyVisual(r.visual)
				r.visual = nil
				r.tag = nil
				r.tagLabel = nil
			end
			r.player = p
		end
		local stale = clock - r.lastSeen > STALE_AFTER or #r.samples == 0
		if (stale and clock - r.lastSeen > 10) or slot == mySlot then
			if r.visual then
				destroyVisual(r.visual)
			end
			remotes[slot] = nil
			continue
		end
		if not p or p == me then
			continue
		end
		if not r.visual then
			r.visual = newVisual(p, 4, attrString(p, "OrbSkin", "orb_classic"), attrString(p, "Trail", "trail_none"))
			r.visual.orb.Name = "Orb_" .. p.UserId
		end
		local v = r.visual :: Visual
		-- the equipped look can change between games
		local skin, trail = attrString(p, "OrbSkin", "orb_classic"), attrString(p, "Trail", "trail_none")
		if v.orb:GetAttribute("Skin") ~= skin or (v.orb:GetAttribute("Trail") or "trail_none") ~= trail then
			reskin(v, skin, trail)
		end
		if stale then
			drive(v, false, Vector3.zero, 4, 0, 0, dt)
			Companions.update(v, p, Vector3.zero, 4, dt, false)
			centres[p.UserId] = nil
			continue
		end
		local x, y, vx, vy, rad, state = sampleAt(r, vt)
		local stateName = Wire.StateName[state] or "Off"
		local show = stateName ~= "Off" and stateName ~= "Tunnel" and stateName ~= "Nest"
		local centre: Vector3
		if stateName == "Ramp" and r.rampStart then
			local u = math.clamp((vt - (r.rampStart :: number)) / Config.Ramp.RideTime, 0, 1)
			local rp = Layout.rampPoint(u)
			centre = Layout.toWorld(rp.X, rp.Y, rp.Z)
			x, y = rp.X, rp.Y
		else
			centre = Layout.toWorld(x, y, rad)
		end
		drive(v, show, centre, rad, vx, vy, dt)
		Companions.update(v, p, centre, v.shownR, dt, show)
		centres[p.UserId] = if show then { pos = centre, r = v.shownR } else nil
		if show then
			ensureTag(r, v, p)
			local afk = p:GetAttribute("Afk") == true
			local ltm = 0
			if afk then
				ltm = Theme.Fx.AfkOrbTransparency
			elseif sim.state ~= "Off" and (centre - ownWorld).Magnitude <= B.OtherOrbFadeRange then
				ltm = Theme.Fx.OtherOrbNearTransparency
			end
			if math.abs(ltm - v.ltm) > 1e-3 then
				v.ltm = ltm
				setLtm(v.parts, ltm)
				local am = v.avatar.model
				if am then
					setLtm(partsOf(am), ltm)
				end
			end
			if r.tagLabel then
				local want = p.DisplayName
				if utf8.len(want) and (utf8.len(want) :: number) > 12 then
					want = string.sub(want, 1, (utf8.offset(want, 13) or 13) - 1)
				end
				if afk then
					want ..= " (AFK)"
				end
				if r.tagLabel.Text ~= want then
					r.tagLabel.Text = want
				end
			end
			remoteBalls[p.UserId] = { x = x, y = y, vx = vx, vy = vy, radius = rad, state = stateName }
			if r.prevX and ((x - r.prevX) ^ 2 + (y - (r.prevY :: number)) ^ 2) > NET.SnapDistance * NET.SnapDistance then
				r.solidAfter = clock + SNAP_GRACE
			end
			r.prevX, r.prevY = x, y
			local newest = r.samples[#r.samples]
			if
				stateName == "Play"
				and clock >= (r.solidAfter or 0)
				and newest
				and vt - newest.t <= NET.ExtrapolateMax
			then
				table.insert(rivals, { slot = slot, x = x, y = y, vx = vx, vy = vy, r = rad })
			end
			-- GIANT contact claim
			if
				Ctx.inGame
				and sim.state == "Play"
				and stateName == "Play"
				and Sim.isGiant(sim)
				and clock - r.giantAt >= 1
			then
				local dx, dy = sim.x - x, sim.y - y
				local reach = sim.radius + rad + 2 -- GDD 26.8: the GIANT radius is now 7.2 (8.8 MegaGrow)
				if dx * dx + dy * dy <= reach * reach then
					r.giantAt = clock
					Ctx.play("GiantTouch", slot, sim.x, sim.y, Ctx.serverNow())
				end
			end
		end
	end
	Sim.setRivals(sim, rivals)
	updateDecor()
end

---------------------------------------------------------------------------------------------------------------------
-- crown (+ gold pillar), crown shield, ball-save halo
---------------------------------------------------------------------------------------------------------------------
local function fxFolder(): Instance
	return folder("Fx")
end

local function ensureCrown(): (Model?, Beam?, Attachment?, Attachment?)
	if crown then
		return crown, pillar, pillarA0, pillarA1
	end
	local ok, m = pcall(Models.Crown, 1)
	if not ok or not m then
		return nil, nil, nil, nil
	end
	crown = m
	local root = Instance.new("Part")
	root.Name = "PillarRoot"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.Size = Vector3.one * 0.2
	root.Parent = m
	local a0 = Instance.new("Attachment")
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Parent = root
	local P = Theme.Crown.Pillar
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(P.Color)
	beam.Width0 = P.Width0
	beam.Width1 = P.Width1
	beam.LightEmission = P.LightEmission
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Transparency = NumberSequence.new(P.Transparency0, P.Transparency1)
	beam.Parent = root
	pillar, pillarA0, pillarA1 = beam, a0, a1
	return crown, pillar, pillarA0, pillarA1
end

local function holderId(): number
	local gs = ReplicatedStorage:FindFirstChild("GameState")
	local h = gs and gs:GetAttribute("CrownHolder")
	return if type(h) == "number" then h else 0
end

local function updateCrown()
	local holder = holderId()
	local at = if holder ~= 0 then centres[holder] else nil
	local hideForG1 = Ctx.game1 and Ctx.inGame
	local m, beam, a0, a1 = ensureCrown()
	if not m then
		return
	end
	if not at or hideForG1 then
		if not crownHidden then
			crownHidden = true
			m.Parent = nil
		end
		return
	end
	if crownHidden or m.Parent == nil then
		crownHidden = false
		m.Parent = fxFolder()
	end
	if holder ~= crownHolder then
		crownHolder = holder
		if Ctx.bus then
			Ctx.bus.Fire("CrownOrb", { holder = holder })
		end
	end
	local r = at.r
	local scale = math.max(0.4, r / 4)
	if math.abs(scale - crownScale) > 1e-3 then
		crownScale = scale
		pcall(function()
			m:ScaleTo(scale)
		end)
	end
	local bob = math.sin(os.clock() * 2) * 0.2
	local spin = os.clock() * 0.8
	local base = at.pos + Vector3.new(0, r + 0.2 + bob, 0)
	m:PivotTo(CFrame.new(base) * CFrame.Angles(0, spin, 0))
	if beam and a0 and a1 then
		local P = Theme.Crown.Pillar
		a0.WorldPosition = base + Vector3.new(0, 2 * scale, 0)
		a1.WorldPosition = base + Vector3.new(0, P.Height, 0)
		-- a soft pulse along the pillar
		local k = (os.clock() % P.PulsePeriod) / P.PulsePeriod
		local t0 = P.Transparency0 + (1 - P.Transparency0) * 0.5 * (1 - math.cos(k * 2 * math.pi)) * P.PulseWidth * 5
		beam.Transparency = NumberSequence.new(math.clamp(t0, 0, 1), P.Transparency1)
	end
end

local function updateShield()
	local at = if shieldVictim ~= 0 then centres[shieldVictim] else nil
	local active = at ~= nil and Ctx.serverNow() < shieldUntil
	if not active then
		if shield and shield.Parent then
			shield.Parent = nil
		end
		return
	end
	if not shield then
		local p = Instance.new("Part")
		p.Name = "CrownShield"
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Color = Theme.Crown.Shield.Color
		p.Material = Theme.Crown.Shield.Material
		shield = p
	end
	local sp = shield :: Part
	local a = at :: { pos: Vector3, r: number }
	local d = 2 * a.r + Theme.Crown.Shield.ExtraDiameter
	sp.Size = Vector3.one * d
	sp.CFrame = CFrame.new(a.pos)
	if sp.Parent == nil then
		sp.Parent = fxFolder()
	end
end

updateHalo = function(centre: Vector3?, r: number)
	if not centre then
		if halo and halo.Parent then
			halo.Parent = nil
		end
		return
	end
	if not halo then
		local H = Theme.Fx.BallSaveHalo
		local p = Instance.new("Part")
		p.Name = "BallSaveHalo"
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Color = H.Color
		p.Material = Theme.Materials.Fx
		p.Transparency = H.Transparency
		halo = p
	end
	local hp = halo :: Part
	local d = 2 * r + Theme.Fx.BallSaveHalo.ExtraDiameter
	hp.Size = Vector3.one * d
	hp.CFrame = CFrame.new(centre)
	if hp.Parent == nil then
		hp.Parent = fxFolder()
	end
end

updateDecor = function()
	local ok, err = pcall(updateCrown)
	if not ok then
		Ctx.warnOnce("orbs:crown", "crown failed: " .. tostring(err))
	end
	ok, err = pcall(updateShield)
	if not ok then
		Ctx.warnOnce("orbs:shield", "shield failed: " .. tostring(err))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------------------------------
function Orbs.init()
	if inited then
		return
	end
	inited = true
	local bus = Ctx.bus
	if bus then
		bus.On("Launch", function()
			launchAt = os.clock()
		end)
		bus.On("CrownShield", function(p)
			if type(p.victim) == "number" and type(p.untilT) == "number" then
				shieldVictim, shieldUntil = p.victim, p.untilT
			end
		end)
		bus.On("GameStart", function()
			launchAt = -math.huge
		end)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		slotOf[p] = nil
		centres[p.UserId] = nil
		for slot, r in remotes do
			if r.player == p then
				if r.visual then
					destroyVisual(r.visual)
				end
				remotes[slot] = nil
			end
		end
	end)
	task.spawn(function()
		local stream = Ctx.remote("OrbStream", NET.RemotesTimeout)
		if stream and stream:IsA("BaseRemoteEvent") then
			(stream :: any).OnClientEvent:Connect(function(frame: any)
				local ok, err = pcall(onFrame, frame)
				if not ok then
					Ctx.warnOnce("orbs:frame", "OrbStream frame failed: " .. tostring(err))
				end
			end)
		else
			Ctx.warnOnce("orbs:stream", "Remotes.OrbStream not found; other players' orbs stay hidden")
		end
	end)
	ensureOwn()
end

function Orbs.getRemoteBall(userId: number): { [string]: any }?
	local b = remoteBalls[userId]
	if not b then
		return nil
	end
	return { x = b.x, y = b.y, radius = b.radius, state = b.state }
end

function Orbs.getOrbPart(userId: number?): BasePart?
	local me = Ctx.player
	if userId == nil or (me and userId == me.UserId) then
		local v = ensureOwn()
		return if v then v.orb.PrimaryPart else nil
	end
	for _, r in remotes do
		if r.player and r.player.UserId == userId and r.visual then
			return r.visual.orb.PrimaryPart
		end
	end
	return nil
end

return Orbs
