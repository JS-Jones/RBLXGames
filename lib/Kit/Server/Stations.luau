--!strict
--[[
	Kit.Server.Stations (Kit v2): AFK training stations (treadmill, bench, anything you stand at for a reward per
	rep). Server-paced: the client only asks to start and stop. Generalised from game 002's Stations.

	Stations.Start({ kinds = { [kind] = { every = 1, reward = fn(h, id, reps) } }, reach = 3, canStart = fn(h, id) -> string? })
		reward runs every `every` s while the player stays on the station (the game grants XP, coins, ...).
		canStart: a reason string refuses (e.g. "carrying"); nil allows.
	Stations.register(id, { kind, stand: BasePart | CFrame })   a station; the player is PivotTo'd to the stand's top
	Stations.bindFolder(folder)   registers every descendant with attribute KitStation = id and KitStationKind = kind
	                              (Lib.Kit.World.Station builds them). A ProximityPrompt under it starts the station.
	Stations.start(h, id): (boolean, reason?)   reasons "bad" "occupied" (or canStart's)
	Stations.stop(h, why?)        also on leave, death, and moving more than `reach` studs from the stand (1 Hz)
	Stations.step(dt)   Stations.occupant(id): Handle?   Stations.of(h): string?   Stations.reps(h): number
	KitAction "Train"(id | "") starts (id) or stops ("").  Attribute KitStation = id ("" = none).
	KitEvent Station { id, on, kind }; Hooks "StationRep"(h, id, kind, reps).
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Handles = require(script.Parent.Handles)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)

type Handle = Handles.Handle
type Map = { [string]: any }

local Stations = {}

local S: Map = { kinds = {}, reach = 3 }
local enabled = false
local defs: { [string]: { kind: string, stand: any } } = {}
local occ: { [string]: Handle } = {}
local at: { [number]: { id: string, acc: number, reps: number } } = {}
local checkAcc = 0

function Stations.enabled(): boolean
	return enabled
end

function Stations.register(id: string, def: { kind: string, stand: any })
	defs[id] = { kind = def.kind, stand = def.stand }
end

local function standCFrame(stand: any): CFrame?
	if typeof(stand) == "CFrame" then
		return stand
	elseif typeof(stand) == "Instance" and stand:IsA("BasePart") then
		return stand.CFrame * CFrame.new(0, stand.Size.Y / 2 + 3, 0)
	end
	return nil
end

function Stations.occupant(id: string): Handle?
	return occ[id]
end

function Stations.of(h: Handle): string?
	local a = at[h.id]
	return a and a.id
end

function Stations.reps(h: Handle): number
	local a = at[h.id]
	return if a then a.reps else 0
end

function Stations.stop(h: Handle, why: string?)
	local a = at[h.id]
	if not a then
		return
	end
	at[h.id] = nil
	if occ[a.id] == h then
		occ[a.id] = nil
	end
	Handles.setAttr(h, "KitStation", "")
	Net.send(h, "Station", { id = a.id, on = false, why = why })
end

function Stations.start(h: Handle, id: string): (boolean, string?)
	local def = defs[id]
	if not def or not (S.kinds or {})[def.kind] then
		return false, "bad"
	end
	local cur = occ[id]
	if cur and cur ~= h and cur.present then
		return false, "occupied"
	end
	if S.canStart then
		local ok, why = pcall(S.canStart, h, id)
		if ok and type(why) == "string" then
			return false, why
		end
	end
	if at[h.id] and at[h.id].id ~= id then
		Stations.stop(h, "switch")
	end
	occ[id] = h
	at[h.id] = { id = id, acc = 0, reps = 0 }
	Handles.setAttr(h, "KitStation", id)
	local cf = standCFrame(def.stand)
	local char = Handles.character(h)
	if cf and char then
		char:PivotTo(cf)
	end
	Net.send(h, "Station", { id = id, on = true, kind = def.kind })
	return true, nil
end

local function farAway(h: Handle, id: string): boolean
	local char = Handles.character(h)
	local cf = standCFrame(defs[id] and defs[id].stand)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (cf and root and root:IsA("BasePart")) then
		return false
	end
	local d = Vector3.new(root.Position.X - cf.X, 0, root.Position.Z - cf.Z).Magnitude
	return d > (S.reach or 3) + 1.5
end

function Stations.step(dt: number)
	checkAcc += dt
	local check = checkAcc >= 1
	if check then
		checkAcc = 0
	end
	for hid, a in at do
		local h = Handles.get(hid)
		if not h or not h.present then
			at[hid] = nil
			if occ[a.id] and occ[a.id].id == hid then
				occ[a.id] = nil
			end
		elseif check and farAway(h, a.id) then
			Stations.stop(h, "moved")
		else
			local def = defs[a.id]
			local k = def and (S.kinds or {})[def.kind]
			if k then
				a.acc += dt
				local every = k.every or 1
				while a.acc >= every do
					a.acc -= every
					a.reps += 1
					if k.reward then
						local ok, err = pcall(k.reward, h, a.id, a.reps)
						if not ok then
							warn("[Kit.Stations] reward: " .. tostring(err))
						end
					end
					Hooks.fire("StationRep", h, a.id, def.kind, a.reps)
				end
			end
		end
	end
end

function Stations.bindFolder(folder: Instance)
	for _, d in folder:GetDescendants() do
		local id = d:GetAttribute("KitStation")
		local kind = d:GetAttribute("KitStationKind")
		if type(id) == "string" and type(kind) == "string" and not d:IsA("ProximityPrompt") then
			local stand = d
			if d:IsA("Model") then
				stand = d:FindFirstChild("Stand") or d.PrimaryPart or d
			end
			Stations.register(id, { kind = kind, stand = if stand:IsA("BasePart") then stand else nil })
		end
	end
end

function Stations.reset()
	for _, h in Handles.all() do
		Stations.stop(h, "reset")
	end
	table.clear(occ)
	table.clear(at)
	checkAcc = 0
end

function Stations.Start(settings: Map, opts: Map?)
	enabled = true
	for k, v in settings do
		S[k] = v
	end
	Net.action("Train", { args = { { t = "str", len = 64 } }, perSec = 2, burst = 4 }, function(h, id)
		if id == "" then
			Stations.stop(h, "client")
			return true, nil
		end
		return Stations.start(h, id)
	end)
	Hooks.on("Leave", function(h: Handle)
		Stations.stop(h, "leave")
	end)
	Hooks.on("Character", function(h: Handle, char: Model)
		Stations.stop(h, "respawn")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Died:Connect(function()
				Stations.stop(h, "death")
			end)
		end
	end)
	if opts and opts.manual then
		return
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local id = prompt:GetAttribute("KitStation")
		local h = Handles.of(player)
		if h and type(id) == "string" and player.Parent == Players then
			Net.runAction(h, "Train", id, nil)
		end
	end)
end

return Stations
