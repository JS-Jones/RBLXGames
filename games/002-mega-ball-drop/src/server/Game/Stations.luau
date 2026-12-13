--!strict
--[[
	Game/Stations rev 8: the AFK training stations (owner: gameplay-engineer; contract §1.8, gdd rev 8 §6).
	Layout.Stations[id] = { id, kind = "Run" (Speed) | "Lift" (Strength), pos }. "Jacks" (Jump) is removed: a Jacks
	station left in the world is refused ("bad").

	Stations.start(P, id): (ok, reason?)   the Train remote / TrainPrompt. Reasons: "bad" "occupied" "busy" (carrying: the stack is dropped)
	                                       PivotTo the Stand; Station / StationId.
	Stations.stop(P, why)                  Train(0), a pick-up, death, moving > Stations.Reach from the Stand (1 Hz)
	Stations.step(dt)                      XP each second: Formula.afkXp(top floor Y, Supersize) to the station's stat
	Stations.bindPrompts()                 connects every workspace.World.Gym TrainPrompt (attribute StationId)
	Stations.occupant(id): P?              Stations.reset()
	GameEvent Station { id, on }.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Layout = require(Shared.Layout)

local Stations = {}

local STAT = { Run = "speed", Lift = "strength" }
local occupied: { [number]: any } = {}
local checkAcc = 0
local bound = false

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

local function standOf(id: number): Vector3
	return Layout.Stations[id].pos + Vector3.new(0, Layout.RiderHeight, 0)
end

function Stations.occupant(id: number): any?
	return occupied[id]
end

function Stations.stop(p: any, _why: string)
	local id = p.station or 0
	if id <= 0 then
		return
	end
	p.station = 0
	if occupied[id] == p then
		occupied[id] = nil
	end
	setAttr(p, "Station", "")
	setAttr(p, "StationId", 0)
	Ctx.event(p.h, "Station", { id = id, on = false })
end

function Stations.start(p: any, id: number): (boolean, string?)
	if not p.ready then
		return false, "busy"
	end
	if id == 0 then
		Stations.stop(p, "remote")
		return true, nil
	end
	local st = Layout.Stations[id]
	if not st or STAT[st.kind] == nil then
		return false, "bad"
	end
	if p.station == id then
		return true, nil
	end
	local who = occupied[id]
	if who ~= nil and who ~= p and Ctx.players[who.h] == who then
		return false, "occupied"
	end
	if Ctx.sys.Tools.flying(p) then
		return false, "busy"
	end
	if p.deck > 0 or (p.slideDeck or 0) > 0 then
		return false, "busy"
	end
	if p.carry > 0 then
		-- owner 2026-12-13: hopping on a station while carrying drops the stack (no refusal)
		Ctx.sys.Trips.returnStack(p, "station")
	end
	Stations.stop(p, "switch")
	occupied[id] = p
	p.station = id
	p.stationAcc = 0
	local at = standOf(id)
	Ctx.sys.Players.pivot(p, CFrame.lookAt(at, at + Vector3.new(0, 0, -1))) -- every station faces north (the machine)
	setAttr(p, "Station", st.kind)
	setAttr(p, "StationId", id)
	Ctx.event(p.h, "Station", { id = id, on = true })
	return true, nil
end

function Stations.step(dt: number)
	checkAcc += dt
	local check = checkAcc >= 1
	if check then
		checkAcc = 0
	end
	for _, p in Ctx.order do
		local id = p.station or 0
		if id <= 0 then
			continue
		end
		if check and not p.h.fake then
			local hrp = Ctx.sys.Players.hrp(p)
			if hrp and (hrp.Position - standOf(id)).Magnitude > Config.Stations.Reach then
				Stations.stop(p, "moved")
				continue
			end
		end
		p.stationAcc += dt
		while p.stationAcc >= 1 - 1e-6 do
			p.stationAcc -= 1
			local d = Ctx.data(p.h)
			if not d then
				break
			end
			local top = Ctx.sys.Training.topFloor(p)
			local xp = Formula.afkXp(Config.Floors[top].Y, d.supersize or 0)
			Ctx.sys.Training.addXp(p, STAT[Layout.Stations[id].kind] or "speed", xp)
			p.afkSeconds = (p.afkSeconds or 0) + 1
			Ctx.sys.Goals.count(p, "afk", 1)
		end
	end
end

function Stations.bindPrompts()
	if bound then
		return
	end
	bound = true
	local world = workspace:FindFirstChild("World")
	local gym = world and world:FindFirstChild("Gym")
	if not gym then
		return
	end
	for _, inst in gym:GetDescendants() do
		if inst:IsA("ProximityPrompt") and inst.Name == "TrainPrompt" then
			local id = inst:GetAttribute("StationId") or tonumber(string.match(inst.Parent and inst.Parent.Name or "", "%d+") or "")
			if type(id) == "number" then
				inst.Triggered:Connect(function(plr: Player)
					local h = Ctx.Kit.Handles.of(plr)
					local p = h and Ctx.players[h]
					if p then
						local ok, why = Stations.start(p, id)
						if not ok and why == "occupied" then
							Ctx.toast(p.h, "Training.StationBusy")
						end
					end
				end)
			end
		end
	end
end

function Stations.reset()
	table.clear(occupied)
	checkAcc = 0
end

return Stations
