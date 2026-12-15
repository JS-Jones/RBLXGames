--!strict
--[[
	Game/Lobby: the between-match lobby (contract §3.1) and the locked looks (§7.5). Kit Rounds runs
	Results 10 -> Lobby 30 (incl. the 5 s countdown); when every queued player (>= Config.Lobby.ReadyMin) is ready,
	Kit.Rounds.shorten (K4) jumps straight to the countdown.

	Lobby.ready(h, on): (ok, why?)   the Ready remote and the World.Lobby.ReadyPad (touch = ready)
	Lobby.step()                     ready counts while the kit is in Lobby/Countdown; clears Ready at match start
	Lobby.counts(): (ready, queued)
	Lobby.lockLooks(h)               player attrs Bird / Hat / Trail / Poof from the Kit Shop equips (redress if changed)
	Lobby.lockTurret(h)              workspace TurretSkin / ShellSkin from the turret player's equips
	Lobby.onEquip(h, item, kind)     Kit Shop onEquip: in the lobby the look applies now; mid-match own "equipNext"
	Lobby.matchEnded()               Match.clear: everyone back to their current equips
	Lobby.bindPad(world)             touch binding (real players only)
	workspace: ReadyCount, QueuedCount; player: Ready (bool)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)

local Ctx = require(script.Parent.Ctx)
local Character = require(script.Parent.Character)

local Lobby = {}

local LOOK_KINDS = { Bird = "bird", Hat = "hat", Trail = "trail", Poof = "poof" }
local wasLobby = true
local shortened = false

local function inLobby(): boolean
	local p = workspace:GetAttribute("KitPhase")
	return p == "Lobby" or p == "Countdown"
end

local function queued(h: any): boolean
	return Kit.Store.isLoaded(h) and h.attrs.KitQueued ~= false
end

function Lobby.counts(): (number, number)
	local ready, need = 0, 0
	for _, h in Kit.Handles.all() do
		if h.present and queued(h) then
			need += 1
			if h.attrs.Ready == true then
				ready += 1
			end
		end
	end
	return ready, need
end

local function check()
	local ready, need = Lobby.counts()
	if workspace:GetAttribute("ReadyCount") ~= ready then
		Ctx.wattr("ReadyCount", ready)
	end
	if workspace:GetAttribute("QueuedCount") ~= need then
		Ctx.wattr("QueuedCount", need)
	end
	if not shortened and need >= Config.Lobby.ReadyMin and ready >= need and workspace:GetAttribute("KitPhase") == "Lobby" then
		if Kit.Rounds.shorten(Config.Rounds.countdown) then
			shortened = true
			Ctx.emitAll("allReady")
		end
	end
end

function Lobby.ready(h: any, on: boolean): (boolean, string?)
	if not inLobby() then
		return false, "phase"
	end
	if on and h.attrs.KitQueued == false then
		Kit.Rounds.setQueued(h, true) -- READY also means "I'm playing"
	end
	Ctx.attr(h, "Ready", on == true)
	check()
	return true, nil
end

function Lobby.step()
	local lobby = inLobby()
	if lobby then
		check()
		if not Ctx.M.active then
			for _, h in Kit.Handles.all() do
				Lobby.lockLooks(h) -- equips (incl. pass / starter grants) show at once in the lobby
			end
		end
	elseif wasLobby then
		shortened = false
		for _, h in Kit.Handles.all() do
			if h.attrs.Ready == true then
				Ctx.attr(h, "Ready", false)
			end
		end
		Ctx.wattr("ReadyCount", 0)
	end
	wasLobby = lobby
end

local function equipped(h: any, kind: string): string
	local id = Kit.Shop.enabled() and Kit.Shop.equipped(h, kind) or nil
	return if type(id) == "string" then id else ""
end

function Lobby.lockLooks(h: any)
	local changed = false
	for attr, kind in LOOK_KINDS do
		local id = equipped(h, kind)
		if h.attrs[attr] ~= id then
			changed = changed or attr == "Bird" or attr == "Hat"
			Ctx.attr(h, attr, id)
		end
	end
	if changed and not h.fake and h.player then
		Character.redress(h.player)
	end
end

-- the tower's turret model wears `skin` (rebuilt like World/Field's mesh swap; TurretView re-finds it by name)
local function skinTurret(skin: string)
	local want = if skin ~= "" then skin else "Sentry"
	local tower = Ctx.world and Ctx.world:FindFirstChild("Tower")
	local old = tower and tower:FindFirstChild("Turret")
	if not tower or not old or not old:IsA("Model") or (old:GetAttribute("Skin") or "Sentry") == want then
		return
	end
	local models = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mod = models and models:FindFirstChild("Turret")
	if not mod or not mod:IsA("ModuleScript") then
		return
	end
	local ok, m = pcall(function()
		return (require(mod) :: any).build({ skin = want, anchored = true })
	end)
	if ok and typeof(m) == "Instance" and m:IsA("Model") then
		m.Name = "Turret"
		m:PivotTo(old:GetPivot())
		old:Destroy()
		m.Parent = tower
	end
end

function Lobby.lockTurret(h: any)
	local skin, shell = equipped(h, "turret"), equipped(h, "shell")
	Ctx.wattr("TurretSkin", skin)
	Ctx.wattr("ShellSkin", shell)
	skinTurret(skin)
end

function Lobby.onEquip(h: any, _item: any?, _kind: string)
	local s = h.attrs.PigeonState
	if s == nil or s == "free" then
		Lobby.lockLooks(h)
	else
		Ctx.emit(h, "equipNext")
	end
end

function Lobby.matchEnded()
	for _, h in Kit.Handles.all() do
		Lobby.lockLooks(h)
	end
	Ctx.wattr("TurretSkin", "")
	Ctx.wattr("ShellSkin", "")
	skinTurret("")
end

function Lobby.bindPad(world: Instance)
	-- the Ready Pad's ProximityPrompt (KitAction = "Ready", world-builder) and touching the pad
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local h = Kit.Handles.of(player)
		if h and prompt:GetAttribute("KitAction") == "Ready" and Kit.RateLimit.allow(h.id, "readyPad", 1, Config.Lobby.ReadyPadRate) then
			Lobby.ready(h, h.attrs.Ready ~= true)
		end
	end)
	local lobby = world:FindFirstChild("Lobby")
	local pad = lobby and lobby:FindFirstChild("ReadyPad", true)
	if not pad or not pad:IsA("BasePart") then
		return
	end
	pad.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local p = if char then Players:GetPlayerFromCharacter(char) else nil
		local h = if p then Kit.Handles.of(p) else nil
		if h and h.attrs.Ready ~= true and Kit.RateLimit.allow(h.id, "readyPad", 1, Config.Lobby.ReadyPadRate) then
			Lobby.ready(h, true)
		end
	end)
end

function Lobby.reset()
	wasLobby = true
	shortened = false
end

return Lobby
