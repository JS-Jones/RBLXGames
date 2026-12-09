--!strict
--[[
	Lib.Kit.UI.Format: PURE helpers for the kit UI (no services, no LocalPlayer, no Instances). Safe to require on a
	headless server, so QA can test them. Every function tolerates nil / missing fields.

	Format.commas(n): string                 25000 -> "25,000" (rounded; NaN -> "0")
	Format.short(n): string                  999 -> "999", 1250 -> "1.2K", 3400000 -> "3.4M"
	Format.clock(seconds): string            "M:SS" (ceil, never negative)
	Format.ordinal(n): string                1 -> "1st", 2 -> "2nd", 11 -> "11th"
	Format.name(name, max = 14): string      truncated with "..."
	Format.itemName(item): string            item.name, else the id made readable ("skin_mint" -> "Mint")
	Format.secondsLeft(readyAt, now): number whole seconds until readyAt (0 when ready)

	Format.content(override?): table         Kit.Shared.Content merged with the UI words below, then `override`
	                                         (one level deep). Has .format(template, params).
	Format.theme(override?): table           Kit.Shared.Theme.merge(override)
	Format.merge(defaults, override?): table a shallow copy of defaults with override's keys (one level deep)
	Format.UIWords                           the extra default words the UI uses (Shop, Hud, Board, Menu, ...)

	Format.payoutLines(coins?, content): { { key, label, amount, text } }
		Results.coins.lines in a fixed order (Score, Minimum, Winner, Friends, then the rest as sent, e.g. a
		negative "Cap"), zero lines dropped; text = "+N" or "-N".
	Format.sortBoard(rows): { row }          a sorted copy (rank asc, then score desc, then name)
	Format.boardView(rows, myId?, max = 5): { row }   the top `max` rows, plus the player's own row (flag you = true)
	                                         appended if they're outside it. Rows keep their fields; own row has you.
	Format.podium(ranking): { row? }         { 1st, 2nd, 3rd } from a ranking (nil holes when fewer players)
	Format.nextGoal(goal?, catalog?, content): string   the Content.NextGoal template filled ({name} from the shop or
	                                         collection item with goal.id; {left} = target - progress)
	Format.kinds(catalog?): { string }       shop kinds present, in order skin, trail, ability, then the rest (sorted)
	Format.shopItems(catalog?, kind): { item }        items of one kind, by price then name
	Format.itemState(item, shopState?, coins): "equipped" | "owned" | "buy" | "funds"
	Format.collectionView(catalog?, coll?): ({ entry }, found, total)
		entry = { item, tier, tierIndex, owned: boolean, count, equipped: boolean }, by tier (catalog order) then name
	Format.dailyDays(daily?): { { day, reward, state: "claimed" | "today" | "future" } }
	Format.challengeText(ch, content): string         Content.Challenges[stat] (or Challenges.Default) filled
]]

local Shared = script.Parent.Parent.Shared
local Content = require(Shared.Content)
local Theme = require(Shared.Theme)

local Format = {}

type Row = { [string]: any }

