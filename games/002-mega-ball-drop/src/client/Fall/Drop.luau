--!strict
--[[
	Fall/Drop: the brain of YOUR fall. Listens to Fall/Balls signals and GameEvent "Slam", and drives the
	Fall Cam, the screen effects, the tally, the combo ladder and the sounds (GDD §10, style "Fall visual effects").
	Other players' balls only get peg flashes and quiet 3D plinks.

	Drop.Start()
	Drop.active(): boolean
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
local Machine = require(script.Parent.Parent.Machine)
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
	popGold: boolean,
	popAt: number,
	jackpot: boolean,
}

local session: Session? = nil

function Drop.active(): boolean
	return session ~= nil
end

local function begin(deck: number, x: number): Session
	local s = session
	if s then
		return s
	end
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
		popGold = false,
		popAt = os.clock(),
		jackpot = false,
	}
	session = ns
	Camera.begin(deck, x)
	Camera.setPouring(LocalPlayer:GetAttribute("Pouring") == true)
	Fx.setStage("Pour")
	Fx.lastRows(false)
	Tally.show()
	Audio.duck(true)
	Audio.play("Whoosh", 0.8, 0.4)
	Ctx.emit("FallActive", true)
	return ns
end

local function finish()
	local s = session
	if not s then
		return
	end
	session = nil
	Fx.setStage("Off")
	Fx.lastRows(false)
	Camera.finish()
	Audio.duck(false)
	Tally.hide(1.6)
	Ctx.emit("FallActive", false)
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
	return begin(tonumber(b.msg.deck) or 1, if ev then ev.x else b.x)
end

local function ballPegPts(b: any): number
	return tonumber(b.msg.pegPts) or 0
end

-- Own peg hit -------------------------------------------------------------------------------------------------------
local function ownPeg(b: any, ev: any)
	local s = sessionFor(b)
	s.hits += 1
	local pts = ballPegPts(b)
	s.tally += pts
	Tally.set(s.tally)
	Tally.hits(s.hits)
	setStage(s)
	local spec = (Theme.Fall :: any)[s.stage] or Theme.Fall.Fall
	local tint = if s.hits >= Theme.Fall.TintFlashFromCombo then Theme.Colors.Pink else nil
	if b.golden then
		tint = Theme.Colors.Gold
	end
	local pos = Machine.flashPeg(ev.id, tint) or Vector3.new(ev.x, ev.y, Ctx.GlassZ)
	Fx.sparks(pos, spec.Sparks or 4, if b.golden then Theme.Colors.Gold else tint or Theme.Colors.Peg)
	Audio.plink()
	-- Batched "+N" pop-ups
	s.popPts += pts
	s.popPos = pos
	s.popGold = s.popGold or b.golden
	-- Combo ladder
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

local function ownLand(b: any, bin: number)
	local s = sessionFor(b)
	s.landed += 1
	s.lastLand = os.clock()
	-- Replace this ball's peg share with its final pay.
	local pay = tonumber(b.msg.pay) or 0
	s.tally += pay - ballPegPts(b) * b.hits
	Tally.set(s.tally)
	Machine.flashBin(bin)
	local color = Theme.Bins[bin] or Theme.Colors.Flash
	Fx.edgeFlash(color, Theme.Fall.BinReveal.FlashT, Theme.Fall.BinReveal.FlashTime)
	local tier = Theme.BinTier(bin)
	Audio.binChord(tier)
	if tier >= 6 then
		Machine.beam(bin)
	end
	local gui = Fx.screen
	if gui then
		local txt = Machine.binText(bin)
		if txt and txt ~= "" then
			HudKit.floatText(gui, Machine.binPos(bin) + Vector3.new(0, 6, 0), txt, color)
		end
		if pay > 0 then
			HudKit.floatText(gui, Vector3.new(b.x, b.y + 3, Ctx.GlassZ), FallMath.fill(Content.Fall.Peg, Format.short(pay)), if b.golden then Theme.Colors.Gold else Theme.Colors.Flash)
		end
	end
end

local function ownGold(b: any)
	sessionFor(b)
	Feedback.banner(Content.Fall.Gold, Theme.Colors.Gold, 1.1)
	Fx.edgeFlash(Theme.Colors.Gold, 0.5, 0.25)
	Fx.sparks(Vector3.new(b.x, b.y, Ctx.GlassZ), 16, Theme.Colors.Gold)
	Audio.play("Whoosh", 1.2, 0.6)
	Audio.play("Shimmer", 1, 0.6)
	local ring = Machine.ringPart()
	if ring then
		HudKit.floatText(Fx.screen, ring.Position, Content.Fall.Gold, Theme.Colors.Gold)
	end
end

local function ownJackpot(b: any)
	local s = sessionFor(b)
	s.jackpot = true
	local J = Theme.Fall.Jackpot
	Balls.freeze(J.Freeze)
	Camera.hold(nil, J.Freeze)
	Fx.jackpotFreeze(Balls.partOf(b))
	Audio.duck(true)
	task.delay(J.Freeze, function()
		Audio.play("Bell", 1, 0.9)
		Audio.play("Arpeggio", 1, 0.7)
		Audio.play("TicketRain", 1, 0.6)
		local pay = tonumber(b.msg.pay) or 0
		Feedback.banner(Content.Fall.Jackpot, Theme.Colors.Gold, 3, FallMath.fill(Content.Fall.JackpotPay, Format.short(pay)))
		local gui = Fx.screen
		if gui then
			HudKit.confetti(gui, 70, Theme.Fall.Confetti)
		end
		Fx.shake(0.6, 0.5)
	end)
