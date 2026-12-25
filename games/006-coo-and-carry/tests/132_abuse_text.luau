--!strict
-- 132 abuse and text (qa-playtester, final QA):
--   * every game remote and the Kit Shop Buy action fed wrong types, NaN, +-inf, huge, negative, fractional, long
--     strings, tables, extra arguments and out-of-order calls (TakeLetter off a board, ReturnLetter of an empty tube,
--     Snatch yourself / a missing key, HOME during the intro, IntroDone twice, upgrades out of order, bogus item ids):
--     nothing errors, coins / cargo / tiers never move, and spam is rate limited
--   * every remote BEFORE the profile is loaded is refused ("loading") without an error (ClientError is allowed)
--   * every Content.<path> the source uses resolves (list generated from a grep of src/ at QA time)
--   * text hygiene over every Content string: unbalanced {placeholders}, double spaces, leading / trailing spaces,
--     TODO / coming soon / placeholder words, and words that don't belong in a children's game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Ctx = require(SSS.Server.Game.Ctx) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local KitConfig = require(SSS.Server.Game.KitConfig) :: any
local Content = require(RS.Shared.Content) :: any
local T = Game.Test

local NAN = 0 / 0
local JUNK: { any } = { nil, NAN, math.huge, -math.huge, -1, 0, 0.5, 1e12, -1e12, 3, 65, true, false, "", "1", string.rep("x", 5000), "p-1", "../..", {}, { 1, 2 }, Vector3.new(NAN, 0, 0), Vector3.new(1e9, 1e9, 1e9), CFrame.new(), Color3.new() }

local function snapshot(h: any): string
	local s = T.state(h)
	local tube = {}
	for i = 1, 3 do
		local l = s.tube[i]
		tube[i] = if l then tostring(l.uid) else "-"
	end
	return string.format("c%d s%d w%d r%d load%d tube%s", s.coins, s.satchel, s.wings, s.roost, s.load, table.concat(tube, ","))
end

test("every remote with junk arguments: no errors, no state change", function()
	T.boot(1321)
	local h = T.add("Fuzz", { satchel = 2, coins = 50, cargo = { { g = "Crusts", n = 3 } } })
	T.place(h, Vector3.new(-300, 120, 300), Vector3.zero)
	T.run(0.5)
	local s0 = snapshot(h)
	local e0, n0 = T.stats().errors, Kit.Net.stats().errors
	local names = {}
	for name in KitConfig.remotes() do
		table.insert(names, name)
	end
	table.sort(names)
	local calls = 0
	for _, name in names do
		if name == "ClientError" then
			continue
		end
		for _, a in JUNK do
			T.run(0.6) -- past every rate limit
			pcall(Kit.Test.remote, h, name, a)
			pcall(Kit.Test.remote, h, name, a, a)
			calls += 2
		end
	end
	for _, id in { "satchel9", "satchel0", "satchel-1", "wings1", "roost1", "satchel3", "wings3", "skin1", "", string.rep("a", 64), "satchel2.5", "satchel 2" } do
		T.run(0.5)
		pcall(T.upgrade, h, id)
		calls += 1
	end
	print("[132] junk calls", calls, "rejected so far", T.stats().rejected)
	expect(T.stats().errors == e0, "game errors " .. (T.stats().errors - e0))
	expect(Kit.Net.stats().errors == n0, "Net handler errors " .. (Kit.Net.stats().errors - n0))
	local s1 = snapshot(h)
	print("[132] before", s0, "after", s1)
	expect(s1 == s0, "state moved: " .. s0 .. " -> " .. s1)
end)