Format.UIWords = {
	Hud = {
		Score = "Score",
		Best = "Best {best}",
		Out = "You're out! Cheer on the others.",
		Queued = "You're in for the next round!",
		Next = "Next round in {time}",
		Starting = "Starting in",
		Lives = "Lives",
		LastSeconds = "Hurry!",
		Play = "Play",
		SitOut = "Sit out",
	},
	Ability = { Ready = "READY", Use = "Use ability" },
	Shop = {
		Title = "Shop",
		Buy = "Buy",
		Equip = "Equip",
		Equipped = "Equipped",
		Bought = "Got {name}!",
		Cooldown = "{s}s recharge",
		Empty = "Nothing here yet",
	},
	CollectionUI = {
		Equip = "Equip",
		Empty = "Empty",
		Locked = "???",
		Count = "x{count}",
		Clear = "Clear",
		Hint = "Tap a slot, then a find to equip it",
	},
	Board = { Title = "This round", Top = "Top 10 all time", Empty = "No scores yet", Out = "OUT" },
	Menu = { Shop = "Shop", Collection = "Collection", Daily = "Daily" },
	ResultsUI = {
		Rank = "{rank} place",
		NoWinner = "Nobody scored this time",
		Close = "Close",
		NextGoal = "Next goal",
		Watched = "You'll be in the next one!",
	},
	DailyUI = {
		Claimed = "Claimed",
		Done = "Done!",
		Tomorrow = "Next reward tomorrow",
	},
	Challenges = {
		rounds = "Play {target} rounds",
		score = "Score {target} in total",
		wins = "Win {target} round",
		coins = "Earn {target} coins",
		Default = "{stat}: reach {target}",
	},
	CoinReasons = {
		Round = "Round reward",
		Daily = "Daily reward",
		Challenge = "Challenge complete!",
		Duplicate = "Duplicate bonus",
	},
	Found = { New = "NEW! {name}", Again = "{name} again" },
	CoinLines = { Cap = "Round limit" },
	Ok = { Equip = "Equipped {name}", Unequip = "Unequipped", Claim = "+{reward} {currency}!" },
}

function Format.merge(defaults: { [string]: any }, override: { [string]: any }?): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in defaults do
		out[k] = if type(v) == "table" then table.clone(v) else v
	end
	if override then
		for k, v in override do
			if type(v) == "table" and type(out[k]) == "table" and getmetatable(v :: any) == nil then
				for k2, v2 in v do
					out[k][k2] = v2
				end
			else
				out[k] = v
			end
		end
	end
	return out
end

function Format.content(override: { [string]: any }?): { [string]: any }
	local base = Content.merge(nil)
	local withWords = Format.merge(base, Format.UIWords)
	local out = Format.merge(withWords, override)
	out.format = Content.format
	return out
end

function Format.theme(override: { [string]: any }?): { [string]: any }
	return Theme.merge(override)
end

