--!strict
--[[
	Control/Snatcher: the Control half of the Snatch (contract §5.7; advice 3). View/SnatchView (ui-engineer) owns the
	geometry on rendered positions, the lock-on and Buttons.setSnatch. This module:
	  Pilot.snatch(id, pos?)   fires Snatch(id) and starts the lunge at once (Pilot.lunge), homing on the target's
	                           rendered position (its character, or the Postbird from the "Actors" stream; pos as the
	                           fallback). A refusal (snatchEnd "refused") aborts the lunge.
	  the DASH key / button    becomes SNATCH while SnatchView.target() is set (Pilot.snatchHook -> SnatchView.press)
	  the glint                opens the counter: DASH goes out even on cooldown (Pilot.glint)

	Snatcher.Start()
	Snatcher.target(): string?        SnatchView's locked target
	Snatcher.actors(): { [string]: { pos: Vector3, t: number } }   the latest stream positions ("h<n>", "n<k>")
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Pilot = require(script.Parent.Pilot)
local Buttons = require(script.Parent.Buttons)

local S = Config.Snatch

local Snatcher = {}

local actors: { [string]: { pos: Vector3, t: number } } = {}

function Snatcher.actors(): { [string]: { pos: Vector3, t: number } }
	return actors
end

local function posOf(key: string): Vector3?
	local uid = string.match(key, "^p(%-?%d+)$")
	if uid then
		local p = Players:GetPlayerByUserId(tonumber(uid) :: number)
		local c = p and p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		return if r and r:IsA("BasePart") then r.Position else nil
	end
	local a = actors[key]
	return a and a.pos
end

local function fire(name: string, ...: any)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local re = remotes and remotes:FindFirstChild(name)
	if re and re:IsA("RemoteEvent") then
		re:FireServer(...)
	end
end

local function snatchView(): any
	local view = script.Parent.Parent:FindFirstChild("View")
	local mod = view and view:FindFirstChild("SnatchView")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok then
			return res
		end
	end
	return nil
end

function Snatcher.target(): string?
	local sv = snatchView()
	if sv and type(sv.target) == "function" then
		local ok, t = pcall(sv.target)
		if ok and type(t) == "string" then
			return t
		end
	end
	return nil
end

-- the local lunge (advice 3): the remote and the lunge start in the same frame
local function snatch(id: string, pos: Vector3?)
	if type(id) ~= "string" then
		return
	end
	fire("Snatch", id)
	local fallback = pos
	Pilot.lunge(function(): Vector3?
		return posOf(id) or fallback
	end, S.Lunge)
end

-- the DASH key / button while a target is locked
local function trySnatch(): boolean
	if not Snatcher.target() then
		return false
	end
	local sv = snatchView()
	if sv and type(sv.press) == "function" then
		local ok, res = pcall(sv.press)
		return ok and res == true
	end
	return false
end

function Snatcher.Start()
	Pilot.snatch = snatch
	Pilot.snatchHook = trySnatch
	Buttons.onSnatch = function()
		local Input = require(script.Parent.Input) :: any
		Input.requestDash()
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		if not remotes then
			return
		end
		local ev = remotes:WaitForChild("GameEvent", 30)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(kind: any, data: any)
				if type(data) ~= "table" then
					return
				end
				if kind == "snatchEnd" and data.result == "refused" then
					Pilot.abortLunge()
				elseif kind == "glint" and type(data.t0) == "number" then
					Pilot.glint(data.t0 + S.CounterWindow + S.LagCap)
				end
			end)
		end
		local st = remotes:WaitForChild("Actors", 30)
		if st and st:IsA("UnreliableRemoteEvent") then
			st.OnClientEvent:Connect(function(buf: any)
				if typeof(buf) ~= "buffer" then
					return
				end
				local now = workspace:GetServerTimeNow()
				for _, a in Rules.unpackActors(buf) do
					local key = (if a.kind == 1 then "h" else "n") .. tostring(a.id)
					actors[key] = { pos = a.pos, t = now }
				end
			end)
		end
	end)
end

return Snatcher
