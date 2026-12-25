--!strict
--[[
	View/LooseView: loose crates (and, in 4B, letters) tumbling along the shared path (contract §5.5; gdd §8; style.md
	"The Snatch, loose items"). The server sends GameEvent loose { item } to all and looseEnd { id, how, by };
	every client draws the item at Shared/Rules.loosePos(item, serverNow), so every bird sees the same crate where
	the server tests catches.
	  crate     Models.Goods.crate(good): spinning, a white outline (Highlight, nearest 10 only: the client cap is
	            31), a warm PointLight, white sparkles, and a white ring round it that shrinks and blinks as the catch
	            window (4 s) runs out
	  yours     the victim sees a DashCyan chevron over it during the head start (1 s)
	  caught    the crate snaps onto the catcher's tower top (TowerView.top); CAUGHT! for you; MISSED! (GameEvent
	            missed) when someone else won the race for it
	  ground    a puff (teacups SHATTER: shards + "CRASH!"), sea: a splash
	  optimistic: flying through it with room in your satchel hides it at once; it comes back if the server sends no
	            looseEnd within 0.5 s (contract §5.5)
	letters   (4B stealing, kind "letter") a paper plane: it banks and sways down along the shared path (the sway is
	          only the look; the catch point stays the server's), a white trail, the same shrinking catch ring (8 s).
	          Yours: "CATCH YOUR LETTER!" stamp + the DashCyan chevron in your head start, and UI/Mail's red compass
	          target points at it (LooseView.myLetter). Catching one needs a free tube, not satchel room; a caught
	          letter flies to the catcher's bird (no tower). The outcome goes out as the local event
	          "letterGone" { uid, how, by, mine (you were the victim), item } for UI/Mail's words.
	LooseView.Start()
	LooseView.myLetter(): Vector3?                 your own letter falling right now (the compass target)
	LooseView.recentLost(seconds): { g, n, name }?   what popped off YOUR tower in the last seconds (BONKED! toast)
	LooseView.count(): number                       live loose items
	LooseView.add(item) / LooseView.finish(d)       the event handlers (tests)
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local DangerMath = require(script.Parent.DangerMath)
local TowerView = require(script.Parent.TowerView)
local Who = require(script.Parent.Who)
local Fx = require(script.Parent.Fx)
local AudioView = require(script.Parent.AudioView)

local LooseView = {}

type Item = {
	id: any,
	item: any,
	model: Model,
	parts: { BasePart },
	rel: { CFrame },
	spin: Vector3,
	light: PointLight?,
	hl: Highlight?,
	ring: BillboardGui,
	ringStrokes: { UIStroke },
	chevron: BillboardGui?,
	mine: boolean,
	hiddenAt: number?,
	ending: boolean,
	pos: Vector3,
}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local C = Theme.Colors
local LT = Theme.Loose
local LC = Config.Loose or {}
local MAX_HL = 10
local HL_RANGE = 260

local items: { [any]: Item } = {}
local lost: { { t: number, g: string, n: number } } = {}
local RulesMod: any = nil
local Models: any = nil
local folder: Folder? = nil

local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "CooLoose"
	n.Parent = workspace
	folder = n
	return n
end

local FeedbackMod: any = false
local function toast(text: string, kind: string?)
	if FeedbackMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		FeedbackMod = if ok then m else nil
	end
	local f = FeedbackMod
	if f and f.screen then
		pcall(f.toast, text, kind or "info")
	end
end

local function goodName(g: string): string
	local c = Content.Goods[g]
	return if type(c) == "table" and c.Name then c.Name elseif type(c) == "string" then c else g
end

local function posOf(item: any, now: number): Vector3
	if RulesMod and type(RulesMod.loosePos) == "function" then
		local ok, p = pcall(RulesMod.loosePos, item, now)
		if ok and typeof(p) == "Vector3" then
			return p
		end
	end
	local p0 = if typeof(item.p0) == "Vector3" then item.p0 else Vector3.zero
	return p0 - Vector3.new(0, (LC.CrateFall or 20) * math.max(0, now - (tonumber(item.t0) or now)), 0)
end

local function groundAt(p: Vector3): number
	local L = Ctx.layout()
	if L and type(L.groundY) == "function" then
		local ok, y = pcall(L.groundY, p.X, p.Z)
		if ok and type(y) == "number" then
			return y
		end
	end
	return 0
end

local function buildModel(item: any): Model
	local m: Model? = nil
	if item.kind == "letter" then
		if Models and Models.Mail and type(Models.Mail.loose) == "function" then
			local ok, r = pcall(Models.Mail.loose)
			m = if ok and typeof(r) == "Instance" and r:IsA("Model") then r else nil
		end
	elseif Models and Models.Goods and type(Models.Goods.crate) == "function" then
		local ok, r = pcall(Models.Goods.crate, tostring(item.g or "Crusts"))
		m = if ok and typeof(r) == "Instance" and r:IsA("Model") then r else nil
	end
	if not m then
		local mm = Instance.new("Model")
		local p = Instance.new("Part")
		p.Name = "Crate"
		if item.kind == "letter" then
			p.Size = LT.Letter.Size
			p.Color = LT.Letter.Envelope
		else
			p.Size = Theme.Tower.CrateSize
			local gt = Theme.Goods[tostring(item.g)]
			p.Color = if gt then gt.Crate else C.Cream
			p.Material = Theme.Tower.Material
		end
		p.Parent = mm
		mm.PrimaryPart = p
		m = mm
	end
	local model = m :: Model
	model.Name = "Loose"
	return model
end

local function ringGui(adornee: BasePart, mine: boolean): (BillboardGui, { UIStroke }, BillboardGui?)
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooLooseRing"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(6, 6)
	bb.MaxDistance = 500
	bb.Adornee = adornee
	local strokes = {}
	for i, spec in { { LT.TimerRing, 0, 7 }, { C.Ink, 0, 3 } } do
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = if i == 1 then UDim2.fromScale(1, 1) else UDim2.fromScale(0.86, 0.86)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local s = Instance.new("UIStroke")
		s.Color = spec[1]
		s.Thickness = spec[3]
		s.Parent = f
		table.insert(strokes, s)
		f.Parent = bb
	end
	bb.Parent = adornee
	local chev: BillboardGui? = nil
	if mine then
		-- the DashCyan "yours" chevron: a V of two pills over the crate, bobbing
		local cb = Instance.new("BillboardGui")
		cb.Name = "CooYours"
		cb.AlwaysOnTop = true
		cb.LightInfluence = 0
		cb.Size = UDim2.fromScale(3, 2.2)
		cb.StudsOffset = Vector3.new(0, 3.2, 0)
		cb.Adornee = adornee
		for _, rot in { -40, 40 } do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5 + (if rot < 0 then -0.17 else 0.17), 0.45)
			f.Size = UDim2.fromScale(0.2, 0.85)
			f.Rotation = rot
			f.BackgroundColor3 = LT.YoursChevron
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
			local s = Instance.new("UIStroke")
			s.Color = C.Ink
			s.Thickness = 2
			s.Parent = f
			f.Parent = cb
		end
		cb.Parent = adornee
		chev = cb
	end
	return bb, strokes, chev
end

local function cleanup(it: Item)
	items[it.id] = nil
	it.model:Destroy()
end

function LooseView.myLetter(): Vector3?
	local uid = Players.LocalPlayer.UserId
	for _, it in items do
		if it.item.kind == "letter" and not it.ending and DangerMath.isMine(it.item.victim, uid) then
			return it.pos
		end
	end
	return nil
end

-- a white paper trail behind a falling letter
local function letterTrail(main: BasePart)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-main.Size.X / 2, 0, 0)
	a0.Parent = main
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(main.Size.X / 2, 0, 0)
	a1.Parent = main
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new((LT.Letter and LT.Letter.Trail) or C.White)
	tr.LightEmission = 0.6
	tr.Lifetime = 0.9
	tr.MinLength = 0.05
	tr.FaceCamera = true
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.WidthScale = NumberSequence.new(1, 0.2)
	tr.Parent = main
