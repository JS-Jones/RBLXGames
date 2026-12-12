--!strict
--[[
	Models/Pickups: popcorn (GDD 10.4). Owner: world-builder. Pivot = base centre at y = 0, facing -Z.

	PopcornPile(opts?): Model "PopcornPile"   5 kernel Balls (Theme.Popcorn.KernelSize), cream + one Neon butter-gold
		glint (it reads across the den and in Lights Out). No collisions (walk over it).
	PopcornBucket(opts?): Model "PopcornBucket"   a tipped striped bucket on its side (mouth toward -Z) + 3 spilled
		kernels: 6 parts. Solid body (players bump it; it is not in Den.Solid, so it never blocks Nozzle's steering).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local P = Theme.Popcorn
local MT = Theme.Materials
local add = Util.add
local at = Util.at
local v = Vector3.new

local Pickups = {}

function Pickups.PopcornPile(opts: Util.Opts?): Model
	local m = Instance.new("Model")
	m.Name = "PopcornPile"
	local k = P.KernelSize
	local list = {
		{ k[1] * 1.3, 0, 0.75, 0, P.Kernel },
		{ k[2] * 1.3, 1.25, 0.62, 0.55, P.Kernel },
		{ k[3] * 1.3, -1.15, 0.58, 0.7, P.Kernel },
		{ k[2] * 1.3, 0.25, 0.62, -1.2, P.Butter },
		{ k[3] * 1.3, 0.15, 1.75, 0.1, P.Kernel },
	}
	local first: BasePart? = nil
	for i, e in list do
		local p = add(m, "Kernel" .. i, "Ball", v(e[1], e[1], e[1]), at(e[2], e[3], e[4]), e[5], if e[5] == P.Butter then MT.Neon else MT.Default, "Kernel")
		first = first or p
	end
	return Util.finish(m, first :: BasePart, opts)
end

function Pickups.PopcornBucket(opts: Util.Opts?): Model
	local m = Instance.new("Model")
	m.Name = "PopcornBucket"
	local body = Util.solid(add(m, "Bucket", "Cylinder", v(7, 5, 5), Util.zcyl(0, 2.5, 0.5), P.BucketStripeA, MT.Default, "Bucket"))
	for i, z in { -1.6, 2.4 } do
		add(m, "Stripe" .. i, "Cylinder", v(1.1, 5.15, 5.15), Util.zcyl(0, 2.5, z), P.BucketStripeB, MT.Default, "Bucket")
	end
	for i, e in { { -1.2, 0.5, -3.8 }, { 0.9, 0.45, -4.6 }, { 0.1, 0.5, -5.8 } } do
		add(m, "Spill" .. i, "Ball", v(1.1, 1.1, 1.1), at(e[1], e[2], e[3]), if i == 2 then P.Butter else P.Kernel, MT.Default, "Kernel")
	end
	Util.finish(m, body, opts)
	return m
end

return Pickups
