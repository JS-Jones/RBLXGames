--!strict
--[[
	Shared/Cards: PURE card data and rules (contract §7, GDD §8). Ids = Content.Cards / Content.Upgrades keys.
	Numbers come from Config.Cards; server-side Game/Draft applies the derived values.

	Cards.Defs: { [id]: Def }       Def = { id, side, rarity 1..4, max, m (1 = M1, 2 = M2), kind }
	Cards.pool(side, milestone): { Def }        defs of that side with m <= milestone
	Cards.odds(side, s, flock): { number }      C/R/E/L percentages (sum 100) after the per-round shift
	Cards.offer(rng, side, stacks, s, flock, n, milestone): { string }   n distinct eligible ids (fewer if not enough)
	Cards.canPick(id, stacks): boolean          Cards.add(stacks, id): stacks (a copy)
	Cards.offerSize(side, flock): number        pigeon: 4 when the flock is 1, else 3; turret 3
	Cards.startStacks(flock): stacks            { FeatherShield = 2 } (1 pigeon), 1 (2 pigeons), {} otherwise
	Cards.derive(side, stacks, flock): Derived  every derived field (pigeon or turret)
]]

local Config = require(script.Parent.Config)

export type Def = { id: string, side: string, rarity: number, max: number, m: number, kind: string }
export type Stacks = { [string]: number }
export type Derived = { [string]: number }

local Cards = {}

local C, R, E, L = 1, 2, 3, 4

local list: { Def } = {
	-- pigeon (M1)
	{ id = "SpeedFeathers", side = "pigeon", rarity = C, max = 5, m = 1, kind = "passive" },
	{ id = "FeatherShield", side = "pigeon", rarity = C, max = 3, m = 1, kind = "passive" },
	{ id = "PoopBomb", side = "pigeon", rarity = C, max = 3, m = 1, kind = "ability" },
	{ id = "DashPlus", side = "pigeon", rarity = R, max = 5, m = 1, kind = "passive" },
	{ id = "SmallerBird", side = "pigeon", rarity = R, max = 3, m = 1, kind = "passive" },
	{ id = "Invisibility", side = "pigeon", rarity = E, max = 3, m = 1, kind = "ability" },
	{ id = "SecondChance", side = "pigeon", rarity = L, max = 2, m = 1, kind = "perMatch" },
	-- turret (M1)
	{ id = "FasterReload", side = "turret", rarity = C, max = 6, m = 1, kind = "passive" },
	{ id = "BiggerShells", side = "turret", rarity = C, max = 4, m = 1, kind = "passive" },
	{ id = "FasterShot", side = "turret", rarity = C, max = 4, m = 1, kind = "passive" },
	{ id = "SplashShot", side = "turret", rarity = R, max = 4, m = 1, kind = "passive" },
	{ id = "RadarPing", side = "turret", rarity = R, max = 3, m = 1, kind = "passive" },
	{ id = "DoubleShot", side = "turret", rarity = E, max = 3, m = 1, kind = "passive" },
	{ id = "Barrage", side = "turret", rarity = L, max = 3, m = 1, kind = "ability" },
}

Cards.Defs = {} :: { [string]: Def }
for _, d in list do
	Cards.Defs[d.id] = d
end

function Cards.pool(side: string, milestone: number?): { Def }
	local out = {}
	for _, d in list do
		if d.side == side and d.m <= (milestone or 1) then
			table.insert(out, d)
		end
	end
	return out
end

function Cards.odds(_side: string, s: number, _flock: number): { number }
	local base, shift = Config.Cards.Odds, Config.Cards.OddsShift
	local o = {}
	for k = 1, 4 do
		o[k] = math.max(0, base[k] + shift[k] * math.max(0, s))
	end
	local sum = o[1] + o[2] + o[3] + o[4]
	for k = 1, 4 do
		o[k] = o[k] * 100 / sum
	end
	return o
end

function Cards.canPick(id: string, stacks: Stacks): boolean
	local d = Cards.Defs[id]
	return d ~= nil and (stacks[id] or 0) < d.max
end