end

function LooseView.count(): number
	local n = 0
	for _ in items do
		n += 1
	end
	return n
end

function LooseView.add(item: any)
	if type(item) ~= "table" or item.id == nil or items[item.id] then
		return
	end
	if typeof(item.p0) ~= "Vector3" or typeof(item.v0) ~= "Vector3" or type(item.t0) ~= "number" then
		return
	end
	-- the chevron and the head start belong to `head` (the victim, or the target who countered a snatch)
	local uid = Players.LocalPlayer.UserId
	-- a path stamped far from our clock (bad data, a clock jump) is rebased to now, so it falls and expires normally
	local skew = Ctx.now() - item.t0
	if math.abs(skew) > 2 then
		item = table.clone(item)
		item.t0 += skew
		item.headUntil = (tonumber(item.headUntil) or item.t0) + skew
		item.expireAt = (tonumber(item.expireAt) or (item.t0 + 4)) + skew
	end
	local mine = DangerMath.isMine(if item.head ~= nil then item.head else item.victim, uid)
	local victimMe = DangerMath.isMine(item.victim, uid)
	local m = buildModel(item)
	local parts: { BasePart } = {}
	local rel: { CFrame } = {}
	local pivot = m:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			table.insert(parts, d)
			table.insert(rel, pivot:ToObjectSpace(d.CFrame))
		end
	end
	local main = m.PrimaryPart or parts[1]
	if not main then
		m:Destroy()
		return
	end
	local light = Instance.new("PointLight")
	light.Color = LT.Light
	light.Range = LT.LightRange
	light.Brightness = 1.2
	light.Parent = main
	local sp = Instance.new("ParticleEmitter")
	sp.Color = ColorSequence.new(LT.Sparkle)
	sp.LightEmission = 1
	sp.Size = NumberSequence.new(0.25, 0)
	sp.Lifetime = NumberRange.new(0.4, 0.7)
	sp.Rate = 8
	sp.Speed = NumberRange.new(1, 2)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Parent = main
	local ring, strokes, chev = ringGui(main, mine)
	m.Parent = getFolder()
	local p = posOf(item, Ctx.now())
	local it: Item = {
		id = item.id,
		item = item,
		model = m,
		parts = parts,
		rel = rel,
		spin = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1).Unit * math.rad(LT.SpinDegPerSec or 180),
		light = light,
		ring = ring,
		ringStrokes = strokes,
		chevron = chev,
		mine = mine,
		ending = false,
		pos = p,
	}
	items[item.id] = it
	if item.kind == "letter" then
		letterTrail(main)
		AudioView.play("Paper", { at = p })
		if victimMe then
			-- within two seconds the victim knows: their letter is out, it's THAT one (red target), catch it
			local S = Theme.Fx.Stamps.Delivered
			Fx.screenStamp(Content.Toasts.LetterOut, S.Color, S.Stroke)
			AudioView.play("Deny")
		end
	else
		AudioView.play("CrateTumble", { at = p })
	end
	if victimMe and item.kind ~= "letter" then
		table.insert(lost, { t = os.clock(), g = tostring(item.g), n = tonumber(item.n) or 1 })
		while #lost > 8 do
			table.remove(lost, 1)
		end
	end
	-- the victim's tower already popped (or is about to): LooseView draws this crate now
	local v = item.victim
	if v ~= nil then
		TowerView.claimPop(if type(v) == "number" then "p" .. tostring(v) else tostring(v))
	end
