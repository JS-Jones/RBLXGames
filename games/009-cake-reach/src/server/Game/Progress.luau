--!strict
--[[
	Progress: which levels a player has opened and the medals earned, saved with the kit's Store (gameplay engineer).
	The room runs on the client, so the client reports each win; the server checks it (types, ranges, the level must
	already be open, one report per 2 s) and keeps the best of every medal. Winning level n opens n + 1.

	Remotes (ReplicatedStorage.Remotes, made here):
	  LevelResult  client -> server  (level: number, medals: { served, tidy, steady, sneaky: boolean }, pulls: number)
	  Progress     server -> client  ({ unlocked: number, levels: { [string]: LevelSave } })   on load and after each
	               result; client -> server (no args) asks for it again
	  Character    client -> server  (id: string)   sit this character in the chair (must be unlocked); saved
	LevelSave = { served, tidy, steady, sneaky: boolean, bestPulls: number }   (keys are level numbers as strings)

	Progress.Start()
	Progress.Report(h, level, medals, pulls): (boolean, string)   the validated update (tests call it with fakes)
	Progress.Choose(h, id): (boolean, string)
	Progress.Get(h): { unlocked, levels }?
	Progress.Apply(save, level, medals, pulls, count): (boolean, string)   the pure rule on a save table
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lib = ReplicatedStorage:WaitForChild("Lib")
local Store = require(Lib:WaitForChild("Kit"):WaitForChild("Server"):WaitForChild("Store")) :: any
local Handles = require(Lib:WaitForChild("Kit"):WaitForChild("Server"):WaitForChild("Handles")) :: any
local Cast = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cast"))
local Levels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sim"):WaitForChild("Levels"))

local Progress = {}

local DEFAULTS = { unlocked = 1, levels = {} }
local RATE = 2
local lastAt: { [number]: number } = {}
local progressEvent: RemoteEvent? = nil

local MEDALS = { "served", "tidy", "steady", "sneaky" }

function Progress.Apply(save: any, level: any, medals: any, pulls: any, count: number): (boolean, string)
	if type(level) ~= "number" or level ~= level or level % 1 ~= 0 or level < 1 or level > count then
		return false, "bad level"
	end
	if type(medals) ~= "table" or medals.served ~= true then
		return false, "not served"
	end
	if type(pulls) ~= "number" or pulls ~= pulls or pulls % 1 ~= 0 or pulls < 0 or pulls > 500 then
		return false, "bad pulls"
	end
	for _, k in MEDALS do
		if medals[k] ~= nil and type(medals[k]) ~= "boolean" then
			return false, "bad medal"
		end
	end
	save.unlocked = save.unlocked or 1
	save.levels = save.levels or {}
	if level > save.unlocked then
		return false, "locked"
	end
	local key = tostring(level)
	local cur = save.levels[key] or { served = false, tidy = false, steady = false, sneaky = false, bestPulls = -1 }
	for _, k in MEDALS do
		cur[k] = cur[k] == true or medals[k] == true
	end
	if cur.bestPulls < 0 or pulls < cur.bestPulls then
		cur.bestPulls = pulls
	end
	save.levels[key] = cur
	if level == save.unlocked and level < count then
		save.unlocked = level + 1
	end
	return true, "ok"
end

local function gameOf(h: any): any
	local d = Store.get(h)
	if not d then
		return nil
	end
	d.game = d.game or {}
	d.game.progress = d.game.progress or { unlocked = 1, levels = {} }
	return d.game.progress
end

function Progress.Get(h: any): any
	return gameOf(h)
end

local function push(h: any)
	local p = gameOf(h)
	local ev = progressEvent
	if p and ev and h.player then
		ev:FireClient(h.player, p)
	end
end

function Progress.Report(h: any, level: any, medals: any, pulls: any): (boolean, string)
	if not Store.isLoaded(h) then
		return false, "not loaded"
	end
	local now = os.clock()
	if now - (lastAt[h.id] or -math.huge) < RATE then
		return false, "too fast"
	end
	lastAt[h.id] = now
	local ok, why = false, "no data"
	Store.update(h, function(d: any)
		d.game = d.game or {}
		d.game.progress = d.game.progress or { unlocked = 1, levels = {} }
		ok, why = Progress.Apply(d.game.progress, level, medals, pulls, Levels.Count)
	end)
	if ok then
		Store.save(h)
		push(h)
	end
	return ok, why
end

function Progress.Choose(h: any, id: any): (boolean, string)
	if not Store.isLoaded(h) then
		return false, "not loaded"
	end
	if type(id) ~= "string" or not Cast.Open(id, gameOf(h)) then
		return false, "locked"
	end
	if gameOf(h).character == id then
		return true, "same"
	end
	-- no save here: the next win or the normal autosave writes it, so flicking between characters costs nothing
	Store.update(h, function(d: any)
		d.game.progress.character = id
	end)
	return true, "ok"
end

function Progress.Start()
	Store.Start("CakeTooFar_v1", { progress = DEFAULTS }, { sessionLock = true, loadFail = "kick" })
	local folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	local result = folder:FindFirstChild("LevelResult") or Instance.new("RemoteEvent")
	result.Name = "LevelResult"
	result.Parent = folder
	local prog = folder:FindFirstChild("Progress") or Instance.new("RemoteEvent")
	prog.Name = "Progress"
	prog.Parent = folder
	progressEvent = prog :: RemoteEvent
	local char = folder:FindFirstChild("Character") or Instance.new("RemoteEvent")
	char.Name = "Character"
	char.Parent = folder;
	(char :: RemoteEvent).OnServerEvent:Connect(function(player: Player, id: any)
		local h = Handles.of(player)
		if h then
			Progress.Choose(h, id)
		end
	end)
	Store.onLoaded(function(h: any, _d: any)
		push(h)
	end);
	(result :: RemoteEvent).OnServerEvent:Connect(function(player: Player, level: any, medals: any, pulls: any)
		local h = Handles.of(player)
		if h then
			Progress.Report(h, level, medals, pulls)
		end
	end);
	(prog :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
		local h = Handles.of(player)
		if h and Store.isLoaded(h) then
			push(h)
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		lastAt[p.UserId] = nil
	end)
end

return Progress