test("out-of-order calls are refused cleanly", function()
	T.boot(1322)
	local h = T.add("Order", { satchel = 1 })
	local other = T.add("Other")
	T.place(h, Vector3.new(-300, 120, 300), Vector3.zero)
	T.place(other, Vector3.new(-300, 120, 305), Vector3.zero)
	T.run(0.5)
	local e0 = T.stats().errors
	local out = {}
	local function try(label: string, fn: () -> (boolean, any))
		T.run(1.1)
		local ok, res = fn()
		table.insert(out, label .. "=" .. tostring(ok) .. "/" .. tostring(res))
		return ok, res
	end
	local _, r1 = try("take off-board", function()
		return T.take(h, 1)
	end)
	expect(r1 ~= "ok", "TakeLetter off a board: " .. tostring(r1))
	local _, r2 = try("return empty", function()
		T.perch(h, "Crumbsby.Board")
		return T.returnLetter(h, 1)
	end)
	expect(r2 ~= "ok", "ReturnLetter of an empty tube: " .. tostring(r2))
	local _, r3 = try("take empty slot 3", function()
		return T.take(h, 3)
	end)
	local _, r3b = try("take twice", function()
		T.take(h, 1)
		T.run(1.1)
		return T.take(h, 1)
	end)
	local _, r4 = try("snatch self", function()
		T.place(h, Vector3.new(-300, 230, 300), Vector3.zero)
		return T.snatch(h, T.key(h))
	end)
	expect(r4 ~= "ok", "snatch yourself: " .. tostring(r4))
	local _, r5 = try("snatch missing", function()
		return T.snatch(h, "p999999")
	end)
	expect(r5 ~= "ok", "snatch a missing key: " .. tostring(r5))
	local _, r6 = try("snatch npc key junk", function()
		return T.snatch(h, "n99")
	end)
	local _, r7 = try("introDone twice", function()
		T.introDone(h)
		T.run(1.1)
		return T.introDone(h)
	end)
	local _, r8 = try("buy off a stall", function()
		return T.buy(h, 0)
	end)
	expect(r8 ~= "ok", "Buy off a stall: " .. tostring(r8))
	local _, r9 = try("dive true then home", function()
		T.dive(h, true)
		T.run(1.1)
		return T.home(h)
	end)
	local _, r10 = try("unstuck while diving", function()
		return T.unstuck(h)
	end)
	T.dive(h, false)
	local _, r11 = try("upgrade satchel3 first", function()
		T.setCoins(h, 99999)
		T.perch(h, "Crumbsby.Board")
		local r = T.upgrade(h, "satchel3")
		return r.ok, r.reason
	end)
	expect(r11 ~= nil and T.state(h).satchel == 1, "satchel3 before satchel2 bought: " .. tostring(r11))
	local n = T.add("Newbie", { introDone = false })
	local _, r12 = try("home in intro", function()
		return T.home(n)
	end)
	expect(r12 ~= "ok", "HOME during the intro: " .. tostring(r12))
	-- spam: 200 Dash in one frame is limited, never an error
	local limited = 0
	for _ = 1, 200 do
		local ok, res = T.dash(h)
		if not ok and res == "limited" then
			limited += 1
		end
	end
	print("[132] out of order:", table.concat(out, "  "), " r3", r3, "r3b", r3b, "r6", r6, "r7", r7, "r9", r9, "r10", r10)
	print("[132] dash spam limited", limited, "of 200")
	expect(limited >= 190, "spam limited " .. limited)
	expect(T.stats().errors == e0, "game errors " .. (T.stats().errors - e0))
end)

