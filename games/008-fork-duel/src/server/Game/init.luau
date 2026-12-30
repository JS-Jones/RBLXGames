--!strict
--[[
	Game: the server side of Fork It Over! (gameplay-engineer). Main.server.luau only calls Game.Start().

	Game.Start(opts?)   opts.manual = true (tests): no Heartbeat loop, no Players hooks; drive with Game.Test.advance.
	                    opts.store = a DataStore-like for lib/Data (tests). Idempotent.
	                    Builds the World, makes ReplicatedStorage.Remotes (DuelInput, DuelState, DuelEvent, DuelAction),
	                    one Duel controller per table, seat watchers and a take-over ProximityPrompt per seat.
	Game.HandleInput(p, seq, x, z, hold) -> boolean    the DuelInput handler (validation + rate limit), tests call it
	Game.HandleAction(p, action) -> boolean            the DuelAction handler
	Game.SimulateMatch(skillA, skillB, seed) -> Bot.Result   a whole headless bot match (rules test hook)
	Game.Tables: { Duel }                              by TableId
	Game.Test = {
		fake(name) -> Folder         a stand-in player (memory stats, never a DataStore)
		sit(p, tableId, side) -> boolean,  action(p, a), input(p, seq, x, z, hold)
		leave(p)                     the player disconnects (PlayerRemoving path)
		advance(seconds)             runs the table loop at 1/60 without waiting
		sent: { {kind, tableId, payload} }   everything the server tried to send (cleared by clearSent())
		bindCharacter(p, model)      makes a stand-in character count as p's (seat path tests)
	}
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Bot = require(ReplicatedStorage.Shared.Duel.Bot)
local Duel = require(script.Duel)
local Stats = require(script.Stats)

local Game = {}
Game.Tables = {} :: { any }

local started = false
local manual = false
local remotes: { [string]: Instance } = {}
local testChars: { [Instance]: Instance } = {}
local standCooldown: { [Instance]: number } = {}
local actionAt: { [Instance]: number } = {}
local sendAcc = 0
local clock = 0

Game.Test = {} :: any
Game.Test.sent = {} :: { any }

local function now(): number
	return clock
end

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -1e5 and v < 1e5
end

local function remote(className: string, name: string, folder: Instance): Instance
	local r = folder:FindFirstChild(name)
	if not r then
		r = Instance.new(className)
		r.Name = name
		r.Parent = folder
	end
	return r :: Instance
end

local function ctlOf(p: Instance): (any, number)
	local id = p:GetAttribute("DuelTable")
	if type(id) == "number" and Game.Tables[id] then
		local ctl = Game.Tables[id]
		local side = ctl:sideOf(p)
		if side > 0 then
			return ctl, side
		end
	end
	return nil, 0
end

local function ownerOf(model: Instance?): Instance?
	if not model then
		return nil
	end
	if testChars[model] then
		return testChars[model]
	end
	return Players:GetPlayerFromCharacter(model)
end

-- who gets a table's state and events: its two people and anyone standing nearby
local function audience(ctl: any): { Player }
	local out = {}
	local origin = (ctl.model.PrimaryPart :: BasePart).Position
	for _, p in Players:GetPlayers() do
		local at = p:GetAttribute("DuelTable")
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if at == ctl.id or (root and (root.Position - origin).Magnitude <= Config.Net.WatchRadius) then
			table.insert(out, p)
		end
	end
	return out
end

local function send(ctl: any, kind: string, payload: any)
	if manual then
		table.insert(Game.Test.sent, { kind = kind, tableId = ctl.id, payload = payload })
		return
	end
	local ev = remotes.DuelEvent :: RemoteEvent
	for _, p in audience(ctl) do
		ev:FireClient(p, ctl.id, payload)
	end
end

local function sendStates()
	for _, ctl in Game.Tables do
		if ctl.sides[1] or ctl.sides[2] or ctl.sim.phase ~= "waiting" then
			local snap = ctl:snapshot()
			if manual then
				table.insert(Game.Test.sent, { kind = "state", tableId = ctl.id, payload = snap })
			else
				local st = remotes.DuelState :: UnreliableRemoteEvent
				for _, p in audience(ctl) do
					local side = ctl:sideOf(p)
					local s = ctl.sides[side]
					st:FireClient(p, ctl.id, snap, if s then s.seq else 0)
				end
			end
		end
	end
end

local function seatOf(ctl: any, side: number): Seat?
	local s = ctl.model:FindFirstChild("Seat" .. side)
	return if s and s:IsA("Seat") then s else nil
end

local function humanoidOf(p: Instance): Humanoid?
	local ch: Model? = nil
	if p:IsA("Player") then
		ch = p.Character
	else
		for model, owner in testChars do
			if owner == p and model:IsA("Model") then
				ch = model
			end
		end
	end
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

-- put a humanoid in a seat. Seat:Sit refuses a humanoid that just left it (a debounce), so a missing weld is made
-- by hand: the engine treats a "SeatWeld" from the seat to the root part as sitting (Occupant is set).
local function seatPerson(seat: Seat, hum: Humanoid)
	pcall(function()
		seat:Sit(hum)
	end)
	if seat.Occupant == hum then
		return
	end
	local root = (hum.Parent :: Instance):FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or seat:FindFirstChild("SeatWeld") then
		return
	end
	local w = Instance.new("Weld")
	w.Name = "SeatWeld"
	w.Part0 = seat
	w.Part1 = root
	w.C0 = CFrame.new(0, seat.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	w.C1 = CFrame.new(0, -1.5, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	w.Parent = seat
	hum.Sit = true
end

-- stand a person up out of the seat (the "leave" action, a forfeit, or being AFK after a match)
local function unseat(ctl: any, side: number, who: Instance, _reason: string)
	standCooldown[who] = now() + Config.Match.StandUpCooldown
	local seat = seatOf(ctl, side)
	local hum = humanoidOf(who)
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld and hum and seat.Occupant == hum then
			weld:Destroy()
		end
	end
	if hum then
		hum.Sit = false
		hum.JumpHeight = 7.2
		hum.JumpPower = 50
		local root = (hum.Parent :: Instance):FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and seat then
			-- step back from the chair, away from the table
			local back = seat.CFrame * CFrame.new(0, 2, 3)
			root.CFrame = CFrame.lookAt(back.Position, back.Position - seat.CFrame.LookVector * -1)
		end
	end
end

local function onOccupant(ctl: any, side: number)
	local seat = seatOf(ctl, side)
	if not seat then
		return
	end
	local hum = seat.Occupant
	local s = ctl.sides[side]
	if hum == nil then
		-- someone got out of the seat. Mid-match a person is put back (no accidental jump-outs); else they stood up.
		if s and s.kind == "player" and s.who then
			local who = s.who
			local h = humanoidOf(who)
			if ctl:active() and h and h.Health > 0 and h.Parent then
				task.defer(function()
					if ctl.sides[side] == s and seat.Occupant == nil and h.Parent and h.Health > 0 then
						seatPerson(seat, h)
					end
				end)
			else
				ctl:stand(side, "leave")
			end
		end
		return
	end
	local model = hum.Parent
	if model and model:GetAttribute("Bot") then
		return
	end
	local who = ownerOf(model)
	if not who then
		return
	end
	if s and s.who == who then
		return -- re-seated
	end
	local refuse = (standCooldown[who] or -1) > now() or (s ~= nil and (s.kind == "player" or ctl:active()))
	if not refuse then
		local other, _ = ctlOf(who)
		refuse = other ~= nil
	end
	if refuse or not ctl:sit(side, who) then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		hum.Sit = false
		return
	end
	-- seated: no jumping out by accident (the Leave button stands you up)
	hum.JumpHeight = 0
	hum.JumpPower = 0
end

local function setupSeat(ctl: any, side: number)
	local seat = seatOf(ctl, side)
	if not seat then
		return
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupant(ctl, side)
	end)
	-- take over a bot's seat between matches
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TakeOver"
	prompt.ActionText = "Take the seat"
	prompt.ObjectText = "Duel here"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player)
		local s = ctl.sides[side]
		if not (s and s.kind == "bot") or ctl:active() or ctlOf(player) then
			return
		end
		local hum = humanoidOf(player)
		if not hum or hum.Health <= 0 then
			return
		end
		ctl:stand(side, "takeover")
		-- the other side is the person this bot was playing; if they're gone the bot already left
		local ok = ctl:sit(side, player)
		if ok then
			seatPerson(seat, hum)
			hum.JumpHeight = 0
			hum.JumpPower = 0
		end
	end)
end

local function refreshPrompts(ctl: any)
	for side = 1, 2 do
		local seat = seatOf(ctl, side)
		local prompt = seat and seat:FindFirstChild("TakeOver") :: ProximityPrompt?
		if prompt then
			local s = ctl.sides[side]
			prompt.Enabled = s ~= nil and s.kind == "bot" and not ctl:active()
		end
	end
end

local function step(dt: number)
	clock += dt
	for _, ctl in Game.Tables do
		local ok, err = pcall(ctl.update, ctl, dt)
		if not ok then
			-- never leave a table stuck: reset it to waiting with whoever is seated
			warn("[Game] table " .. ctl.id .. " recovered: " .. tostring(err))
			for side = 1, 2 do
				pcall(ctl.stand, ctl, side, "error")
			end
		end
		refreshPrompts(ctl)
	end
	sendAcc += dt
	if sendAcc >= 1 / Config.Net.StateRate then
		sendAcc = 0
		sendStates()
	end
end

function Game.HandleInput(p: Instance, seq: any, x: any, z: any, hold: any): boolean
	if not finite(seq) or not finite(x) or not finite(z) or type(hold) ~= "boolean" then
		return false
	end
	local ctl, side = ctlOf(p)
	if not ctl then
		return false
	end
	local s = ctl.sides[side]
	-- token bucket: InputRate per second, InputBurst at most
	if s.tokens < 1 then
		return false
	end
	s.tokens -= 1
	ctl:input(p, math.floor(seq), math.clamp(x, -50, 50), math.clamp(z, -50, 50), hold)
	return true
end

function Game.HandleAction(p: Instance, action: any): boolean
	if action ~= "rematch" and action ~= "leave" then
		return false
	end
	local t = actionAt[p]
	if t and now() - t < Config.Net.ActionCooldown then
		return false
	end
	actionAt[p] = now()
	local ctl = ctlOf(p)
	if not ctl then
		return false
	end
	ctl:action(p, action)
	return true
end

local function refill(dt: number)
	for _, ctl in Game.Tables do
		for side = 1, 2 do
			local s = ctl.sides[side]
			if s and s.kind == "player" then
				s.tokens = math.min(Config.Net.InputBurst, s.tokens + Config.Net.InputRate * dt)
			end
		end
	end
end

local function playerGone(p: Instance)
	local ctl, side = ctlOf(p)
	if ctl then
		ctl:stand(side, "gone")
	end
	standCooldown[p] = nil
	actionAt[p] = nil
end

function Game.SimulateMatch(skillA: number, skillB: number, seed: number): any
	return Bot.playMatch(Bot.params(skillA), Bot.params(skillB), seed)
end

function Game.Start(opts: { manual: boolean?, store: any? }?)
	if started then
		return
	end
	started = true
	local o = opts or {}
	manual = o.manual == true

	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	remotes.DuelInput = remote("UnreliableRemoteEvent", "DuelInput", folder :: Instance)
	remotes.DuelState = remote("UnreliableRemoteEvent", "DuelState", folder :: Instance)
	remotes.DuelEvent = remote("RemoteEvent", "DuelEvent", folder :: Instance)
	remotes.DuelAction = remote("RemoteEvent", "DuelAction", folder :: Instance)

	local World = require(ServerScriptService.Server.World) :: any
	World.Build()
	local hooks = {
		send = send,
		unseat = unseat,
		record = Stats.record,
		skillOf = function(who: Instance): number
			return Stats.get(who).botSkill or Config.Bot.StartSkill
		end,
		now = now,
	}
	for i, model in World.Tables() do
		local id = model:GetAttribute("TableId") or i
		local ctl = Duel.new(model, id, hooks)
		Game.Tables[id] = ctl
		setupSeat(ctl, 1)
		setupSeat(ctl, 2)
	end

	if manual then
		Stats.Start({ store = o.store or (require(ReplicatedStorage.Lib.Data) :: any).memoryStore() })
		return
	end
	Stats.Start({ store = o.store })
	;(remotes.DuelInput :: UnreliableRemoteEvent).OnServerEvent:Connect(function(p, seq, x, z, hold)
		Game.HandleInput(p, seq, x, z, hold)
	end)
	;(remotes.DuelAction :: RemoteEvent).OnServerEvent:Connect(function(p, action)
		Game.HandleAction(p, action)
	end)
	Players.PlayerRemoving:Connect(playerGone)
	local function onPlayer(p: Player)
		p:SetAttribute("DuelTable", 0)
		p:SetAttribute("DuelSide", 0)
		p.CharacterAdded:Connect(function(ch)
			local hum = ch:WaitForChild("Humanoid", 10) :: Humanoid?
			if hum then
				hum.Died:Connect(function()
					local ctl, side = ctlOf(p)
					if ctl then
						ctl:stand(side, "died")
					end
				end)
			end
		end)
		p.CharacterRemoving:Connect(function()
			local ctl, side = ctlOf(p)
			if ctl then
				ctl:stand(side, "gone")
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	RunService.Heartbeat:Connect(function(dt)
		refill(dt)
		step(math.min(dt, 0.25))
	end)
end

-- test hooks -------------------------------------------------------------------------------------------------------
function Game.Test.fake(name: string): Instance
	local f = Instance.new("Folder")
	f.Name = name
	f:SetAttribute("DuelTable", 0)
	f:SetAttribute("DuelSide", 0)
	local holder = ReplicatedStorage:FindFirstChild("TestPlayers") or Instance.new("Folder")
	holder.Name = "TestPlayers"
	holder.Parent = ReplicatedStorage
	f.Parent = holder
	return f
end

function Game.Test.sit(p: Instance, tableId: number, side: number): boolean
	local ctl = Game.Tables[tableId]
	if not ctl or ctlOf(p) then
		return false
	end
	return ctl:sit(side, p)
end

function Game.Test.action(p: Instance, action: any): boolean
	return Game.HandleAction(p, action)
end

function Game.Test.input(p: Instance, seq: any, x: any, z: any, hold: any): boolean
	return Game.HandleInput(p, seq, x, z, hold)
end

function Game.Test.leave(p: Instance)
	playerGone(p)
end

function Game.Test.advance(seconds: number)
	local dt = 1 / 60
	for _ = 1, math.max(1, math.floor(seconds / dt + 0.5)) do
		refill(dt)
		step(dt)
	end
end

function Game.Test.clearSent()
	table.clear(Game.Test.sent)
end

function Game.Test.bindCharacter(p: Instance, model: Instance)
	testChars[model] = p
end

function Game.Test.ctl(tableId: number): any
	return Game.Tables[tableId]
end

return Game
