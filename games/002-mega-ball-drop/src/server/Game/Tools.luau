--!strict
--[[
	Game/Tools rev 7: the Flying Carpet and the Auto-Pour rule (owner: gameplay-engineer; contract-monetization §3-§5).
	The Speed and Jump Coils live in Players.applyWalk / Players.walkSpeed and Jump.request (Robux.toolOn).

	Tools.carpet(P, floor, where?): { ok, reason? }   the Carpet remote. Reasons: "pass" "bad" "locked" "where" "busy"
	        "cooldown" "empty". `where` ("pile" | "pad") is for fakes only (no HRP); real players are located by their
	        HRP: within Pile.Radius + Pile.Reach of the Pile (below Pile.MaxY) or on a Jump Pad (Layout.padAt).
	        Not while jumping, sliding, at a station, on a deck, flying, or with a drop open. At the Pile with no balls
	        it picks the stack up first. Sets CarpetT0 / CarpetTo / CarpetFrom / CarpetDest; GameEvent Carpet.
	Tools.step(dt)      at CarpetT0 + Tools.CarpetTime: pivot onto the rail end, tripMaxY, climbed = max(climbed + gain,
	                    deck Y), Strength XP once (strengthXp(gain, baseCarry) x Supersize bonus; no Speed XP), then
	                    Trips.enterDeck. GameEvent CarpetLanded { floor }.
	Tools.flying(P): boolean     Tools.clear(P) (death / respawn / leave)
	Tools.autoPour(P, now): boolean   Auto-Pour pass + toggle, tutorial done, on a deck with balls: true while the
	                    drop line is over >= 1 ring, and always after Tools.AutoPourAfter s on the rail
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Layout = require(Shared.Layout)
local Motion = require(Shared.Motion)

local Tools = {}

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

function Tools.flying(p: any): boolean
	return p ~= nil and p.carpetT0 ~= nil
end

function Tools.clear(p: any)
	if p.carpetT0 ~= nil then
		p.carpetT0 = nil
		setAttr(p, "CarpetT0", 0)
	end
end

local function located(p: any, where: string?): (string?, Vector3?)
	if p.h.fake then
		if where == "pile" then
			return "pile", Layout.Pile.Home
		elseif where == "pad" then
			return "pad", Layout.padPos(-1, 0) + Vector3.new(0, Layout.RiderHeight, 0)
		end
		return nil, nil
	end
	local hrp = Ctx.sys.Players.hrp(p)
	if not hrp then
		return nil, nil
	end
	local pos = hrp.Position
	local c = Layout.Pile.Center
	local dx, dz = pos.X - c.X, pos.Z - c.Z
	local r = Layout.Pile.Radius + Config.Pile.Reach
	if dx * dx + dz * dz <= r * r and pos.Y < Config.Pile.MaxY then
		return "pile", pos
	end
	if Layout.padAt(pos) ~= nil then
		return "pad", pos
	end
	return nil, pos
end

function Tools.carpet(p: any, floor: number, where: string?): { [string]: any }
	if not p.ready then
		return { ok = false, reason = "busy" }
	end
	if not Ctx.sys.Robux.owns(p, "FlyingCarpet") then
		return { ok = false, reason = "pass" }
	end
	if type(floor) ~= "number" or floor % 1 ~= 0 or not Config.Floors[floor] then
		return { ok = false, reason = "bad" }
	end
	local _, speed = Ctx.sys.Players.levels(p)
	if floor > Formula.topFloor(speed) then
		return { ok = false, reason = "locked" }
	end
	if Tools.flying(p) or Ctx.sys.Jump.busy(p) or (p.slideDeck or 0) > 0 or (p.station or 0) > 0 or p.deck > 0
		or Ctx.sys.Trips.openDrops(p) then
		return { ok = false, reason = "busy" }
	end
	local now = Ctx.now()
	if now - (p.carpetLast or -math.huge) < Config.Tools.CarpetCooldown then
		return { ok = false, reason = "cooldown" }
	end
	local at, pos = located(p, where)
	if not at or not pos then
		return { ok = false, reason = "where" }
	end
	if p.carry <= 0 then
		if at ~= "pile" then
			return { ok = false, reason = "empty" }
		end
		Ctx.sys.Trips.pickUp(p, pos.Y)
		if p.carry <= 0 then
			return { ok = false, reason = "empty" }
		end
	else
		-- the climb so far counts up to where the carpet starts
		Ctx.sys.Trips.sample(p, pos.Y)
	end
	local side = if pos.X < 0 then -1 else 1
	local R = Config.Rail
	local x0 = if side < 0 then R.XMin else R.XMax
	local dest = Layout.railPos(floor, x0)
	p.carpetT0 = now
	p.carpetTo = floor
	p.carpetX = x0
	p.carpetFrom = pos
	p.carpetDest = dest
	p.carpetLast = now
	setAttr(p, "CarpetTo", floor)
	setAttr(p, "CarpetFrom", pos)
	setAttr(p, "CarpetDest", dest)
	setAttr(p, "CarpetT0", now)
	Ctx.event(p.h, "Carpet", { to = floor, t0 = now })
	Ctx.dirty(p)
	return { ok = true }
end

local function land(p: any)
	local floor, dest = p.carpetTo, p.carpetDest
	Tools.clear(p)
	local look = Vector3.new(dest.X, dest.Y, Layout.Board.Z)
	Ctx.sys.Players.pivot(p, if (look - dest).Magnitude > 0.1 then CFrame.lookAt(dest, look) else CFrame.new(dest))
	if p.carry <= 0 then
		Ctx.sys.Trips.home(p, "carpet")
		return
	end
	local deckY = Config.Floors[floor].Y
	local gain = math.max(0, deckY - p.tripMaxY)
	p.tripMaxY = math.max(p.tripMaxY, deckY)
	p.climbed = math.max(p.climbed + gain, deckY)
	if gain > 0 then
		local d = Ctx.data(p.h)
		local mult = Formula.bonus(if d then d.supersize or 0 else 0)
		Ctx.sys.Training.addXp(p, "strength", Formula.strengthXp(gain, p.baseCarry or p.carry) * mult)
	end
	local ok, reason = Ctx.sys.Trips.enterDeck(p, floor, p.carpetX)
	if not ok then
		Ctx.err("carpet landing: " .. tostring(reason))
		Ctx.sys.Trips.returnStack(p, "carpet")
		local home = Layout.Pile.Home
		Ctx.sys.Players.pivot(p, CFrame.new(home))
	end
	Ctx.event(p.h, "CarpetLanded", { floor = floor })
end

function Tools.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if p.ready and p.carpetT0 ~= nil and now - p.carpetT0 >= Config.Tools.CarpetTime then
			land(p)
		end
	end
end

function Tools.autoPour(p: any, now: number): boolean
	if p.deck <= 0 or p.carry <= 0 or not Ctx.sys.Robux.toolOn(p, "AutoPour") then
		return false
	end
	local gd = Ctx.data(p.h)
	if not gd or (gd.tutorial or 0) < Config.Tutorial.Done then
		return false
	end
	if now - p.railEnterT >= Config.Tools.AutoPourAfter then
		return true
	end
	local reach = Formula.ringReach(gd.upgrades.ringReach or 1)
	return #Motion.lineRings(p.deck, Ctx.sys.Trips.railX(p, now), now, Ctx.sys.Machine.attrs, reach) > 0
end

return Tools
