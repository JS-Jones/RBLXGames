--!strict
-- Clock: the only server time source (design/contract.md 5.3). Real = workspace:GetServerTimeNow(); tests use a fake.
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
	fake = t0 or 0
end

function Clock.advance(dt: number)
	local f = fake
	if f then
		fake = f + dt
	end
end

function Clock.useReal()
	fake = nil
end

function Clock.isFake(): boolean
	return fake ~= nil
end

return Clock
