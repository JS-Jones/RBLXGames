--!strict
--[[
	Game/Tools rev 10: the Flying Carpet (Auto-Pour removed, owner 2026-12-11) (owner: gameplay-engineer; contract-monetization §3-§5).
	The Speed and Jump Coils live in Players.applyWalk / Players.walkSpeed (Robux.toolOn; rev 8: no Super Jump).

	Tools.carpet(P, floor, where?): { ok, reason? }   the Carpet remote. Reasons: "pass" "bad" "locked" "where" "busy"
	        "cooldown" "empty". `where` ("pile" | "ground") is for fakes only (no HRP). Owner patch 3: real players
	        launch from ANY grounded spot (Humanoid.FloorMaterial ~= Air; else "where"). Refused on a rail / deck,
	        on the slide, at a station, mid-flight, or while their balls fall. With no balls it picks the stack up
	        first (anywhere). Sets CarpetT0 / CarpetTo / CarpetFrom / CarpetDest; GameEvent Carpet.
	Tools.step(dt)      at CarpetT0 + Tools.CarpetTime: pivot onto the rail end, tripMaxY, climbed = max(climbed + gain,
	                    deck Y), Strength XP once (strengthXp(gain, baseCarry) x Supersize bonus; no Speed XP), then
	                    Trips.enterDeck. GameEvent CarpetLanded { floor }.
	Tools.flying(P): boolean     Tools.clear(P) (death / respawn / leave)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Layout = require(Shared.Layout)

local Tools = {}

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

function Tools.flying(p: any): boolean
	return p ~= nil and p.carpetT0 ~= nil
end

function Tools.clear(p: any)
	if p.carpetT0 ~= nil then
		p.carpetT0 = nil
		setAttr(p, "CarpetT0", 0)
	end
end

-- owner patch 3: the carpet launches from ANY grounded spot (fakes: where = "pile" | "ground"; nil = not located)
local function located(p: any, where: string?): (string?, Vector3?)
	if p.h.fake then
		if where == "pile" then
			return "pile", Layout.Pile.Home
		elseif where == "ground" then
			return "ground", Vector3.new(30, Layout.RiderHeight, 60)
		end
		return nil, nil
	end
	local hrp = Ctx.sys.Players.hrp(p)
	local hum = p.char and p.char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		return nil, nil
	end
	-- grounded: the Humanoid stands on something, or there is ground within 6 studs below the HRP (a raycast that
	-- ignores the character; robust to a FloorMaterial that lags a frame)
	local pos = hrp.Position
	if hum.FloorMaterial ~= Enum.Material.Air then
		return "ground", pos
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { p.char }
	if workspace:Raycast(pos, Vector3.new(0, -6, 0), rp) then
		return "ground", pos
	end
	return "air", pos -- mid-jump or falling: not grounded
end

-- free = the tutorial's taste of the top (Tools.taste): no pass needed and the floor need not be owned
function Tools.carpet(p: any, floor: number, where: string?, free: boolean?): { [string]: any }
	if not p.ready then
		return { ok = false, reason = "busy" }
	end
	if not free and not Ctx.sys.Robux.owns(p, "FlyingCarpet") then
		return { ok = false, reason = "pass" }
	end
	if type(floor) ~= "number" or floor % 1 ~= 0 or not Config.Floors[floor] then
		return { ok = false, reason = "bad" }
	end
	if not free and floor > Ctx.sys.Floors.owned(p) then
		return { ok = false, reason = "locked" }
	end
	if Tools.flying(p) or (p.slideDeck or 0) > 0 or (p.station or 0) > 0 or p.deck > 0
		or Ctx.sys.Trips.openDrops(p) then
		return { ok = false, reason = "busy" }
	end
	local now = Ctx.now()
	if now - (p.carpetLast or -math.huge) < Config.Tools.CarpetCooldown then
		return { ok = false, reason = "cooldown" }
	end
	local at, pos = located(p, where)
	if not at or not pos then
		return { ok = false, reason = "where" }
	end
	if at == "air" then
		return { ok = false, reason = "where" }
	end
	if p.carry <= 0 then
		-- empty-handed anywhere: the carpet swoops by the Pile for your stack (owner patch 3)
		Ctx.sys.Trips.pickUp(p, pos.Y)
		if p.carry <= 0 then
			return { ok = false, reason = "empty" }
		end
	else
		-- the climb so far counts up to where the carpet starts
		Ctx.sys.Trips.sample(p, pos.Y)
	end
	local side = if pos.X < 0 then -1 else 1
	local R = Config.Rail
	local x0 = if side < 0 then R.XMin else R.XMax
	local dest = Layout.railPos(floor, x0)
	p.carpetT0 = now
	p.carpetTo = floor
	p.carpetX = x0
	p.carpetFrom = pos
	p.carpetDest = dest
	p.carpetLast = now
	setAttr(p, "CarpetTo", floor)
	setAttr(p, "CarpetFrom", pos)
	setAttr(p, "CarpetDest", dest)
	setAttr(p, "CarpetT0", now)
	Ctx.event(p.h, "Carpet", { to = floor, t0 = now })
	Ctx.dirty(p)
	return { ok = true }
end

-- owner 2026-12-17: the tutorial's free ride to the top floor for ONE drop (guide step "taste"). The TasteTop remote.
function Tools.taste(p: any, where: string?): { [string]: any }
	local d = p.ready and Ctx.data(p.h)
	if not d or Ctx.sys.Guide.of(p.h) ~= "taste" or d.topTaste == true then
		return { ok = false, reason = "bad" }
	end
	local floor = Config.Tutorial.TasteFloor
	p.tasteFloor = floor
	local r = Tools.carpet(p, floor, where, true)
	if not r.ok then
		p.tasteFloor = nil
		return r
	end
	p.tutTrip = false -- the taste drop is not a scripted tutorial trip (no forced jackpot)
	return r
end

local function land(p: any)
	local floor, dest = p.carpetTo, p.carpetDest
	Tools.clear(p)
	local look = Vector3.new(dest.X, dest.Y, Layout.Board.Z)
	Ctx.sys.Players.pivot(p, if (look - dest).Magnitude > 0.1 then CFrame.lookAt(dest, look) else CFrame.new(dest))
	if p.carry <= 0 then
		Ctx.sys.Trips.home(p, "carpet")
		return
	end
	local deckY = Config.Floors[floor].Y
	local gain = math.max(0, deckY - p.tripMaxY)
	p.tripMaxY = math.max(p.tripMaxY, deckY)
	p.climbed = math.max(p.climbed + gain, deckY)
	if gain > 0 and not p.tasteFloor then -- the free taste ride gives no climb XP
		local d = Ctx.data(p.h)
		local mult = Formula.bonus(if d then d.supersize or 0 else 0)
		Ctx.sys.Training.addXp(p, "strength", Formula.strengthXp(gain, p.baseCarry or p.carry) * mult)
	end
	local ok, reason = Ctx.sys.Trips.enterDeck(p, floor, p.carpetX)
	if not ok then
		Ctx.err("carpet landing: " .. tostring(reason))
		Ctx.sys.Trips.returnStack(p, "carpet")
		local home = Layout.Pile.Home
		Ctx.sys.Players.pivot(p, CFrame.new(home))
	end
	Ctx.event(p.h, "CarpetLanded", { floor = floor })
end

function Tools.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if p.ready and p.carpetT0 ~= nil and now - p.carpetT0 >= Config.Tools.CarpetTime then
			land(p)
		end
	end
end

return Tools
