--!strict
--[[
	HudMath: PURE helpers for the UI and View (no services, no Instances; Vector3 math only). QA requires this
	headlessly. Every string comes from the Content table passed in.

	HudMath.clock(seconds): string                         "0:24" (ceil, never negative)
	HudMath.rarityName(r: number | string?): string        1..4 or a name -> "Common" | "Rare" | "Epic" | "Legendary"
	HudMath.canon(id): string                              contract ids -> Content ids (BiggerSnowball -> BiggerShells,
	                                                       SnowStorm -> Barrage); anything else unchanged
	HudMath.card(Content, id, Cards?): Card                { id, name, desc, stackText, rarity, side, max }
	HudMath.stackBadge(Content, have, max): (string, string)   ("NEW" | "x1 → x2" | "MAXED", kind "new" | "stack" | "max")
	HudMath.chips(Content, stacks, Cards?): { Card & { n } }   owned cards sorted by rarity (high first) then name
	HudMath.flockLine(Content, flock { [id]: count }, Cards?): string   "2x Invisibility, 1x Speed Feathers" | nothing new
	HudMath.revealTip(Content, turretId): string?          the counter tip line under TURRET GOT (nil = none)
	HudMath.recapLine(Content, crossed, poofed): string    "6 crossed, 2 poofed" / "All 6 crossed!" / "Nobody poofed!"
	HudMath.leftLine(Content, alive): string               "3 pigeons left" / "1 pigeon left!"
	HudMath.pointsText(Content, key, n): string            "POOF! +10" ... (Config.Points keys)
	HudMath.count(v): number                               a number, or the length of a list (recap fields)
	HudMath.lobbyText(Content, o): string                  o = { waiting, players, min, nextId, myId, nextName, running, round }
	HudMath.objective(Content, o): string                  the always-visible goal line; o = { kitPhase, phase, turret,
	                                                       state, waiting, nextIsMe }
	HudMath.aimDir(yawDeg, pitchDeg): Vector3              CFrame.fromOrientation(pitch, yaw, 0).LookVector convention
	HudMath.rayDistance(origin, dir, p): number            distance from p to the forward ray (behind = to origin)
	HudMath.cooldownFrac(readyAt, cooldown, now): number   0 just fired .. 1 ready
	HudMath.abilities(attrs, side?, wattrs?): { { id, slot, left, max, kind, untilT } }   ability buttons in slot order,
	                                                       at most 3. Pigeon: PoopBomb, Invisibility (M1 attrs), then the
	                                                       generic list; turret ("turret"): Barrage (StormSecs/StormLeft),
	                                                       then the generic list. Generic (B2): attr `Abilities` = "Id,Id"
	                                                       (slot order), `AbLeft_<Id>` uses left, `AbMax_<Id>`, `AbUntil_<Id>`
	HudMath.abilityLabel(Content, id): string              the button word (Content.Buttons) for an ability card
	HudMath.BOOTHS / HudMath.boothKinds(booth?): { kind }  lobby booth -> shop kinds (nil = every kind)
	HudMath.itemRarity(item): string                       item.rarity (1..4 / name), else the GDD §14 price ladder; pass
	                                                       items are "Legendary"
	HudMath.itemState(item, shop, coins, passes): string   "equipped" | "owned" | "buy" | "funds" | "pass" (Robux-only, locked)
	HudMath.shopItems(catalog, kinds): { item }            items of those kinds: Crumb items by price, then pass items
	HudMath.readyLine(Content, ready, queued): string      "2/4 READY" ("" when nobody is queued)
	HudMath.viewAge(localAge, lag, catch): number          snowball display age: eases from the muzzle to the true age
	HudMath.edgeWeights(rel: Vector3): (l, r, t, b)       the 4 screen-edge glow strengths toward a camera-space point
]]

local HudMath = {}

export type Card = {
	id: string,
	name: string,
	desc: string,
	stackText: string,
	rarity: string,
	side: string,
	max: number,
}

local RARITY = { "Common", "Rare", "Epic", "Legendary" }
local RANK = { Common = 1, Rare = 2, Epic = 3, Legendary = 4 }

local ALIAS: { [string]: string } = {
	BiggerSnowball = "BiggerShells",
	SnowStorm = "Barrage",
}

