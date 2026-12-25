--!strict
-- 042 FULL DELIVERY (decision 42): a letter delivered and >= MinWeight of wanted goods sold in the same town visit,
-- either order, within Window s, without leaving the town: the letter's postage + tip pay x Mult. Letter first (paid
-- at the sale, reason "full"), goods first ("Full" line on the letter), parcels count as goods, the timeout, the
-- minimum weight, leaving the town, no double pay, and every town sill inside its town's area.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Layout = require(RS.Shared.Layout) :: any
local Sky = require(RS.Shared.Sky) :: any
local T = Game.Test

local FC = Config.Full
local TOWN, RID = "Millwhistle", "Barnaby"

local function spec(postage: number, parcel: any?): any
	return { kind = "oneoff", from = "GrannyPip", to = RID, town = TOWN, dist = 1100, postage = postage, par = 9999, parcel = parcel }
end

local function line(lines: any, key: string): number?
	for _, l in lines or {} do
		if l.key == key then
			return l.amount
		end
	end
	return nil
end

local function sell(h: any, n: number)
	T.seedCargo(h, { { g = "Crusts", n = n } })
	assert(T.perch(h, TOWN .. ".Chute"), "chute")
	T.run(n * Config.Goods.ChuteStep + 1, 0.04)
end

local function fullEvents(h: any): { any }
	local out = {}
	for _, e in T.events(h, "fullDelivery") do
		table.insert(out, e[2])
	end
	return out
end

local function fullPays(h: any): number
	local t = 0
	for _, e in T.events(h, "pay") do
		if e[2].reason == "full" then
			t += e[2].total
		end
	end
	return t
end

