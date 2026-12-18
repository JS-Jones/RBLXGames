--!strict
--[[
	Fall/Drop (Rock Tycoon, forked from 002): the brain of your drop. Listens to Fall/Balls signals and GameEvent
	"Slam", and drives the Fall Cam, the screen effects, the tally, the combo ladder and the sounds. Same sounds,
	timings, camera, combo rungs, tally and slam as 002 (owner: keep the drop's sounds and visuals).

	New for the 250-stud cliff: the PLUNGE stage. A ball entering a Cruise segment of >= 1 s (a long free fall below
	the last peg row) starts it: 002's Whoosh, speed streaks up the screen sides, a cool vignette, the camera rides the
	lead ball (Camera.setPlunge). It ends when no ball is still cruising; the Riser plays as the lead nears the bins.

	Drop.Start()
	Drop.active(): boolean
	Drop.skipCam()          hand the camera back now (the tally and slam still play)
	Drop.camOn(): boolean   the Fall Cam is driving the camera
	Pop value per hit: msg.pegPop (one point at this rep) x the hit's points x the ball's comet factor. At the landing a
	ball's share is replaced by its final pay (the tally ends on exactly what the slam credits).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)
local Balls = require(script.Parent.Balls)
local Camera = require(script.Parent.Camera)
local Fx = require(script.Parent.Fx)
local Tally = require(script.Parent.Tally)
local Audio = require(script.Parent.Audio)
local Elements = require(script.Parent.Parent.Elements)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local LocalPlayer = Players.LocalPlayer

local Drop = {}

type Session = {
	hits: number,
	tally: number,
	rung: number,
	stage: string,
	spawned: number,
	landed: number,
	lastLand: number,
	startedAt: number,
	lastRows: boolean,
	slam: any,
	slamAt: number,
	ending: boolean,
	popPts: number,
	popPos: Vector3?,
	popAt: number,
	jackpot: boolean,
	plunge: boolean,
	firstDrop: boolean,
	cam: boolean,
}

local session: Session? = nil

function Drop.active(): boolean
	return session ~= nil
end

function Drop.camOn(): boolean
	local s = session
	return s ~= nil and s.cam
end

function Drop.skipCam()
	local s = session
	if s and s.cam then
		s.cam = false
		Camera.finish()
		Ctx.emit("FallCam", false)
	end
end

local function hrpX(): number
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h.Position.X else 0
end

local function begin(x: number): Session
	local s = session
	if s then
		return s
	end
	local st = Ctx.state
	local drops = type(st) == "table" and type(st.stats) == "table" and tonumber(st.stats.drops) or nil
	local ns: Session = {
		hits = 0,
		tally = 0,
		rung = 0,
		stage = "Pour",
		spawned = 0,
		landed = 0,
		lastLand = 0,
		startedAt = os.clock(),
		lastRows = false,
		slam = nil,
		slamAt = 0,
		ending = false,
		popPts = 0,
		popPos = nil,
		popAt = os.clock(),
		jackpot = false,
		plunge = false,
		firstDrop = drops == 0,
		cam = true,
	}
	session = ns
	Camera.begin(x)
	Camera.setPouring(LocalPlayer:GetAttribute("Pouring") == true)
	Fx.setStage("Pour")
	Fx.lastRows(false)
	Tally.show()
	Audio.duck(true)
	Audio.play("Whoosh", 0.8, 0.4)
	Ctx.emit("FallActive", true)
	Ctx.emit("FallCam", true)
	return ns
end

local function finish()
	local s = session
	if not s then
		return
	end
	session = nil
	Fx.plunge(false)
	Fx.setStage("Off")
	Fx.lastRows(false)
	Camera.finish()
	Audio.duck(false)
	Tally.hide(1.6)
	Ctx.emit("FallActive", false)
	Ctx.emit("FallCam", false)
end

local function setStage(s: Session)
	local st = FallMath.stage(s.hits)
	if st ~= s.stage then
		s.stage = st
		Fx.setStage(st)
	end
end

local function sessionFor(b: any): Session
	local s = session
	if s then
		return s
	end
	local ev = b.msg.events and b.msg.events[1]
	return begin(if ev then ev.x else b.x)
end

-- One hit ---------------------------------------------------------------------------------------------------------
local function ownHit(b: any, ev: any, kind: number)
	local s = sessionFor(b)
	s.hits += 1
	local pts = (tonumber(b.msg.pegPop) or 0) * FallMath.pts(kind) * (tonumber(b.comet) or 1)
	b.share = (b.share or 0) + pts
	s.tally += pts
	Tally.set(s.tally)
	Tally.hits(s.hits)
	setStage(s)
	local spec = (Theme.Fall :: any)[s.stage] or Theme.Fall.Fall
	local tint = if s.hits >= Theme.Fall.TintFlashFromCombo then Theme.Colors.BinRed else nil
	local pos = Elements.flashPeg(ev.id, tint) or Vector3.new(ev.x, ev.y, Ctx.FrontZ)
	Fx.sparks(pos, spec.Sparks or 4, tint or Theme.Colors.Gold)
	Audio.plink()
	s.popPts += pts
	s.popPos = pos
	local r = FallMath.rung(s.hits)
	if r > s.rung then
		s.rung = r
		Tally.light(r)
		Fx.pulse()
		Fx.edgeFlash(Theme.Combo[math.min(r, #Theme.Combo)].color, 0.55, 0.2)
		Fx.shake(FallMath.rungShake(r), 0.25)
		Camera.punch(-2)
		Audio.play("Chime", FallMath.chimePitch(r), 0.6)
	end
end

local rateLog: { [string]: { number } } = {}
local function allow(key: string, perSec: number): boolean
	local now = os.clock()
	local l = rateLog[key]
	if not l then
		l = {}
		rateLog[key] = l
	end
	while l[1] and now - l[1] > 1 do
		table.remove(l, 1)
	end
	if #l >= perSec then
		return false
	end
	table.insert(l, now)
	return true
end

local function ownJackpot(b: any)
	local s = sessionFor(b)
	s.jackpot = true
	local J = Theme.Fall.Jackpot
	Balls.freeze(J.Freeze)
	Camera.hold(nil, J.Freeze)
	Fx.jackpotFreeze(Balls.partOf(b))
	task.delay(J.Freeze, function()
		Audio.play("Bell", 1, 0.9)
		Audio.play("Arpeggio", 1, 0.7)
		Audio.play("TicketRain", 1, 0.6)
		local pay = tonumber(b.msg.pay) or 0
		Feedback.banner(FallMath.fill(Content.Fall.Jackpot, FallMath.mult(Elements.binValue(b.bin) or 100)), Theme.Colors.Gold, 3, FallMath.fill(Content.Fall.JackpotPay, Format.short(pay)))
		local gui = Fx.screen
		if gui then
			HudKit.confetti(gui, 70, Theme.Fall.Confetti)
		end
		Fx.shake(0.6, 0.5)
	end)
end

local function ownLand(b: any, bin: number)
	local s = sessionFor(b)
	s.landed += 1
	s.lastLand = os.clock()
	local pay = tonumber(b.msg.pay) or 0
	s.tally += pay - (b.share or 0)
	b.share = pay
	Tally.set(s.tally)
	local n = tonumber(b.msg.bins) or Elements.binCount()
	local color = Theme.BinColor(bin, n)
	local tier = Theme.BinTier(bin, n)
	Elements.flashBin(bin, color)
	if allow("edge", 6) or tier >= 6 then
		Fx.edgeFlash(color, Theme.Fall.BinReveal.FlashT, Theme.Fall.BinReveal.FlashTime)
	end
	if allow("chord", 10) or tier >= 6 then
		Audio.binChord(tier)
	end
	if tier >= 6 then
		Fx.shake(0.12, 0.2)
	end
	local gui = Fx.screen
	if gui and (allow("landText", 8) or tier >= 6) then
		local txt = Elements.binText(bin)
		if txt ~= "" then
			HudKit.floatText(gui, Elements.binPos(bin) + Vector3.new(0, 6, 0), txt, color)
		end
		if pay > 0 then
			HudKit.floatText(gui, Vector3.new(b.x, b.y + 3, Ctx.FrontZ), FallMath.fill(Content.Fall.Peg, Format.short(pay)), Theme.Colors.Gold)
		end
	end
	if Balls.flag(b.msg, 4, "jackpot") then
		ownJackpot(b)
	end
end

-- Slam ------------------------------------------------------------------------------------------------------------
local function slamLines(p: any): { string }
	local out = {}
	if type(p.lines) == "table" then
		for _, line in p.lines do
			if type(line) == "string" then
				table.insert(out, line)
			elseif type(line) == "table" and type(line.key) == "string" then
				local t = Ctx.text("Fall." .. line.key, if line.amount then Format.short(tonumber(line.amount) or 0) else line.params)
				if t then
					table.insert(out, t)
				end
			end
		end
	end
	return out
end

local function doSlam(s: Session, p: any)
	s.ending = true
	local total = tonumber(p.total) or s.tally
	local S = Theme.Fall.Slam
	Fx.plunge(false)
	Fx.setStage("Off")
	Fx.lastRows(false)
	Fx.flash(S.Flash, S.FlashT, S.FlashTime, S.FlashTo)
	Fx.shake(S.Shake, 0.3)
	Audio.play("Slam", 1, 0.9)
	Audio.play("CoinRoll", 1, 0.6)
	local lines = slamLines(p)
	Tally.slam(total, Ctx.moneyGui, function()
		Ctx.emit("CashArrive", p.balance)
	end, lines)
	if s.firstDrop then
		task.delay(0.5, function()
			Feedback.banner(FallMath.fill(Content.Fall.Starter, Format.short(total)), Theme.Colors.Gold, 2.4, Content.Fall.FirstDrop)
			Audio.play("Fanfare", 1, 0.8)
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 50, Theme.Fall.Confetti)
			end
		end)
	elseif p.newBest then
		task.delay(0.4, function()
			Feedback.banner(Content.Fall.NewBest, Theme.Colors.Gold, 1.8)
			Audio.play("Fanfare", 1, 0.8)
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 40, Theme.Fall.Confetti)
			end
		end)
	elseif p.mega then
		task.delay(0.4, function()
			Feedback.banner(Content.Fall.MegaDrop, Theme.Colors.BinRed, 1.8)
		end)
	end
	task.delay(1.3, finish)
end

local function step(_dt: number)
	local s = session
	if not s or s.ending then
		return
	end
	local pouring = LocalPlayer:GetAttribute("Pouring") == true
	Camera.setPouring(pouring)
	if pouring then
		Camera.trackX(hrpX())
	end
	local now = os.clock()
	if s.popPts > 0 and now - s.popAt > 0.15 then
		local gui = Fx.screen
		local pos = s.popPos
		if gui and pos then
			HudKit.floatText(gui, pos, FallMath.fill(Content.Fall.Peg, Format.short(s.popPts)), Theme.Colors.Flash)
		end
		s.popPts = 0
		s.popAt = now
	end
	local own = Balls.own()
	local lowest = math.huge
	local rt = Balls.renderTime()
	local cruising = false
	for _, b in own do
		lowest = math.min(lowest, b.y)
		if (b.plungeUntil or 0) > rt then
			cruising = true
		end
	end
	-- Plunge on / off
	if cruising ~= s.plunge then
		s.plunge = cruising
		Fx.plunge(cruising)
		Camera.setPlunge(cruising)
		if cruising then
			Audio.play("Whoosh", 1.0, 0.6)
			Camera.punch(-3)
		end
	end
	-- the lead nears the bins: tighten, contrast up, the riser
	local inLast = lowest < 40
	if inLast ~= s.lastRows then
		s.lastRows = inLast
		Fx.lastRows(inLast)
		if inLast then
			Audio.play("Riser", 1, 0.5)
		end
	end
	local carrying = (LocalPlayer:GetAttribute("Carry") or 0) :: number
	local allIn = #own == 0 and s.spawned > 0 and s.landed >= s.spawned and (carrying == 0 or not pouring)
	if s.slam and (allIn or now - s.slamAt > 1.5) then
		doSlam(s, s.slam)
	elseif (not s.slam and allIn and now - s.lastLand > 4) or (s.spawned == 0 and now - s.startedAt > 8) then
		finish()
	end
end

function Drop.Start()
	Balls.on("Spawn", function(b: any)
		local s = sessionFor(b)
		s.spawned += 1
		if allow("glug", 14) then
			Audio.play("Glug", FallMath.pourPitch(s.spawned), 0.5)
		end
	end)
	Balls.on("Peg", function(b: any, ev: any)
		ownHit(b, ev, ev.kind)
	end)
	Balls.on("Element", function(b: any, ev: any, kind: number)
		ownHit(b, ev, kind)
		Elements.hit(ev, kind, true)
	end)
	Balls.on("Portal", function(b: any, ev: any)
		ownHit(b, ev, 17)
		Elements.hit(ev, 17, true)
	end)
	Balls.on("VortexIn", function(b: any, ev: any)
		ownHit(b, ev, 19)
		Elements.hit(ev, 19, true)
	end)
	Balls.on("VortexOut", function(_b: any, ev: any)
		-- rev 2 Vortex: the held ball leaves worth x2, straight down to the centre bins
		local gui = Fx.screen
		if gui and type(ev) == "table" and allow("vortex", 4) then
			local pos = Vector3.new(tonumber(ev.x) or 0, tonumber(ev.y) or 0, Ctx.FrontZ)
			HudKit.floatText(gui, pos + Vector3.new(0, 3, 0), Content.Fall.Vortex, (Theme.Elements.Vortex and Theme.Elements.Vortex.Arms) or Theme.Colors.Gold)
			Audio.play("Whoosh", 0.8, 0.45)
			Fx.shake(0.1, 0.15)
		end
	end)
	Balls.on("Splitter", function(b: any, ev: any)
		sessionFor(b)
		Elements.hit(ev, 16, true)
	end)
	Balls.on("Plunge", function(b: any, _seconds: number)
		sessionFor(b)
	end)
	Balls.on("Land", function(b: any, bin: number)
		ownLand(b, bin)
	end)
	Ctx.on("GE:Slam", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local s = session
		if s then
			s.slam = p
			s.slamAt = os.clock()
		else
			Ctx.emit("CashArrive", p.balance)
			Feedback.banner(FallMath.fill(Content.Fall.Slam, Format.short(tonumber(p.total) or 0)), Theme.Colors.Gold, 1.4)
			Audio.play("Slam", 1, 0.7)
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return Drop
