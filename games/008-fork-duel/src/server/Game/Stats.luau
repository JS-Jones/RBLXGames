--!strict
--[[
	Game/Stats: saved wins, matches played and each player's adaptive bot skill (gameplay-engineer).
	Real players go through lib/Data (session-locked, autosave); test stand-ins (any non-Player Instance) live in
	memory only and never touch a DataStore.

	Stats.Start(opts?)        opts.store = a DataStore-like (tests); hooks PlayerAdded via lib/Data
	Stats.get(p) -> { wins, played, botSkill }   (defaults until loaded)
	Stats.ready(p) -> boolean the save finished loading (until then a match still plays, results apply on load)
	Stats.record(p, won, vsBot)  +1 played, +1 win if won; vs a bot nudges botSkill (Config.Bot.StepUp/StepDown);
	                             updates the "Wins" leaderstat and the Wins attribute
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(ReplicatedStorage.Lib.Data)

local Stats = {}

local store: any = nil
local memory: { [Instance]: { [string]: any } } = {}

local function isPlayer(p: Instance): boolean
	return p:IsA("Player")
end

local function showWins(p: Instance, wins: number)
	p:SetAttribute("Wins", wins)
	local ls = p:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = p
	end
	local v = ls:FindFirstChild("Wins") :: IntValue?
	if not v then
		local nv = Instance.new("IntValue")
		nv.Name = "Wins"
		nv.Parent = ls
		v = nv
	end
	(v :: IntValue).Value = wins
end

function Stats.Start(opts: { store: any? }?)
	if store then
		return
	end
	local o = opts or {}
	store = Data.new(Config.Data.StoreName, Config.Data.Defaults, {
		sessionLock = true,
		store = o.store,
	})
	store:OnLoaded(function(player: Player, d)
		showWins(player, d.wins or 0)
	end)
	store:Start()
	Players.PlayerAdded:Connect(function(player)
		showWins(player, 0)
	end)
end

function Stats.get(p: Instance): { [string]: any }
	if isPlayer(p) and store then
		local d = store:Get(p :: Player)
		if d then
			return d
		end
	end
	local m = memory[p]
	if not m then
		m = table.clone(Config.Data.Defaults)
		memory[p] = m
		p.Destroying:Connect(function()
			memory[p] = nil
		end)
	end
	return m
end

function Stats.ready(p: Instance): boolean
	if isPlayer(p) and store then
		return store:IsLoaded(p :: Player)
	end
	return true
end

function Stats.record(p: Instance, won: boolean, vsBot: boolean)
	local function apply(d: { [string]: any })
		d.played = (d.played or 0) + 1
		if won then
			d.wins = (d.wins or 0) + 1
		end
		if vsBot then
			local s = d.botSkill or Config.Bot.StartSkill
			s += if won then Config.Bot.StepUp else -Config.Bot.StepDown
			d.botSkill = math.clamp(s, 0, 1)
		end
	end
	if isPlayer(p) and store and store:Get(p :: Player) then
		store:Update(p :: Player, apply)
	else
		apply(Stats.get(p))
	end
	showWins(p, Stats.get(p).wins or 0)
end

return Stats
