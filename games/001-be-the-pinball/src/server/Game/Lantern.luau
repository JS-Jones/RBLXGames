--!strict
-- Lantern: the private 5 s x-ray look (GDD 15; design/contract.md 5.3). It doesn't reveal anything for others.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Lantern = {}
local LC = Config.Lantern

function Lantern.tryUse(ps: PState): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local now = Clock.now()
	if (ps.data.lanterns or 0) <= 0 then
		return false, "Empty"
	end
	if now < ps.lanternCooldownUntil then
		return false, "Cooldown"
	end
	ps.data.lanterns -= 1
	ps.lanternUntil = now + LC.Duration
	ps.lanternCooldownUntil = now + LC.Cooldown
	Registry.setAttr(ps, "Lanterns", ps.data.lanterns)
	Net.send(ps, "LanternUse", {
		charges = ps.data.lanterns,
		untilT = ps.lanternUntil,
		ghosts = Sys.Ghosts.lanternList(ps),
	})
	return true, nil
end

-- Adds charges; anything past the max becomes Fossils. Returns how many charges overflowed.
function Lantern.give(ps: PState, n: number, _reason: string): number
	local have = ps.data.lanterns or 0
	local add = math.min(n, LC.MaxCharges - have)
	local spill = n - math.max(0, add)
	if add > 0 then
		ps.data.lanterns = have + add
		Registry.setAttr(ps, "Lanterns", ps.data.lanterns)
		Net.send(ps, "LanternGain", { charges = ps.data.lanterns })
	end
	if spill > 0 then
		Sys.Economy.credit(ps, spill * LC.OverflowFossils, _reason)
	end
	return spill
end

return Lantern
