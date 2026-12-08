--!strict
--[[
	Table/Ctx: shared state of the client table runtime (design/contract.md 4.2). Owner: gameplay-engineer (WP-Table).
	Every Table/* module reads and writes this one table. Nothing here touches LocalPlayer, Workspace or remotes at
	require time (QA requires the Table modules headlessly on a server); Ctx.setup(Bus) binds the player.

	Ctx.setup(bus)                    -- binds Ctx.player and Ctx.bus (call once, from TableClient.Start)
	Ctx.sim                           -- the local ball sim (Sim.new at require time: pure)
	Ctx.warnOnce(key, msg)            -- warn at most once per 10 s per key
	Ctx.serverNow(): number           -- workspace:GetServerTimeNow() (os.clock() before setup / on failure)
	Ctx.remote(name, timeout?): Instance?  -- ReplicatedStorage.Remotes.<name>; yields up to `timeout` (nil/0 = no yield)
	Ctx.play(kind, ...)               -- Remotes.Play:FireServer(kind, ...) if the remote exists (never yields)
	Ctx.isTouch(): boolean            -- a touch screen without a keyboard
	Ctx.world(): Instance?            -- workspace.World (no yield)
	Ctx.waitWorld(timeout): Instance? -- yields up to `timeout` s for workspace.World (call only from a task)
	Ctx.anchor(name): BasePart?       -- workspace.World.Anchors.<name> (no yield)
	Ctx.flash(key)                    -- records a hit flash ("BumperL", "BumperR", "BumperNest", "SlingL", "SlingR",
	                                     "FlipHit") for Props / Flippers; Ctx.flashAt[key] = os.clock()
	Game-flow fields (written by TableClient, Reporter, Input, Nest): inGame, game1, perfectStreak, laneLit,
	multiplier, skillLane, lastBallReady, ballSaveSecs, ballSaveUsed, drainAt, overToken, kickbackArmed,
	kickbackSilent, plungerIdle, lastInputAt, inputEnabled, timeScale, timeScaleUntil, viewLag, fx,
	touchStickX/Y (TouchControls -> Input), ownOrbWorld (Nest -> Orbs: the orb's world position while in the Nest).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sim = require(Shared:WaitForChild("Sim"))

type CtxT = {
	player: Player,
	bus: any,
	sim: Sim.Sim,
	fx: Folder?,
	inGame: boolean,
	game1: boolean,
	perfectStreak: number,
	laneLit: { boolean },
	multiplier: number,
	skillLane: number,
	lastBallReady: { [string]: any }?,
	ballSaveSecs: number,
	ballSaveUsed: boolean,
	drainAt: number?,
	overToken: any,
	kickbackArmed: boolean,
	kickbackSilent: boolean,
	plungerIdle: number,
	lastInputAt: number,
	inputEnabled: boolean,
	timeScale: number,
	timeScaleUntil: number?,
	viewLag: number,
	touchStickX: number,
	touchStickY: number,
	ownOrbWorld: Vector3?,
	heldAt: number?,
	flashAt: { [string]: number },
	[string]: any,
}

local Ctx: CtxT = {
	player = nil :: any,
	bus = nil,
	sim = Sim.new({ seed = 1 }),
	fx = nil,
	inGame = false,
	game1 = false,
	perfectStreak = 0,
	laneLit = { false, false, false, false },
	multiplier = 1,
	skillLane = 0,
	lastBallReady = nil,
	ballSaveSecs = Config.Game.BallSave,
	ballSaveUsed = false,
	drainAt = nil,
	overToken = nil,
	kickbackArmed = false,
	kickbackSilent = false,
	plungerIdle = 0,
	lastInputAt = -math.huge,
	inputEnabled = true,
	timeScale = 1,
	timeScaleUntil = nil,
	viewLag = 0,
	touchStickX = 0,
	touchStickY = 0,
	ownOrbWorld = nil,
	heldAt = nil,
	flashAt = {},
} :: any

local warnedAt: { [string]: number } = {}
local remotesFolder: Instance? = nil

function Ctx.warnOnce(key: string, msg: string)
	local now = os.clock()
	local at = warnedAt[key]
	if at and now - at < 10 then
		return
	end
	warnedAt[key] = now
	warn("[Table] " .. msg)
end

function Ctx.setup(bus: any)
	Ctx.bus = bus
	Ctx.player = Players.LocalPlayer
	Ctx.lastInputAt = os.clock()
end

function Ctx.serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	if ok and type(t) == "number" then
		return t
	end
	return os.clock()
end

function Ctx.remote(name: string, timeout: number?): Instance?
	local folder = remotesFolder
	if not folder or folder.Parent == nil then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder and timeout and timeout > 0 then
			folder = ReplicatedStorage:WaitForChild("Remotes", timeout)
		end
		remotesFolder = folder
	end
	if not folder then
		return nil
	end
	local r = folder:FindFirstChild(name)
	if not r and timeout and timeout > 0 then
		r = folder:WaitForChild(name, timeout)
	end
	return r
end

function Ctx.play(kind: string, ...: any)
	local r = Ctx.remote("Play")
	if r and r:IsA("RemoteEvent") then
		local args = table.pack(...)
		local ok, err = pcall(function()
			r:FireServer(kind, table.unpack(args, 1, args.n))
		end)
		if not ok then
			Ctx.warnOnce("play:" .. kind, "Play(" .. kind .. ") failed: " .. tostring(err))
		end
	else
		Ctx.warnOnce("play:missing", "Remotes.Play is not there yet; dropped " .. kind)
	end
end

function Ctx.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Ctx.world(): Instance?
	return workspace:FindFirstChild("World")
end

function Ctx.waitWorld(timeout: number): Instance?
	return workspace:FindFirstChild("World") or workspace:WaitForChild("World", timeout)
end

function Ctx.anchor(name: string): BasePart?
	local world = workspace:FindFirstChild("World")
	local anchors = world and world:FindFirstChild("Anchors")
	local a = anchors and anchors:FindFirstChild(name, true)
	if a and a:IsA("BasePart") then
		return a
	end
	return nil
end

function Ctx.flash(key: string)
	Ctx.flashAt[key] = os.clock()
end

-- The camera mode while the local ball isn't in a game (contract 16.2): "Lobby" (Custom on the Humanoid) when the
-- player isn't in a round, or is Out and pressed LOBBY; otherwise (Out, still watching the table) the "Hub" overview
-- of the table, following the round leader ("Spectate"; Table/init picks the ball).
function Ctx.idleCameraMode(): string
	local p = Ctx.player
	if not p then
		return "Lobby"
	end
	local inRound = p:GetAttribute("InRound") == true
	local out = p:GetAttribute("Out") == true
	local inLobby = p:GetAttribute("InLobby") == true
	if not inRound or (out and inLobby) then
		return "Lobby"
	end
	return "Spectate"
end

return Ctx