end

function LooseView.recentLost(seconds: number): { g: string, n: number, name: string }?
	local t = os.clock()
	local g: string? = nil
	local n = 0
	for _, e in lost do
		if t - e.t <= seconds then
			if not g then
				g = e.g
			end
			if e.g == g then
				n += e.n
			end
		end
	end
	return if g then { g = g, n = n, name = goodName(g) } else nil
end

local function snapTo(it: Item, key: string)
	it.ending = true
	it.ring.Enabled = false
	if it.chevron then
		it.chevron.Enabled = false
	end
	local from = it.pos
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / 0.16, 0, 1)
		local isLetter = it.item.kind == "letter"
		local top = if isLetter then nil else TowerView.top(key)
		local tp = (top and top.Position) or Who.pos(key) or from
		local p = from:Lerp(tp + Vector3.new(0, 0.6, 0), k * k)
		local cf = CFrame.new(p)
		for i, part in it.parts do
			part.CFrame = cf * it.rel[i]
		end
		if k >= 1 then
			if conn then
				conn:Disconnect()
			end
			if not isLetter then
				TowerView.kick(key, nil, -1)
			end
			cleanup(it)
		end
	end)
end

function LooseView.finish(d: any)
	local it = items[d.id]
	if not it or it.ending then
		return
	end
	local how = string.lower(tostring(d.how or ""))
	local by = d.by
	if type(by) == "number" then
		by = "p" .. tostring(by)
	end
	local p = it.pos
	local good = tostring(it.item.g or "")
	if it.item.kind == "letter" then
		local lv = if type(it.item.letter) == "table" then it.item.letter else {}
		Ctx.emit("letterGone", { uid = it.item.uid or lv.uid, how = how, by = by, mine = DangerMath.isMine(it.item.victim, Players.LocalPlayer.UserId), item = it.item })
		if (how == "caught" or how == "catch") and type(by) == "string" and by ~= "" and not Who.isMe(by) and DangerMath.isMine(it.item.victim, Players.LocalPlayer.UserId) then
			Fx.screenStamp(Content.Toasts.Nicked, C.White, C.Ink)
		end
	end
	if how == "caught" or how == "catch" then
		if type(by) == "string" and by ~= "" then
			if Who.isMe(by) then
				local S = Theme.Fx.Stamps.Caught
				Fx.screenStamp(S.Text, S.Color, S.Stroke)
				Fx.ring(p, C.White, 3)
				AudioView.play("Caught")
			end
			snapTo(it, by)
			return
		end
	end
	it.ending = true
	if how == "sea" or how == "splash" then
		Fx.splash(Vector3.new(p.X, math.max(p.Y, -2), p.Z))
		AudioView.play("Splash", { at = p, volume = 0.4 / 0.7 })
	elseif how == "shatter" or (good == "Teacups" and (how == "ground" or how == "land")) then
		Fx.shatter(p)
		AudioView.play("Crash", { at = p, rollMax = 200 })
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - p).Magnitude < 120 then
			Fx.stamp(p, string.match(Content.Toasts.Shattered, "^(%S+)") or "CRASH!", C.White, C.Ink)
		end
	else
		Fx.puff(p, C.White, 2.2, 0.35)
	end
	cleanup(it)
