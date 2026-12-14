--!strict
--[[
	Game/Pigeons: pigeon state and the server side of DASH (contract §4.4, §5). Build step 2 = the `free` state
	everywhere; Match (step 3) drives nest / fly / crossed / out / spectate through Pigeons.setState.

	Pigeons.setup(h)                 defaults: Role "pigeon", PigeonState "free", base derived stats, 1 Dash charge
	Pigeons.state(h): string         Pigeons.setState(h, state)
	Pigeons.applyDerived(h, d)       SpeedMult, ClimbMult, Scale, DashMax, DashCooldown attrs from Cards.derive
	Pigeons.dash(h, dir): (ok, reason?)   the Dash remote: state free/fly/crossed, not Countdown, Rules.dashUse with
	                                 Config.Dash.Tolerance; ok = charge spent, DashCharges/DashNextAt/DashAt attrs,
	                                 Guard budget, stats.dashes and the saved stat
	Pigeons.dashInfo(h): { charges, nextAt, max, cooldown }
	Pigeons.forget(h)                Pigeons.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Guard = require(script.Parent.Guard)

local Pigeons = {}

local dashes: { [number]: Rules.DashState } = {}

local DASH_STATES = { free = true, fly = true, crossed = true }

function Pigeons.state(h: any): string
	local s = h.attrs.PigeonState
	return if type(s) == "string" then s else "free"
end

function Pigeons.setState(h: any, state: string)
	Ctx.attr(h, "PigeonState", state)
end

function Pigeons.applyDerived(h: any, d: { [string]: number })
	Ctx.attr(h, "SpeedMult", d.speedMult or 1)
	Ctx.attr(h, "ClimbMult", d.climbMult or 1)
	Ctx.attr(h, "Scale", d.scale or 1)
	local max = d.dashMax or Config.Dash.Charges
	local cd = d.dashCooldown or Config.Dash.Cooldown
	local s = dashes[h.id] or { charges = max, max = max, cooldown = cd, nextAt = 0 }
	local c, n = Rules.dashState(s, Ctx.now())
	if max > s.max then
		c += max - s.max -- a new charge arrives ready
	end
	dashes[h.id] = { charges = math.min(c, max), max = max, cooldown = cd, nextAt = n }
	Ctx.attr(h, "DashMax", max)
	Ctx.attr(h, "DashCooldown", cd)
	Ctx.attr(h, "DashCharges", math.min(c, max))
	Ctx.attr(h, "DashNextAt", n)
end

function Pigeons.setup(h: any)
	dashes[h.id] = nil
	Ctx.attr(h, "Role", "pigeon")
	Pigeons.setState(h, "free")
	Ctx.attr(h, "DashAt", 0)
	Pigeons.applyDerived(h, {})
end

function Pigeons.dashInfo(h: any): Rules.DashState
	local s = dashes[h.id]
	if not s then
		return { charges = Config.Dash.Charges, max = Config.Dash.Charges, cooldown = Config.Dash.Cooldown, nextAt = 0 }
	end
	local c, n = Rules.dashState(s, Ctx.now())
	return { charges = c, max = s.max, cooldown = s.cooldown, nextAt = n }
end

function Pigeons.dash(h: any, dir: Vector3): (boolean, string?)
	if dir.Magnitude > 1.5 then
		return false, "bad"
	end
	if not DASH_STATES[Pigeons.state(h)] then
		return false, "state"
	end
	if workspace:GetAttribute("MatchPhase") == "Countdown" then
		return false, "phase"
	end
	local s = dashes[h.id]
	if not s then
		Pigeons.applyDerived(h, {})
		s = dashes[h.id]
	end
	local now = Ctx.now()
	-- the client predicts with its own clock: allow the tolerance on the refill time
	local ok, s2 = Rules.dashUse(s :: Rules.DashState, now + Config.Dash.Tolerance)
	if not ok then
		return false, "cooldown"
	end
	if s2.charges + 1 >= s2.max then
		s2.nextAt = math.max(s2.nextAt - Config.Dash.Tolerance, now) -- the refill counts from the real time
	end
	dashes[h.id] = s2
	Ctx.attr(h, "DashCharges", s2.charges)
	Ctx.attr(h, "DashNextAt", s2.nextAt)
	Ctx.attr(h, "DashAt", now)
	Guard.dashed(h)
	Ctx.stats.dashes += 1
	if Kit.Store.isLoaded(h) then
		Kit.Store.update(h, function(d: any)
			local g = d.game
			if g and g.stats then
				g.stats.dashes = (g.stats.dashes or 0) + 1
			end
		end)
	end
	Kit.count(h, "dashes", 1)
	return true, nil
end

function Pigeons.forget(h: any)
	dashes[h.id] = nil
end

function Pigeons.reset()
	table.clear(dashes)
end

return Pigeons
