--!strict
-- Registry: per-player server state (design/contract.md 5.2). Real players and headless fakes (id < 0, player = nil)
-- share one PState shape. Characters are parked in the sealed room (contract 7.2); the game never depends on them.
local Players = game:GetService("Players")

local Clock = require(script.Parent.Clock)
local Sys = require(script.Parent.Sys)

local Registry = {}

export type SizeName = "Normal" | "Giant" | "Shrink"
export type Sample = {
	t: number,
	x: number,
	y: number,
	vx: number,
	vy: number,
	radius: number,
	state: number,
	flags: number,
	recvAt: number,
}
export type GameRun = {
	number: number,
	game1: boolean,
	startedAt: number,
	score: number,
	echoPoints: number,
	ballNumber: number,
	ballsLeft: number,
	extraBalls: number,
	multiplier: number,
	lit: { boolean },
	skillLane: number,
	roarThisBall: number,
	bestRoarInBall: number,
	kickbackArmed: boolean,
	kickbackUnlimited: boolean,
	state: "Plunger" | "Play" | "Draining" | "Over",
	launchAt: number,
	ballSaveUsed: boolean,
	skillEligible: boolean,
	lastRampAt: number,
	flips: number,
	perfectStreak: number,
	catches: number,
	catchFossils: number,
	assists: number,
	assistFossils: number,
	rexBonks: number,
	reactionFossils: number,
	maxFriends: number,
	maxActive: number,
	bumperT: { [string]: number }, -- claim t of the last accepted hit per bumper (QA-16) -- most non-AFK players in the server during this game (OTHERS_GAME)
	giantBumpers: number,
	extrasPaid: { [string]: number },
	-- private server bookkeeping
	firstLaunchDone: boolean,
	relaunchNoSkill: boolean,
	lastFlipDownAt: number,
	perfectUsed: boolean,
	newBestFired: boolean,
	pointsLog: { { t: number, points: number, cycle: number } },
	tableLog: { { t: number, base: number } },
	eggsCracked: number,
	scoredSinceLaunch: boolean,
	lastScoreAt: number,
	kickbacksThisLaunch: number,
	kickbackCapped: boolean,
	kickbackStale: boolean,
}
export type NestVisit = { enteredAt: number, rewards: { string }, cracked: { boolean }, megaPending: boolean }
export type PState = {
	id: number,
	player: Player?,
	name: string,
	slot: number,
	data: { [string]: any },
	loaded: boolean,
	canSave: boolean,
	attrs: { [string]: any },
	outbox: { { name: string, payload: any } }?,
	run: GameRun?,
	track: { Sample },
	jumpUntil: number,
	size: SizeName,
	sizeEndsAt: number,
	sizePaused: boolean,
	heldUntil: number,
	gulpImmuneUntil: number,
	shieldUntil: number,
	lastInputAt: number,
	afk: boolean,
	cyclePoints: number,
	medal: number,
	nestCooldownUntil: number,
	nest: NestVisit?,
	lanternUntil: number,
	lanternCooldownUntil: number,
	friends: { [number]: boolean },
	strikes: { number },
	-- private server bookkeeping
	joinedAt: number,
	lastSeq: number,
	orbFlags: number,
	prevRadius: number,
	sizeChangedAt: number,
	sizeWarned: boolean,
	heldAt: number,
	revealRequested: { [number]: boolean },
	thiefCooldown: { [number]: number },
	cycleCarry: number,
	tutorial: { catchDone: boolean, growDone: boolean, growAt: number, giantPausedFor: number },
	removed: boolean,
}

local list: { PState } = {}
local byPlayer: { [Player]: PState } = {}
local byIdMap: { [number]: PState } = {}
local nextFakeId = -1

local function freeSlot(): number
	local used = {}
	for _, ps in list do
		used[ps.slot] = true
	end
	for i = 1, 255 do
		if not used[i] then
			return i
		end
	end
	return 255
end

local function newState(id: number, player: Player?, name: string, data: { [string]: any }): PState
	local now = Clock.now()
	local ps: PState = {
		id = id,
		player = player,
		name = name,
		slot = freeSlot(),
		data = data,
		loaded = false,
		canSave = false,
		attrs = {},
		outbox = nil,
		run = nil,
		track = {},
		jumpUntil = 0,
		size = "Normal",
		sizeEndsAt = 0,
		sizePaused = false,
		heldUntil = 0,
		gulpImmuneUntil = 0,
		shieldUntil = 0,
		lastInputAt = now,
		afk = false,
		cyclePoints = 0,
		medal = 0,
		nestCooldownUntil = 0,
		nest = nil,
		lanternUntil = 0,
		lanternCooldownUntil = 0,
		friends = {},
		strikes = {},
		joinedAt = now,
		lastSeq = -1,
		orbFlags = 0,
		prevRadius = 4,
		sizeChangedAt = -100,
		sizeWarned = false,
		heldAt = 0,
		revealRequested = {},
		thiefCooldown = {},
		cycleCarry = 0,
		tutorial = { catchDone = false, growDone = false, growAt = 0, giantPausedFor = 0 },
		removed = false,
	}
	return ps
end

function Registry.setAttr(ps: PState, name: string, value: any)
	if ps.attrs[name] == value then
		return
	end
	ps.attrs[name] = value
	local p = ps.player
	if p then
		p:SetAttribute(name, value)
	end
end

