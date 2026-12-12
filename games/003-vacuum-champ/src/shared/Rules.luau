--!strict
--[[
	Rules: PURE game rules shared by the server, the client and the tests (contract 3.1). No Instances, no services.
	Owner: gameplay-engineer.

	Rules.sizeScale(s): number            Rules.shrink(s) / Rules.grow(s): Size
	Rules.scaling(n): Scaling             player-count row (GDD 5.4)
	Rules.flat(v): Vector3                v with y = 0
	Rules.inCone(origin: CFrame, p, reach, deg): boolean   flat XZ, from origin along its LookVector
	Rules.inLane(origin: CFrame, p, len, width): boolean
	Rules.suctionRange(s, mult?): number  Rules.pullSpeed(s): number   Rules.knockMult(s): number
	Rules.pickAttack(ctx): string?         M1 moves (Jab / Haymaker / Suction); nil = keep chasing
	Rules.actionContext(ctx): "rescue" | "crank" | "eat" | nil
	Rules.fits(size, gate): boolean       gate "" | "Small" | "Tiny"
	Rules.payoutExtra(score, kitTotal, mult): { { key, amount } }
	Rules.nozzleGeometry(scale): Geometry  pivot-relative CFrames (pivot = floor point under the body centre, facing -Z)
	Rules.binSlot(i, scale): CFrame        pivot-relative CFrame of bin slot i (1-based)
	Rules.bellAt(elapsed): number          1..Count
	Rules.yawToward(cf, target, maxDeg): CFrame   turns a flat CFrame toward target by at most maxDeg
]]
local Config = require(script.Parent.Config)

local Rules = {}

export type Size = "Normal" | "Small" | "Tiny"
export type Scaling = { max: number, hunt: number, suction: number, gassedAdd: number, crank: number, binTime: number }
export type Geometry = {
	floorHead: CFrame,
	gloves: CFrame,
	latch: CFrame,
	head: CFrame,
	bin: { center: CFrame, radius: number, length: number },
	halfWidth: number,
	halfLength: number,
}

function Rules.sizeScale(s: string): number
	return (Config.SizeScale :: any)[s] or 1
end

function Rules.shrink(s: string): Size
	if s == "Normal" then
		return "Small"
	end
	return "Tiny"
end

function Rules.grow(s: string): Size
	if s == "Tiny" then
		return "Small"
	end
	return "Normal"
end

