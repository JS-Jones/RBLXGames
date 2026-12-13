--!strict
-- 30_owner_shapes (Producer): owner 2026-12-13. The shop's Shapes tab (visual only: the fall is still a ball, so no
-- shape can wedge), Ticket multipliers on skins (1.1-5x), trails (1.1-5x) and shapes (1.25-6x) folded into the boost,
-- and the shape carried on every BallMsg.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

test("catalog: 7 shapes in the Shapes kind, priced in order, multipliers rising; every skin / trail has one in range", function()
	T.start()
	local shapes = {}
	for _, it in Kit.Shop.catalog() do
		if it.kind == "shape" then
			table.insert(shapes, it)
		end
	end
	expect(#shapes == #Config.Cosmetics.Shapes and #shapes == 7, "7 shapes: " .. #shapes)
	for i = 2, #shapes do
		expect(shapes[i].price > shapes[i - 1].price, "price order " .. shapes[i].id)
		expect(Config.CosmeticMult[shapes[i].id] > Config.CosmeticMult[shapes[i - 1].id], "mult order " .. shapes[i].id)
	end
	for _, id in Config.Cosmetics.Skins do
		local m = Config.CosmeticMult[id]
		expect(m and m >= 1 and m <= 5, "skin mult " .. id)
	end
	for _, id in Config.Cosmetics.Trails do
		local m = Config.CosmeticMult[id]
		expect(m and m >= 1.1 and m <= 5, "trail mult " .. id)
	end
	expect(Formula.cosmeticMult("skin_blackhole", "trail_rocketflame", "shape_diamond") == 150, "max stack 5 x 5 x 6")
	expect(Formula.cosmeticMult(nil, nil, nil) == 1 and Formula.cosmeticMult("nope", nil, nil) == 1, "unknown = x1")
end)

test("equipped skin x trail x shape multiply the boost, and the shape rides on every BallMsg", function()
	T.start()
	local h = T.addFake("Shaper", -3001)
	local p = T.P(h)
	expect(Kit.Shop.owns(h, "shape_ball"), "starter owns the plain ball shape")
	local b0 = T.Ctx.sys.Robux.boost(p)
	T.grant(h, 1e6)
	for _, id in { "skin_sky", "trail_sparkle", "shape_cube" } do
		local r = Kit.Test.action(h, "Buy", id)
		expect(r.ok, "buy " .. id .. ": " .. tostring(r.reason))
		Kit.Test.action(h, "Equip", id)
	end
	local b1 = T.Ctx.sys.Robux.boost(p)
	expect(math.abs(b1 / b0 - 1.1 * 1.1 * 1.25) < 1e-6, ("boost x%.4f"):format(b1 / b0))
	T.runTrip(h, 1)
	local balls = T.balls(h)
	expect(#balls > 0, "balls sent")
	local want = table.find(Config.Cosmetics.Shapes, "shape_cube")
	expect(balls[1].shape == want, "BallMsg.shape = " .. tostring(balls[1].shape) .. " want " .. tostring(want))
	noErrors()
end)
