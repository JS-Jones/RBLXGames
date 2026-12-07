--!strict
-- Boards: leaderstats (Best, Cycle), the global top 10 and the cycle best (GDD 14; design/contract.md 5.3, 7.5).
-- The cliff boards themselves are client-rendered by UI/Boards from these values.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content)
local Registry = require(script.Parent.Registry)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Boards = {}

local names: { [number]: string } = {}
local refreshing = false
local nextRefresh = 0

local function leaderstats(ps: PState)
	local p = ps.player
	if not p then
		return
	end
	local ls = p:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		local best = Instance.new("IntValue")
		best.Name = Content.Leaderstats.Best
		best.Parent = ls
		local cyc = Instance.new("IntValue")
		cyc.Name = Content.Leaderstats.Cycle
		cyc.Parent = ls
		ls.Parent = p
	end
	local folder = ls :: Instance
	local best = folder:FindFirstChild(Content.Leaderstats.Best)
	local cyc = folder:FindFirstChild(Content.Leaderstats.Cycle)
	if best and best:IsA("IntValue") then
		best.Value = math.floor(ps.data.bestScore or 0)
	end
	if cyc and cyc:IsA("IntValue") then
		cyc.Value = math.floor(ps.cyclePoints)
	end
end

local function nameOf(userId: number): string
	local cached = names[userId]
	if cached then
		return cached
	end
	local live = Players:GetPlayerByUserId(userId)
	if live then
		names[userId] = live.DisplayName
		return live.DisplayName
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(n) == "string" then
		names[userId] = n
		return n
	end
	return "#" .. tostring(userId)
end

local function refreshGlobal()
	if refreshing then
		return
	end
	local store = Sys.Save and Sys.Save.bestStore()
	if not store then
		return
	end
	refreshing = true
	task.spawn(function()
		local ok, err = pcall(function()
			local pages = store:GetSortedAsync(false, 10)
			local page = pages:GetCurrentPage()
			local list = {}
			for _, entry in page do
				local uid = tonumber(entry.key)
				if uid and #list < 10 then
					table.insert(list, { userId = uid, name = nameOf(uid), score = entry.value })
				end
			end
			local gs = Sys.gameState
			if gs then
				gs:SetAttribute("GlobalTop", HttpService:JSONEncode(list))
			end
		end)
		if not ok then
			warn("[Boards] global top refresh failed:", err)
		end
		refreshing = false
	end)
end

-- Called at 1 Hz from Game.Step.
function Boards.step()
	for _, ps in Registry.all() do
		if ps.loaded then
			leaderstats(ps)
		end
	end
	if os.clock() >= nextRefresh then
		nextRefresh = os.clock() + Config.Data.GlobalRefresh
		refreshGlobal()
	end
end

function Boards.Start()
	local gs = Sys.gameState
	if gs and gs:GetAttribute("GlobalTop") == nil then
		gs:SetAttribute("GlobalTop", "[]")
	end
	nextRefresh = os.clock() + 5
end

return Boards