function HudMath.clock(seconds: number?): string
	local s = math.max(0, math.ceil(tonumber(seconds) or 0))
	return string.format("%d:%02d", s // 60, s % 60)
end

function HudMath.rarityName(r: any): string
	if type(r) == "number" then
		return RARITY[math.clamp(math.floor(r), 1, 4)]
	elseif type(r) == "string" and RANK[r] then
		return r
	end
	return "Common"
end

function HudMath.canon(id: string): string
	return ALIAS[id] or id
end

local function def(Cards: any, id: string): any
	if type(Cards) ~= "table" then
		return nil
	end
	local defs = Cards.Defs or Cards.defs
	if type(defs) ~= "table" then
		return nil
	end
	local d = defs[id]
	if type(d) ~= "table" then
		-- some lists are arrays of defs
		for _, v in defs do
			if type(v) == "table" and v.id == id then
				return v
			end
		end
		return nil
	end
	return d
end

function HudMath.card(Content: any, id: string, Cards: any?): Card
	local key = HudMath.canon(id)
	local entry = Content.Cards[key]
	local side = "pigeon"
	if not entry then
		entry = Content.Upgrades[key]
		side = "turret"
	end
	local d = def(Cards, id) or def(Cards, key)
	if d and (d.side == "turret" or d.side == "pigeon") then
		side = d.side
	end
	local rarity = HudMath.rarityName((d and d.rarity) or (entry and entry.Rarity))
	return {
		id = id,
		name = if entry then entry.Name else key,
		desc = if entry then entry.Desc else "",
		stackText = if entry then (entry.Stack or entry.Desc) else "",
		rarity = rarity,
		side = side,
		max = tonumber(d and d.max) or 0,
	}
end

function HudMath.stackBadge(Content: any, have: number, max: number): (string, string)
	local D = Content.Draft
	if have <= 0 then
		return D.New, "new"
	end
	if max > 0 and have >= max then
		return D.Maxed, "max"
	end
	return string.format(D.Stack, have, have + 1), "stack"
end

function HudMath.chips(Content: any, stacks: { [string]: number }?, Cards: any?): { { [string]: any } }
	local out = {}
	for id, n in stacks or {} do
		local k = tonumber(n) or 0
		if type(id) == "string" and k > 0 then
			local c: { [string]: any } = HudMath.card(Content, id, Cards) :: any
			c.n = k
			table.insert(out, c)
		end
	end
	table.sort(out, function(a, b)
		local ra, rb = RANK[a.rarity] or 1, RANK[b.rarity] or 1
		if ra ~= rb then
			return ra > rb
		end
		return a.name < b.name
	end)
	return out
end

function HudMath.flockLine(Content: any, flock: { [string]: number }?, Cards: any?): string
	local list = {}
	for id, n in flock or {} do
		local k = tonumber(n) or 0
		if type(id) == "string" and k > 0 then
			table.insert(list, { name = HudMath.card(Content, id, Cards).name, n = k })
		end
	end
	if #list == 0 then
		return Content.Reveal.FlockNothing
	end
	table.sort(list, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		end
		return a.name < b.name
	end)
	local parts = {}
	for _, it in list do
		table.insert(parts, string.format(Content.Reveal.FlockLine, it.n, it.name))
	end
	return table.concat(parts, ", ")
end

function HudMath.revealTip(Content: any, turretId: string?): string?
	if type(turretId) ~= "string" then
		return nil
	end
	local tip = Content.Counters[HudMath.canon(turretId)]
	if type(tip) ~= "string" then
		return nil
	end
	return string.format(Content.Reveal.Counter, tip)
end

function HudMath.count(v: any): number
	if type(v) == "number" then
		return v
	elseif type(v) == "table" then
		return #v
	end
	return 0
end

function HudMath.recapLine(Content: any, crossed: number, poofed: number): string
	local R = Content.Recap
	if poofed <= 0 and crossed > 0 then
		return string.format(R.AllCrossed, crossed)
	end
	if poofed <= 0 then
		return R.NonePoofed
	end
	return string.format(R.Line, crossed, poofed)
end

function HudMath.leftLine(Content: any, alive: number): string
	if alive == 1 then
		return Content.Recap.OneLeft
	end
	return string.format(Content.Recap.Left, alive)
end

local POINT_KEYS: { [string]: string } = {
	poof = "Poof",
	pop = "Pop",
	multi = "MultiHit",
	wipe = "Wipe",
	cross = "Crossed",
	first = "FirstAcross",
	closeCall = "CloseCall",
	splat = "Splat",
	fullFlight = "FullFlight",
	finish = "Finished",
	turretFled = "TurretFled",
	showOff = "ShowOff",
	bounty = "BountyStar",
}

function HudMath.pointsText(Content: any, key: string?, n: number): string
	local k = key and POINT_KEYS[key]
	local t = k and Content.Pops[k]
	if type(t) == "string" then
		return string.format(t, n)
	end
	return "+" .. tostring(n)
end

function HudMath.lobbyText(Content: any, o: { [string]: any }): string
	local L = Content.Lobby
	if o.running then
		return string.format(L.MatchRunning, math.max(1, tonumber(o.round) or 1))
	end
	local missing = math.max(0, (tonumber(o.min) or 2) - (tonumber(o.players) or 0))
	if o.waiting or missing > 0 then
		missing = math.max(missing, 1)
		return if missing == 1 then L.Waiting else string.format(L.WaitingN, missing)
	end
	local nextId = tonumber(o.nextId) or 0
	if nextId ~= 0 and nextId == o.myId then
		return L.YouAreNext
	end
	if nextId ~= 0 and type(o.nextName) == "string" and o.nextName ~= "" then
		return string.format(L.NextTurret, o.nextName)
	end
	return L.FreeFly
end

function HudMath.objective(Content: any, o: { [string]: any }): string
	local kp = o.kitPhase
	if kp == "Results" then
		return Content.Kit.Results.PlayAgain
	end
	if kp ~= "Playing" then
		if o.waiting then
			return Content.Lobby.FreeFly
		end
		return if o.nextIsMe then Content.Lobby.YouAreNext else Content.Lobby.YouArePigeon
	end
	local st = o.state
	if st == "spectate" then
		return Content.Lobby.JoinNextMatch
	end
	local phase = o.phase
	if o.turret then
		if phase == "Draft" then
			return Content.Draft.TitleTurret
		end
		return Content.Intro.TurretLines[2]
	end
	if st == "out" then
		return Content.Hud.Out
	end
	if phase == "Draft" then
		return Content.Draft.TitlePigeon
	end
	if phase == "Reveal" then
		return Content.Hints.Reveal
	end
	if st == "crossed" then
		return Content.Hud.Safe
	end
	return Content.Hints.Goal
end

function HudMath.aimDir(yawDeg: number, pitchDeg: number): Vector3
	local y, p = math.rad(yawDeg), math.rad(pitchDeg)
	-- CFrame.fromOrientation(p, y, 0).LookVector
	return Vector3.new(-math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))
