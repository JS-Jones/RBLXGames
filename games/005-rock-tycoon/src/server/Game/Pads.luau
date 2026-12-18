--!strict
--[[
	Game/Pads: the tycoon buttons (owner: gameplay-engineer; contract §2.1, §2.2).
	Pads.visible(P): { string }          Config.Pads order (Formula.visibleList)
	Pads.buy(P, id, via): (ok, reason?)  via "step" | "click" | "test". Reasons: loading, bad, owned, locked, far,
	                                     limited, funds, paused. Spend + mark owned happen with no yield in between.
	Pads.refresh(P)                      spawn newly visible pads (World.spawnPad), drop bought / hidden ones
	Pads.step(dt)                        10 Hz step-on check: a pad ARMS only once the HRP has been outside its disc
	Pads.onJoin(P)                       rebuild every owned pad's thing (no animation) and the visible pads
	Pads.inside(P, id): boolean
	Pads.bindPrompts()                   the pads' BuyPrompt (server Triggered) -> Pads.onPrompt
	Pads.onPrompt(P, prompt): (ok, reason?)   the prompt handler: PadId from the prompt's ancestors -> Pads.buy(click)
	                                     (the altar opens the Rebirth card). A click that fails for funds runs Kit
	                                     Offers.cantAfford(h, "pad:<id>") (guardrailed; never on a step).
	The Rebirth altar (id "rebirth", Anchors.Pads.rebirth) shows once area5 is owned; a step sends RebirthCard.
	Standing on a pad you couldn't afford buys it as soon as the cash arrives (QA m-8).
]]

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Pads = {}

local shown: { [string]: boolean } = {}
local acc = 0

local function drops(P: any): number
	local g = Ctx.data(P.h)
	return g and g.stats.drops or 0
end

function Pads.visible(P: any): { string }
	local g = Ctx.data(P.h)
	if not g then
		return {}
	end
	return Formula.visibleList(g.pads, drops(P))
end

-- the Rebirth altar pad: shown once the Elemental Altar is owned; a step opens the confirm card, never buys
local ALTAR = "rebirth"
local function altarOn(P: any): boolean
	local g = Ctx.data(P.h)
	return g ~= nil and g.pads.area5 == true
end

function Pads.spot(id: string): Vector3?
	local cf = Anchors.Pads[id]
	return cf and cf.Position
end

function Pads.inside(P: any, id: string): boolean
	local p = Ctx.pos(P)
	local s = Pads.spot(id)
	if not (p and s) then
		return false
	end
	local flat = Vector3.new(p.X - s.X, 0, p.Z - s.Z).Magnitude
	local dy = p.Y - s.Y
	return flat <= Config.Pad.Radius and dy >= -2 and dy <= Config.Pad.Height
end

function Pads.refresh(P: any)
	local list = Pads.visible(P)
	if altarOn(P) then
		table.insert(list, ALTAR)
	end
	local want = {}
	for _, id in list do
		want[id] = true
	end
	-- remove bought / hidden pads FIRST, so a chain's next pad never spawns on top of the old one
	for id in shown do
		if not want[id] then
			shown[id] = nil
			P.padArmed[id] = nil
			P.padFail[id] = nil
			Ctx.world("removePad", id)
		end
	end
	for _, id in list do
		if not shown[id] then
			shown[id] = true
			-- a pad that appears under you never buys itself: it arms only after you step off
			P.padArmed[id] = not Pads.inside(P, id)
			local m = Ctx.world("spawnPad", id)
			local def = Config.PadById[id]
			if typeof(m) == "Instance" and def then
				m:SetAttribute("PadId", id)
				m:SetAttribute("Price", def.price)
				m:SetAttribute("Chain", def.chain)
			end
		end
	end
end

local function rate(P: any): boolean
	local now = Ctx.now()
	local list = P.buys
	while #list > 0 and now - list[1] >= 1 do
		table.remove(list, 1)
	end
	if #list >= Config.Pad.PerSec then
		return false
	end
	table.insert(list, now)
	return true
end