test("every town recipient's sill lies inside its town's area (Safe Roof + Margin)", function()
	for rid, r in Layout.Recipients do
		local c = Sky.center(r.town)
		local t = Config.World.Towns[r.town]
		if c and t then
			local d = (Vector3.new(r.sill.X, 0, r.sill.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude
			expect(d <= t.safe + FC.Margin, string.format("%s's sill %.0f studs from %s (area %d)", rid, d, r.town, t.safe + FC.Margin))
		end
	end
end)

test("letter first, then goods: the extra pays at the sale (reason full), once", function()
	T.boot(4201)
	local h = T.add("Ana", { satchel = 3 })
	T.give(h, spec(20))
	local d = T.deliver(h, 1)
	expect(d and line(d.lines, "Full") == nil, "no Full yet")
	local base = (line(d.lines, "Postage") or 0) + (line(d.lines, "Tip") or 0)
	sell(h, 6)
	local ev = fullEvents(h)
	expect(#ev == 1 and ev[1].coins == math.floor(base * (FC.Mult - 1)) and ev[1].to == RID and ev[1].town == TOWN, "fullDelivery " .. #ev)
	expect(fullPays(h) == ev[1].coins, "paid as reason full: " .. fullPays(h))
	sell(h, 6)
	expect(#fullEvents(h) == 1, "no second Full for the same letter")
end)

test("goods first, then the letter: a Full line on the letter's own pay", function()
	T.boot(4202)
	local h = T.add("Ben", { satchel = 3 })
	T.give(h, spec(20))
	sell(h, 4)
	local d = T.deliver(h, 1)
	local base = (line(d.lines, "Postage") or 0) + (line(d.lines, "Tip") or 0)
	expect(line(d.lines, "Full") == math.floor(base * (FC.Mult - 1)), "Full line = postage + tip: " .. tostring(line(d.lines, "Full")))
	expect(#fullEvents(h) == 1, "fullDelivery event")
	sell(h, 4)
	expect(#fullEvents(h) == 1 and fullPays(h) == 0, "nothing more after")
end)

test("the timeout: goods sold more than Window s after the letter don't count", function()
	T.boot(4203)
	local h = T.add("Cy", { satchel = 3 })
	T.give(h, spec(20))
	T.deliver(h, 1)
	T.run(FC.Window + 2, 0.5)
	sell(h, 6)
	expect(#fullEvents(h) == 0, "too late")
end)

test("the minimum weight: 1 then 2 crusts (3 in the window) pays only at the third", function()
	T.boot(4204)
	local h = T.add("Dot", { satchel = 3 })
	T.give(h, spec(20))
	T.deliver(h, 1)
	sell(h, 1)
	expect(#fullEvents(h) == 0, "one crust isn't a delivery")
	sell(h, 1)
	expect(#fullEvents(h) == 0, "two isn't either")
	sell(h, 1)
	expect(#fullEvents(h) == 1, "three is")
end)

test("leaving the town between the letter and the sale cancels it", function()
	T.boot(4205)
	local h = T.add("Eve", { satchel = 3 })
	T.give(h, spec(20))
	T.deliver(h, 1)
	local c = Sky.center(TOWN)
	T.place(h, c + Vector3.new(Config.World.Towns[TOWN].safe + FC.Margin + 60, 80, 0))
	T.run(1)
	sell(h, 6)
	expect(#fullEvents(h) == 0, "left the town: no Full")
end)

test("parcel goods handed over with the letter count as the goods", function()
	T.boot(4206)
	local h = T.add("Fay", { satchel = 3, cargo = { { g = "Crusts", n = 4 } } })
	T.give(h, spec(20, { good = "Crusts", qty = 4, price = 14 }))
	local d = T.deliver(h, 1)
	local base = (line(d.lines, "Postage") or 0) + (line(d.lines, "Tip") or 0)
	expect(line(d.lines, "Parcel") == 56, "the parcel paid")
	expect(line(d.lines, "Full") == math.floor(base * (FC.Mult - 1)), "the parcel made it a Full Delivery")
end)

-- decision 49: one rule for letters plus goods
test("a parcel delivered with ALL its goods is a Full Delivery by itself, even below MinWeight; a partial one isn't", function()
	T.boot(4210)
	local h = T.add("Pia", { satchel = 3, cargo = { { g = "Crusts", n = 2 } } })
	T.give(h, spec(20, { good = "Crusts", qty = 2, price = 14 })) -- 2 weight < MinWeight 3
	local d = T.deliver(h, 1)
	local base = (line(d.lines, "Postage") or 0) + (line(d.lines, "Tip") or 0)
	expect(line(d.lines, "Full") == math.floor(base * (FC.Mult - 1)), "the whole parcel = Full Delivery")
	T.boot(4211)
	local h2 = T.add("Pat", { satchel = 3, cargo = { { g = "Crusts", n = 2 } } })
	T.give(h2, spec(20, { good = "Crusts", qty = 5, price = 14 }))
	local d2 = T.deliver(h2, 1)
	expect(line(d2.lines, "Full") == nil, "a partial parcel under MinWeight isn't")
end)

test("parcel letters only from Satchel II (one-offs and story letters)", function()
	local MR = require(RS.Shared.MailRules) :: any
	local origin = Sky.center("Crumbsby") :: Vector3
	local p1, p2 = 0, 0
	for seed = 1, 300 do
		local a = MR.pickOne("Crumbsby", origin, Random.new(seed), { rank = 1, wings = 1, cap = 6, satchel = 1 })
		local b = MR.pickOne("Crumbsby", origin, Random.new(seed), { rank = 1, wings = 1, cap = 10, satchel = 2 })
		if a and a.parcel then
			p1 += 1
		end
		if b and b.parcel then
			p2 += 1
		end
	end
	expect(p1 == 0, "Satchel I never gets a parcel: " .. p1)
	expect(p2 > 60, "Satchel II does (about a third): " .. p2)
	local s1 = MR.arcSpec("CrustFeud", 2, origin, { rank = 1, wings = 1, satchel = 1 })
	local s2 = MR.arcSpec("CrustFeud", 2, origin, { rank = 1, wings = 1, satchel = 2 })
	expect(s1 and s1.parcel == nil and s2 and s2.parcel ~= nil, "the story parcel waits for Satchel II too")
end)
