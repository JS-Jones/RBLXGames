--!strict
--[[
	Game/AutoDrop: the Cliff Belt (owner: gameplay-engineer; GDD §6.6, contract §2.4). Late automation: mining and
	trekking stay manual. With the `autobelt` pad (or the Auto Carry pass) and AUTO on (SetAuto remote, saved
	g.autoDrop), every Config.AutoDrop.Every s the platform's balls (<= Max) leave on the second belt (GameEvent
	AutoBelt { n, value, travel }) and pour Travel s later from the chute: Balls.openAuto (unaimed, wire flag 8).
	workspace attributes: AutoDrop (bool, on), AutoBelt (bool, owned: the world shows the belt), ChuteT0 (server time
	the chute started; Motion.chuteX(ChuteT0, t)).
	AutoDrop.set(P, on): boolean   AutoDrop.step(dt)   AutoDrop.reset()
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula

local AutoDrop = {}

local acc = 0

function AutoDrop.set(P: any, on: boolean): boolean
	local g = Ctx.data(P.h)
	if not (g and P.d.autobelt) then
		return false
	end
	g.autoDrop = on == true
	Ctx.ws("AutoDrop", g.autoDrop)
	Ctx.toast(P.h, if g.autoDrop then "AutoDrop.On" else "AutoDrop.Off")
	Ctx.saveSoon(P)
	Ctx.dirty(P)
	return true
end

function AutoDrop.step(dt: number)
	acc += dt
	if acc < Config.AutoDrop.Every then
		return
	end
	acc = 0
	local P = Ctx.owner
	if not (P and P.ready and P.d.autobelt) or P.adrop then
		return
	end
	local g = Ctx.data(P.h)
	if not (g and g.autoDrop) then
		return
	end
	local n = math.min(Formula.runsCount(g.platform), Config.AutoDrop.Max)
	if n <= 0 then
		return
	end
	local runs = Formula.takeRuns(g.platform, n)
	local value = Formula.runsValue(runs)
	local A = Config.AutoDrop
	Ctx.sys.Balls.openAuto(P, runs, A.Travel)
	Ctx.event(P.h, "AutoBelt", { n = n, value = value, travel = A.Travel })
	Ctx.sys.Players.publish(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
end

function AutoDrop.reset()
	acc = 0
	if workspace:GetAttribute("ChuteT0") == nil then
		Ctx.ws("ChuteT0", Ctx.now())
	end
end

return AutoDrop