end

function HudMath.rayDistance(origin: Vector3, dir: Vector3, p: Vector3): number
	local d = if dir.Magnitude > 1e-6 then dir.Unit else Vector3.new(0, 0, -1)
	local v = p - origin
	local t = v:Dot(d)
	if t <= 0 then
		return v.Magnitude
	end
	return (v - d * t).Magnitude
end

function HudMath.cooldownFrac(readyAt: number, cooldown: number, now: number): number
	if cooldown <= 0 then
		return 1
	end
	local left = readyAt - now
	if left <= 0 then
		return 1
	end
	return math.clamp(1 - left / cooldown, 0, 1)
end

local ABILITY_WORD: { [string]: string } = {
	PoopBomb = "Poop",
	Invisibility = "Invisible",
	DecoyPigeon = "Decoy",
	SmokeCloud = "Smoke",
	MindSwap = "MindSwap",
	Blink = "Blink",
	ShowOff = "ShowOff",
	DiscoPigeon = "Disco",
	FlockShield = "FlockShield",
	CrateDisguise = "Crate",
	BulletTime = "SlowMo",
	Barrage = "Storm",
	SnowStorm = "Storm",
	MegaShell = "Mega",
	EmpPulse = "Emp",
	Lockdown = "Lockdown",
	Mortar = "Mortar",
	AirStrike = "AirStrike",
}
HudMath.ABILITY_WORD = ABILITY_WORD

function HudMath.abilityLabel(Content: any, id: string): string
	local k = ABILITY_WORD[id]
	local w = k and Content.Buttons and Content.Buttons[k]
	if type(w) == "string" then
		return w
	end
	local c = Content.Cards and Content.Cards[id] or Content.Upgrades and Content.Upgrades[id]
	return if c then string.upper(c.Name) else string.upper(id)
end

function HudMath.abilities(attrs: { [string]: any }, side: string?, wattrs: { [string]: any }?): { { [string]: any } }
	local out = {}
	local seen: { [string]: boolean } = {}
	local w = wattrs or {}
	local function add(id: string, left: number, max: number, untilT: number?)
		if seen[id] or #out >= 3 then
			return
		end
		seen[id] = true
		table.insert(out, {
			id = id,
			left = left,
			max = max,
			kind = ABILITY_WORD[id] or id,
			untilT = untilT or 0,
		})
	end
	if side == "turret" then
		local secs = tonumber(w.StormSecs or attrs.StormSecs) or 0
		if secs > 0 then
			add("Barrage", tonumber(w.StormLeft or attrs.StormLeft) or 0, 1, tonumber(w.StormUntil))
		end
	else
		local poopMax = tonumber(attrs.PoopMax) or 0
		if poopMax > 0 then
			add("PoopBomb", tonumber(attrs.PoopLeft) or 0, poopMax)
		end
		local invis = tonumber(attrs.InvisSecs) or 0
		if invis > 0 then
			add("Invisibility", tonumber(attrs.InvisLeft) or 0, 1, tonumber(attrs.InvisUntil))
		end
	end
	local list = attrs.Abilities
	if type(list) == "string" and list ~= "" then
		for id in string.gmatch(list, "[^,%s]+") do
			local left = tonumber(attrs["AbLeft_" .. id]) or 0
			local max = tonumber(attrs["AbMax_" .. id]) or math.max(left, 1)
			add(id, left, max, tonumber(attrs["AbUntil_" .. id]))
		end
	end
	for i, a in out do
		a.slot = i
	end
	return out