function Pads.buy(P: any, id: string, via: string): (boolean, string?)
	local h = P.h
	if not P.ready or not Kit.Store.isLoaded(h) then
		return false, "loading"
	end
	local def = type(id) == "string" and Config.PadById[id]
	if not def then
		return false, "bad"
	end
	local g = Ctx.data(h)
	if not g then
		return false, "loading"
	end
	if g.pads[id] then
		return false, "owned"
	end
	if not Formula.visible(g.pads, id, g.stats.drops) then
		return false, "locked"
	end
	local p = Ctx.pos(P)
	local s = Pads.spot(id)
	if via ~= "test" then
		if not (p and s) or (p - s).Magnitude > Config.Pad.Reach then
			return false, "far"
		end
		if Ctx.sys.Players.paused(P) then
			return false, "paused"
		end
	end
	if not rate(P) then
		return false, "limited"
	end
	if not Kit.Currency.spend(h, def.price) then
		Ctx.event(h, "PadDenied", { id = id, reason = "funds", need = def.price - Kit.Currency.balance(h) })
		if via == "click" then
			-- your own click only (never by walking): the guardrailed can't-afford offer (Kit Offers)
			if Config.Monetization.Enabled then
				pcall(Kit.Offers.cantAfford, h, "pad:" .. id)
			end
		end
		return false, "funds"
	end
	-- no yield between the spend and the mark
	g.pads[id] = true
	g.stats.pads += 1
	Kit.count(h, "pads", 1)
	Ctx.saveSoon(P)
	Ctx.sys.Players.rederive(P)
	Ctx.world("applyPad", id, true)
	local e = def.effect
	if e.rows or e.type or e.bins or e.boost or e.pegRate then
		Ctx.sys.Board.apply(P, true)
	end
	if e.furnace or e.smelt or e.producer then
		Ctx.sys.Factory.onPad(P)
	end
	if e.area then
		Ctx.event(h, "AreaOpened", { area = e.area })
	end
	if e.autobelt then
		-- the Cliff Belt starts OFF (the manual drop stays the default); AUTO is the player's saved choice
		Ctx.ws("AutoDrop", g.autoDrop == true)
	end
	if id == Config.Pads[#Config.Pads].id or e.area == "elemental" then
		Ctx.dirty(P)
	end
	Ctx.event(h, "PadBought", { id = id, price = def.price })
	Pads.refresh(P)
	Ctx.dirty(P)
	return true, nil
end

function Pads.onJoin(P: any)
	table.clear(shown)
	local g = Ctx.data(P.h)
	if g then
		for _, def in Config.Pads do
			if g.pads[def.id] then
				Ctx.world("applyPad", def.id, false)
			end
		end
	end
	Pads.refresh(P)
end

function Pads.step(dt: number)
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	for id in shown do
		local inside = Pads.inside(P, id)
		if not inside then
			P.padArmed[id] = true
			P.padIn[id] = nil
			P.padFail[id] = nil
		elseif P.padArmed[id] and not P.padIn[id] and id == ALTAR then
			P.padIn[id] = true
			Ctx.sys.Rebirth.card(P)
		elseif P.padArmed[id] and not P.padIn[id] then
			P.padIn[id] = true -- one attempt per entry
			local ok, why = Pads.buy(P, id, "step")
			if not ok and why ~= "funds" then
				Ctx.event(P.h, "PadDenied", { id = id, reason = why })
			end
			P.padFail[id] = not ok and why == "funds"
		elseif P.padFail[id] and Config.PadById[id] and Kit.Currency.balance(P.h) >= Config.PadById[id].price then
			-- QA m-8: still standing on it when the cash arrives: buy it now
			P.padFail[id] = nil
			Pads.buy(P, id, "step")
		end
	end
end

-- QA M-3 / M1 gate #8: the "Buy" ProximityPrompt (accessibility, mobile) runs the same validated purchase path.
-- Pads.onPrompt(P, prompt) is that handler (tests call it with a prompt inside a spawned pad).
function Pads.onPrompt(P: any, prompt: Instance): (boolean, string?)
	if prompt.Name ~= "BuyPrompt" then
		return false, "bad"
	end
	local node: Instance? = prompt
	local id: any = nil
	while node and not id do
		id = node:GetAttribute("PadId")
		node = node.Parent
	end
	if type(id) ~= "string" then
		return false, "bad"
	end
	if id == ALTAR then
		if altarOn(P) then
			Ctx.sys.Rebirth.card(P)
			return true, nil
		end
		Ctx.toast(P.h, "Rebirth.Locked")
		return false, "locked"
	end
	local ok, why = Pads.buy(P, id, "click")
	if not ok and why ~= "funds" then
		Ctx.event(P.h, "PadDenied", { id = id, reason = why })
	end
	return ok, why
end

function Pads.bindPrompts()
	local PPS = game:GetService("ProximityPromptService")
	PPS.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local h = Kit.Handles.of(player)
		local P = h and Ctx.players[h]
		if P and P.ready then
			Pads.onPrompt(P, prompt)
		end
	end)
end

function Pads.reset()
	table.clear(shown)
	acc = 0
end

return Pads
