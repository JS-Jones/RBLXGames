--!strict
--[[
	UI/FullMath: PURE helpers for FULL DELIVERY on the HUD (decision 42; server: Game/Full). No services, no Instances.
	A letter delivered in a town + goods that town buys sold there on the same visit (either order, within
	Config.Full.Window s, at least MinWeight weight) = the letter's postage and tip x2. The client mirrors the visit
	only to TELL the player what to do next; the server alone decides and pays (GameEvent fullDelivery).

	FullMath.area(pos, towns, margin): string?    the town whose area (Safe Roof radius + margin) holds pos;
	                                              towns = { { id, center: Vector3, safe: number } }
	FullMath.newVisit(town): Visit                Visit = { town, letters = { { uid, t, paid } }, sales = { { t, w } } }
	FullMath.weight(v, t, window): number         weight sold within `window` s of t
	FullMath.state(s): "sell" | "mail" | nil      what finishes a FULL DELIVERY here right now:
	    s = { visit, now, window, minWeight, tubeTowns: { string }, sellable: boolean (you carry goods visit.town buys) }
	    "sell": a letter delivered here (unpaid, in the window) and you carry goods this town buys
	    "mail": enough sold here in the window and a letter in your tube goes here
	FullMath.match(tubeTowns, cargoGoods, wants): string?   a tube letter's town that buys something you carry
	                                              (the SAME TOWN: x2! chip); wants(town) -> { good }
	FullMath.stock(s): { good, town }?            the objective "FILL Crusts FOR Millwhistle!": you're in town `here`,
	    a tube letter's town buys what `here` makes, you carry none of the goods that town buys, and the bag has room.
	    s = { here, tubeTowns, cargoGoods, makes: (town) -> good?, wants: (town) -> { good }, room }
	FullMath.style(n): Style                 how big the n-th FULL DELIVERY of the session plays, so it stays a treat:
	    1-3 the whole show; 4-8 shorter (no confetti or fanfare); 9+ a quick stamp that still counts the coins.
	    Style = { slam, hold, scale, confetti, shake, fanfare, flash }
]]

local FullMath = {}

export type Visit = { town: string, letters: { { uid: any, t: number, paid: boolean } }, sales: { { t: number, w: number } } }

function FullMath.area(pos: Vector3, towns: { { id: string, center: Vector3, safe: number } }, margin: number): string?
	for _, t in towns do
		local r = t.safe + margin
		local dx, dz = pos.X - t.center.X, pos.Z - t.center.Z
		if dx * dx + dz * dz <= r * r then
			return t.id
		end
	end
	return nil
end

function FullMath.newVisit(town: string): Visit
	return { town = town, letters = {}, sales = {} }
end

function FullMath.weight(v: Visit, t: number, window: number): number
	local w = 0
	for _, s in v.sales do
		if math.abs(s.t - t) <= window then
			w += s.w
		end
	end
	return w
end

function FullMath.state(s: { [string]: any }): string?
	local v = s.visit :: Visit?
	if not v then
		return nil
	end
	local now, window = tonumber(s.now) or 0, tonumber(s.window) or 60
	if s.sellable then
		for _, l in v.letters do
			if not l.paid and now - l.t <= window then
				return "sell"
			end
		end
	end
	if FullMath.weight(v, now, window) >= (tonumber(s.minWeight) or 1) then
		for _, t in s.tubeTowns or {} do
			if t == v.town then
				return "mail"
			end
		end
	end
	return nil
end

local function buys(wants: (string) -> { string }, town: string, g: string): boolean
	local ok, list = pcall(wants, town)
	return ok and type(list) == "table" and table.find(list, g) ~= nil
end

function FullMath.match(tubeTowns: { string }, cargoGoods: { string }, wants: (string) -> { string }): string?
	for _, t in tubeTowns do
		for _, g in cargoGoods do
			if buys(wants, t, g) then
				return t
			end
		end
	end
	return nil
end

function FullMath.stock(s: { [string]: any }): { good: string, town: string }?
	local here = s.here
	if type(here) ~= "string" or (tonumber(s.room) or 0) < 1 then
		return nil
	end
	local okM, good = pcall(s.makes, here)
	if not okM or type(good) ~= "string" then
		return nil
	end
	for _, t in s.tubeTowns or {} do
		if t ~= here and buys(s.wants, t, good) then
			local have = false
			for _, g in s.cargoGoods or {} do
				if buys(s.wants, t, g) then
					have = true
				end
			end
			if not have then
				return { good = good, town = t }
			end
		end
	end
	return nil
end

export type Style = { slam: number, hold: number, scale: number, confetti: number, shake: number, fanfare: boolean, flash: boolean }

function FullMath.style(n: number): Style
	if n <= 3 then
		return { slam = 2.6, hold = 2.4, scale = 1, confetti = 60, shake = 0.7, fanfare = true, flash = true }
	elseif n <= 8 then
		return { slam = 1.8, hold = 1.5, scale = 0.9, confetti = 0, shake = 0.4, fanfare = false, flash = true }
	end
	return { slam = 1.4, hold = 1.0, scale = 0.75, confetti = 0, shake = 0, fanfare = false, flash = false }
end

return FullMath