end

local function ownNearMiss(_b: any)
	Camera.hold(Machine.cupPos(), 0.4)
	Feedback.banner(Content.Fall.SoClose, Theme.Colors.Pink, 1.2)
	Audio.play("SlideWhistle", 1, 0.7)
end

-- The cup kicked your gold ball out: a juicy near-miss beat (it still lands x3).
local function ownKicked(b: any)
	sessionFor(b)
	Camera.hold(Machine.cupPos(), 0.35)
	Camera.punch(-3)
	Fx.flash(Theme.Colors.Gold, 0.55, 0.12)
	Fx.edgeFlash(Theme.Colors.Gold, 0.4, 0.3)
	Fx.shake(0.35, 0.3)
	Fx.sparks(Vector3.new(b.x, b.y, Ctx.GlassZ), 20, Theme.Colors.Gold)
	Feedback.banner(Content.Fall.KickedOut or Content.Fall.SoClose, Theme.Colors.Gold, 1.6)
	Audio.play("SlideWhistle", 1, 0.8)
end

-- Slam ------------------------------------------------------------------------------------------------------------
local function doSlam(s: Session, p: any)
	s.ending = true
	local total = tonumber(p.total) or s.tally
	local S = Theme.Fall.Slam
	Fx.setStage("Off")
	Fx.lastRows(false)
	Fx.flash(S.Flash, S.FlashT, S.FlashTime, S.FlashTo)
	Fx.shake(S.Shake, 0.3)
	Audio.play("Slam", 1, 0.9)
	Audio.play("CoinRoll", 1, 0.6)
	Tally.slam(total, Ctx.ticketsGui, function()
		Ctx.emit("TicketsArrive", p.balance)
	end)
	if p.newBest then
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
			Feedback.banner(Content.Fall.MegaDrop, Theme.Colors.Pink, 1.8)
		end)
	end
	task.delay(1.3, finish)
end

local function step(_dt: number)
	local s = session
	if not s or s.ending then
		return
	end
	Camera.setPouring(LocalPlayer:GetAttribute("Pouring") == true)
	-- Batched peg pop-ups every 0.15 s
	local now = os.clock()
	if s.popPts > 0 and now - s.popAt > 0.15 then
		local gui = Fx.screen
		local pos = s.popPos
		if gui and pos then
			HudKit.floatText(gui, pos, FallMath.fill(Content.Fall.Peg, Format.short(s.popPts)), if s.popGold then Theme.Colors.Gold else Theme.Colors.Flash)
		end
		s.popPts = 0
		s.popGold = false
		s.popAt = now
	end
	-- Last rows: the lowest of your balls in the last 3 peg rows
	local own = Balls.own()
	local lowest = math.huge
	for _, b in own do
		lowest = math.min(lowest, b.y)
	end
	local inLast = lowest < 14 + 8 * Theme.Fall.LastRowsCount - 4
	if inLast ~= s.lastRows then
		s.lastRows = inLast
		Fx.lastRows(inLast)
		if inLast then
			Audio.play("Riser", 1, 0.5)
		end
	end
	-- Slam when the server says so and every ball you saw has landed (or 1.5 s later at most).
	local carrying = (LocalPlayer:GetAttribute("Carry") or 0) :: number
	local allIn = #own == 0 and s.spawned > 0 and s.landed >= s.spawned and carrying == 0
	if s.slam and (allIn or now - s.slamAt > 1.5) then
		doSlam(s, s.slam)
	elseif (not s.slam and allIn and now - s.lastLand > 4) or (s.spawned == 0 and now - s.startedAt > 8) then
		finish() -- no Slam arrived (e.g. the drop was cancelled); never hang on the fall cam
	end
end

function Drop.Start()
	Balls.on("Spawn", function(b: any, own: boolean)
		if not own then
			return
		end
		local s = sessionFor(b)
		s.spawned += 1
		Audio.play("Glug", FallMath.pourPitch(s.spawned), 0.5)
	end)
	Balls.on("Peg", function(b: any, ev: any, own: boolean)
		if own then
			ownPeg(b, ev)
		else
			local pos = Machine.flashPeg(ev.id)
			Audio.otherPlink(pos)
		end
	end)
	Balls.on("Land", function(b: any, bin: number, own: boolean)
		if own then
			ownLand(b, bin)
		end
	end)
	Balls.on("Gold", function(b: any, _ev: any, own: boolean)
		if own then
			ownGold(b)
		end
	end)
	Balls.on("Jackpot", function(b: any, _ev: any, own: boolean)
		if own then
			ownJackpot(b)
		end
	end)
	Balls.on("Kicked", function(b: any, _ev: any, own: boolean)
		if own then
			ownKicked(b)
		end
	end)
	Balls.on("NearMiss", function(b: any, _ev: any, own: boolean)
		if own then
			ownNearMiss(b)
		end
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
			-- Slam with no visible fall (e.g. joined mid-drop): still pay it out visibly.
			Ctx.emit("TicketsArrive", p.balance)
			Feedback.banner(FallMath.fill(Content.Fall.Slam, Format.short(tonumber(p.total) or 0)), Theme.Colors.Gold, 1.4)
		end
	end)
	Ctx.on("Fx:Jackpot", function(p: any)
		if type(p) ~= "table" or p.userId == LocalPlayer.UserId then
			return
		end
		Feedback.toast(FallMath.fill(Content.Announce.Jackpot, Format.name(tostring(p.name or ""), 12)), "gold", 3.5)
		Audio.play("Bell", 1.2, 0.35)
	end)
	RunService.RenderStepped:Connect(step)
end

return Drop