local function register(ps: PState)
	table.insert(list, ps)
	byIdMap[ps.id] = ps
	Registry.setAttr(ps, "Slot", ps.slot)
	Registry.setAttr(ps, "DataReady", false)
	Registry.setAttr(ps, "DataSaves", false)
	Registry.setAttr(ps, "InGame", false)
	Registry.setAttr(ps, "Size", "Normal")
	Registry.setAttr(ps, "SizeEndsAt", 0)
	Registry.setAttr(ps, "Afk", false)
	Registry.setAttr(ps, "ShieldUntil", 0)
	Registry.setAttr(ps, "CyclePoints", 0)
	Registry.setAttr(ps, "Medal", 0)
	Registry.setAttr(ps, "Score", 0)
	Registry.setAttr(ps, "Balls", 0)
	Registry.setAttr(ps, "Multiplier", 1)
	Registry.setAttr(ps, "FriendBoost", 0)
	-- Until the data loads, treat the player as game 1 (hides the server Rex and the not-game-1 events).
	Registry.setAttr(ps, "GamesPlayed", 0)
	Registry.setAttr(ps, "Game1", true)
	if ps.attrs.AvatarVersion == nil then
		Registry.setAttr(ps, "AvatarVersion", 0)
	end
end

-- The parked character (contract 7.2).
local function parkCFrame(): CFrame
	local world = workspace:FindFirstChild("World")
	local anchors = world and world:FindFirstChild("Anchors")
	local park = anchors and anchors:FindFirstChild("CharacterPark")
	if park and park:IsA("BasePart") then
		return park.CFrame
	end
	return CFrame.new(0, -400, -600)
end

local function onCharacter(ps: PState, player: Player, character: Model)
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if not (hrp and hrp:IsA("BasePart")) or character.Parent == nil then
		return
	end
	character.Archivable = true
	pcall(function()
		character:PivotTo(parkCFrame())
	end)
	hrp.Anchored = true
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.UseJumpPower = true
		hum.JumpPower = 0
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	if not player:HasAppearanceLoaded() then
		local done = false
		local conn = player.CharacterAppearanceLoaded:Connect(function()
			done = true
		end)
		local deadline = os.clock() + 8
		while not done and os.clock() < deadline and character.Parent ~= nil do
			task.wait(0.1)
		end
		conn:Disconnect()
	end
	if character.Parent == nil or ps.removed then
		return
	end
	Registry.setAttr(ps, "AvatarVersion", (ps.attrs.AvatarVersion or 0) + 1)
end

function Registry.add(player: Player): PState
	local existing = byPlayer[player]
	if existing then
		return existing
	end
	local Save = Sys.Save
	local data = if Save then Save.migrate({}) else {}
	local ps = newState(player.UserId, player, player.DisplayName, data)
	byPlayer[player] = ps
	register(ps)
	player.CharacterAdded:Connect(function(character)
		task.spawn(onCharacter, ps, player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, ps, player, player.Character)
	end
	return ps
end

function Registry.addFake(opts: { name: string?, data: { [string]: any }? }): PState
	local id = nextFakeId
	nextFakeId -= 1
	local Save = Sys.Save
	local raw = opts.data or {}
	local data = if Save then Save.migrate(raw) else raw
	local ps = newState(id, nil, opts.name or ("Fake" .. tostring(-id)), data)
	ps.outbox = {}
	register(ps)
	return ps
end

-- Pays the running game (as a leave) BEFORE the save; called from Lib.Data's OnLeaving for real players.
function Registry.remove(ps: PState, reason: "Leave" | "Shutdown" | "Test")
	if ps.removed then
		return
	end
	local how = if reason == "Shutdown" then "Shutdown" else "Leave"
	local steps: { (PState) -> () } = {
		function(p)
			if p.run and Sys.TableRules then
				Sys.TableRules.endGame(p, how)
			end
		end,
		function(p)
			if Sys.Ghosts then
				Sys.Ghosts.onLeave(p)
			end
		end,
		function(p)
			if Sys.Rex then
				Sys.Rex.onLeave(p)
			end
		end,
		function(p)
			if Sys.Save then
				Sys.Save.submitBest(p, true)
			end
		end,
	}
	for _, fn in steps do
		local ok, err = pcall(fn, ps)
		if not ok then
			warn("[Registry] remove step failed:", err)
		end
	end
	ps.removed = true
	local idx = table.find(list, ps)
	if idx then
		table.remove(list, idx)
	end
	byIdMap[ps.id] = nil
	local p = ps.player
	if p and byPlayer[p] == ps then
		byPlayer[p] = nil
	end
	for _, fn in { "Social", "Crown", "Cycle" } do
		local sys = Sys[fn]
		if sys and sys.onLeave then
			local ok, err = pcall(sys.onLeave, ps)
			if not ok then
				warn("[Registry] onLeave failed:", fn, err)
			end
		end
	end
end

function Registry.get(player: Player): PState?
	return byPlayer[player]
end

function Registry.byId(id: number): PState?
	return byIdMap[id]
end

function Registry.bySlot(slot: number): PState?
	for _, ps in list do
		if ps.slot == slot then
			return ps
		end
	end
	return nil
end

function Registry.all(): { PState }
	return list
end

function Registry.nonAfkCount(): number
	local n = 0
	for _, ps in list do
		if not ps.afk then
			n += 1
		end
	end
	return n
end

function Registry.reset()
	for _, ps in table.clone(list) do
		ps.removed = true
	end
	table.clear(list)
	table.clear(byPlayer)
	table.clear(byIdMap)
	nextFakeId = -1
end

function Registry.Start()
	Players.PlayerAdded:Connect(function(p)
		Registry.add(p)
	end)
	for _, p in Players:GetPlayers() do
		Registry.add(p)
	end
	-- Fallback: Lib.Data's OnLeaving normally removes the player before the save; this catches anything left over.
	Players.PlayerRemoving:Connect(function(p)
		task.defer(function()
			local ps = byPlayer[p]
			if ps then
				Registry.remove(ps, "Leave")
			end
		end)
	end)
end

return Registry