end

-- lobby shops (GDD §14) ------------------------------------------------------------------------------------------------
HudMath.KINDS = { "bird", "hat", "trail", "poof", "turret", "shell" }
HudMath.BOOTHS = {
	BirdCoop = { "bird" },
	HatRack = { "hat" },
	TrailStand = { "trail", "poof" },
	Armory = { "turret", "shell" },
}

function HudMath.boothKinds(booth: string?): { string }
	local k = booth and HudMath.BOOTHS[booth]
	return if k then k else HudMath.KINDS
end

function HudMath.itemRarity(item: { [string]: any }): string
	local r = item.rarity
	if type(r) == "number" or (type(r) == "string" and RANK[r]) then
		return HudMath.rarityName(r)
	end
	if type(item.pass) == "string" and item.pass ~= "" then
		return "Legendary"
	end
	local p = tonumber(item.price) or 0
	if p >= 10000 then
		return "Legendary"
	elseif p >= 2500 then
		return "Epic"
	elseif p >= 700 then
		return "Rare"
	end
	return "Common"
end

function HudMath.itemState(item: { [string]: any }, shop: { [string]: any }?, coins: number?, passes: { string }?): string
	if shop then
		local eq = shop.equipped
		if type(eq) == "table" and eq[item.kind] == item.id then
			return "equipped"
		end
		if type(shop.owned) == "table" and table.find(shop.owned, item.id) then
			return "owned"
		end
	end
	local pass = item.pass
	if type(pass) == "string" and pass ~= "" then
		if passes and table.find(passes, pass) then
			return "owned" -- the server grants pass items; until the next State, treat them as owned
		end
		return "pass"
	end
	if (tonumber(coins) or 0) >= (tonumber(item.price) or 0) then
		return "buy"
	end
	return "funds"
end

function HudMath.shopItems(catalog: { [string]: any }?, kinds: { string }): { { [string]: any } }
	local out = {}
	if catalog and type(catalog.shop) == "table" then
		for _, it in catalog.shop do
			if type(it) == "table" and table.find(kinds, it.kind) then
				table.insert(out, it)
			end
		end
	end
	table.sort(out, function(a, b)
		local pa = type(a.pass) == "string" and a.pass ~= ""
		local pb = type(b.pass) == "string" and b.pass ~= ""
		if pa ~= pb then
			return pb
		end
		local ka, kb = table.find(kinds, a.kind) or 0, table.find(kinds, b.kind) or 0
		if ka ~= kb then
			return ka < kb
		end
		local xa, xb = tonumber(a.price) or 0, tonumber(b.price) or 0
		if xa ~= xb then
			return xa < xb
		end
		return tostring(a.id) < tostring(b.id)
	end)
	return out
end

function HudMath.readyLine(Content: any, ready: number?, queued: number?): string
	local q = tonumber(queued) or 0
	if q <= 0 then
		return ""
	end
	return string.format(Content.Lobby.ReadyCount, math.clamp(tonumber(ready) or 0, 0, q), q)
end

function HudMath.viewAge(localAge: number, lag: number, catch: number): number
	local k = if catch <= 0 then 1 else math.clamp(localAge / catch, 0, 1)
	return localAge + math.max(0, lag) * k
end

function HudMath.edgeWeights(rel: Vector3): (number, number, number, number)
	-- rel: the turret in camera space (X right, Y up, -Z forward). Behind the camera = the bottom edge glows most.
	local x, y = rel.X, rel.Y
	local behind = rel.Z > 0
	local m = math.max(math.abs(x), math.abs(y), 1e-3)
	local nx, ny = x / m, y / m
	local l = math.clamp(-nx, 0, 1)
	local r = math.clamp(nx, 0, 1)
	local t = math.clamp(ny, 0, 1)
	local b = math.clamp(-ny, 0, 1)
	if behind then
		b = math.max(b, 0.8)
	end
	-- every edge glows a little, the turret's side glows most
	return 0.25 + 0.75 * l, 0.25 + 0.75 * r, 0.25 + 0.75 * t, 0.25 + 0.75 * b
end

return HudMath
