--!strict
--[[
	Game/Jump: the Jump stat's Super Jump between Jump Pads (owner: gameplay-engineer; contract §1.7, gdd §6).
	Unlocked at Speed >= Config.Jump.UnlockSpeed. jumpFloors = Formula.jumpFloors(Jump level).

	Jump.request(P, side?, from?): { ok, reason?, to? }   the SuperJump remote (Jump Coil: +1 floor, clamped to topFloor) (side/from only from tests; real players
	        are located by their HRP with Layout.padAt). Reasons: "locked" "pad" "top" "cooldown" "busy".
	        Sets JumpT0 / JumpFrom / JumpTo / JumpSide; the owning client flies its HRP along Motion.jumpPos.
	Jump.step(dt)       at JumpT0 + Jump.Time: PivotTo the target pad (authoritative), credit the climb (tripMaxY +
	                    climbed, Strength XP for the height when carrying; only when tripMaxY reached the FROM pad, QA-19)
	                    and Jump XP (XpPerFloor x floors x bonus). request() samples the HRP height first.
	Jump.clear(P)       death / respawn mid-jump: the jump is dropped (Trips.returnStack calls it)
	Jump.busy(P): boolean
	GameEvent Jumped { from, to }.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Layout = require(Shared.Layout)
local Motion = require(Shared.Motion)

local Jump = {}

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

function Jump.busy(p: any): boolean
	return p.jumpT0 ~= nil
end

function Jump.clear(p: any)
	if p.jumpT0 ~= nil then
		p.jumpT0 = nil
		setAttr(p, "JumpT0", 0)
	end
end

function Jump.request(p: any, side: number?, from: number?): { [string]: any }
	if not p.ready then
		return { ok = false, reason = "busy" }
	end
	local J = Config.Jump
	local _, speed, jump = Ctx.sys.Players.levels(p)
	if speed < J.UnlockSpeed then
		return { ok = false, reason = "locked" }
	end
	if p.jumpT0 ~= nil or p.deck > 0 or (p.station or 0) > 0 or (p.slideDeck or 0) > 0 or Ctx.sys.Tools.flying(p) then
		return { ok = false, reason = "busy" }
	end
	local now = Ctx.now()
	if now - p.lastJump < J.Cooldown then
		return { ok = false, reason = "cooldown" }
	end
	local s, f = side, from
	if s == nil or f == nil then
		local hrp = Ctx.sys.Players.hrp(p)
		if not hrp then
			return { ok = false, reason = "pad" }
		end
		-- QA-19: sample the climb first, so a teleport onto a high pad can't be credited by the jump
		Ctx.sys.Trips.sample(p, hrp.Position.Y)
		s, f = Layout.padAt(hrp.Position)
	end
	if s == nil or f == nil then
		return { ok = false, reason = "pad" }
	end
	local top = Formula.topFloor(speed)
	-- Jump Coil (rev 7): +1 floor, after the UnlockSpeed check, still clamped to the unlocked top floor
	local bonus = if Ctx.sys.Robux.toolOn(p, "JumpCoil") then Config.Tools.SuperJumpBonus else 0
	local to = math.min(f + Formula.jumpFloors(jump) + bonus, top)
	if to <= f then
		return { ok = false, reason = "top" }
	end
	p.jumpT0 = now
	p.jumpFrom = f
	p.jumpTo = to
	p.jumpSide = if s < 0 then -1 else 1
	setAttr(p, "JumpFrom", f)
	setAttr(p, "JumpTo", to)
	setAttr(p, "JumpSide", p.jumpSide)
	setAttr(p, "JumpT0", now)
	return { ok = true, to = to }
end

local function land(p: any, now: number)
	local from, to, side = p.jumpFrom, p.jumpTo, p.jumpSide
	p.jumpT0 = nil
	p.lastJump = now
	setAttr(p, "JumpT0", 0)
	local pos = Motion.jumpPos(side, from, to, math.huge)
	local inward = Vector3.new(0, pos.Y, pos.Z)
	Ctx.sys.Players.pivot(p, if (inward - pos).Magnitude > 0.1 then CFrame.lookAt(pos, inward) else CFrame.new(pos))
	local d = Ctx.data(p.h)
	local mult = Formula.bonus(if d then d.supersize or 0 else 0)
	local J = Config.Jump
	Ctx.sys.Training.addXp(p, "jump", J.XpPerFloor * (to - from) * mult)
	local fromY = Layout.padPos(side, from).Y + Layout.RiderHeight
	if p.carry > 0 and p.deck == 0 and p.tripMaxY >= fromY - Config.Training.DeckSlack then
		-- a Super Jump credits its height to the trip (deck entry) and Strength, never Speed, but only from a pad
		-- the climb counter really reached (QA-19): gain = y - max(tripMaxY, from pad)
		local y = pos.Y
		local base = math.max(p.tripMaxY, fromY)
		if y > base then
			local gain = y - base
			p.tripMaxY = y
			p.climbed += gain
			Ctx.sys.Training.addXp(p, "strength", Formula.strengthXp(gain, p.baseCarry or p.carry) * mult)
		end
	end
	Ctx.event(p.h, "Jumped", { from = from, to = to })
end

function Jump.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if p.jumpT0 ~= nil and now - p.jumpT0 >= Config.Jump.Time then
			land(p, now)
		end
	end
end

return Jump
