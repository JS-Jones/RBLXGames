--!strict
--[[
	Motion: PURE movement math shared by the client (own character) and the server (virtual fakes/bots), so both
	apply the same pull, shove and knock (contract 3.3, adv. 1). Owner: gameplay-engineer.

	Motion.pullVelocity(pos, toward, speed): Vector3     flat velocity toward a point (0 when on it)
	Motion.active(endsAt, now): boolean
	Motion.tellAlpha(tellEndsAt, tellTime, now): number   0..1 progress of a tell (client poses; adv. 7)
	Motion.smooth(current: CFrame, target: CFrame, dt, rate = 12): CFrame   frame-rate independent follow
	Motion.knockDecay(v, dt, rate = 4): Vector3          a knock velocity that dies off
]]
local Motion = {}

function Motion.pullVelocity(pos: Vector3, toward: Vector3, speed: number): Vector3
	local d = Vector3.new(toward.X - pos.X, 0, toward.Z - pos.Z)
	if d.Magnitude < 0.05 then
		return Vector3.zero
	end
	return d.Unit * speed
end

function Motion.active(endsAt: any, now: number): boolean
	return type(endsAt) == "number" and endsAt > now
end

function Motion.tellAlpha(tellEndsAt: number, tellTime: number, now: number): number
	if tellTime <= 0 then
		return 1
	end
	return math.clamp(1 - (tellEndsAt - now) / tellTime, 0, 1)
end

function Motion.smooth(current: CFrame, target: CFrame, dt: number, rate: number?): CFrame
	local a = 1 - math.exp(-(rate or 12) * dt)
	return current:Lerp(target, a)
end

function Motion.knockDecay(v: Vector3, dt: number, rate: number?): Vector3
	return v * math.exp(-(rate or 4) * dt)
end

return Motion