function Rules.scaling(n: number): Scaling
	for _, row in Config.Scaling do
		if n <= row.max then
			return row :: any
		end
	end
	return Config.Scaling[#Config.Scaling] :: any
end

function Rules.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Rules.inCone(origin: CFrame, p: Vector3, reach: number, deg: number): boolean
	local d = Rules.flat(p - origin.Position)
	local dist = d.Magnitude
	if dist > reach then
		return false
	end
	if dist < 1e-3 then
		return true
	end
	local look = Rules.flat(origin.LookVector)
	if look.Magnitude < 1e-3 then
		return false
	end
	local cos = d.Unit:Dot(look.Unit)
	return cos >= math.cos(math.rad(deg / 2))
end

function Rules.inLane(origin: CFrame, p: Vector3, len: number, width: number): boolean
	local rel = origin:PointToObjectSpace(p)
	return -rel.Z >= 0 and -rel.Z <= len and math.abs(rel.X) <= width / 2
end

function Rules.suctionRange(s: string, mult: number?): number
	return ((Config.SuctionRange :: any)[s] or 14) * (mult or 1)
end

function Rules.pullSpeed(s: string): number
	return (Config.PullSpeed :: any)[s] or 10
end

function Rules.knockMult(s: string): number
	return (Config.KnockBySize :: any)[s] or 1
end

export type AttackCtx = {
	moves: { string },
	dist: number, -- flat distance from the gloves to the target
	suctionRange: number, -- for the target's size, scaled
	targetDown: boolean, -- the target is ragdolled
	followUp: boolean, -- not the combo's opener
}

local function has(list: { string }, name: string): boolean
	return table.find(list, name) ~= nil
end

function Rules.pickAttack(ctx: AttackCtx): string?
	local m = ctx.moves
	if ctx.targetDown and ctx.dist <= ctx.suctionRange and has(m, "Suction") then
		return "Suction"
	end
	if ctx.dist < 8 and has(m, "Jab") then
		return "Jab"
	end
	if ctx.dist <= Config.Attacks.Haymaker.reach and has(m, "Haymaker") then
		return "Haymaker"
	end
	if ctx.dist <= ctx.suctionRange * 0.9 and has(m, "Suction") then
		return "Suction"
	end
	return nil
end

export type ActionCtx = {
	nearLatch: boolean,
	binCount: number,
	nearCrank: boolean,
	crankable: boolean,
	bellyFull: boolean,
	size: string,
	inGap: boolean,
}

function Rules.actionContext(ctx: ActionCtx): string?
	if ctx.nearLatch and ctx.binCount > 0 then
		return "rescue"
	end
	if ctx.nearCrank and ctx.crankable then
		return "crank"
	end
	if ctx.bellyFull and ctx.size ~= "Normal" and not ctx.inGap then
		return "eat"
	end
	return nil
end

function Rules.fits(size: string, gate: string?): boolean
	if gate == nil or gate == "" then
		return true
	end
	if gate == "Small" then
		return size == "Small" or size == "Tiny"
	end
	if gate == "Tiny" then
		return size == "Tiny"
	end
	return true
end

function Rules.payoutExtra(score: number, kitTotal: number, mult: number): { { key: string, amount: number } }
	local lines = {}
	local base = kitTotal
	local P = Config.Payout
	if score >= P.MinScore and base < P.Minimum then
		table.insert(lines, { key = "Minimum", amount = P.Minimum - base })
		base = P.Minimum
	end
	if mult > 1 then
		local extra = math.floor(base * (mult - 1))
		if extra > 0 then
			table.insert(lines, { key = "Boost", amount = extra })
		end
	end
	return lines
end

function Rules.nozzleGeometry(scale: number?): Geometry
	local s = scale or Config.Nozzle.Scale
	return {
		floorHead = CFrame.new(0, 1 * s, -18.5 * s),
		gloves = CFrame.new(0, 3 * s, -11.2 * s),
		latch = CFrame.new(0, 5.6 * s, 8.1 * s),
		head = CFrame.new(0, 13 * s, -14 * s),
		bin = { center = CFrame.new(0, 5.6 * s, 1 * s), radius = 4.25 * s, length = 12 * s },
		halfWidth = 9.2 * s,
		halfLength = 16.3 * s,
	}
end

function Rules.binSlot(i: number, scale: number?): CFrame
	local g = Rules.nozzleGeometry(scale)
	local n = Config.Bin.Slots
	local ring = (i - 1) % n
	local layer = math.floor((i - 1) / n)
	local a = ring / n * math.pi * 2
	local r = g.bin.radius * 0.5
	local z = (if ring % 2 == 0 then -1 else 1) * g.bin.length * 0.2 + layer * g.bin.length * 0.1
	return g.bin.center * CFrame.new(math.cos(a) * r, math.sin(a) * r * 0.6, z)
end

function Rules.bellAt(elapsed: number): number
	return math.clamp(math.floor(elapsed / Config.Bells.Length) + 1, 1, Config.Bells.Count)
end

function Rules.yawToward(cf: CFrame, target: Vector3, maxDeg: number): CFrame
	local pos = cf.Position
	local want = Rules.flat(target - pos)
	if want.Magnitude < 1e-3 then
		return cf
	end
	local look = Rules.flat(cf.LookVector)
	local cur = math.atan2(-look.X, -look.Z)
	local goal = math.atan2(-want.X, -want.Z)
	local diff = (goal - cur + math.pi) % (2 * math.pi) - math.pi
	local stepRad = math.rad(maxDeg)
	local turn = math.clamp(diff, -stepRad, stepRad)
	return CFrame.new(pos) * CFrame.Angles(0, cur + turn, 0)
end

return Rules
