--!strict
--[[
	Game/Trips rev 4: pick-up -> climb (either staircase) -> deck rail -> pour -> teleport home (owner: gameplay-engineer;
	contract §1.6). No slide.

	Trips.pickUp(P, y?): number             Carry = Robux.carry(P, balls(Strength)) if not carrying and not on a deck
	                                        (Ball Burst, Ball Rain, x2 Balls; P.baseCarry = before x2 Balls); starts a trip
	Trips.sample(P, y)                      one climb sample at HRP height y (new max height this trip only; each gain
	                                        capped at SampleEvery * Players.walkSpeed(P) + 1, so teleports don't count;
	                                        never during a Flying Carpet flight)
	Trips.openDrops(P): boolean             a drop is open, unslammed or has pending balls
	Trips.enterDeck(P, floor, x?): (ok, reason?)   reasons: "bad" "empty" "busy" "locked" (no climb gate, owner 2026-12-12)
	Trips.railX(P, t?): number              the server's rail position (never stopped, rev 8)
	Trips.pour(P, on): true | reason        the Pour remote: "loading" "deck" "empty"
	Trips.returnStack(P, why)               death / respawn / off the rail: the stack goes back, the rail is left
	Trips.home(P, why)                      teleport to Layout.Pile.Home (from a deck or the slide), HomeAt, GameEvent Home
	Trips.down(P, why)                      the way down after a drop: the slide when Layout.slide(deck) exists
	                                        (SlideDeck, SlideT0; GameEvent Slide { deck, t0, time }), else home
	Trips.skip(P): boolean                  the SkipSlide remote: a rider teleports home now
	Trips.onSlam(P)                         Balls calls this after a slam: down once the stack is empty and no drop is open
	Trips.step(dt)                          real-player polling (10 Hz), AFK auto-pour, the HomeMax fallback
	Player attributes: Carry, Deck, RailT0, RailX0, RailDir, Pouring, Busy, HomeAt, SlideDeck, SlideT0.
	The owning client drives its HRP by Motion.slidePos; at SlideT0 + Motion.slideTime the server pivots it to the exit.
	A full ride pays Slide.StrengthXp x deck Y Strength XP and Slide.SpeedXp x deck Y Speed XP (x Supersize bonus).
	rev 8: the rail NEVER stops (Pour.PauseRail false): each ball leaves from the rail's x at its release, one per Pour.Gap s.
	Attributes RailX0 / RailT0 / RailDir are set once at deck entry; clients ride Motion.railX from them, always.
	Down = at the slam, or Trip.HomeMax (8) s after the pour ended, whichever first.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Formula = require(Shared.Formula)
local Motion = require(Shared.Motion)

local Trips = {}

local pollAcc = 0

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

function Trips.railX(p: any, t: number?): number
	-- rev 8 (owner): the rail never stops; you keep riding while you pour and while your balls fall
	local now = t or Ctx.now()
	return Motion.railX(p.railX0, p.railDir, now - p.railT0)
end

local function setCarry(p: any, n: number)
	p.carry = n
	setAttr(p, "Carry", n)
end
Trips.setCarry = setCarry

local function setPouring(p: any, on: boolean, _now: number)
	if p.pouring ~= on then
		p.pouring = on
		setAttr(p, "Pouring", on)
		if on then
			p.sendNow = true
			p.pourAcc = math.max(p.pourAcc, 1)
		end
	end
end

local function setBusy(p: any, on: boolean)
	if p.busy ~= on then
		p.busy = on
		setAttr(p, "Busy", on)
		Ctx.event(p.h, "Busy", { on = on })
	end
end
Trips.setBusy = setBusy

local function leaveRail(p: any)
	p.deck = 0
	p.intent = false
	setPouring(p, false, Ctx.now())
	setBusy(p, false)
	p.blockedSince = nil
	setAttr(p, "Deck", 0)
end

function Trips.pickUp(p: any, y: number?): number
	if not p.ready or p.carry > 0 or p.deck > 0 or (p.slideDeck or 0) > 0 then
		return p.carry
	end
	-- owner 2026-12-13: during the tutorial's "train" step, and its "supersize" step once affordable, the Pile is closed
	-- (a toast at most every 3 s says why). Fake test players skip this unless the test sets p.guideGate.
	if (not p.h.fake or p.guideGate) and Ctx.sys.Guide then
		local g = Ctx.sys.Guide.of(p.h)
		local key = if g == "train" then "Guide.PileTrain"
			elseif g == "supersize" and Ctx.sys.Guide.ready(p.h) then "Guide.PileSupersize"
			else nil
		if key then
			local now = Ctx.now()
			if now - (p.pileToastAt or -math.huge) >= 3 then
				p.pileToastAt = now
				Ctx.toast(p.h, key)
			end
			return 0
		end
	end
	local strength = Ctx.sys.Players.levels(p)
	Ctx.sys.Stations.stop(p, "pickUp")
	local n, base = Ctx.sys.Robux.carry(p, Ctx.sys.Abilities.onPickUp(p, Formula.balls(strength)), Formula.balls(strength))
	p.baseCarry = base
	setCarry(p, n)
	local gdp = Ctx.data(p.h)
	if gdp and n > 0 and gdp.firstPickup ~= true then
		gdp.firstPickup = true -- saved: the client's Pile arrow guide hides for good
	end
	p.tripMaxY = y or 3
	p.climbed = 0
	local gd = Ctx.data(p.h)
	p.tutTrip = gd ~= nil and (gd.tutorial or 0) < Config.Tutorial.Done
	Ctx.sys.Tutorial.reset(p)
	Ctx.dirty(p)
	return p.carry
end

function Trips.sample(p: any, y: number)
	if p.carry <= 0 or p.deck > 0 or Ctx.sys.Tools.flying(p) then
		return
	end
	if y > p.tripMaxY then
		local T = Config.Training
		local cap = T.SampleEvery * Ctx.sys.Players.walkSpeed(p) + T.SampleCapBase
		local gain = math.min(y - p.tripMaxY, cap)
		p.tripMaxY = y
		p.climbed += gain
		Ctx.sys.Training.climb(p, gain)
	end
end

function Trips.enterDeck(p: any, floor: number, x: number?): (boolean, string?)
	if type(floor) ~= "number" or not Config.Floors[floor] then
		return false, "bad"
	end
	if not p.ready or p.carry <= 0 then
		return false, "empty"
	end
	if p.deck > 0 or (p.slideDeck or 0) > 0 then
		return false, "busy"
	end
	if Ctx.sys.Floors.owned(p) < floor and p.tasteFloor ~= floor then
		return false, "locked"
	end
	-- owner 2026-12-12: no climb gate. Owning the floor and standing in its deck zone (the server's HRP poll) is enough;
	-- Climb XP still comes only from the capped climb counter (Trips.sample), so nothing can be farmed
	local R = Config.Rail
	local x0 = math.clamp(x or R.XMin, R.XMin, R.XMax)
	local now = Ctx.now()
	p.deck = floor
	p.side = if x0 < 0 then -1 else 1
	p.railT0 = now
	p.railX0 = x0
	p.railDir = if x0 < 0 then 1 else -1
	p.railEnterT = now
	p.intent = false
	p.pourAcc = 0
	p.offRailT = 0
	setAttr(p, "RailT0", p.railT0)
	setAttr(p, "RailX0", p.railX0)
	setAttr(p, "RailDir", p.railDir)
	setAttr(p, "Deck", floor)
	Ctx.dirty(p)
	return true, nil
end

-- the remaining stack returns to the Pile (nothing is lost; the poured balls still pay)
function Trips.returnStack(p: any, why: string)
	p.tasteFloor = nil -- an unused taste ride can be tried again (saved topTaste stays false)
	if p.carry > 0 then
		setCarry(p, 0)
	end
	Ctx.sys.Balls.closeDrop(p)
	if p.deck > 0 then
		leaveRail(p)
	end
	Trips.clearSlide(p)
	if why == "death" or why == "respawn" then
		Ctx.sys.Tools.clear(p)
		Ctx.sys.Stations.stop(p, why)
	end
end

function Trips.clearSlide(p: any)
	if (p.slideDeck or 0) > 0 then
		p.slideDeck = 0
		setAttr(p, "SlideDeck", 0)
		setAttr(p, "SlideT0", 0)
	end
end

function Trips.home(p: any, _why: string)
	if p.deck <= 0 and (p.slideDeck or 0) <= 0 then
		return
	end
	if p.deck > 0 then
		leaveRail(p)
	end
	Trips.clearSlide(p)
	local now = Ctx.now()
	local home = Layout.Pile.Home
	local look = Vector3.new(Layout.Pile.Center.X, home.Y, Layout.Pile.Center.Z - 40)
	Ctx.sys.Players.pivot(p, CFrame.lookAt(home, look))
	setAttr(p, "HomeAt", now)
	Ctx.event(p.h, "Home", { at = now })
end

function Trips.down(p: any, why: string)
	local deck = p.deck
	if deck <= 0 then
		return
	end
	local pts = Layout.slide(deck)
	local time = Motion.slideTime(deck)
	if not pts or not time then
		Trips.home(p, why)
		return
	end
	leaveRail(p)
	local now = Ctx.now()
	p.slideDeck = deck
	p.slideT0 = now
	p.slideF = 0
	setAttr(p, "SlideT0", now)
	setAttr(p, "SlideDeck", deck)
	Ctx.sys.Players.pivot(p, CFrame.new(pts[1]))
	Ctx.event(p.h, "Slide", { deck = deck, t0 = now, time = time })
end

function Trips.skip(p: any): boolean
	if (p.slideDeck or 0) <= 0 then
		return false
	end
	Trips.home(p, "skip")
	return true
end

-- slide XP accrues while riding (gdd rev 5): every SlideXpEvery of the ride credits its share of
-- Slide.StrengthXp x deck Y and Slide.SpeedXp x deck Y; GameEvent SlideXp { strength, speed } per chunk. SKIP stops it.
local function slideXp(p: any, now: number)
	local deck = p.slideDeck
	local time = Motion.slideTime(deck) or 1
	local f = math.clamp((now - p.slideT0) / time, 0, 1)
	local df = f - (p.slideF or 0)
	if df < Config.Slide.XpEvery and f < 1 then
		return
	end
	p.slideF = f
	if df <= 0 then
		return
	end
	local d = Ctx.data(p.h)
	local mult = Formula.bonus(if d then d.supersize or 0 else 0)
	local y = Config.Floors[deck].Y
	local st, sp = Config.Slide.StrengthXp * y * mult * df, Config.Slide.SpeedXp * y * mult * df
	Ctx.sys.Training.addXp(p, "strength", st)
	Ctx.sys.Training.addXp(p, "speed", sp)
	Ctx.event(p.h, "SlideXp", { strength = st, speed = sp })
end

local function endSlide(p: any, now: number)
	local deck = p.slideDeck
	Trips.clearSlide(p)
	local pos = Motion.slidePos(deck, math.huge)
	if pos then
		local look = Vector3.new(Layout.Pile.Center.X, pos.Y, Layout.Pile.Center.Z)
		Ctx.sys.Players.pivot(p, if (look - pos).Magnitude > 0.1 then CFrame.lookAt(pos, look) else CFrame.new(pos))
	end
	setAttr(p, "HomeAt", now)
	Ctx.event(p.h, "Home", { at = now, slide = true })
end

local function openDrops(p: any): boolean
	if p.drop ~= nil then
		return true
	end
	for _, d in p.drops do
		if not d.slammed then
			return true
		end
	end
	return Ctx.sys.Balls.hasPending(p)
end
Trips.openDrops = openDrops

function Trips.onSlam(p: any)
	if p.deck > 0 and p.carry <= 0 and not openDrops(p) then
		Trips.down(p, "slam")
	end
end

function Trips.pour(p: any, on: boolean): any
	if not p.ready then
		return "loading"
	end
	if not on then
		p.intent = false
		return true
	end
	if p.deck <= 0 then
		return "deck"
	end
	if p.carry <= 0 then
		return "empty"
	end
	p.intent = true
	return true
end

local function bounceBack(p: any, floor: number, x: number)
	if Ctx.sys.Floors.owned(p) < floor then
		Ctx.toast(p.h, "Training.FloorLocked") -- "That floor is locked!" (the gate shows the price)
	end
	local b = Layout.Decks[floor].Bounce
	Ctx.sys.Players.pivot(p, CFrame.new(if x < 0 then b.W else b.E))
end

local function poll(p: any, now: number)
	local hrp = Ctx.sys.Players.hrp(p)
	if not hrp then
		return
	end
	local pos = hrp.Position
	if Ctx.sys.Tools.flying(p) then
		return
	end
	if p.deck == 0 then
		if p.carry == 0 then
			local c = Layout.Pile.Center
			local dx, dz = pos.X - c.X, pos.Z - c.Z
			if dx * dx + dz * dz <= Config.Pile.Reach * Config.Pile.Reach and pos.Y < Config.Pile.MaxY then
				Trips.pickUp(p, pos.Y)
			end
			return
		end
		Trips.sample(p, pos.Y)
		for f = #Config.Floors, 1, -1 do
			if Layout.inZone(f, pos) then
				local ok, reason = Trips.enterDeck(p, f, pos.X)
				if not ok and reason == "locked" then
					bounceBack(p, f, pos.X)
				end
				break
			end
		end
		return
	end
	-- on the rail: the client drives its own HRP; drop off only if it's far away for a while
	local want = Layout.railPos(p.deck, Trips.railX(p, now))
	if (pos - want).Magnitude > Config.Rail.LeaveDistance then
		p.offRailT += Config.Training.SampleEvery
		if p.offRailT >= Config.Rail.LeaveTime then
			if p.carry > 0 then
				Trips.returnStack(p, "offRail")
			else
				leaveRail(p)
			end
		end
	else
		p.offRailT = 0
	end
end

function Trips.step(dt: number)
	local now = Ctx.now()
	pollAcc += dt
	local doPoll = pollAcc >= Config.Training.SampleEvery
	if doPoll then
		pollAcc = 0
	end
	for _, p in Ctx.order do
		if not p.ready then
			continue
		end
		if (p.slideDeck or 0) > 0 then
			slideXp(p, now)
			if now - p.slideT0 >= (Motion.slideTime(p.slideDeck) or 0) then
				endSlide(p, now)
			end
			continue
		end
		if doPoll and not p.h.fake then
			poll(p, now)
		end
		if p.deck > 0 then
			if p.carry <= 0 then
				setPouring(p, false, now)
				if not openDrops(p) or now - p.lastRelease >= Config.Trip.HomeMax then
					Trips.down(p, "done")
				end
			else
				local afk = now - p.railEnterT >= Config.Pour.AfkAfter and Ctx.sys.Tutorial.allowAfk(p)
				local want = p.intent or afk
				setPouring(p, want and Ctx.sys.Tutorial.gateOpen(p), now)
			end
		end
	end
end

function Trips.reset()
	pollAcc = 0
end

return Trips
