--!strict
--[[
	HudMath: PURE client helpers (no services, no Instances, no LocalPlayer). QA requires it on a headless server.

	HudMath.secs(endsAt, now): number                     whole seconds left (ceil, >= 0)
	HudMath.actionContext(c): "Rescue" | "Crank" | nil    the ACTION label the client PREDICTS (the server decides):
		c = { nearLatch: boolean, binCount: number, nozzleDown: boolean, nearCrank: boolean, gloveIdle: boolean,
		      gateOk: boolean }   priority Rescue > Crank (GDD §4)
	HudMath.tellKind(attack): "white" | "red" | "orange" | "blue" | nil      NozzleRig.SetTell colour per attack
	HudMath.tellTime(attack, theme, config?): number      the tell length (Config.Attacks[a].tell, else Theme)
	HudMath.pose(state, attack): string                   the NozzleRig pose for a server state
	HudMath.punchArea(attack): (range, degrees)?          the floor fan drawn under a tell (GDD §5.2)
	HudMath.suctionRange(size, scaling?): number          14 / 20 / 26 (GDD §10.1) x scaling
	HudMath.smooth(dt, rate): number                      frame-rate independent lerp alpha (1 - e^(-rate dt))
	HudMath.binSlot(i, bin): CFrame                       slot i (1..8) inside the bin, relative to bin.center:
		6 on a ring of radius 0.5 x bin radius, > 6 a second layer; bin = { radius, length }
	HudMath.teamRows(list, now, myId): { row }            list = { { id, name, inRound, binned, binEndsAt, out } }
		-> rows { id, name, status = "free" | "binned" | "out", secs, you } (in-round only; you first, then by name)
	HudMath.steerDir(moveX: number, button: number): number   -1 / 0 / 1 (buttons win over the stick)
]]

local HudMath = {}

function HudMath.secs(endsAt: any, now: number): number
	local e = tonumber(endsAt)
	if not e then
		return 0
	end
	return math.max(0, math.ceil(e - now))
end

function HudMath.actionContext(c: { [string]: any }): string?
	if c.nearLatch and (tonumber(c.binCount) or 0) > 0 and not c.nozzleDown then
		return "Rescue"
	end
	if c.nearCrank and c.gloveIdle and c.gateOk ~= false then
		return "Crank"
	end
	return nil
end

local TELL = { Jab = "white", Haymaker = "red", Uppercut = "orange", Suction = "blue", Sweep = "blue", Charge = "red" }
function HudMath.tellKind(attack: any): string?
	return TELL[tostring(attack)]
end

function HudMath.tellTime(attack: any, theme: any, config: any?): number
	local spec = config and config.Attacks and config.Attacks[tostring(attack)]
	if spec and tonumber(spec.tell) then
		return tonumber(spec.tell) :: number
	end
	local t = theme and theme.Nozzle and theme.Nozzle.Tell and theme.Nozzle.Tell[tostring(attack)]
	return (t and tonumber(t.Time)) or 0.6
end

local STATE_POSE = {
	PATROL = "Crawl",
	HUNT = "Gallop",
	PROWL = "Crawl",
	GASSED = "Gassed",
	SNIFF = "Sniff",
	BELL = "Flex",
	KNOCKED_DOWN = "KnockedDown",
	FLEX = "Victory",
	HOP = "Gallop",
}
local WINDUP_POSE = { Suction = "Suction", Sweep = "Sweep", Charge = "Gallop", DustStorm = "Flex" }
local ATTACK_POSE = {
	Jab = "Jab",
	Haymaker = "Haymaker",
	Uppercut = "Uppercut",
	Suction = "Suction",
	Sweep = "Sweep",
	Charge = "Gallop",
	DustStorm = "Flex",
}

function HudMath.pose(state: any, attack: any): string
	local s, a = tostring(state), tostring(attack)
	if s == "WINDUP" then
		return WINDUP_POSE[a] or "RearUp"
	elseif s == "ATTACK" then
		return ATTACK_POSE[a] or "Jab"
	end
	return STATE_POSE[s] or "Crawl"
end

local AREAS = { Jab = { 9, 60 }, Haymaker = { 12, 90 }, Uppercut = { 8, 70 } }
function HudMath.punchArea(attack: any): (number?, number?)
	local a = AREAS[tostring(attack)]
	if a then
		return a[1], a[2]
	end
	return nil, nil
end

local RANGE = { Normal = 14, Small = 20, Tiny = 26 }
function HudMath.suctionRange(size: any, scaling: number?): number
	return (RANGE[tostring(size)] or 14) * (scaling or 1)
end

function HudMath.smooth(dt: number, rate: number): number
	return 1 - math.exp(-math.max(0, dt) * rate)
end

function HudMath.binSlot(i: number, bin: { [string]: any }): CFrame
	local radius = tonumber(bin.radius) or 2.1
	local length = tonumber(bin.length) or 6
	local k = ((i - 1) % 6)
	local layer = if i > 6 then 1 else 0
	local ang = (k / 6) * math.pi * 2 + layer * (math.pi / 6)
	local r = radius * 0.5
	local z = if layer == 0 then -length * 0.12 else length * 0.22
	return CFrame.new(math.cos(ang) * r, math.sin(ang) * r * 0.8, z)
end

function HudMath.teamRows(list: { { [string]: any } }, now: number, myId: number?): { { [string]: any } }
	local rows = {}
	for _, p in list do
		if p.inRound then
			local status = if p.out then "out" elseif p.binned then "binned" else "free"
			table.insert(rows, {
				id = p.id,
				name = tostring(p.name or ""),
				status = status,
				secs = if status == "binned" then HudMath.secs(p.binEndsAt, now) else 0,
				you = myId ~= nil and p.id == myId,
			})
		end
	end
	table.sort(rows, function(a, b)
		if a.you ~= b.you then
			return a.you == true
		end
		return a.name < b.name
	end)
	return rows
end

function HudMath.steerDir(moveX: number, button: number): number
	if button ~= 0 then
		return if button > 0 then 1 else -1
	end
	if moveX > 0.35 then
		return 1
	elseif moveX < -0.35 then
		return -1
	end
	return 0
end

return HudMath
