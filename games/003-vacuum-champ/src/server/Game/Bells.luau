--!strict
--[[
	Game/Bells: the 3 bells (GDD 3, 10.2): bell changes, the staged shrink, player-count scaling, lighting presets.
	Bells.step(elapsed)   Bells.current(): number   Bells.scaling(): Rules.Scaling   Bells.force(n)   Bells.reset()
	Workspace attributes: Bell (0 outside a round), BellEndsAt (server time).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Bells = {}

local cur = 0
local scale: Rules.Scaling = Rules.scaling(1)

local function sky(preset: string)
	local server = ServerScriptService:FindFirstChild("Server")
	local world = server and server:FindFirstChild("World")
	local mod = world and world:FindFirstChild("Sky")
	if mod and mod:IsA("ModuleScript") then
		pcall(function()
			local Sky = require(mod) :: any
			if type(Sky.apply) == "function" then
				Sky.apply(preset)
			end
		end)
	end
end

local function recount()
	local n = 0
	for _, a in Ctx.S.Actors.all() do
		if not a.out then
			n += 1
		end
	end
	scale = Rules.scaling(math.max(1, n))
end

function Bells.current(): number
	return math.max(cur, 1)
end

function Bells.scaling(): Rules.Scaling
	return scale
end

function Bells.recount()
	recount()
end

local function onBell(n: number)
	cur = n
	recount()
	local now = Ctx.now()
	workspace:SetAttribute("Bell", n)
	workspace:SetAttribute("BellEndsAt", now + math.max(0, n * Config.Bells.Length - Kit.Rounds.elapsed()))
	if n == 1 then
		sky("Base")
		return
	end
	Ctx.S.Scoring.bellFree(n)
	Ctx.S.Ragdoll.step(0)
	for _, a in Ctx.S.Actors.all() do
		Ctx.S.Ragdoll.cancelPull(a)
	end
	if Config.ShrinkBells[n] then
		for _, a in Ctx.S.Actors.all() do
			if not a.out then
				local to = Rules.shrink(a.size)
				if a.binned then
					a.size = to
					Kit.Handles.setAttr(a.h, "Size", to)
				else
					Ctx.S.Sizes.apply(a, to, Config.ShrinkTime)
				end
				Ctx.emit(a.h, "shrink", { size = to })
				Ctx.S.Scoring.tip(a.h, "FirstShrink")
			end
		end
	end
	Ctx.S.Nozzle.bell()
	Ctx.emitAll("bell", { n = n })
	sky("Bell" .. n)
end

function Bells.step(elapsed: number)
	local n = Rules.bellAt(elapsed)
	if n > cur then
		for b = cur + 1, n do
			onBell(b)
		end
	end
end

function Bells.force(n: number)
	for b = cur + 1, math.clamp(n, 1, Config.Bells.Count) do
		onBell(b)
	end
end

function Bells.reset()
	cur = 0
	workspace:SetAttribute("Bell", 0)
	workspace:SetAttribute("BellEndsAt", 0)
	recount()
	sky("Base")
end

return Bells