function Cards.add(stacks: Stacks, id: string): Stacks
	local s = table.clone(stacks)
	local d = Cards.Defs[id]
	if d then
		s[id] = math.min(d.max, (s[id] or 0) + 1)
	end
	return s
end

function Cards.offerSize(side: string, flock: number): number
	if side == "pigeon" and flock <= 1 then
		return Config.Cards.LoneOffer
	end
	return Config.Cards.Offer
end

function Cards.startStacks(flock: number): Stacks
	local n = Config.Cards.StartShields[flock]
	return if n then { FeatherShield = n } else {}
end

local function roll(rng: Random, odds: { number }): number
	local r = rng:NextNumber() * 100
	for k = 1, 4 do
		r -= odds[k]
		if r < 0 then
			return k
		end
	end
	return 1
end

function Cards.offer(rng: Random, side: string, stacks: Stacks, s: number, flock: number, n: number, milestone: number?): { string }
	local odds = Cards.odds(side, s, flock)
	local byTier: { { Def } } = { {}, {}, {}, {} }
	for _, d in Cards.pool(side, milestone) do
		if Cards.canPick(d.id, stacks) then
			table.insert(byTier[d.rarity], d)
		end
	end
	local out: { string } = {}
	local taken: { [string]: boolean } = {}
	local function take(tier: number): boolean
		local cands = {}
		for _, d in byTier[tier] do
			if not taken[d.id] then
				table.insert(cands, d)
			end
		end
		if #cands == 0 then
			return false
		end
		local d = cands[rng:NextInteger(1, #cands)]
		taken[d.id] = true
		table.insert(out, d.id)
		return true
	end
	for _ = 1, n do
		local tier = roll(rng, odds)
		local ok = false
		for t = tier, 1, -1 do -- next lower tier first
			if take(t) then
				ok = true
				break
			end
		end
		if not ok then
			for t = tier + 1, 4 do -- then higher
				if take(t) then
					ok = true
					break
				end
			end
		end
		if not ok then
			break
		end
	end
	return out
end

function Cards.derive(side: string, stacks: Stacks, _flock: number): Derived
	local function n(id: string): number
		return stacks[id] or 0
	end
	if side == "pigeon" then
		local P = Config.Cards.Pigeon
		local dashPlus = n("DashPlus")
		local extraCharges = math.min(dashPlus, P.DashChargeMax - Config.Dash.Charges)
		local faster = dashPlus - extraCharges
		return {
			speedMult = 1 + P.SpeedStep * n("SpeedFeathers"),
			climbMult = 1 + P.ClimbStep * n("BiggerFlap"),
			shieldsPerRound = P.ShieldStep * n("FeatherShield"),
			poopUses = P.PoopStep * n("PoopBomb"),
			dashMax = Config.Dash.Charges + extraCharges,
			dashCooldown = math.max(P.DashCooldownMin, Config.Dash.Cooldown - P.DashCooldownStep * faster),
			scale = math.max(P.ScaleMin, P.ScaleStep ^ n("SmallerBird")),
			invisSecs = if n("Invisibility") > 0 then P.InvisBase + P.InvisStep * (n("Invisibility") - 1) else 0,
			secondChances = P.SecondChanceStep * n("SecondChance"),
		}
	end
	local T = Config.Cards.Turret
	return {
		cooldown = math.max(T.CooldownMin, Config.Turret.Cooldown - T.CooldownStep * n("FasterReload")),
		radius = math.min(T.RadiusMax, Config.Shell.Radius + T.RadiusStep * n("BiggerShells")),
		speed = math.min(T.SpeedMax, Config.Shell.Speed + T.SpeedStep * n("FasterShot")),
		splash = if n("SplashShot") > 0 then math.min(T.SplashMax, T.SplashBase + T.SplashStep * (n("SplashShot") - 1)) else 0,
		radarEvery = if n("RadarPing") > 0 then math.max(T.RadarMin, T.RadarBase - T.RadarStep * (n("RadarPing") - 1)) else 0,
		shots = math.min(T.ShotsMax, 1 + n("DoubleShot")),
		stormSecs = if n("Barrage") > 0 then math.min(T.StormMax, T.StormBase + T.StormStep * (n("Barrage") - 1)) else 0,
	}
end

return Cards