end

local function frame()
	local now = Ctx.now()
	local t = os.clock()
	local me = Who.root()
	local myPos = me and me.Position
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	local room = Ctx.num("Load", 0) < Ctx.num("Cap", 0)
	local tubeRoom = string.find(Ctx.str("Tubes"), "0", 1, true) ~= nil
	local catchR = (LC.CatchRadius or 5) + 1
	-- the nearest MAX_HL items get the outline
	local order: { Item } = {}
	for _, it in items do
		if not it.ending then
			table.insert(order, it)
		end
	end
	if camPos then
		table.sort(order, function(a, b)
			return (a.pos - camPos).Magnitude < (b.pos - camPos).Magnitude
		end)
	end
	for i, it in order do
		local item = it.item
		local p = posOf(item, now)
		local gy = groundAt(p)
		if p.Y < gy + 0.6 then
			p = Vector3.new(p.X, gy + 0.6, p.Z) -- resting until the server's looseEnd arrives
		end
		it.pos = p
		local st = DangerMath.loose(item, now)
		if st.gone and t > (it.hiddenAt or t) + 1.5 then
			-- the server's looseEnd never came: let it go quietly
			it.ending = true
			Fx.puff(p, C.White, 2, 0.3)
			cleanup(it)
			continue
		end
		local age = now - (tonumber(item.t0) or now)
		local cf: CFrame
		if item.kind == "letter" then
			-- a paper plane: nose along its drift, banking side to side as it sways down (look only)
			local v0 = if typeof(item.v0) == "Vector3" then item.v0 else Vector3.zero
			local dir = Vector3.new(v0.X, 0, v0.Z)
			if dir.Magnitude < 0.1 then
				dir = Vector3.new(1, 0, 0)
			end
			local sway = math.sin(age * 2.6)
			local side = dir.Unit:Cross(Vector3.yAxis)
			cf = CFrame.lookAt(p + side * sway * 0.7, p + side * sway * 0.7 + dir.Unit)
				* CFrame.Angles(math.rad(-12), 0, math.rad(sway * 38))
		else
			cf = CFrame.new(p) * CFrame.fromAxisAngle(it.spin.Unit, it.spin.Magnitude * age)
		end
		for k, part in it.parts do
			part.CFrame = cf * it.rel[k]
		end
		-- optimistic catch (only when the satchel has room and the head start allows you)
		local hidden = it.hiddenAt ~= nil
		local canTake = if item.kind == "letter" then tubeRoom else room
		if not hidden and myPos and canTake and (it.mine or not st.head) and (myPos - p).Magnitude <= catchR then
			it.hiddenAt = t
			hidden = true
		elseif hidden and t - (it.hiddenAt :: number) > 0.5 then
			it.hiddenAt = nil
			hidden = false
		end
		for _, part in it.parts do
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
		-- the timer ring shrinks with the window and blinks in the last second
		local blink = st.frac < 0.25 and (t * 8) % 1 < 0.4
		it.ring.Enabled = not hidden
		it.ring.Size = UDim2.fromScale(3 + 4 * st.frac, 3 + 4 * st.frac)
		for _, s in it.ringStrokes do
			s.Transparency = if blink then 0.7 else 0
		end
		if it.chevron then
			it.chevron.Enabled = st.head and not hidden
			it.chevron.StudsOffset = Vector3.new(0, 3.2 + math.sin(t * 9) * 0.35, 0)
		end
		local wantHl = i <= MAX_HL and camPos ~= nil and (p - (camPos :: Vector3)).Magnitude < HL_RANGE and not hidden
		if wantHl and not it.hl then
			local h = Instance.new("Highlight")
			h.FillTransparency = 1
			h.OutlineColor = LT.Outline
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = it.model
			h.Parent = it.model
			it.hl = h
		elseif not wantHl and it.hl then
			(it.hl :: Highlight):Destroy()
			it.hl = nil
		end
	end
end

local started = false
function LooseView.Start()
	if started then
		return
	end
	started = true
	local okR, R = pcall(function()
		return require(Ctx.Shared:WaitForChild("Rules", 10) :: any)
	end)
	RulesMod = if okR and type(R) == "table" then R else nil
	local okM, M = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 10) :: any)
	end)
	Models = if okM and type(M) == "table" then M else nil
	Ctx.on("loose", function(d: any)
		LooseView.add(if type(d) == "table" and type(d.item) == "table" then d.item else d)
	end)
	-- the server tells the loser of a two-bird race ("missed") and a full bird ("full" { id }: Trade says it)
	Ctx.on("missed", function(d: any)
		local it = type(d) == "table" and items[d.id]
		if it then
			it.hiddenAt = nil
		end
		toast(Content.Toasts.Missed, "info")
	end)
	Ctx.on("looseEnd", function(d: any)
		if type(d) == "table" then
			LooseView.finish(d)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(frame)
		if not ok then
			Ctx.warnOnce("LooseView", err)
		end
	end)
end

return LooseView
