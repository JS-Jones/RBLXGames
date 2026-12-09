--!strict
--[[
	Kit.Server.Clock: the only time source the kit uses (rate limits, cooldowns, daily days, phase end times).
	Clock.now(): number          real: workspace:GetServerTimeNow() (Unix seconds); fake: the fake time
	Clock.useFake(t0?)           switch to a fake clock (default t0 = 1_800_000_000, a fixed Unix time)
	Clock.advance(dt)            moves the fake clock (no-op on the real clock)
	Clock.useReal() / Clock.isFake()
	Tests never task.wait: Kit.Server.Test.step(dt) advances this clock and steps the rounds together.
]]
local Clock = {}

local fake: number? = nil

function Clock.now(): number
	local f = fake
	if f then
		return f
	end
	return workspace:GetServerTimeNow()
end

function Clock.useFake(t0: number?)
	fake = t0 or 1_800_000_000
end

function Clock.useReal()
	fake = nil
end

function Clock.isFake(): boolean
	return fake ~= nil
end

function Clock.advance(dt: number)
	local f = fake
	if f then
		fake = f + dt
	end
end

return Clock
