--!strict
-- QA: Lib.Kit.UI.Format (pure UI helpers) requires headlessly and formats real server payloads correctly.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test

local ui = RS.Lib.Kit:FindFirstChild("UI")
local mod = ui and ui:FindFirstChild("Format")
local okReq, Format = false, nil :: any
if mod then
	okReq, Format = pcall(require, mod)
end

test("Lib.Kit.UI.Format exists and requires on a headless server", function()
	expect(mod ~= nil, "Lib.Kit.UI.Format not in this build")
	expect(okReq, "require failed: " .. tostring(Format))
end)

if okReq then
	test("Format: commas, short, clock, ordinal, name, itemName, secondsLeft", function()
		expect(Format.commas(25000) == "25,000" and Format.commas(1000000) == "1,000,000", "commas")
		expect(Format.commas(999) == "999" and Format.commas(0) == "0" and Format.commas(-1234) == "-1,234", "commas small/neg")
		expect(Format.commas(0 / 0) == "0" and Format.commas(nil) == "0", "commas NaN/nil")
		expect(Format.short(999) == "999", "short 999 -> " .. Format.short(999))
		expect(Format.short(12500) == "12.5K", "short 12500 -> " .. Format.short(12500))
		expect(Format.short(3400000) == "3.4M", "short 3.4M -> " .. Format.short(3400000))
		expect(Format.clock(90) == "1:30" and Format.clock(0) == "0:00" and Format.clock(-5) == "0:00", "clock")
		expect(Format.clock(59.2) == "1:00" and Format.clock(300) == "5:00" and Format.clock(0 / 0) == "0:00", "clock ceil/NaN")
		local ord = {}
		for _, n in { 1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111 } do
			table.insert(ord, Format.ordinal(n))
		end
		expect(table.concat(ord, " ") == "1st 2nd 3rd 4th 11th 12th 13th 21st 22nd 23rd 101st 111th", "ordinal " .. table.concat(ord, " "))
		local long = Format.name("abcdefghijklmnopqrstu", 14)
		expect(#long <= 15 and string.sub(long, -3) == "...", "name truncation " .. long)
		expect(Format.name("Ann") == "Ann" and Format.name(nil) == "", "short names / nil")
		expect(Format.itemName({ id = "skin_mint", kind = "skin" }) == "Mint", "itemName from id")
		expect(Format.itemName({ id = "x", name = "Golden Star" }) == "Golden Star" and Format.itemName(nil) == "", "itemName name/nil")
		expect(Format.secondsLeft(10.2, 5) == 6 and Format.secondsLeft(3, 5) == 0 and Format.secondsLeft(nil, 5) == 0, "secondsLeft")
	end)

	test("Format.short matches its header example (1250 -> 1.2K)", function()
		expect(Format.short(1250) == "1.2K", "header says 1250 -> \"1.2K\", got " .. Format.short(1250))
	end)

	test("Format on real server payloads: payout lines, board view, podium, next goal", function()
		T.reset()
		Demo.Test.clear()
		local list = {}
		for i = 1, 7 do
			table.insert(list, T.addFake("Ui" .. i))
		end
		expect(T.toPhase("Playing", 30), "not playing")
		for i, h in list do
			Kit.Score.add(h, (8 - i) * 50)
		end
		T.endRound()
		local content = Format.content()
		local me = list[7]
		local res = T.results(me)
		local pl = Format.payoutLines(res.coins, content)
		local sum = 0
		for _, l in pl do
			sum += l.amount
			expect(type(l.label) == "string" and l.label ~= l.key, "label for " .. l.key)
			expect(l.text == "+" .. Format.commas(l.amount), "line text")
		end
		expect(sum == res.coins.total, "payoutLines sum " .. sum .. " vs total " .. res.coins.total)
		local view = Format.boardView(res.ranking, me.id, 5)
		expect(#view == 6 and view[6].id == me.id and view[6].you == true, "own row appended")
		local view2 = Format.boardView(res.ranking, list[1].id, 5)
		expect(#view2 == 5 and view2[1].you == true, "own row inside the top 5")
		local pod = Format.podium(res.ranking)
		expect(pod[1].id == list[1].id and pod[3].id == list[3].id, "podium")
		local two = Format.podium({ res.ranking[1], res.ranking[2] })
		expect(two[3] == nil and two[2] ~= nil, "podium holes")
		local goalText = Format.nextGoal(res.nextGoal, Kit.catalog(), content)
		expect(type(goalText) == "string" and #goalText > 0 and not string.find(goalText, "{", 1, true), "nextGoal text '" .. goalText .. "'")
		local buy = Format.nextGoal({ kind = "BuyNow", id = "skin_mint", progress = 120, target = 100 }, Kit.catalog(), content)
		expect(string.find(buy, "Mint", 1, true) ~= nil, "BuyNow text lacks the item name: " .. buy)
		expect(Format.nextGoal(nil, nil, content) == content.NextGoal.Play, "nil goal -> Play")
	end)

	test("Format on real server payloads: shop kinds/items/state, collection view, daily days", function()
		T.reset()
		local h = T.addFake("UiShop")
		local cat = Kit.catalog()
		expect(table.concat(Format.kinds(cat), ",") == "skin,trail,ability", "kinds")
		local skins = Format.shopItems(cat, "skin")
		expect(#skins == 2 and skins[1].id == "skin_mint" and skins[2].id == "skin_sunset", "skins by price")
		Kit.Currency.credit(h, 150, "Test")
		local st = T.state(h)
		expect(Format.itemState(skins[1], st.shop, st.coins) == "buy", "affordable")
		expect(Format.itemState(skins[2], st.shop, st.coins) == "funds", "too expensive")
		T.action(h, "Buy", "skin_mint")
		st = T.state(h)
		expect(Format.itemState(skins[1], st.shop, st.coins) == "owned", "owned")
		T.action(h, "Equip", "skin_mint")
		st = T.state(h)
		expect(Format.itemState(skins[1], st.shop, st.coins) == "equipped", "equipped")
		Kit.Collection.grant(h, "star_gold")
		Kit.Collection.grant(h, "star_red")
		T.action(h, "CollectEquip", 1, "star_gold")
		st = T.state(h)
		local entries, found, total = Format.collectionView(cat, st.coll)
		expect(found == 2 and total == 6 and #entries == 6, "collection counts " .. found .. "/" .. total)
		expect(entries[1].tier == "Common" and entries[6].tier == "Epic", "tier order")
		expect(entries[6].owned and entries[6].equipped and entries[6].count == 1, "gold entry")
		if st.daily then
			local days = Format.dailyDays(st.daily)
			expect(#days == 7, "daily days " .. #days)
			for _, ch in st.daily.challenges do
				local txt = Format.challengeText(ch, Format.content())
				expect(#txt > 0 and not string.find(txt, "{", 1, true), "challenge text '" .. txt .. "'")
			end
		end
		T.reset()
	end)
end