function Format.commas(n: number?): string
	local v = tonumber(n) or 0
	if v ~= v or v == math.huge or v == -math.huge then
		return "0"
	end
	local neg = v < 0
	local s = tostring(math.floor(math.abs(v) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return if neg then "-" .. out else out
end

function Format.short(n: number?): string
	local v = tonumber(n) or 0
	if v ~= v then
		return "0"
	end
	local a = math.abs(v)
	local function one(x: number, suffix: string): string
		local r = math.floor(x * 10) / 10
		local s = if r == math.floor(r) then tostring(math.floor(r)) else string.format("%.1f", r)
		return (if v < 0 then "-" else "") .. s .. suffix
	end
	if a >= 1e9 then
		return one(a / 1e9, "B")
	elseif a >= 1e6 then
		return one(a / 1e6, "M")
	elseif a >= 1e3 then
		return one(a / 1e3, "K")
	end
	return Format.commas(v)
end

function Format.clock(seconds: number?): string
	local s = tonumber(seconds) or 0
	if s ~= s or s < 0 then
		s = 0
	end
	local total = math.ceil(s)
	return string.format("%d:%02d", total // 60, total % 60)
end

function Format.ordinal(n: number?): string
	local v = math.floor(tonumber(n) or 0)
	local mod100 = v % 100
	local suffix = "th"
	if mod100 < 11 or mod100 > 13 then
		local m = v % 10
		suffix = if m == 1 then "st" elseif m == 2 then "nd" elseif m == 3 then "rd" else "th"
	end
	return tostring(v) .. suffix
end

function Format.name(name: string?, max: number?): string
	local s = name or ""
	local limit = max or 14
	if utf8.len(s) and (utf8.len(s) :: number) > limit then
		local cut = utf8.offset(s, limit - 1)
		if cut then
			return string.sub(s, 1, cut - 1) .. "..."
		end
	end
	return s
end

function Format.itemName(item: { [string]: any }?): string
	if not item then
		return ""
	end
	if type(item.name) == "string" and item.name ~= "" then
		return item.name
	end
	local id = tostring(item.id or "")
	local kind = item.kind
	if type(kind) == "string" and string.sub(id, 1, #kind + 1) == kind .. "_" then
		id = string.sub(id, #kind + 2)
	end
	local words = {}
	for w in string.gmatch(id, "[^_%-%s]+") do
		table.insert(words, string.upper(string.sub(w, 1, 1)) .. string.sub(w, 2))
	end
	return table.concat(words, " ")
end

function Format.secondsLeft(readyAt: number?, now: number): number
	local r = tonumber(readyAt) or 0
	return math.max(0, math.ceil(r - now))
end

local LINE_ORDER = { "Score", "Minimum", "Winner", "Friends" }

function Format.payoutLines(coins: { [string]: any }?, content: { [string]: any }): { Row }
	local out: { Row } = {}
	if not coins or type(coins.lines) ~= "table" then
		return out
	end
	local labels = content.CoinLines or {}
	local used: { [number]: boolean } = {}
	local function push(i: number, line: Row)
		used[i] = true
		local amount = tonumber(line.amount) or 0
		if amount ~= 0 then
			local key = tostring(line.key)
			table.insert(out, {
				key = key,
				label = labels[key] or key,
				amount = amount,
				text = (if amount > 0 then "+" else "") .. Format.commas(amount),
			})
		end
	end
	for _, key in LINE_ORDER do
		for i, line in coins.lines do
			if not used[i] and line.key == key then
				push(i, line)
			end
		end
	end
	for i, line in coins.lines do
		if not used[i] then
			push(i, line)
		end
	end
	return out
end

function Format.sortBoard(rows: { Row }?): { Row }
	local out: { Row } = {}
	if not rows then
		return out
	end
	for _, r in rows do
		table.insert(out, r)
	end
	table.sort(out, function(a: Row, b: Row): boolean
		local ra, rb = tonumber(a.rank) or math.huge, tonumber(b.rank) or math.huge
		if ra ~= rb then
			return ra < rb
		end
		local sa, sb = tonumber(a.score) or 0, tonumber(b.score) or 0
		if sa ~= sb then
			return sa > sb
		end
		return tostring(a.name or "") < tostring(b.name or "")
	end)
	return out
end

function Format.boardView(rows: { Row }?, myId: number?, max: number?): { Row }
	local sorted = Format.sortBoard(rows)
	local limit = max or 5
	local out: { Row } = {}
	local mineShown = false
	for i, r in sorted do
		if i > limit then
			break
		end
		local row = table.clone(r)
		if myId ~= nil and r.id == myId then
			row.you = true
			mineShown = true
		end
		table.insert(out, row)
	end
	if myId ~= nil and not mineShown then
		for _, r in sorted do
			if r.id == myId then
				local row = table.clone(r)
				row.you = true
				table.insert(out, row)
				break
			end
		end
	end
	return out
end

function Format.podium(ranking: { Row }?): { Row? }
	local sorted = Format.sortBoard(ranking)
	return { sorted[1], sorted[2], sorted[3] }
end

local function findItem(catalog: { [string]: any }?, id: any): { [string]: any }?
	if not catalog or id == nil then
		return nil
	end
	for _, list in { catalog.shop, catalog.collection and catalog.collection.items } do
		if type(list) == "table" then
			for _, it in list do
				if it.id == id then
					return it
				end
			end
		end
	end
	return nil
end

function Format.nextGoal(goal: { [string]: any }?, catalog: { [string]: any }?, content: { [string]: any }): string
	local templates = content.NextGoal or {}
	if not goal then
		return templates.Play or ""
	end
	local template = templates[goal.kind] or templates.Play or ""
	local progress = tonumber(goal.progress) or 0
	local target = tonumber(goal.target) or 0
	local item = findItem(catalog, goal.id)
	local params = {
		name = if item then Format.itemName(item) else tostring(goal.id or ""),
		progress = Format.commas(progress),
		target = Format.commas(target),
		left = Format.commas(math.max(0, target - progress)),
	}
	return Content.format(template, params)
end

local KIND_ORDER = { skin = 1, trail = 2, ability = 3 }

function Format.kinds(catalog: { [string]: any }?): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	if catalog and type(catalog.shop) == "table" then
		for _, it in catalog.shop do
			local k = tostring(it.kind)
			if not seen[k] then
				seen[k] = true
				table.insert(out, k)
			end
		end
	end
	table.sort(out, function(a: string, b: string): boolean
		local oa, ob = KIND_ORDER[a] or 99, KIND_ORDER[b] or 99
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	return out
end

function Format.shopItems(catalog: { [string]: any }?, kind: string): { Row }
	local out: { Row } = {}
	if catalog and type(catalog.shop) == "table" then
		for _, it in catalog.shop do
			if it.kind == kind then
				table.insert(out, it)
			end
		end
	end
	table.sort(out, function(a: Row, b: Row): boolean
		local pa, pb = tonumber(a.price) or 0, tonumber(b.price) or 0
		if pa ~= pb then
			return pa < pb
		end
		return Format.itemName(a) < Format.itemName(b)
	end)
	return out
end

function Format.itemState(item: { [string]: any }, shop: { [string]: any }?, coins: number?): string
	if shop then
		local eq = shop.equipped
		if type(eq) == "table" and eq[item.kind] == item.id then
			return "equipped"
		end
		if type(shop.owned) == "table" then
			for _, id in shop.owned do
				if id == item.id then
					return "owned"
				end
			end
		end
	end
	if (tonumber(coins) or 0) >= (tonumber(item.price) or 0) then
		return "buy"
	end
	return "funds"
end

function Format.collectionView(catalog: { [string]: any }?, coll: { [string]: any }?): ({ Row }, number, number)
	local out: { Row } = {}
	local c = catalog and catalog.collection
	if type(c) ~= "table" or type(c.items) ~= "table" then
		return out, 0, 0
	end
	local tierIndex: { [string]: number } = {}
	if type(c.tiers) == "table" then
		for i, t in c.tiers do
			tierIndex[tostring(t.id)] = i
		end
	end
	local found = if coll and type(coll.found) == "table" then coll.found else {}
	local equipped: { [string]: boolean } = {}
	if coll and type(coll.equipped) == "table" then
		for _, id in coll.equipped do
			if id ~= "" then
				equipped[id] = true
			end
		end
	end
	local nFound = 0
	for _, it in c.items do
		local count = tonumber(found[it.id]) or 0
		if count > 0 then
			nFound += 1
		end
		table.insert(out, {
			item = it,
			tier = it.tier,
			tierIndex = tierIndex[tostring(it.tier)] or 99,
			owned = count > 0,
			count = count,
			equipped = equipped[it.id] == true,
		})
	end
	table.sort(out, function(a: Row, b: Row): boolean
		if a.tierIndex ~= b.tierIndex then
			return a.tierIndex < b.tierIndex
		end
		return Format.itemName(a.item) < Format.itemName(b.item)
	end)
	local total = #out
	if coll and tonumber(coll.total) then
		total = math.max(total, tonumber(coll.total) :: number)
	end
	return out, nFound, total
end

function Format.dailyDays(daily: { [string]: any }?): { Row }
	local out: { Row } = {}
	if not daily or type(daily.rewards) ~= "table" then
		return out
	end
	local today = tonumber(daily.streakDay) or 1
	local claimable = daily.claimable == true
	for day, reward in daily.rewards do
		local state
		if day < today then
			state = "claimed"
		elseif day == today then
			state = if claimable then "today" else "claimed"
		else
			state = "future"
		end
		table.insert(out, { day = day, reward = reward, state = state })
	end
	return out
end

function Format.challengeText(ch: { [string]: any }, content: { [string]: any }): string
	local templates = content.Challenges or {}
	local template = templates[ch.id] or templates[ch.stat] or templates.Default or "{stat}: {target}"
	return Content.format(template, {
		stat = tostring(ch.stat or ""),
		target = Format.commas(tonumber(ch.target) or 0),
		progress = Format.commas(tonumber(ch.progress) or 0),
		reward = Format.commas(tonumber(ch.reward) or 0),
	})
end

return Format