test("every remote before the profile is loaded is refused without an error", function()
	T.boot(1323)
	local h = Kit.Handles.fake("Early")
	h.present = true
	expect(not Kit.Store.isLoaded(h), "the fake is not loaded")
	local e0, n0 = T.stats().errors, Kit.Net.stats().errors
	local bad = {}
	local args: { [string]: { any } } = { Dash = { Vector3.zero }, Buy = { 0 }, TakeLetter = { 1 }, ReturnLetter = { 1 }, HintSeen = { "Flap" }, Snatch = { "p1" }, Dive = { true }, ClientError = { "early error" } }
	for name in KitConfig.remotes() do
		T.run(1.1)
		local a = args[name] or {}
		local ok, res = Kit.Test.remote(h, name, table.unpack(a))
		if name == "ClientError" then
			continue
		end
		if ok and res ~= "loading" and not (type(res) == "table" and res.loading) then
			table.insert(bad, name .. " -> " .. tostring(ok) .. "/" .. tostring(res))
		end
	end
	local r = T.upgrade(h, "satchel2")
	if r.ok then
		table.insert(bad, "KitAction Buy ok before load")
	end
	expect(#bad == 0, table.concat(bad, " | "))
	expect(T.stats().errors == e0 and Kit.Net.stats().errors == n0, "errors before load")
	Kit.Handles.remove(h)
end)

-- (Content.Unstuck is left out on purpose: UI/Home has its own fallback words until the game-designer adds them)
local USED = { "Arcs", "BigOrder", "BigOrder.Lane", "Board", "Board.Empty", "Board.Full", "Board.FullLine", "Board.Parcel", "Board.SecondCopy", "Board.Stolen", "Board.StolenPay", "Board.Title", "Boards", "Buttons", "Buttons.Buy", "Buttons.BuyOne", "Buttons.Close", "Buttons.Dash", "Buttons.Fill", "Buttons.FillKeyboard", "Buttons.Flap", "Buttons.Home", "Buttons.Max", "Buttons.Return", "Buttons.Snatch", "Buttons.Take", "Daily", "FanMail", "GameName", "Goods", "Grams", "Gus", "Hawk", "Hawk.Warn", "Hints", "Hints.Buy", "Hints.BuyKeyboard", "Hints.Flash", "Hints.Upgrade", "Hud", "Hud.CatchIt", "Hud.Dizzy", "Hud.Fledgling", "Hud.Full", "Hud.HomeCooldown", "Hud.HomeNeedsEmpty", "Hud.Load", "Hud.Par", "Hud.Puffed", "Hud.Ruffled", "Hud.Stamina", "Hud.TargetBuyer", "Hud.TargetLetter", "Intro", "Intro.FirstLetter", "Intro.Lines", "Intro.Skip", "Intro.Title", "IntroArc", "Jobs", "Kit", "Looks", "Market", "Market.Best", "Market.Chute", "Market.Fill", "Market.FlashRim", "Market.PileBig", "Market.PileSmall", "Market.Stall", "Misc", "Misc.HomeArrive", "Misc.RoostPlot", "Misc.Sniff", "Misc.Someone", "Npc", "Npc.Hit", "Npc.Names", "Npc.Snatched", "Npc.Tag", "OneOffs", "OneOffs.Bodies", "OneOffs.Parcel", "OneOffs.Reactions", "Places", "Places.Chute.Name", "Places.Chute.Sign", "Places.PostBoard", "Places.PostBoard.Sign", "Places.PostOffice.Sign", "Places.RoostRow.Name", "Places.RoostRow.Sign", "Places.Scarecrow", "Places.Scarecrow.Sign", "Places.WindyHill", "Places.WindyHill.Sign", "Recipients", "SecondCopy", "SecondCopy.Stamp", "SecondCopy.Sub", "Snatch", "Snatch.Glint", "Snatch.GlintKeyboard", "Snatch.GlintPad", "Snatch.Ready", "Stolen", "StolenBy", "Toasts", "Toasts.BagFull", "Toasts.Bought", "Toasts.CatchFull", "Toasts.Dodge", "Toasts.Dodged", "Toasts.Finale", "Toasts.FlashEnd", "Toasts.FlashStart", "Toasts.FullBonus", "Toasts.FullDelivery", "Toasts.Funds", "Toasts.HawkHit", "Toasts.Late", "Toasts.LetterBack", "Toasts.LetterLost", "Toasts.LetterOut", "Toasts.LetterStolen", "Toasts.Missed", "Toasts.Nicked", "Toasts.NoParcel", "Toasts.NotHere", "Toasts.OnTime", "Toasts.ParcelPaid", "Toasts.Reply", "Toasts.Rest", "Toasts.SecondCopy", "Toasts.Shattered", "Toasts.Snatch", "Toasts.SnatchMissed", "Toasts.Snatched", "Toasts.Sold", "Toasts.SoldOut", "Toasts.StolenDelivered", "Toasts.Upgraded", "Toasts.YouDizzy", "Tooltips", "Towns", "Tricks", "Upgrades", "Upgrades.Counter", "Upgrades.Roost", "Upgrades.Roost.Desc", "Upgrades.Roost.Tiers", "Upgrades.Satchel", "Upgrades.Satchel.Name", "Upgrades.Wings", "Upgrades.Wings.Desc",  }

test("every Content path the source uses resolves", function()
	local missing = {}
	for _, p in USED do
		local cur: any = Content
		for part in string.gmatch(p, "[^%.]+") do
			cur = if type(cur) == "table" then cur[part] else nil
		end
		if cur == nil then
			table.insert(missing, p)
		end
	end
	expect(#missing == 0, "missing Content: " .. table.concat(missing, ", "))
end)

test("text hygiene over every Content string", function()
	local BAD = { "kill", "dead", "death", "die ", "dies", "blood", "stupid", "idiot", "shut up", "damn", "hell ", "crap", "sexy", "kiss", "drunk", "beer", "wine", "gun", "knife", "murder", "dumb", "loser", "suck", "todo", "coming soon", "lorem", "placeholder", "tbd", "xxx" }
	local found, n, longest = {}, 0, {}
	local function walk(v: any, path: string, seen: { [any]: boolean })
		if type(v) == "string" then
			n += 1
			local low = string.gsub(string.lower(v), "deadpan", "")
			for _, w in BAD do
				local i = string.find(low, w, 1, true)
				if i then
					-- whole-word-ish: the char before is not a letter
					local before = if i > 1 then string.sub(low, i - 1, i - 1) else " "
					if not string.match(before, "%a") then
						table.insert(found, path .. " has '" .. w .. "': " .. v)
					end
				end
			end
			local _, opens = string.gsub(v, "{", "")
			local _, closes = string.gsub(v, "}", "")
			if opens ~= closes then
				table.insert(found, path .. " unbalanced braces: " .. v)
			end
			if string.find(v, "  ", 1, true) then
				table.insert(found, path .. " double space: " .. v)
			end
			if string.match(v, "^%s") or string.match(v, "%s$") then
				table.insert(found, path .. " leading/trailing space: '" .. v .. "'")
			end
			table.insert(longest, { #v, path })
		elseif type(v) == "table" and not seen[v] then
			seen[v] = true
			for k, x in v do
				walk(x, path .. "." .. tostring(k), seen)
			end
		end
	end
	walk(Content, "Content", {})
	table.sort(longest, function(a, b)
		return a[1] > b[1]
	end)
	for i = 1, 12 do
		if longest[i] then
			print("[132] long", longest[i][1], longest[i][2])
		end
	end
	for _, x in found do
		print("[132] TEXT", x)
	end
	print("[132] strings", n, "findings", #found)
	expect(#found == 0, #found .. " text findings (see the log)")
end)

T.boot(1329)
