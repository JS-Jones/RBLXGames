--!strict
--[[
	Game/Trips: one trip = Pile pick-up -> climb -> deck rail -> pour -> slide (owner: gameplay-engineer; contract §1.3).

	Trips.pickUp(P, y?): number             Carry = Strength (max 40) if not carrying, not on a deck, not sliding
	Trips.sample(P, y)                      one climb sample at HRP height y (new max height this trip only, the
	                                        gain capped at SampleEvery * WalkSpeed + 1, so teleports don't count)
	Trips.enterDeck(P, deck, x?): (ok, reason?)   reasons: "empty" "busy" "locked" "climb" "bad"
	Trips.railX(P, t?): number              the server's rail position (pours use it; client positions are never used)
	Trips.pour(P, on): true | reason        the Pour remote: "deck" "empty" "slide" (held as intent while the
	                                        tutorial gate is closed)
	Trips.returnStack(P, why)               death / respawn / off the rail: the stack goes back to the Pile
	Trips.step(dt)                          real-player polling (10 Hz), pour state, AFK auto-pour, slides
	Player attributes: Carry, Deck, RailT0, RailX0, RailDir, Pouring, Busy, SlideT0, SlideDeck.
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
	local now = t or Ctx.now()
	return Motion.railX(p.railX0, p.railDir, now - p.railT0)
end

local function setCarry(p: any, n: number)
	p.carry = n
	setAttr(p, "Carry", n)
end

local function setPouring(p: any, on: boolean)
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
	setPouring(p, false)
	setBusy(p, false)
	p.blockedSince = nil
	p.tut = nil
	setAttr(p, "Deck", 0)
end

function Trips.pickUp(p: any, y: number?): number
	if not p.ready or p.carry > 0 or p.deck > 0 or p.slideDeck > 0 then
		return p.carry
	end
	local strength = Ctx.sys.Players.levels(p)
	setCarry(p, Formula.carryCap(strength))
	p.tripMaxY = y or 3
	p.climbed = 0
	Ctx.dirty(p)
	return p.carry
end

function Trips.sample(p: any, y: number)
	if p.carry <= 0 or p.deck > 0 or p.slideDeck > 0 then
		return
	end
	if y > p.tripMaxY then
		local _, speed = Ctx.sys.Players.levels(p)
		local T = Config.Training
		local cap = T.SampleEvery * Formula.walkSpeed(speed) + T.SampleCapBase
		local gain = math.min(y - p.tripMaxY, cap)
		p.tripMaxY = y
		p.climbed += gain
		Ctx.sys.Training.climb(p, gain)
	end
end

function Trips.enterDeck(p: any, deck: number, x: number?): (boolean, string?)
	if type(deck) ~= "number" or not Config.Decks[deck] then
		return false, "bad"
	end
	if not p.ready or p.carry <= 0 then
		return false, "empty"
	end
	if p.deck > 0 or p.slideDeck > 0 then
		return false, "busy"
	end
	local _, speed = Ctx.sys.Players.levels(p)
	local need = Config.Decks[deck].Speed
	if speed < need then
		return false, "locked"
	end
	if p.climbed < Config.Decks[deck].Y - Config.Training.DeckSlack then
		return false, "climb"
	end
	local R = Config.Rail
	local x0 = math.clamp(x or R.XMin, R.XMin, R.XMax)
	p.deck = deck
	p.railT0 = Ctx.now()
	p.railX0 = x0
	p.railDir = if x0 < 0 or x0 <= R.XMin then 1 else -1
	p.railEnterT = p.railT0
	p.intent = false
	p.pourAcc = 0
	p.offRailT = 0
	setAttr(p, "RailT0", p.railT0)
	setAttr(p, "RailX0", p.railX0)
	setAttr(p, "RailDir", p.railDir)
	setAttr(p, "Deck", deck)
	Ctx.sys.Tutorial.onEnterDeck(p)
	if p.tipNext then
		p.tipNext = false
		Ctx.toast(p.h, "Onboarding.WaitLinedUp")
	end
	Ctx.dirty(p)
	return true, nil
end

-- the remaining stack returns to the Pile (nothing is lost; the poured balls still pay)
function Trips.returnStack(p: any, _why: string)
	if p.carry > 0 then
		setCarry(p, 0)
	end
	if p.deck > 0 then
		leaveRail(p)
	end
	if p.slideDeck > 0 then
		p.slideDeck = 0
		setAttr(p, "SlideDeck", 0)
		setAttr(p, "SlideT0", 0)
	end
	Ctx.sys.Balls.closeDrop(p)
end

function Trips.pour(p: any, on: boolean): any
	if not p.ready then
		return "loading"
	end
	if not on then
		p.intent = false
		return true
	end
	if p.slideDeck > 0 then
		return "slide"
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

local function startSlide(p: any)
	local deck = p.deck
	leaveRail(p)
	p.slideDeck = deck
	p.slideT0 = Ctx.now()
	setAttr(p, "SlideT0", p.slideT0)
	setAttr(p, "SlideDeck", deck)
end

local function endSlide(p: any)
	p.slideDeck = 0
	setAttr(p, "SlideDeck", 0)
	setAttr(p, "SlideT0", 0)
	local char = p.char
	if char and char.Parent then
		pcall(function()
			char:PivotTo(CFrame.lookAt(Layout.SlideExit + Vector3.new(0, Layout.RiderHeight, 0), Layout.Pile.Center + Vector3.new(0, Layout.RiderHeight, 0)))
		end)
	end
end

local function bounceBack(p: any, deck: number)
	local _, speed = Ctx.sys.Players.levels(p)
	if speed < Config.Decks[deck].Speed then
		Ctx.toast(p.h, "Training.DeckLocked", { Config.Decks[deck].Speed })
	end
	local char = p.char
	if char and char.Parent then
		pcall(function()
			char:PivotTo(CFrame.new(Layout.Decks[deck].Bounce))
		end)
	end
end

local function poll(p: any, now: number)
	local hrp = Ctx.sys.Players.hrp(p)
	if not hrp then
		return
	end
	local pos = hrp.Position
	if p.slideDeck > 0 then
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
		for d = #Config.Decks, 1, -1 do
			if Layout.inZone(d, pos) then
				local ok, reason = Trips.enterDeck(p, d, pos.X)
				if not ok and reason == "locked" then
					bounceBack(p, d)
				elseif not ok and reason == "climb" and now - (p.climbToastAt or -math.huge) >= 5 then
					-- QA-09: the climb wasn't credited (e.g. a teleport): say why instead of failing silently
					p.climbToastAt = now
					Ctx.toast(p.h, "Onboarding.Climb")
				end
				break
			end
		end
		return
	end
	-- on the rail: the client drives its own HRP; drop off the rail only if it's far away for a while
	local want = Layout.railPos(p.deck, Trips.railX(p, now))
	if (pos - want).Magnitude > Config.Rail.LeaveDistance then
		p.offRailT += 0.1
		if p.offRailT >= Config.Rail.LeaveTime then
			Trips.returnStack(p, "offRail")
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
		if doPoll and not p.h.fake then
			poll(p, now)
		end
		if p.deck > 0 then
			if p.carry <= 0 then
				if not Ctx.sys.Balls.hasPending(p) then
					startSlide(p)
				end
			else
				local afk = now - p.railEnterT >= Config.Pour.AfkAfter and Ctx.sys.Tutorial.allowAfk(p)
				local want = p.intent or afk
				setPouring(p, want and Ctx.sys.Tutorial.gateOpen(p))
			end
		elseif p.slideDeck > 0 then
			if now - p.slideT0 >= (Config.Slide.Time[p.slideDeck] or 5) then
				endSlide(p)
			end
		end
	end
end

function Trips.reset()
	pollAcc = 0
end

return Trips
