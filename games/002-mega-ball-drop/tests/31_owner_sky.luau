--!strict
-- 31_owner_sky (Producer): owner 2026-12-14 ("the moon seems to be jumping around ... between floors 8 and 9"). The
-- sky keys must never run the clock backwards (that sweeps Roblox's sun / moon across the sky while you climb), and
-- the top floors get space by floor 8, deep space at floor 9 and heaven at floor 10.
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

test("sky keys: Y rising, ClockTime never decreasing; space by floor 8, heaven at floor 10", function()
	local K = Theme.SkyKeys
	for i = 2, #K do
		expect(K[i].Y > K[i - 1].Y, "Y order at key " .. i)
		expect(K[i].Clock >= K[i - 1].Clock, ("clock goes backwards at Y %s (%s -> %s)"):format(K[i].Y, K[i - 1].Clock, K[i].Clock))
	end
	local function keyAt(y: number): any
		local best = K[1]
		for _, k in K do
			if k.Y <= y then
				best = k
			end
		end
		return best
	end
	expect(keyAt(Config.Floors[8].Y).Stars >= 5000, "full stars by floor 8")
	expect(keyAt(Config.Floors[10].Y).Clock % 24 == 12 and keyAt(Config.Floors[10].Y).Stars == 0, "heaven (noon, no stars) at floor 10")
	local E = Theme.Environment
	expect(E.Moon.ShowFrom <= Config.Floors[8].Y and E.Deep.ShowFrom <= Config.Floors[9].Y and E.Heaven.ShowFrom <= Config.Floors[10].Y, "beats in range")
end)
